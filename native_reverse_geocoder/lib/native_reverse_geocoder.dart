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
  }) {
    return NativeReverseGeocoderPlatform.instance.reverseGeocode(
      latitude: latitude,
      longitude: longitude,
      localeIdentifier: localeIdentifier,
    );
  }

  static Future<String?> getFormattedAddress({
    required double latitude,
    required double longitude,
    String? localeIdentifier,
  }) async {
    final res = await reverseGeocode(
      latitude: latitude,
      longitude: longitude,
      localeIdentifier: localeIdentifier,
    );
    return res?.formattedAddress;
  }
}
