import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../config/api_config.dart';
import 'api_client.dart';
import 'token_storage_service.dart';
import 'role_service.dart';

class UserInfo {
  final int userId;
  final String username;
  final String email;
  final bool isAdmin;
  final String? tenantId;
  final String? tenantName;
  final String? database;

  const UserInfo({
    required this.userId,
    required this.username,
    required this.email,
    required this.isAdmin,
    this.tenantId,
    this.tenantName,
    this.database,
  });

  factory UserInfo.fromJson(Map<String, dynamic> json) {
    return UserInfo(
      userId: json['userId'] as int? ?? 0,
      username: json['username'] as String? ?? '',
      email: json['email'] as String? ?? '',
      isAdmin: json['isAdmin'] as bool? ?? false,
      tenantId: json['tenantId'] as String?,
      tenantName: json['tenantName'] as String?,
      database: json['database'] as String?,
    );
  }
}

class LoginResult {
  final bool success;
  final String message;
  final bool mustChangePassword;
  final bool requiresMfa;
  final String? mfaChallengeToken;

  const LoginResult({
    required this.success,
    required this.message,
    this.mustChangePassword = false,
    this.requiresMfa = false,
    this.mfaChallengeToken,
  });
}

/// Central authentication state management service for NT-MMS.
/// Follows existing Controller->Service architecture conventions with ApiResponse unwrapping.
class AuthService extends ChangeNotifier {
  static final AuthService instance = AuthService._internal();

  AuthService._internal() {
    // Hook into ApiClient for automatic silent refresh and session expiration routing
    ApiClient.instance.refreshTokenHandler = silentRefresh;
    ApiClient.instance.onSessionExpired = _handleSessionExpired;
  }

  bool _isInitialized = false;
  bool _isLoggedIn = false;
  bool _mustChangePassword = false;
  bool _persistSession = true;
  UserInfo? _currentUser;
  MyPermissions? _myPermissions;

  bool get isInitialized => _isInitialized;
  bool get isLoggedIn => _isLoggedIn;
  bool get mustChangePassword => _mustChangePassword;
  UserInfo? get currentUser => _currentUser;
  MyPermissions? get myPermissions => _myPermissions;

  /// Fetches and caches the granted permissions for the active session.
  Future<void> refreshPermissions() async {
    if (!_isLoggedIn) {
      _myPermissions = null;
      notifyListeners();
      return;
    }

    try {
      _myPermissions = await RoleService.fetchMyPermissions();
    } catch (e) {
      debugPrint('Failed to load user permissions: $e');
      if (_currentUser?.isAdmin == true) {
        _myPermissions = MyPermissions(isAdmin: true, permissions: []);
      } else {
        _myPermissions = MyPermissions(isAdmin: false, permissions: []);
      }
    }
    notifyListeners();
  }

  /// Fast permission bootstrap: admins already carry `isAdmin` in their verified JWT,
  /// so UI can render immediately while permissions refresh in the background.
  Future<void> _loadPermissionsFast() async {
    if (_currentUser?.isAdmin == true) {
      _myPermissions = MyPermissions(isAdmin: true, permissions: []);
      notifyListeners();
      unawaited(refreshPermissions());
    } else {
      await refreshPermissions();
    }
  }

  static UserInfo? _parseUserFromJwt(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      var normalized = base64Url.normalize(parts[1]);
      final payloadString = utf8.decode(base64Url.decode(normalized));
      final Map<String, dynamic> payload = jsonDecode(payloadString);
      final userIdStr = payload['nameid'] ?? payload['sub'] ?? '0';
      final userId = int.tryParse(userIdStr.toString()) ?? 0;
      final username = payload['unique_name'] ?? payload['name'] ?? '';
      final email = payload['email'] ?? '';
      final isAdmin = payload['isAdmin'] == 'true' || payload['isAdmin'] == true;
      final tenantId = payload['tenantId'] as String?;
      final tenantName = payload['tenantName'] as String?;
      final database = payload['locationCode'] as String?;
      return UserInfo(
        userId: userId,
        username: username,
        email: email,
        isAdmin: isAdmin,
        tenantId: tenantId,
        tenantName: tenantName,
        database: database,
      );
    } catch (_) {
      return null;
    }
  }

  static bool _isJwtExpired(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return true;
      final normalized = base64Url.normalize(parts[1]);
      final payloadString = utf8.decode(base64Url.decode(normalized));
      final Map<String, dynamic> payload = jsonDecode(payloadString);
      final exp = payload['exp'];
      if (exp is! num) return true;
      final expiry = DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000, isUtc: true);
      return DateTime.now().toUtc().isAfter(expiry.subtract(const Duration(seconds: 30)));
    } catch (_) {
      return true;
    }
  }

  String get _authBaseUrl => '${ApiConfig.baseUrl}/auth';

  /// Initializes session state at app startup.
  /// On Web: silently queries /api/auth/refresh-web to check for valid HttpOnly cookie.
  /// On Native: checks secure storage for stored access token; if missing/expired, attempts silentRefresh().
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      if (kIsWeb) {
        // On web, access token is lost on page refresh; attempt silent re-acquisition via HttpOnly cookie
        final success = await silentRefresh();
        if (success) {
          _isLoggedIn = true;
          await _loadPermissionsFast();
        }
      } else {
        final token = await TokenStorageService.instance.getAccessToken();
        if (token != null && token.isNotEmpty && !_isJwtExpired(token)) {
          _isLoggedIn = true;
          _currentUser ??= _parseUserFromJwt(token);
          await _loadPermissionsFast();
        } else {
          // Access token is missing or expired: try silent refresh using stored refresh token
          final refreshed = await silentRefresh();
          if (refreshed) {
            _isLoggedIn = true;
            final newToken = await TokenStorageService.instance.getAccessToken();
            if (newToken != null && newToken.isNotEmpty) {
              _currentUser ??= _parseUserFromJwt(newToken);
            }
            await _loadPermissionsFast();
          } else {
            await TokenStorageService.instance.clearTokens();
          }
        }
      }
    } catch (_) {
      _isLoggedIn = false;
    } finally {
      _isInitialized = true;
      notifyListeners();
    }
  }

  /// Authenticates user with username & password.
  Future<LoginResult> login(
    String username,
    String password, {
    String? deviceInfo,
    bool rememberMe = true,
  }) async {
    try {
      final response = await ApiClient.instance.post(
        '$_authBaseUrl/login',
        body: {
          'username': username.trim(),
          'password': password,
          'deviceInfo': deviceInfo ?? (kIsWeb ? 'Web Browser' : defaultTargetPlatform.name),
          'rememberMe': rememberMe,
        },
        skipAuthRetry: true,
      );

      final body = ApiClient.instance.decodeResponse(response);
      final success = body['success'] as bool? ?? false;
      final message = body['message'] as String? ?? '';
      final data = body['data'] as Map<String, dynamic>?;

      if (!success || data == null) {
        return LoginResult(success: false, message: message.isNotEmpty ? message : 'Invalid credentials.');
      }

      // Check if MFA is required
      final requiresMfa = data['requiresMfa'] as bool? ?? false;
      if (requiresMfa) {
        return LoginResult(
          success: true,
          message: message,
          requiresMfa: true,
          mfaChallengeToken: data['mfaChallengeToken'] as String?,
        );
      }

      final accessToken = data['accessToken'] as String?;
      final refreshToken = data['refreshToken'] as String?;
      final mustChange = data['mustChangePassword'] as bool? ?? false;
      final isPersistent = data['isPersistent'] as bool? ?? rememberMe;

      if (accessToken != null) {
        _persistSession = isPersistent;
        await TokenStorageService.instance.saveTokens(
          accessToken: accessToken,
          refreshToken: refreshToken,
          persist: isPersistent,
        );

        if (data['user'] != null) {
          _currentUser = UserInfo.fromJson(data['user'] as Map<String, dynamic>);
        } else {
          _currentUser = _parseUserFromJwt(accessToken);
        }

        _mustChangePassword = mustChange;
        _isLoggedIn = true;
        ApiClient.instance.clearCache();
        await _loadPermissionsFast();

        return LoginResult(
          success: true,
          message: message,
          mustChangePassword: mustChange,
        );
      }

      return LoginResult(success: false, message: 'Missing token in authentication response.');
    } on ApiException catch (e) {
      return LoginResult(success: false, message: e.message);
    } catch (e) {
      return LoginResult(success: false, message: 'Authentication error: $e');
    }
  }

  /// Second-step verification for MFA challenge during login.
  Future<LoginResult> verifyMfaLogin(
    String challengeToken,
    String code, {
    String? deviceInfo,
    bool rememberMe = true,
  }) async {
    try {
      final response = await ApiClient.instance.post(
        '$_authBaseUrl/mfa/login',
        body: {
          'challengeToken': challengeToken,
          'code': code.trim(),
          'deviceInfo': deviceInfo ?? (kIsWeb ? 'Web Browser' : defaultTargetPlatform.name),
          'rememberMe': rememberMe,
        },
        skipAuthRetry: true,
      );

      final body = ApiClient.instance.decodeResponse(response);
      final success = body['success'] as bool? ?? false;
      final message = body['message'] as String? ?? '';
      final data = body['data'] as Map<String, dynamic>?;

      if (!success || data == null) {
        return LoginResult(success: false, message: message.isNotEmpty ? message : 'Invalid MFA code.');
      }

      final accessToken = data['accessToken'] as String?;
      final refreshToken = data['refreshToken'] as String?;
      final mustChange = data['mustChangePassword'] as bool? ?? false;
      final isPersistent = data['isPersistent'] as bool? ?? rememberMe;

      if (accessToken != null) {
        _persistSession = isPersistent;
        await TokenStorageService.instance.saveTokens(
          accessToken: accessToken,
          refreshToken: refreshToken,
          persist: isPersistent,
        );

        if (data['user'] != null) {
          _currentUser = UserInfo.fromJson(data['user'] as Map<String, dynamic>);
        } else {
          _currentUser = _parseUserFromJwt(accessToken);
        }

        _mustChangePassword = mustChange;
        _isLoggedIn = true;
        ApiClient.instance.clearCache();
        await _loadPermissionsFast();

        return LoginResult(
          success: true,
          message: message,
          mustChangePassword: mustChange,
        );
      }

      return LoginResult(success: false, message: 'Missing token in MFA response.');
    } on ApiException catch (e) {
      return LoginResult(success: false, message: e.message);
    } catch (e) {
      return LoginResult(success: false, message: 'MFA verification failed: $e');
    }
  }

  /// Performs transparent Refresh Token Rotation (RTR).
  /// - Web: Calls /api/auth/refresh-web with HttpOnly cookie.
  /// - Native: Calls /api/auth/refresh with body refresh token from secure storage.
  Future<bool> silentRefresh() async {
    try {
      if (kIsWeb) {
        final response = await ApiClient.instance.post(
          '$_authBaseUrl/refresh-web',
          skipAuthRetry: true,
        );
        if (response.statusCode == 200) {
          final body = jsonDecode(response.body) as Map<String, dynamic>;
          final data = body['data'] as Map<String, dynamic>?;
          final newAccessToken = data?['accessToken'] as String?;
          final isPersistent = data?['isPersistent'] as bool? ?? _persistSession;
          _persistSession = isPersistent;
          if (newAccessToken != null) {
            await TokenStorageService.instance.saveTokens(
              accessToken: newAccessToken,
              persist: isPersistent,
            );
            if (data?['user'] != null) {
              _currentUser = UserInfo.fromJson(data!['user'] as Map<String, dynamic>);
            } else {
              _currentUser ??= _parseUserFromJwt(newAccessToken);
            }
            if (_isLoggedIn) {
              await refreshPermissions();
            }
            return true;
          }
        }
      } else {
        final currentRefreshToken = await TokenStorageService.instance.getRefreshToken();
        if (currentRefreshToken == null || currentRefreshToken.isEmpty) {
          return false;
        }

        final response = await ApiClient.instance.post(
          '$_authBaseUrl/refresh',
          body: {'refreshToken': currentRefreshToken},
          skipAuthRetry: true,
        );

        if (response.statusCode == 200) {
          final body = jsonDecode(response.body) as Map<String, dynamic>;
          final data = body['data'] as Map<String, dynamic>?;
          final newAccessToken = data?['accessToken'] as String?;
          final newRefreshToken = data?['refreshToken'] as String?;
          final isPersistent = data?['isPersistent'] as bool? ?? _persistSession;
          _persistSession = isPersistent;

          if (newAccessToken != null) {
            await TokenStorageService.instance.saveTokens(
              accessToken: newAccessToken,
              refreshToken: newRefreshToken,
              persist: isPersistent,
            );
            if (data?['user'] != null) {
              _currentUser = UserInfo.fromJson(data!['user'] as Map<String, dynamic>);
            } else {
              _currentUser ??= _parseUserFromJwt(newAccessToken);
            }
            if (_isLoggedIn) {
              await refreshPermissions();
            }
            return true;
          }
        }
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Logs out the user and clears all local and session tokens.
  Future<void> logout() async {
    try {
      final refreshToken = await TokenStorageService.instance.getRefreshToken();
      await ApiClient.instance.post(
        '$_authBaseUrl/logout',
        body: {'refreshToken': refreshToken},
      );
    } catch (_) {
      // Best effort logout on server
    } finally {
      ApiClient.instance.clearCache();
      await TokenStorageService.instance.clearTokens();
      _isLoggedIn = false;
      _currentUser = null;
      _myPermissions = null;
      _mustChangePassword = false;
      notifyListeners();
    }
  }

  /// Changes the user's password.
  Future<bool> changePassword(String currentPassword, String newPassword) async {
    try {
      final response = await ApiClient.instance.post(
        '$_authBaseUrl/change-password',
        body: {
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        },
      );

      final body = ApiClient.instance.decodeResponse(response);
      final success = body['success'] as bool? ?? false;
      if (success) {
        _mustChangePassword = false;
        notifyListeners();
      }
      return success;
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to change password: $e');
    }
  }

  /// Requests MFA enrollment secret and QR code URI.
  Future<Map<String, String>> setupMfa() async {
    final response = await ApiClient.instance.post('$_authBaseUrl/mfa/setup');
    final body = ApiClient.instance.decodeResponse(response);
    final data = body['data'] as Map<String, dynamic>? ?? {};
    return {
      'secretKey': data['secretKey'] as String? ?? '',
      'otpAuthUri': data['otpAuthUri'] as String? ?? '',
    };
  }

  /// Confirms MFA activation with user-provided 6-digit code.
  Future<bool> verifyAndEnableMfa(String secretKey, String code) async {
    final response = await ApiClient.instance.post(
      '$_authBaseUrl/mfa/verify',
      body: {
        'secretKey': secretKey,
        'code': code.trim(),
      },
    );
    final body = ApiClient.instance.decodeResponse(response);
    return body['success'] as bool? ?? false;
  }

  void _handleSessionExpired() {
    ApiClient.instance.clearCache();
    TokenStorageService.instance.clearTokens();
    _isLoggedIn = false;
    _currentUser = null;
    _myPermissions = null;
    notifyListeners();
  }
}
