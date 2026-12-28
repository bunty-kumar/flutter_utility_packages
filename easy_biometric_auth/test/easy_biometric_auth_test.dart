import 'package:flutter_test/flutter_test.dart';
import 'package:easy_biometric_auth/easy_biometric_auth.dart';

void main() {
  test('EasyAuthResult success creation', () {
    final result = EasyAuthResult.success(AuthMethod.biometric);
    expect(result.isSuccess, true);
    expect(result.method, AuthMethod.biometric);
    expect(result.errorMessage, isNull);
  });

  test('EasyAuthResult failure creation', () {
    final result = EasyAuthResult.failure('Authentication failed');
    expect(result.isSuccess, false);
    expect(result.method, AuthMethod.none);
    expect(result.errorMessage, 'Authentication failed');
  });

  test('EasyAuthResult cancel creation', () {
    final result = EasyAuthResult.canceled();
    expect(result.isSuccess, false);
    expect(result.isCanceled, true);
  });
}
