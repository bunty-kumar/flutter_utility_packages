/// Represents all possible failures while obtaining the user's location.
enum LocationFailure {
  /// User denied the permission request.
  permissionDenied,

  /// User permanently denied the permission request.
  permissionDeniedForever,

  /// Device location services (GPS) are disabled.
  locationServiceDisabled,

  /// Unable to retrieve a valid location.
  locationUnavailable,

  /// Timed out while waiting for a location fix.
  timeout,

  /// User cancelled or a secondary request was made while one is pending.
  cancelled,

  /// Unknown failure.
  unknown,
}
