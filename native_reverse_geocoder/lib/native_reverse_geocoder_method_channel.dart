import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'native_reverse_geocoder_platform_interface.dart';

/// An implementation of [NativeReverseGeocoderPlatform] that uses method channels.
class MethodChannelNativeReverseGeocoder extends NativeReverseGeocoderPlatform {
  @visibleForTesting
  final methodChannel = const MethodChannel('native_reverse_geocoder');

  @override
  Future<String?> getPlatformVersion() async {
    return methodChannel.invokeMethod<String>('getPlatformVersion');
  }

  @override
  Future<ReverseGeocodeResult?> reverseGeocode({
    required double latitude,
    required double longitude,
    String? localeIdentifier,
  }) async {
    final map = await methodChannel.invokeMapMethod<Object?, Object?>(
      'reverseGeocode',
      {
        'latitude': latitude,
        'longitude': longitude,
        if (localeIdentifier != null) 'localeIdentifier': localeIdentifier,
      },
    );
    if (map == null) return null;
    final result = ReverseGeocodeResult.fromMap(map);
    return result.formattedAddress.trim().isEmpty ? null : result;
  }
}
