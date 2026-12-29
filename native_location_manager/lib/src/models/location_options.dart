/// Configuration for a location request.
///
/// This class is intentionally lightweight for v1 and can be safely extended
/// in future releases without breaking the public API.
class LocationOptions {
  /// Maximum time to wait for a valid location.
  ///
  /// Default: 15 seconds.
  final Duration timeout;

  const LocationOptions({this.timeout = const Duration(seconds: 15)});

  /// Default options used when no configuration is provided.
  static const LocationOptions defaults = LocationOptions();

  /// Creates a copy with updated values.
  LocationOptions copyWith({Duration? timeout}) {
    return LocationOptions(timeout: timeout ?? this.timeout);
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is LocationOptions &&
            runtimeType == other.runtimeType &&
            timeout == other.timeout;
  }

  @override
  int get hashCode => timeout.hashCode;

  @override
  String toString() {
    return 'LocationOptions(timeout: $timeout)';
  }
}
