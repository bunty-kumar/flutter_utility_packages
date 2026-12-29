import '../models/location_failure.dart';

/// Internal exception used by the plugin implementation.
///
/// This exception should never be exposed outside the plugin.
/// All exceptions must be converted into a [LocationResult]
/// before returning to the consumer.
class LocationException implements Exception {
  /// Failure category.
  final LocationFailure failure;

  /// Human-readable error message.
  final String message;

  /// Original platform exception, if available.
  final Object? cause;

  /// Original stack trace, if available.
  final StackTrace? stackTrace;

  const LocationException({
    required this.failure,
    required this.message,
    this.cause,
    this.stackTrace,
  });

  @override
  String toString() {
    return 'LocationException('
        'failure: $failure, '
        'message: $message'
        ')';
  }
}
