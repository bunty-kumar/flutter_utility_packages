import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'native_reverse_geocoder_method_channel.dart';

class ReverseGeocodeResult {
  final String formattedAddress;
  final String? addressLine;
  final String? name;
  final String? street;
  final String? subLocality;
  final String? locality;
  final String? administrativeArea;
  final String? postalCode;
  final String? country;
  final List<Map<String, dynamic>> candidates;

  const ReverseGeocodeResult({
    required this.formattedAddress,
    this.addressLine,
    this.name,
    this.street,
    this.subLocality,
    this.locality,
    this.administrativeArea,
    this.postalCode,
    this.country,
    this.candidates = const [],
  });

  factory ReverseGeocodeResult.fromMap(Map<Object?, Object?> map) {
    final rawCandidates = map['candidates'];
    final parsedCandidates = <Map<String, dynamic>>[];
    if (rawCandidates is List) {
      for (final item in rawCandidates) {
        if (item is Map) {
          parsedCandidates.add(
            item.map((k, v) => MapEntry(k?.toString() ?? '', v)),
          );
        }
      }
    }

    return ReverseGeocodeResult(
      formattedAddress: (map['formattedAddress'] as String?) ?? '',
      addressLine: map['addressLine'] as String?,
      name: map['name'] as String?,
      street: map['street'] as String?,
      subLocality: map['subLocality'] as String?,
      locality: map['locality'] as String?,
      administrativeArea: map['administrativeArea'] as String?,
      postalCode: map['postalCode'] as String?,
      country: map['country'] as String?,
      candidates: parsedCandidates,
    );
  }

  Map<String, dynamic> toMap() => {
    'formattedAddress': formattedAddress,
    'addressLine': addressLine,
    'name': name,
    'street': street,
    'subLocality': subLocality,
    'locality': locality,
    'administrativeArea': administrativeArea,
    'postalCode': postalCode,
    'country': country,
    'candidates': candidates,
  };
}

abstract class NativeReverseGeocoderPlatform extends PlatformInterface {
  NativeReverseGeocoderPlatform() : super(token: _token);

  static final Object _token = Object();

  static NativeReverseGeocoderPlatform _instance =
      MethodChannelNativeReverseGeocoder();

  static NativeReverseGeocoderPlatform get instance => _instance;

  static set instance(NativeReverseGeocoderPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }

  Future<ReverseGeocodeResult?> reverseGeocode({
    required double latitude,
    required double longitude,
    String? localeIdentifier,
  }) {
    throw UnimplementedError('reverseGeocode() has not been implemented.');
  }
}
