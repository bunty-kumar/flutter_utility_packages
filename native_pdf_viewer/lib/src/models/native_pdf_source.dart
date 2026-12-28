import 'dart:io';

import 'package:flutter/foundation.dart';

@immutable
sealed class NativePdfSource {
  const NativePdfSource();
}

@immutable
final class NativePdfFileSource extends NativePdfSource {
  const NativePdfFileSource(this.file);

  final File file;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is NativePdfFileSource && other.file.path == file.path;
  }

  @override
  int get hashCode => file.path.hashCode;
}

@immutable
final class NativePdfPathSource extends NativePdfSource {
  const NativePdfPathSource(this.path);

  final String path;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is NativePdfPathSource && other.path == path;
  }

  @override
  int get hashCode => path.hashCode;
}

@immutable
final class NativePdfNetworkSource extends NativePdfSource {
  NativePdfNetworkSource({
    required this.url,
    Map<String, String> headers = const <String, String>{},
  }) : headers = Map<String, String>.unmodifiable(headers);

  final String url;
  final Map<String, String> headers;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is NativePdfNetworkSource &&
            other.url == url &&
            mapEquals(other.headers, headers);
  }

  @override
  int get hashCode => Object.hash(
    url,
    Object.hashAll(
      headers.entries.map(
        (MapEntry<String, String> entry) => Object.hash(entry.key, entry.value),
      ),
    ),
  );
}

@immutable
final class NativePdfMemorySource extends NativePdfSource {
  const NativePdfMemorySource({required this.bytes, this.cacheKey});

  final Uint8List bytes;

  /// Stable key is strongly recommended.
  ///
  /// Example:
  /// employee-policy-v4
  final String? cacheKey;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is! NativePdfMemorySource) {
      return false;
    }

    if (cacheKey != null && other.cacheKey != null) {
      return cacheKey == other.cacheKey;
    }

    return identical(bytes, other.bytes);
  }

  @override
  int get hashCode {
    return cacheKey?.hashCode ?? identityHashCode(bytes);
  }
}
