import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import '../models/auth_result.dart';
import '../models/auth_status.dart';

class BiometricCore {
  final LocalAuthentication _auth = LocalAuthentication();

  /// Check whether device has any hardware biometric or device credential support
  Future<bool> canAuthenticateWithDevice() async {
    try {
      final bool canCheck = await _auth.canCheckBiometrics;
      final bool isSupported = await _auth.isDeviceSupported();
      return canCheck || isSupported;
    } catch (_) {
      return false;
    }
  }

  /// Get list of enrolled biometric types
  Future<List<BiometricType>> getAvailableBiometrics() async {
    try {
      return await _auth.getAvailableBiometrics();
    } catch (_) {
      return [];
    }
  }

  /// Get status of biometric hardware & enrollment
  Future<BiometricAvailability> getBiometricAvailability() async {
    try {
      final List<BiometricType> biometrics = await _auth.getAvailableBiometrics();
      if (biometrics.isNotEmpty) {
        return BiometricAvailability.available;
      }

      final bool canCheck = await _auth.canCheckBiometrics;
      final bool isSupported = await _auth.isDeviceSupported();
      if (canCheck || isSupported) {
        return BiometricAvailability.notEnrolled;
      }

      return BiometricAvailability.notSupported;
    } catch (_) {
      return BiometricAvailability.notSupported;
    }
  }

  /// Authenticate strictly with biometrics (Fingerprint / Face ID).
  Future<EasyAuthResult> authenticate({
    required String localizedReason,
    bool biometricOnly = true,
  }) async {
    try {
      final bool didAuth = await _auth.authenticate(
        localizedReason: localizedReason,
        biometricOnly: biometricOnly,
        persistAcrossBackgrounding: true,
      );

      if (didAuth) {
        return EasyAuthResult.success(AuthMethod.biometric);
      } else {
        return EasyAuthResult.canceled('Authentication canceled or dismissed');
      }
    } on LocalAuthException catch (e) {
      if (e.code == LocalAuthExceptionCode.userCanceled) {
        return EasyAuthResult.canceled('Authentication canceled by user');
      }

      String friendlyMessage = e.description ?? e.code.name;
      switch (e.code) {
        case LocalAuthExceptionCode.temporaryLockout:
          friendlyMessage = 'Too many attempts. Biometric sensor temporarily locked.';
          break;
        case LocalAuthExceptionCode.biometricLockout:
          friendlyMessage = 'Biometrics locked out. Please unlock phone using your passcode.';
          break;
        case LocalAuthExceptionCode.noBiometricsEnrolled:
          friendlyMessage = 'No fingerprints enrolled in device settings.';
          break;
        case LocalAuthExceptionCode.noBiometricHardware:
        case LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable:
          friendlyMessage = 'Biometric sensor is not available.';
          break;
        default:
          break;
      }

      return EasyAuthResult.failure(friendlyMessage);
    } on PlatformException catch (e) {
      return EasyAuthResult.failure(e.message ?? 'Biometric platform error');
    } catch (e) {
      return EasyAuthResult.failure('Authentication error: $e');
    }
  }

  /// Cancel any pending system authentication
  Future<void> cancelAuthentication() async {
    try {
      await _auth.stopAuthentication();
    } catch (_) {}
  }
}
