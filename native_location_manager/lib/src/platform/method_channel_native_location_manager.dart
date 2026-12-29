import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../exceptions/location_exception.dart';
import '../models/location_failure.dart';
import '../models/location_options.dart';
import '../models/location_result.dart';
import '../utils/constants.dart';
import 'native_location_manager_platform.dart';

/// Default MethodChannel implementation.
final class MethodChannelNativeLocationManager
    implements NativeLocationManagerPlatform {
  /// Flutter → Native communication.
  @visibleForTesting
  final MethodChannel methodChannel;

  /// Native → Flutter communication.
  @visibleForTesting
  final EventChannel eventChannel;

  MethodChannelNativeLocationManager({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  }) : methodChannel =
           methodChannel ??
           const MethodChannel(NativeLocationConstants.methodChannel),
       eventChannel =
           eventChannel ??
           const EventChannel(NativeLocationConstants.eventChannel);

  @override
  Future<LocationResult> ensureLocation({
    LocationOptions options = LocationOptions.defaults,
  }) async {
    try {
      final response = await methodChannel.invokeMapMethod<dynamic, dynamic>(
        NativeLocationConstants.ensureLocation,
        {'timeout': options.timeout.inMilliseconds},
      );

      if (response == null) {
        return const LocationResult.failure(failure: LocationFailure.unknown);
      }

      return LocationResult.fromMap(response);
    } on PlatformException catch (e, stackTrace) {
      throw LocationException(
        failure: LocationFailure.unknown,
        message: e.message ?? 'Platform exception.',
        cause: e,
        stackTrace: stackTrace,
      );
    } catch (e, stackTrace) {
      throw LocationException(
        failure: LocationFailure.unknown,
        message: e.toString(),
        cause: e,
        stackTrace: stackTrace,
      );
    }
  }
}
