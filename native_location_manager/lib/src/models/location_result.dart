import 'location_failure.dart';

/// Represents the result of a location request.
class LocationResult {
  /// Whether the request completed successfully.
  final bool success;

  /// Latitude of the current location.
  final double? latitude;

  /// Longitude of the current location.
  final double? longitude;

  /// Horizontal accuracy in meters.
  final double? accuracy;

  /// Failure reason if [success] is false.
  final LocationFailure? failure;

  /// Creates a successful location result.
  const LocationResult.success({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
  }) : success = true,
       failure = null;

  /// Creates a failed location result.
  const LocationResult.failure({required this.failure})
    : success = false,
      latitude = null,
      longitude = null,
      accuracy = null;

  /// Returns true if latitude and longitude are available.
  bool get hasLocation => latitude != null && longitude != null;

  /// Converts to a map for MethodChannel / WebView communication.
  Map<String, dynamic> toMap() {
    return {
      'success': success,
      'latitude': latitude,
      'longitude': longitude,
      'accuracy': accuracy,
      'failure': failure?.name,
    };
  }

  /// Creates a LocationResult from a platform map.
  factory LocationResult.fromMap(Map<dynamic, dynamic> map) {
    final success = map['success'] == true;

    if (success) {
      return LocationResult.success(
        latitude: (map['latitude'] as num).toDouble(),
        longitude: (map['longitude'] as num).toDouble(),
        accuracy: ((map['accuracy'] ?? 0) as num).toDouble(),
      );
    }

    final failureStr = map['failure']?.toString();
    return LocationResult.failure(
      failure: LocationFailure.values.firstWhere(
        (e) => e.name == failureStr,
        orElse: () => LocationFailure.unknown,
      ),
    );
  }

  @override
  String toString() {
    return 'LocationResult('
        'success: $success, '
        'latitude: $latitude, '
        'longitude: $longitude, '
        'accuracy: $accuracy, '
        'failure: ${failure?.name}'
        ')';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is LocationResult &&
            success == other.success &&
            latitude == other.latitude &&
            longitude == other.longitude &&
            accuracy == other.accuracy &&
            failure == other.failure;
  }

  @override
  int get hashCode =>
      Object.hash(success, latitude, longitude, accuracy, failure);
}
