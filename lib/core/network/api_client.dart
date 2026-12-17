import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import '../config/app_config.dart';
import '../storage/secure_storage_service.dart';
import 'api_endpoints.dart';
import 'api_response.dart';
import 'error_handler.dart';

class ApiClient {
  late final Dio dio;
  final SecureStorageService storage;

  final _sessionExpiredController = StreamController<void>.broadcast();
  Stream<void> get onSessionExpired => _sessionExpiredController.stream;

  final _policyAcceptanceRequiredController =
      StreamController<void>.broadcast();
  Stream<void> get onPolicyAcceptanceRequired =>
      _policyAcceptanceRequiredController.stream;

  ApiClient({SecureStorageService? storageService})
    : storage = storageService ?? SecureStorageService() {
    dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'ngrok-skip-browser-warning': 'true',
        },
      ),
    );

    dio.interceptors.add(_createAuthInterceptor());
  }

  void updateBaseUrl(String baseUrl) {
    dio.options.baseUrl = baseUrl;
  }

  /// Creates an independent Dio without the auth queue interceptor so token
  /// refresh and post-refresh retries can never deadlock `QueuedInterceptorsWrapper`.
  Dio _createBareDio() {
    return Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        sendTimeout: AppConfig.connectTimeout,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'ngrok-skip-browser-warning': 'true',
        },
      ),
    );
  }

  void _emitSessionExpired() {
    if (!_sessionExpiredController.isClosed) {
      _sessionExpiredController.add(null);
    }
  }

  void _emitPolicyAcceptanceRequired() {
    if (!_policyAcceptanceRequiredController.isClosed) {
      _policyAcceptanceRequiredController.add(null);
    }
  }

  bool _isPolicyAcceptanceRequiredError(DioException error) {
    final response = error.response;
    if (response == null) return false;
    if (response.statusCode == 428) return true;
    final data = response.data;
    if (data is Map) {
      final code = (data['code'] ?? data['errorCode'])?.toString();
      if (code == 'POLICY_ACCEPTANCE_REQUIRED') return true;
    }
    return false;
  }

  /// Returns `true` only when [token] is a valid 3-part JWT whose `exp` claim
  /// is already expired or within [leeway] of expiring. Non-JWT tokens return
  /// `false` so tests and opaque tokens fall back to reactive 401 refresh.
  static bool isJwtExpiringSoon(
    String token, {
    Duration leeway = const Duration(seconds: 30),
  }) {
    final parts = token.split('.');
    if (parts.length != 3) return false;
    try {
      final normalized = base64Url.normalize(parts[1]);
      final payload = jsonDecode(utf8.decode(base64Url.decode(normalized)));
      if (payload is! Map || payload['exp'] is! num) return false;
      final expiry = DateTime.fromMillisecondsSinceEpoch(
        (payload['exp'] as num).toInt() * 1000,
        isUtc: true,
      );
      return DateTime.now().toUtc().add(leeway).isAfter(expiry);
    } catch (_) {
      return false;
    }
  }

  /// Attempts to rotate the stored refresh token and persist the new pair.
  /// Returns the new access token on success.
  /// On terminal auth rejection (400/401/403), clears persisted auth and emits
  /// [onSessionExpired]. On temporary network/5xx errors, preserves auth.
  Future<String?> refreshAccessToken() async {
    final refreshToken = await storage.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      await storage.clearAuth();
      _emitSessionExpired();
      return null;
    }

    final refreshDio = _createBareDio();
    try {
      final refreshResponse = await refreshDio.post(
        ApiEndpoints.refresh,
        data: {'refreshToken': refreshToken},
      );
      final data = refreshResponse.data;
      final payload = data is Map ? (data['data'] ?? data) : null;
      final newAccessToken = payload is Map ? payload['accessToken'] : null;
      final newRefreshToken = payload is Map
          ? (payload['refreshToken'] ?? refreshToken)
          : refreshToken;

      if (newAccessToken == null || newAccessToken.toString().isEmpty) {
        throw StateError('Refresh response did not include an access token');
      }

      await storage.saveTokens(
        accessToken: newAccessToken.toString(),
        refreshToken: newRefreshToken.toString(),
      );
      return newAccessToken.toString();
    } on DioException catch (refreshError) {
      final status = refreshError.response?.statusCode;
      if (status == 400 || status == 401 || status == 403) {
        await storage.clearAuth();
        _emitSessionExpired();
      }
      rethrow;
    } finally {
      refreshDio.close(force: true);
    }
  }

  QueuedInterceptor _createAuthInterceptor() {
    return QueuedInterceptorsWrapper(
      onRequest: (options, handler) async {
        // Dynamically ensure request uses the latest configured baseUrl
        options.baseUrl = AppConfig.baseUrl;
        options.headers['ngrok-skip-browser-warning'] = 'true';

        // Do not attach token for public auth endpoints
        final path = options.path;
        if (!path.startsWith('/api/auth/login') &&
            !path.startsWith('/api/auth/register') &&
            !path.startsWith('/api/auth/google') &&
            !path.startsWith('/api/auth/refresh') &&
            !path.startsWith('/api/auth/forgot-password') &&
            !path.startsWith('/api/auth/reset-password')) {
          var token = await storage.getAccessToken();
          if (token != null &&
              token.isNotEmpty &&
              isJwtExpiringSoon(token)) {
            try {
              final refreshed = await refreshAccessToken();
              if (refreshed != null && refreshed.isNotEmpty) {
                token = refreshed;
              }
            } catch (_) {
              // Keep existing token on temporary outage; if rejected, storage
              // was already cleared and onSessionExpired emitted.
              token = await storage.getAccessToken();
            }
          }
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          } else {
            options.headers.remove('Authorization');
          }
        }
        return handler.next(options);
      },
      onError: (DioException error, handler) async {
        // Emit 428 Policy Acceptance Required signal to open blocking re-consent gate
        if (_isPolicyAcceptanceRequiredError(error)) {
          _emitPolicyAcceptanceRequired();
          return handler.next(error);
        }

        // If 401 Unauthorized on a non-auth endpoint, perform single-flight refresh
        if (error.response?.statusCode == 401 &&
            !error.requestOptions.path.contains('/api/auth/')) {
          if (error.requestOptions.extra['authRetry'] == true) {
            await storage.clearAuth();
            _emitSessionExpired();
            return handler.next(error);
          }

          // Single-flight guard: if an earlier queued 401 already rotated the
          // token, retry directly with the latest access token instead of
          // calling /api/auth/refresh again (which would trigger backend replay
          // detection and revoke all sessions!).
          final failedAuthHeader =
              error.requestOptions.headers['Authorization']?.toString();
          final currentAccessToken = await storage.getAccessToken();
          if (currentAccessToken != null &&
              currentAccessToken.isNotEmpty &&
              failedAuthHeader != null &&
              failedAuthHeader != 'Bearer $currentAccessToken') {
            return _retryWithBareDio(error, currentAccessToken, handler);
          }

          final refreshToken = await storage.getRefreshToken();
          if (refreshToken == null || refreshToken.isEmpty) {
            await storage.clearAuth();
            _emitSessionExpired();
            return handler.next(error);
          }

          try {
            final newAccessToken = await refreshAccessToken();
            if (newAccessToken == null || newAccessToken.isEmpty) {
              return handler.next(error);
            }
            return _retryWithBareDio(error, newAccessToken, handler);
          } on DioException catch (refreshError) {
            return handler.next(refreshError);
          } catch (_) {
            return handler.next(error);
          }
        }
        return handler.next(error);
      },
    );
  }

  Future<void> _retryWithBareDio(
    DioException originalError,
    String accessToken,
    ErrorInterceptorHandler handler,
  ) async {
    final retryDio = _createBareDio();
    try {
      final newOptions = originalError.requestOptions.copyWith(
        baseUrl: AppConfig.baseUrl,
        headers: {
          ...originalError.requestOptions.headers,
          'Authorization': 'Bearer $accessToken',
          'ngrok-skip-browser-warning': 'true',
        },
        extra: {...originalError.requestOptions.extra, 'authRetry': true},
      );
      final clonedResponse = await retryDio.fetch(newOptions);
      return handler.resolve(clonedResponse);
    } on DioException catch (retryError) {
      if (_isPolicyAcceptanceRequiredError(retryError)) {
        _emitPolicyAcceptanceRequired();
      } else if (retryError.response?.statusCode == 401) {
        await storage.clearAuth();
        _emitSessionExpired();
      }
      return handler.next(retryError);
    } catch (_) {
      return handler.next(originalError);
    } finally {
      retryDio.close(force: true);
    }
  }

  // Generic Request Handlers
  Future<ApiResponse<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    T Function(dynamic json)? fromJsonT,
  }) async {
    try {
      final res = await dio.get(path, queryParameters: queryParameters);
      return ApiResponse.fromJson(res.data, fromJsonT);
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    }
  }

  Future<ApiResponse<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    T Function(dynamic json)? fromJsonT,
  }) async {
    try {
      final res = await dio.post(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return ApiResponse.fromJson(res.data, fromJsonT);
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    }
  }

  Future<ApiResponse<T>> put<T>(
    String path, {
    dynamic data,
    Options? options,
    T Function(dynamic json)? fromJsonT,
  }) async {
    try {
      final res = await dio.put(path, data: data, options: options);
      return ApiResponse.fromJson(res.data, fromJsonT);
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    }
  }

  Future<ApiResponse<T>> patch<T>(
    String path, {
    dynamic data,
    T Function(dynamic json)? fromJsonT,
  }) async {
    try {
      final res = await dio.patch(path, data: data);
      return ApiResponse.fromJson(res.data, fromJsonT);
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    }
  }

  Future<ApiResponse<T>> delete<T>(
    String path, {
    dynamic data,
    T Function(dynamic json)? fromJsonT,
  }) async {
    try {
      final res = await dio.delete(path, data: data);
      return ApiResponse.fromJson(res.data, fromJsonT);
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    }
  }

  void dispose() {
    if (!_sessionExpiredController.isClosed) {
      _sessionExpiredController.close();
    }
    if (!_policyAcceptanceRequiredController.isClosed) {
      _policyAcceptanceRequiredController.close();
    }
  }
}
