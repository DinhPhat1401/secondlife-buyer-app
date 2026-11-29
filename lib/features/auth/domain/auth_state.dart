import 'user_model.dart';

enum AuthStatus {
  initial,
  authenticated,
  unauthenticated,
  needsEmailVerification,
  loading,
}

class AuthState {
  final AuthStatus status;
  final UserModel? user;
  final String? errorMessage;
  final int? errorStatusCode;

  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.errorMessage,
    this.errorStatusCode,
  });

  bool get isAuthenticated =>
      status == AuthStatus.authenticated &&
      user != null &&
      (user!.id.isNotEmpty || user!.email.isNotEmpty);
  bool get isSeller => user?.isSeller ?? false;

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    bool clearUser = false,
    String? errorMessage,
    int? errorStatusCode,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      errorMessage: errorMessage,
      errorStatusCode: errorStatusCode,
    );
  }
}
