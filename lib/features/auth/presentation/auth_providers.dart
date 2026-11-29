import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/error_handler.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../policy/data/policy_repository.dart';
import '../data/auth_repository.dart';
import '../data/google_auth_service.dart';
import '../domain/auth_state.dart';
import '../domain/user_model.dart';

export '../domain/auth_state.dart';

final secureStorageProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService();
});

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(secureStorageProvider);
  final client = ApiClient(storageService: storage);
  ref.onDispose(client.dispose);
  return client;
});

final googleAuthServiceProvider = Provider<GoogleAuthService>((ref) {
  return GoogleAuthService();
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  final storage = ref.watch(secureStorageProvider);
  final googleAuthService = ref.watch(googleAuthServiceProvider);
  return AuthRepository(
    client: client,
    storage: storage,
    googleAuthService: googleAuthService,
  );
});

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    // Listen to session expiry from client
    final client = ref.watch(apiClientProvider);
    final sub = client.onSessionExpired.listen((_) {
      handleSessionExpired();
    });
    ref.onDispose(sub.cancel);

    // Initial session check
    Future.microtask(() => checkAuth());
    return const AuthState();
  }

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  Future<void> checkAuth() async {
    if (!ref.mounted) return;
    state = state.copyWith(status: AuthStatus.loading);
    try {
      final user = await _repository.getCurrentUser();
      if (!ref.mounted) return;
      if (user != null) {
        state = state.copyWith(
          status: AuthStatus.authenticated,
          user: user,
          errorMessage: null,
        );
      } else {
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          clearUser: true,
        );
      }
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearUser: true,
      );
    }
  }

  Future<bool> login({
    required String email,
    required String password,
    required bool acceptTerms,
    required String acceptedPolicyVersionId,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, errorMessage: null);
    try {
      final user = await _repository.login(
        email: email,
        password: password,
        acceptTerms: acceptTerms,
        acceptedPolicyVersionId: acceptedPolicyVersionId,
      );
      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
        errorMessage: null,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: e.toString(),
        errorStatusCode: e is AppException ? e.statusCode : null,
      );
      return false;
    }
  }

  Future<bool> loginWithGoogle({
    required String idToken,
    required bool acceptTerms,
    required String acceptedPolicyVersionId,
  }) async {
    state = state.copyWith(
      status: AuthStatus.loading,
      errorMessage: null,
      errorStatusCode: null,
    );
    try {
      final user = await _repository.loginWithGoogle(
        idToken: idToken,
        acceptTerms: acceptTerms,
        acceptedPolicyVersionId: acceptedPolicyVersionId,
      );
      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
        errorMessage: null,
        errorStatusCode: null,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: e.toString(),
        errorStatusCode: e is AppException ? e.statusCode : null,
      );
      return false;
    }
  }

  Future<bool> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
    String? gender,
    required bool acceptTerms,
    required String acceptedPolicyVersionId,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, errorMessage: null);
    try {
      final user = await _repository.register(
        email: email,
        password: password,
        fullName: fullName,
        phone: phone,
        gender: gender,
        acceptTerms: acceptTerms,
        acceptedPolicyVersionId: acceptedPolicyVersionId,
      );
      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
        errorMessage: null,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: e.toString(),
        errorStatusCode: e is AppException ? e.statusCode : null,
      );
      return false;
    }
  }

  Future<void> sendEmailOtp(String email) async {
    await _repository.sendEmailVerification(email);
  }

  Future<void> requestPasswordReset(String email) async {
    await _repository.requestPasswordReset(email);
  }

  Future<void> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
    required String confirmPassword,
  }) async {
    await _repository.resetPassword(
      email: email,
      otp: otp,
      newPassword: newPassword,
      confirmPassword: confirmPassword,
    );
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    await _repository.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
      confirmPassword: confirmPassword,
    );
  }

  Future<String> uploadAvatar(String filePath) =>
      _repository.uploadAvatar(filePath);

  Future<UserModel> updateProfile({
    required String fullName,
    String? phone,
    String? avatarUrl,
  }) async {
    final updated = await _repository.updateProfile(
      fullName: fullName,
      phone: phone,
      avatarUrl: avatarUrl,
    );
    if (ref.mounted) {
      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: updated,
        errorMessage: null,
      );
    }
    return updated;
  }

  Future<bool> verifyEmailOtp(String email, String otp) async {
    try {
      await _repository.confirmEmailVerification(email: email, otp: otp);
      await checkAuth();
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  Future<void> logout() async {
    await _repository.logout();
    if (ref.mounted) {
      ref.read(policyConsentNotifierProvider.notifier).reset();
    }
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  void handleSessionExpired() {
    if (ref.mounted) {
      ref.read(policyConsentNotifierProvider.notifier).reset();
    }
    state = const AuthState(
      status: AuthStatus.unauthenticated,
      errorMessage: 'Phiên làm việc đã hết hạn. Vui lòng đăng nhập lại.',
    );
  }
}

final authNotifierProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
