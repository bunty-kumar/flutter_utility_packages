import 'native_reverse_geocoder_platform_interface.dart';

export 'native_reverse_geocoder_platform_interface.dart' show ReverseGeocodeResult;

class NativeReverseGeocoder {
  Future<String?> getPlatformVersion() {
    return NativeReverseGeocoderPlatform.instance.getPlatformVersion();
  }

  static Future<ReverseGeocodeResult?> reverseGeocode({
    required double latitude,
    required double longitude,
    String? localeIdentifier,
    Duration timeout = const Duration(seconds: 6),
  }) {
    return NativeReverseGeocoderPlatform.instance
        .reverseGeocode(
          latitude: latitude,
          longitude: longitude,
          localeIdentifier: localeIdentifier,
        )
        .timeout(timeout, onTimeout: () => null);
  }

  static Future<String?> getFormattedAddress({
    required double latitude,
    required double longitude,
    String? localeIdentifier,
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final res = await reverseGeocode(
      latitude: latitude,
      longitude: longitude,
      localeIdentifier: localeIdentifier,
      timeout: timeout,
    );
    return res?.formattedAddress;
  }
}
