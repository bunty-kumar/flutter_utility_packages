import 'auth_status.dart';

/// Result returned from authentication attempts
class EasyAuthResult {
  final bool isSuccess;
  final AuthMethod method;
  final String? errorMessage;
  final bool isCanceled;
  final bool wantsPinFallback;

  const EasyAuthResult({
    required this.isSuccess,
    this.method = AuthMethod.none,
    this.errorMessage,
    this.isCanceled = false,
    this.wantsPinFallback = false,
  });

  factory EasyAuthResult.success(AuthMethod method) {
    return EasyAuthResult(
      isSuccess: true,
      method: method,
    );
  }

  factory EasyAuthResult.failure(String message) {
    return EasyAuthResult(
      isSuccess: false,
      method: AuthMethod.none,
      errorMessage: message,
    );
  }

  factory EasyAuthResult.canceled([String? reason]) {
    return EasyAuthResult(
      isSuccess: false,
      method: AuthMethod.none,
      isCanceled: true,
      errorMessage: reason ?? 'Authentication was canceled',
    );
  }

  factory EasyAuthResult.switchToPin() {
    return const EasyAuthResult(
      isSuccess: false,
      method: AuthMethod.none,
      wantsPinFallback: true,
    );
  }

  @override
  String toString() {
    return 'EasyAuthResult(isSuccess: $isSuccess, method: $method, error: $errorMessage, wantsPinFallback: $wantsPinFallback)';
  }
}
