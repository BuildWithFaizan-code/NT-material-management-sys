import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'http_client_factory.dart';
import 'token_storage_service.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic data;

  ApiException(this.message, {this.statusCode, this.data});

  @override
  String toString() => 'ApiException: $message (status: $statusCode)';
}

class _CachedHttpResponse {
  final http.Response response;
  final DateTime expiresAt;
  const _CachedHttpResponse(this.response, this.expiresAt);
  bool get isValid => DateTime.now().isBefore(expiresAt);
}

/// Single shared HTTP client wrapper for the NT-MMS application.
/// Satisfies Phase 2 & Phase 3 requirements:
/// - Automatically injects `Authorization: Bearer <token>`
/// - Adds "X-Client-Platform" header ("web" vs native)
/// - Intercepts 401 responses, performs transparent silent refresh, and retries request
/// - Dispatches session expiration on failure to route user cleanly to login
/// - Coalesces concurrent identical GET requests & caches GET responses with automatic write invalidation
class ApiClient {
  static final ApiClient instance = ApiClient._internal();

  ApiClient._internal() : _client = getPlatformHttpClient();

  final http.Client _client;
  static const Duration _timeout = ApiConfig.defaultTimeout;
  static const int _maxCacheEntries = 120;

  // Short-lived in-memory GET cache & in-flight request deduplication
  final Map<String, _CachedHttpResponse> _getCache = {};
  final Map<String, Future<http.Response>> _inFlightGets = {};

  // Callback registered by AuthService or App to trigger redirection on expired session
  VoidCallback? onSessionExpired;

  // Function reference for silent refresh provided by AuthService to prevent circular DI
  Future<bool> Function()? refreshTokenHandler;

  bool _isRefreshing = false;

  /// Clears all cached GET responses (e.g., on logout or user switch).
  void clearCache() {
    _getCache.clear();
  }

  /// Extracts the controller resource segment after `/api/` (e.g. `materialreceipt`).
  static String _extractResourceKey(Uri uri) {
    final segments = uri.pathSegments.map((s) => s.toLowerCase()).toList();
    final apiIdx = segments.indexOf('api');
    if (apiIdx >= 0 && apiIdx + 1 < segments.length) {
      return segments[apiIdx + 1];
    }
    return segments.isNotEmpty ? segments.first : '';
  }

  static bool _isCacheableGet(Uri uri, Map<String, String>? headers) {
    if (headers != null) {
      final cc = headers['Cache-Control'] ?? headers['cache-control'] ?? '';
      if (cc.toLowerCase().contains('no-cache')) return false;
    }
    if (uri.queryParameters['noCache']?.toLowerCase() == 'true') return false;

    final resource = _extractResourceKey(uri);
    if (resource == 'auth' ||
        resource == 'users' ||
        resource == 'roles' ||
        resource == 'ai' ||
        resource == 'health') {
      return false;
    }
    return true;
  }

  static Duration _resolveGetTtl(Uri uri) {
    final lowerPath = uri.path.toLowerCase();
    if (lowerPath.contains('next') || lowerPath.contains('preview')) {
      return const Duration(seconds: 3);
    }
    final resource = _extractResourceKey(uri);
    if (lowerPath.contains('/lookups') ||
        lowerPath.contains('/books') ||
        lowerPath.contains('/shades') ||
        resource.contains('master') ||
        resource.contains('nonstockable')) {
      return const Duration(seconds: 60);
    }
    return const Duration(seconds: 15);
  }

  void _invalidateForWrite(Uri uri) {
    final resource = _extractResourceKey(uri);
    if (resource.isEmpty) return;

    final isMasterWrite = resource.contains('master') || resource.contains('nonstockable');
    _getCache.removeWhere((key, _) {
      final lowerKey = key.toLowerCase();
      if (lowerKey.contains('/api/$resource') || lowerKey.contains('/api/dashboard')) {
        return true;
      }
      if (isMasterWrite && lowerKey.contains('/lookups')) {
        return true;
      }
      return false;
    });
  }

  void _putCache(String key, http.Response response, Duration ttl) {
    if (_getCache.length >= _maxCacheEntries) {
      // Evict expired first, then oldest entry
      _getCache.removeWhere((_, v) => !v.isValid);
      if (_getCache.length >= _maxCacheEntries && _getCache.isNotEmpty) {
        _getCache.remove(_getCache.keys.first);
      }
    }
    _getCache[key] = _CachedHttpResponse(response, DateTime.now().add(ttl));
  }

  Map<String, String> _buildHeaders(Map<String, String>? customHeaders, String? token) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'X-Client-Platform': kIsWeb ? 'web' : 'native',
    };

    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    if (customHeaders != null) {
      headers.addAll(customHeaders);
    }

    return headers;
  }

  /// Sends a GET request (with in-flight deduplication and short-lived TTL caching)
  Future<http.Response> get(
    String url, {
    Map<String, String>? headers,
    Map<String, String>? queryParams,
    bool forceRefresh = false,
  }) async {
    var uri = Uri.parse(url);
    if (queryParams != null && queryParams.isNotEmpty) {
      uri = uri.replace(queryParameters: queryParams);
    }

    final cacheable = !forceRefresh && _isCacheableGet(uri, headers);
    final cacheKey = uri.toString();

    if (cacheable) {
      final cached = _getCache[cacheKey];
      if (cached != null && cached.isValid) {
        return cached.response;
      }

      // Coalesce concurrent identical GET requests into a single network round-trip
      final inFlight = _inFlightGets[cacheKey];
      if (inFlight != null) {
        return inFlight;
      }
    }

    final future = _sendWithRetry(() async {
      final token = await TokenStorageService.instance.getAccessToken();
      return _client.get(uri, headers: _buildHeaders(headers, token)).timeout(_timeout);
    });

    if (!cacheable) {
      return future;
    }

    _inFlightGets[cacheKey] = future;
    try {
      final response = await future;
      if (response.statusCode == 200) {
        _putCache(cacheKey, response, _resolveGetTtl(uri));
      }
      return response;
    } finally {
      _inFlightGets.remove(cacheKey);
    }
  }

  /// Sends a POST request
  Future<http.Response> post(
    String url, {
    Map<String, String>? headers,
    Object? body,
    bool skipAuthRetry = false,
  }) async {
    final uri = Uri.parse(url);
    final response = await _sendWithRetry(
      () async {
        final token = await TokenStorageService.instance.getAccessToken();
        return _client
            .post(
              uri,
              headers: _buildHeaders(headers, token),
              body: body is String ? body : (body != null ? jsonEncode(body) : null),
            )
            .timeout(_timeout);
      },
      skipAuthRetry: skipAuthRetry,
    );
    if (response.statusCode < 400) {
      _invalidateForWrite(uri);
    }
    return response;
  }

  /// Sends a PUT request
  Future<http.Response> put(String url, {Map<String, String>? headers, Object? body}) async {
    final uri = Uri.parse(url);
    final response = await _sendWithRetry(() async {
      final token = await TokenStorageService.instance.getAccessToken();
      return _client
          .put(
            uri,
            headers: _buildHeaders(headers, token),
            body: body is String ? body : (body != null ? jsonEncode(body) : null),
          )
          .timeout(_timeout);
    });
    if (response.statusCode < 400) {
      _invalidateForWrite(uri);
    }
    return response;
  }

  /// Sends a PATCH request
  Future<http.Response> patch(String url, {Map<String, String>? headers, Object? body}) async {
    final uri = Uri.parse(url);
    final response = await _sendWithRetry(() async {
      final token = await TokenStorageService.instance.getAccessToken();
      return _client
          .patch(
            uri,
            headers: _buildHeaders(headers, token),
            body: body is String ? body : (body != null ? jsonEncode(body) : null),
          )
          .timeout(_timeout);
    });
    if (response.statusCode < 400) {
      _invalidateForWrite(uri);
    }
    return response;
  }

  /// Sends a DELETE request
  Future<http.Response> delete(String url, {Map<String, String>? headers, Map<String, String>? queryParams, Object? body}) async {
    var uri = Uri.parse(url);
    if (queryParams != null && queryParams.isNotEmpty) {
      uri = uri.replace(queryParameters: queryParams);
    }
    final response = await _sendWithRetry(() async {
      final token = await TokenStorageService.instance.getAccessToken();
      return _client
          .delete(
            uri,
            headers: _buildHeaders(headers, token),
            body: body is String ? body : (body != null ? jsonEncode(body) : null),
          )
          .timeout(_timeout);
    });
    if (response.statusCode < 400) {
      _invalidateForWrite(uri);
    }
    return response;
  }

  /// Handles 401 interception, silent refresh token rotation, and single retry
  Future<http.Response> _sendWithRetry(
    Future<http.Response> Function() requestFn, {
    bool skipAuthRetry = false,
  }) async {
    try {
      var response = await requestFn();

      if (response.statusCode == 401) {
        if (skipAuthRetry) {
          return response;
        }

        // Avoid recursive refreshing
        if (_isRefreshing) {
          _notifySessionExpired();
          return response;
        }

        if (refreshTokenHandler != null) {
          _isRefreshing = true;
          bool refreshed = false;
          try {
            refreshed = await refreshTokenHandler!();
          } catch (_) {
            refreshed = false;
          } finally {
            _isRefreshing = false;
          }

          if (refreshed) {
            // Retry the original request with new access token
            response = await requestFn();
            if (response.statusCode == 401) {
              _notifySessionExpired();
            }
            return response;
          }
        }

        // Refresh failed or unavailable
        _notifySessionExpired();
      }

      return response;
    } on http.ClientException catch (e) {
      throw ApiException('Network connection failed: ${e.message}');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error occurred: $e');
    }
  }

  void _notifySessionExpired() {
    clearCache();
    onSessionExpired?.call();
  }

  /// Helper to decode JSON response safely and throw ApiException on error
  Map<String, dynamic> decodeResponse(http.Response response) {
    if (response.body.isEmpty) {
      return {};
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        if (response.statusCode >= 400) {
          final msg = decoded['message'] as String? ?? 'Request failed with status ${response.statusCode}';
          throw ApiException(msg, statusCode: response.statusCode, data: decoded['data']);
        }
        return decoded;
      }
      return {'data': decoded};
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Invalid server response format (${response.statusCode})', statusCode: response.statusCode);
    }
  }

  void dispose() {
    _client.close();
  }
}
