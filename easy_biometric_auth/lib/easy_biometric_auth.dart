import 'package:flutter/material.dart';
import 'src/models/auth_result.dart';
import 'src/models/auth_status.dart';
import 'src/services/biometric_core.dart';
import 'src/services/secure_pin_storage.dart';
import 'src/ui/biometric_verify_sheet.dart';
import 'src/ui/pin_setup_sheet.dart';
import 'src/ui/pin_verify_sheet.dart';

export 'src/models/auth_result.dart';
export 'src/models/auth_status.dart';
export 'src/ui/pin_keypad_widget.dart';
export 'src/ui/pin_setup_sheet.dart';
export 'src/ui/pin_verify_sheet.dart';
export 'src/ui/biometric_verify_sheet.dart';

class EasyBiometricAuth {
  static final BiometricCore _core = BiometricCore();

  /// Primary authentication entry point:
  ///
  /// - **Priority 1 (Fingerprint Available)**:
  ///   If the device has enrolled biometrics (Fingerprint / Face ID),
  ///   prompts the native fingerprint sensor directly.
  ///
  /// - **Priority 2 (Fingerprint NOT Available / Fallback)**:
  ///   If the device does NOT have fingerprint hardware or enrolled biometrics:
  ///   Automatically falls back to the in-app 4-digit PIN view!
  ///   (First time: sets up PIN; Subsequent times: verifies PIN).
  static Future<EasyAuthResult> authenticate(
    BuildContext context, {
    String title = 'Verify Identity',
    String localizedReason = 'Touch the fingerprint sensor to unlock',
    bool showBiometricBottomSheet = true,
    bool allowPinFallback = true,
  }) async {
    if (!context.mounted) return EasyAuthResult.canceled();

    final availability = await _core.getBiometricAvailability();
    final bool hasBiometrics = availability == BiometricAvailability.available;

    // PRIORITY 1: Fingerprint is available on the device!
    if (hasBiometrics) {
      if (showBiometricBottomSheet) {
        if (!context.mounted) return EasyAuthResult.canceled(); final result = await BiometricVerifySheet.show(
          context,
          title: title,
          subtitle: localizedReason,
          biometricCore: _core,
          onUsePin: allowPinFallback ? () {} : null,
        );

        if (result.isSuccess) return result;

        // If user tapped "Use PIN" on the sheet
        if (result.wantsPinFallback && allowPinFallback && context.mounted) {
          return await handleCustomPin(context);
        }

        return result;
      } else {
        return await _core.authenticate(
          localizedReason: localizedReason,
          biometricOnly: true,
        );
      }
    }

    // PRIORITY 2: Fingerprint is NOT available on this device!
    // -> Automatically falls back to In-App PIN
    if (allowPinFallback && context.mounted) {
      return await handleCustomPin(context);
    }

    return EasyAuthResult.failure(
      'Biometric hardware is not available on this device.',
    );
  }

  /// Handles in-app custom PIN flow:
  /// - If no PIN registered: Prompts PIN Registration.
  /// - If PIN registered: Prompts PIN Verification.
  static Future<EasyAuthResult> handleCustomPin(BuildContext context) async {
    final bool hasPin = await SecurePinStorage.hasCustomPin();
    if (!context.mounted) return EasyAuthResult.canceled();

    if (!hasPin) {
      return await PinSetupSheet.show(
        context,
        title: 'Create Security PIN',
        subtitle: 'No fingerprint detected. Set a 4-digit PIN to secure access.',
      );
    } else {
      return await PinVerifySheet.show(
        context,
        title: 'Enter Security PIN',
        subtitle: 'Enter your 4-digit PIN to authenticate',
      );
    }
  }

  /// Explicitly trigger custom PIN setup (e.g., from App Settings)
  static Future<EasyAuthResult> registerCustomPin(
    BuildContext context, {
    String? title,
    String? subtitle,
  }) async {
    return await PinSetupSheet.show(
      context,
      title: title,
      subtitle: subtitle,
    );
  }

  /// Check whether an in-app custom PIN is already configured
  static Future<bool> hasCustomPin() async {
    return await SecurePinStorage.hasCustomPin();
  }

  /// Clear in-app custom PIN (e.g. on logout or reset)
  static Future<void> clearCustomPin() async {
    await SecurePinStorage.clearCustomPin();
  }

  /// Check whether device has biometric hardware & enrolled credentials
  static Future<BiometricAvailability> checkBiometrics() async {
    return await _core.getBiometricAvailability();
  }

  /// Get list of available biometrics (e.g. fingerprint, face)
  static Future<List<dynamic>> getEnrolledBiometrics() async {
    return await _core.getAvailableBiometrics();
  }
}
