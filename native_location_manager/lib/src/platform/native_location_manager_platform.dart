import '../models/location_options.dart';
import '../models/location_result.dart';
import 'method_channel_native_location_manager.dart';

/// Platform interface for the Native Location Manager.
///
/// Platform implementations (Android/iOS) must implement this contract.
/// Consumers should access the plugin through [NativeLocationManager].
abstract interface class NativeLocationManagerPlatform {
  /// Returns the singleton platform implementation.
  static NativeLocationManagerPlatform instance =
      MethodChannelNativeLocationManager();

  /// Ensures:
  /// - Location permission is granted.
  /// - Location services are enabled.
  /// - A valid location is obtained.
  ///
  /// Returns a [LocationResult] containing either the location
  /// or the failure reason.
  Future<LocationResult> ensureLocation({
    LocationOptions options = LocationOptions.defaults,
  });
}
