import 'package:flutter/foundation.dart';

class ApiConfig {
  static const String localUrl = 'http://localhost:5000/api';
  static const String _nativeProdUrl = 'https://nt-material-management-sys-api.onrender.com/api';
  static const String _webProdUrl = '/api';
  static const String prodUrl = kIsWeb ? _webProdUrl : _nativeProdUrl;

  /// Compile-time environment override if provided via `--dart-define=API_BASE_URL=...`
  static const String _envUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');

  /// Base API URL.
  /// - Uses `--dart-define=API_BASE_URL=...` when explicitly provided.
  /// - In release mode on Web, uses relative `/api` (first-party Netlify proxy).
  /// - In release mode on Native, uses the Render HTTPS API URL.
  /// - In debug mode, uses localhost.
  static String get baseUrl {
    if (_envUrl.isNotEmpty) {
      return _envUrl;
    }
    return kReleaseMode ? prodUrl : localUrl;
  }

  /// Network timeout for requests
  static const Duration defaultTimeout = Duration(seconds: 30);
}
