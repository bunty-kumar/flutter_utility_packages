import 'src/models/location_options.dart';
import 'src/models/location_result.dart';
import 'src/platform/native_location_manager_platform.dart';

export 'src/models/location_failure.dart';
export 'src/models/location_options.dart';
export 'src/models/location_result.dart';

/// Public entry point for the Native Location Manager plugin.
///
/// This is the only class consumers should interact with.
final class NativeLocationManager {
  NativeLocationManager._();

  /// Singleton instance.
  static final NativeLocationManager instance = NativeLocationManager._();

  /// Ensures:
  /// - Location permission is granted.
  /// - Location services are enabled.
  /// - A valid location is available.
  ///
  /// Returns a [LocationResult] describing the outcome.
  Future<LocationResult> ensureLocation({
    LocationOptions options = LocationOptions.defaults,
  }) {
    return NativeLocationManagerPlatform.instance.ensureLocation(
      options: options,
    );
  }
}
