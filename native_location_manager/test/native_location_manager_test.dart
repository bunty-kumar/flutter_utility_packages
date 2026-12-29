import 'package:flutter_test/flutter_test.dart';
import 'package:native_location_manager/native_location_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LocationResult tests', () {
    test('success result serialization and deserialization', () {
      const result = LocationResult.success(
        latitude: 37.7749,
        longitude: -122.4194,
        accuracy: 5.0,
      );

      expect(result.success, isTrue);
      expect(result.latitude, 37.7749);
      expect(result.longitude, -122.4194);
      expect(result.accuracy, 5.0);
      expect(result.failure, isNull);

      final map = result.toMap();
      expect(map['success'], isTrue);
      expect(map['latitude'], 37.7749);
      expect(map['longitude'], -122.4194);

      final deserialized = LocationResult.fromMap(map);
      expect(deserialized.success, isTrue);
      expect(deserialized.latitude, 37.7749);
      expect(deserialized.longitude, -122.4194);
      expect(deserialized.accuracy, 5.0);
    });

    test('failure result serialization and deserialization', () {
      const result = LocationResult.failure(
        failure: LocationFailure.permissionDenied,
      );

      expect(result.success, isFalse);
      expect(result.latitude, isNull);
      expect(result.longitude, isNull);
      expect(result.failure, LocationFailure.permissionDenied);

      final map = result.toMap();
      expect(map['success'], isFalse);
      expect(map['failure'], 'permissionDenied');

      final deserialized = LocationResult.fromMap(map);
      expect(deserialized.success, isFalse);
      expect(deserialized.failure, LocationFailure.permissionDenied);
    });
  });
}
