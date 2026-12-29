/// Private constructor to prevent instantiation.
final class NativeLocationConstants {
  NativeLocationConstants._();

  // ===========================================================================
  // Method Channel
  // ===========================================================================

  /// MethodChannel used for Flutter ↔ Native communication.
  static const String methodChannel =
      'com.bunty.native_location_manager/methods';

  /// EventChannel used for Native → Flutter events.
  static const String eventChannel = 'com.bunty.native_location_manager/events';

  // ===========================================================================
  // Method Names
  // ===========================================================================

  /// Ensures permission, location services, and returns the current location.
  static const String ensureLocation = 'ensureLocation';

  /// Opens application settings.
  static const String openAppSettings = 'openAppSettings';

  /// Opens device location settings.
  static const String openLocationSettings = 'openLocationSettings';

  /// Checks whether location permission is granted.
  static const String checkPermission = 'checkPermission';

  /// Checks whether location services are enabled.
  static const String isLocationServiceEnabled = 'isLocationServiceEnabled';

  // ===========================================================================
  // Event Names
  // ===========================================================================

  /// Native plugin initialized.
  static const String initialized = 'initialized';

  /// User returned from settings.
  static const String appResumed = 'appResumed';

  /// Permission state changed.
  static const String permissionChanged = 'permissionChanged';

  /// Location service state changed.
  static const String serviceChanged = 'serviceChanged';

  /// Location request completed.
  static const String locationUpdated = 'locationUpdated';

  // ===========================================================================
  // Platform Keys
  // ===========================================================================

  static const String success = 'success';
  static const String latitude = 'latitude';
  static const String longitude = 'longitude';
  static const String accuracy = 'accuracy';
  static const String failure = 'failure';
  static const String message = 'message';

  // ===========================================================================
  // Defaults
  // ===========================================================================

  /// Default timeout in milliseconds.
  static const int defaultTimeoutMillis = 20000;
}
