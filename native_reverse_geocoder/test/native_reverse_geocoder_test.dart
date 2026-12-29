import 'package:flutter_test/flutter_test.dart';
import 'package:native_reverse_geocoder/native_reverse_geocoder.dart';
import 'package:native_reverse_geocoder/native_reverse_geocoder_platform_interface.dart';
import 'package:native_reverse_geocoder/native_reverse_geocoder_method_channel.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockNativeReverseGeocoderPlatform
    with MockPlatformInterfaceMixin
    implements NativeReverseGeocoderPlatform {
  @override
  Future<String?> getPlatformVersion() => Future.value('42');

  @override
  Future<ReverseGeocodeResult?> reverseGeocode({
    required double latitude,
    required double longitude,
    String? localeIdentifier,
  }) => Future.value(
    const ReverseGeocodeResult(
      formattedAddress: 'Patliputra Industrial Area, Patna, Bihar, 800013, India',
      locality: 'Patna',
      postalCode: '800013',
    ),
  );
}

void main() {
  final NativeReverseGeocoderPlatform initialPlatform = NativeReverseGeocoderPlatform.instance;

  test('$MethodChannelNativeReverseGeocoder is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelNativeReverseGeocoder>());
  });

  test('getPlatformVersion', () async {
    NativeReverseGeocoder nativeReverseGeocoderPlugin = NativeReverseGeocoder();
    MockNativeReverseGeocoderPlatform fakePlatform = MockNativeReverseGeocoderPlatform();
    NativeReverseGeocoderPlatform.instance = fakePlatform;

    expect(await nativeReverseGeocoderPlugin.getPlatformVersion(), '42');
  });

  test('getFormattedAddress returns formatted address', () async {
    MockNativeReverseGeocoderPlatform fakePlatform = MockNativeReverseGeocoderPlatform();
    NativeReverseGeocoderPlatform.instance = fakePlatform;

    final addr = await NativeReverseGeocoder.getFormattedAddress(
      latitude: 25.629039,
      longitude: 85.102522,
    );
    expect(addr, 'Patliputra Industrial Area, Patna, Bihar, 800013, India');
  });

  test('reverseGeocode returns null on timeout', () async {
    MockNativeReverseGeocoderPlatform fakePlatform = _HangingMockPlatform();
    NativeReverseGeocoderPlatform.instance = fakePlatform;

    final res = await NativeReverseGeocoder.reverseGeocode(
      latitude: 25.629039,
      longitude: 85.102522,
      timeout: const Duration(milliseconds: 20),
    );
    expect(res, isNull);
  });
}

class _HangingMockPlatform extends MockNativeReverseGeocoderPlatform {
  @override
  Future<ReverseGeocodeResult?> reverseGeocode({
    required double latitude,
    required double longitude,
    String? localeIdentifier,
  }) => Future.delayed(const Duration(seconds: 2));
}
