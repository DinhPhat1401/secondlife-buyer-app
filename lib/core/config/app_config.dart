import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AppConfig {
  static const String appName = 'SecondLife';
  static const String appVersion = '1.0.0';

  static const String _storageKey = 'sl_buyer_custom_base_url';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  static String? _customBaseUrl;

  /// Tự động load URL máy chủ đã lưu từ bộ nhớ an toàn khi khởi chạy app
  static Future<void> init() async {
    try {
      final saved = await _storage.read(key: _storageKey);
      if (saved != null && saved.trim().isNotEmpty) {
        final isLocalDev =
            saved.contains('127.0.0.1') || saved.contains('10.0.2.2');
        if (isLocalDev && !kDebugMode) {
          await _storage.delete(key: _storageKey);
          _customBaseUrl = null;
        } else {
          _customBaseUrl = _cleanUrl(saved.trim());
        }
      }
    } catch (_) {}
  }

  /// Cập nhật và lưu bền vững URL máy chủ (hỗ trợ Ngrok HTTPS, IP nội bộ, USB)
  static Future<void> setCustomBaseUrl(String? url) async {
    if (url == null || url.trim().isEmpty) {
      _customBaseUrl = null;
      try {
        await _storage.delete(key: _storageKey);
      } catch (_) {}
      return;
    }

    final cleaned = _cleanUrl(url.trim());
    _customBaseUrl = cleaned;
    try {
      await _storage.write(key: _storageKey, value: cleaned);
    } catch (_) {}
  }

  static String _cleanUrl(String raw) {
    var url = raw.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    return url;
  }

  static const String defaultProductionUrl =
      'https://be-secondlife.onrender.com';
  static const String fallbackNgrokUrl =
      'https://clinking-slicing-visibly.ngrok-free.dev';

  /// Default API Origin (can be overridden with --dart-define=API_BASE_URL=...)
  static String get baseUrl {
    if (_customBaseUrl != null && _customBaseUrl!.isNotEmpty) {
      return _customBaseUrl!;
    }

    const definedUrl = String.fromEnvironment('API_BASE_URL');
    if (definedUrl.isNotEmpty) {
      return _cleanUrl(definedUrl);
    }

    // Default to deployed Render backend
    return defaultProductionUrl;
  }

  /// WebSocket URL for STOMP over SockJS
  static String get wsUrl {
    final base = baseUrl;
    if (base.startsWith('https://')) {
      return '${base.replaceFirst('https://', 'wss://')}/ws';
    } else if (base.startsWith('http://')) {
      return '${base.replaceFirst('http://', 'ws://')}/ws';
    }
    return '$base/ws';
  }

  /// Connection timeout settings
  static const Duration connectTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 60);

  // Pagination defaults
  static const int defaultPageSize = 10;

  /// Google OAuth Web Client ID (used as serverClientId / audience for ID token verification)
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '473663185250-h6iu28cqthfjien8hup8ng91tih0ve5u.apps.googleusercontent.com',
  );

  /// Optional Google OAuth iOS Client ID (override via --dart-define=GOOGLE_IOS_CLIENT_ID=...)
  static const String googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
    defaultValue: '',
  );
}
