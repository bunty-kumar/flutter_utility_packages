import 'dart:io';
import 'dart:typed_data';

sealed class AppFileSource {
  const AppFileSource();

  const factory AppFileSource.file(File file) = AppLocalFileSource;

  const factory AppFileSource.path(String path) = AppPathFileSource;

  const factory AppFileSource.network(
    String url, {
    Map<String, String> headers,
    String? cacheKey,
  }) = AppNetworkFileSource;

  factory AppFileSource.memory(
    Uint8List bytes, {
    required String fileName,
    String? cacheKey,
  }) = AppMemoryFileSource;
}

final class AppLocalFileSource extends AppFileSource {
  const AppLocalFileSource(this.file);

  final File file;
}

final class AppPathFileSource extends AppFileSource {
  const AppPathFileSource(this.path);

  final String path;
}

final class AppNetworkFileSource extends AppFileSource {
  const AppNetworkFileSource(
    this.url, {
    this.headers = const <String, String>{},
    this.cacheKey,
  });

  final String url;
  final Map<String, String> headers;
  final String? cacheKey;
}

final class AppMemoryFileSource extends AppFileSource {
  AppMemoryFileSource(this.bytes, {required this.fileName, this.cacheKey});

  final Uint8List bytes;
  final String fileName;
  final String? cacheKey;
}
