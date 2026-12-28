/// The authentication method used to successfully verify identity
enum AuthMethod {
  /// Biometric authentication (Fingerprint, Touch ID, Face ID, etc.)
  biometric,

  /// System-level device credentials (Android Pattern/PIN or iOS Passcode)
  deviceCredential,

  /// Custom in-app numeric PIN (used when device has no biometrics/passcode enabled)
  customPin,

  /// No method / unauthenticated
  none,
}

/// The biometric capability of the device
enum BiometricAvailability {
  /// Biometrics (Fingerprint/Face) are supported and enrolled
  available,

  /// Device hardware has biometrics, but none are enrolled in system settings
  notEnrolled,

  /// No biometric sensor hardware on device
  notSupported,
}
