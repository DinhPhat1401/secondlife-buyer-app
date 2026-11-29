import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/error_handler.dart';

class GoogleSignInOutcome {
  final String? idToken;
  final bool isCancelled;

  const GoogleSignInOutcome({
    required this.idToken,
    required this.isCancelled,
  });

  const GoogleSignInOutcome.success(String this.idToken) : isCancelled = false;

  const GoogleSignInOutcome.cancelled()
      : idToken = null,
        isCancelled = true;
}

class GoogleAuthService {
  static Future<void>? _initFuture;

  Future<void> _ensureInitialized() {
    return _initFuture ??= _initialize();
  }

  Future<void> _initialize() async {
    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    final iosClientId = AppConfig.googleIosClientId.trim();
    try {
      await GoogleSignIn.instance.initialize(
        clientId: isIos && iosClientId.isNotEmpty ? iosClientId : null,
        serverClientId: AppConfig.googleServerClientId,
      );
    } catch (_) {
      _initFuture = null;
      rethrow;
    }
  }

  Future<GoogleSignInOutcome> signInAndGetIdToken() async {
    try {
      await _ensureInitialized();
      final GoogleSignInAccount account =
          await GoogleSignIn.instance.authenticate(
        scopeHint: const ['email', 'profile'],
      );
      final String? idToken = account.authentication.idToken;
      if (idToken == null || idToken.trim().isEmpty) {
        throw AppException(
          message:
              'Không thể lấy mã xác thực từ Google. Vui lòng thử lại hoặc kiểm tra cấu hình Google Sign-In.',
        );
      }
      return GoogleSignInOutcome.success(idToken);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        if (_isConfigurationErrorMaskedAsCanceled(e.description)) {
          throw AppException(
            message:
                'Xác thực Google thất bại ([16] Account reauth failed). Vui lòng kiểm tra cấu hình Android OAuth Client ID (Package Name + SHA-1) trên Google Cloud Console.',
          );
        }
        return const GoogleSignInOutcome.cancelled();
      }
      throw AppException(message: _mapGoogleExceptionMessage(e));
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException(
        message: 'Đăng nhập Google không thành công. Vui lòng thử lại.',
      );
    }
  }

  Future<void> signOut() async {
    try {
      await _ensureInitialized();
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Ignore sign-out errors if Google Sign-In was not initialized or signed in
    }
  }

  bool _isConfigurationErrorMaskedAsCanceled(String? description) {
    if (description == null || description.trim().isEmpty) return false;
    final lower = description.toLowerCase();
    return lower.contains('reauth failed') ||
        lower.contains('[16]') ||
        lower.contains('28444') ||
        lower.contains('developer') ||
        lower.contains('configuration') ||
        lower.contains('sha-1');
  }

  String _mapGoogleExceptionMessage(GoogleSignInException e) {
    switch (e.code) {
      case GoogleSignInExceptionCode.clientConfigurationError:
        return 'Cấu hình Google Sign-In cho ứng dụng chưa hợp lệ. Vui lòng liên hệ hỗ trợ kỹ thuật.';
      case GoogleSignInExceptionCode.providerConfigurationError:
        return 'Dịch vụ Google Play Services không khả dụng hoặc chưa được cấu hình trên thiết bị này.';
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'Không thể hiển thị cửa sổ đăng nhập Google lúc này. Vui lòng thử lại.';
      case GoogleSignInExceptionCode.interrupted:
        return 'Quá trình đăng nhập Google bị gián đoạn. Vui lòng thử lại.';
      case GoogleSignInExceptionCode.userMismatch:
        return 'Tài khoản Google không khớp với phiên đăng nhập hiện tại. Vui lòng thử lại.';
      case GoogleSignInExceptionCode.canceled:
        return 'Đã hủy đăng nhập Google.';
      case GoogleSignInExceptionCode.unknownError:
        final desc = e.description?.trim();
        if (desc != null && desc.isNotEmpty) {
          return 'Đăng nhập Google thất bại: $desc';
        }
        return 'Đăng nhập Google thất bại. Vui lòng thử lại.';
    }
  }
}
