import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../detector/file_type_detector.dart';
import '../models/app_file_config.dart';
import '../models/app_file_source.dart';
import '../models/app_file_type.dart';
import 'remote_file_cache.dart';

typedef AppDownloadProgress = void Function(int receivedBytes, int? totalBytes);

class ResolvedAppFile {
  const ResolvedAppFile({
    required this.file,
    required this.fileName,
    required this.type,
    required this.sizeBytes,
    required this.isTemporary,
    this.sourceUrl,
  });

  final File file;
  final String fileName;
  final AppFileType type;
  final int sizeBytes;
  final bool isTemporary;
  final String? sourceUrl;
}

class AppFileResolver {
  AppFileResolver({http.Client? client, RemoteFileCache? cache})
    : _client = client ?? http.Client(),
      _ownsClient = client == null,
      _cache = cache ?? RemoteFileCache();

  final http.Client _client;

  final bool _ownsClient;

  final RemoteFileCache _cache;

  final Map<String, Future<ResolvedAppFile>> _activeNetworkRequests =
      <String, Future<ResolvedAppFile>>{};

  bool _disposed = false;

  Future<ResolvedAppFile> resolve({
    required AppFileSource source,
    required AppFileConfig config,
    AppDownloadProgress? onProgress,
  }) {
    _ensureNotDisposed();

    return switch (source) {
      AppLocalFileSource() => _resolveLocalFile(source.file, config),

      AppPathFileSource() => _resolveLocalFile(File(source.path), config),

      AppNetworkFileSource() => _resolveNetwork(source, config, onProgress),

      AppMemoryFileSource() => _resolveMemory(source, config),
    };
  }

  Future<ResolvedAppFile> _resolveLocalFile(
    File file,
    AppFileConfig config,
  ) async {
    if (!await file.exists()) {
      throw AppFileResolverException('File does not exist: ${file.path}');
    }

    final int sizeBytes = await file.length();

    _validateSize(sizeBytes, config.maxFileSizeBytes);

    final AppFileType? type = detectAppFileType(file.path);

    if (type == null) {
      throw AppFileResolverException('Unsupported file type: ${file.path}');
    }

    return ResolvedAppFile(
      file: file,
      fileName: p.basename(file.path),
      type: type,
      sizeBytes: sizeBytes,
      isTemporary: false,
    );
  }

  Future<ResolvedAppFile> _resolveMemory(
    AppMemoryFileSource source,
    AppFileConfig config,
  ) async {
    final int sizeBytes = source.bytes.lengthInBytes;

    _validateSize(sizeBytes, config.maxFileSizeBytes);

    final AppFileType? type = detectAppFileType(source.fileName);

    if (type == null) {
      throw AppFileResolverException(
        'Unsupported memory file type: '
        '${source.fileName}',
      );
    }

    final Directory tempDirectory = await getTemporaryDirectory();

    final String extension = _safeExtension(
      p.extension(source.fileName).toLowerCase(),
    );

    final String identity =
        source.cacheKey ??
        '${source.fileName}:'
            '$sizeBytes:'
            '${_fastBytesFingerprint(source.bytes)}';

    final String fileKey = _stableHash(identity);

    final File file = File(
      p.join(tempDirectory.path, 'afv_memory_$fileKey$extension'),
    );

    final bool needsWrite =
        !await file.exists() || await file.length() != sizeBytes;

    if (needsWrite) {
      await _writeBytesAtomically(file: file, bytes: source.bytes);
    }

    return ResolvedAppFile(
      file: file,
      fileName: source.fileName,
      type: type,
      sizeBytes: sizeBytes,
      isTemporary: true,
    );
  }

  Future<ResolvedAppFile> _resolveNetwork(
    AppNetworkFileSource source,
    AppFileConfig config,
    AppDownloadProgress? onProgress,
  ) {
    final Uri? uri = Uri.tryParse(source.url);

    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw AppFileResolverException('Invalid network URL: ${source.url}');
    }

    final String requestIdentity = _networkIdentity(source);

    final Future<ResolvedAppFile>? active =
        _activeNetworkRequests[requestIdentity];

    if (active != null) {
      return active;
    }

    final Future<ResolvedAppFile> future = _downloadNetworkFile(
      source: source,
      uri: uri,
      config: config,
      onProgress: onProgress,
    );

    _activeNetworkRequests[requestIdentity] = future;

    future.whenComplete(() {
      if (identical(_activeNetworkRequests[requestIdentity], future)) {
        _activeNetworkRequests.remove(requestIdentity);
      }
    });

    return future;
  }

  Future<ResolvedAppFile> _downloadNetworkFile({
    required AppNetworkFileSource source,
    required Uri uri,
    required AppFileConfig config,
    AppDownloadProgress? onProgress,
  }) async {
    final String requestIdentity = _networkIdentity(source);

    final String cacheKey = _stableHash(requestIdentity);

    if (config.enableRemoteCache) {
      final File? cachedFile = await _cache.find(cacheKey: cacheKey);

      if (cachedFile != null) {
        final int sizeBytes = await cachedFile.length();

        _validateSize(sizeBytes, config.maxFileSizeBytes);

        final AppFileType? cachedType = detectAppFileType(cachedFile.path);

        if (cachedType != null) {
          return ResolvedAppFile(
            file: cachedFile,
            fileName: p.basename(cachedFile.path),
            type: cachedType,
            sizeBytes: sizeBytes,
            isTemporary: true,
            sourceUrl: source.url,
          );
        }
      }
    }

    final http.Request request = http.Request('GET', uri);

    request.headers.addAll(source.headers);

    final http.StreamedResponse response;

    try {
      response = await _client.send(request).timeout(config.connectionTimeout);
    } on TimeoutException {
      throw const AppFileResolverException(
        'Connection timed out while '
        'downloading file.',
      );
    } catch (error) {
      throw AppFileResolverException(
        'Unable to start file download: '
        '$error',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      await response.stream.drain<void>();

      throw AppFileResolverException(
        'File download failed with HTTP '
        '${response.statusCode}.',
      );
    }

    final int? contentLength = response.contentLength;

    if (contentLength != null) {
      _validateSize(contentLength, config.maxFileSizeBytes);
    }

    final String fileName = _resolveNetworkFileName(
      uri: uri,
      headers: response.headers,
    );

    final String? contentType = response.headers['content-type'];

    final AppFileType? type =
        detectAppFileType(fileName) ?? detectAppFileTypeFromMime(contentType);

    if (type == null) {
      await response.stream.drain<void>();

      throw AppFileResolverException(
        'Unsupported remote file type. '
        'File: $fileName, '
        'Content-Type: '
        '${contentType ?? 'unknown'}',
      );
    }

    final String fileExtension = _safeExtension(
      p.extension(fileName).toLowerCase(),
    );

    final String resolvedExtension = fileExtension.isNotEmpty
        ? fileExtension
        : extensionForAppFileType(type, mimeType: contentType);

    final ({File finalFile, File partialFile}) target =
        await _createNetworkTarget(
          cacheKey: cacheKey,
          extension: resolvedExtension,
          enableCache: config.enableRemoteCache,
        );

    final File finalFile = target.finalFile;

    final File partialFile = target.partialFile;

    await _deleteSafely(partialFile);

    IOSink? sink;

    int receivedBytes = 0;

    try {
      sink = partialFile.openWrite();

      await for (final List<int> chunk in response.stream.timeout(
        config.receiveTimeout,
      )) {
        receivedBytes += chunk.length;

        _validateSize(receivedBytes, config.maxFileSizeBytes);

        sink.add(chunk);

        onProgress?.call(receivedBytes, contentLength);
      }

      await sink.flush();
      await sink.close();

      sink = null;

      if (receivedBytes <= 0) {
        throw const AppFileResolverException('Downloaded file is empty.');
      }

      await _deleteSafely(finalFile);

      await partialFile.rename(finalFile.path);

      if (config.enableRemoteCache) {
        unawaited(_cache.cleanup());
      }

      return ResolvedAppFile(
        file: finalFile,
        fileName: _resolvedDisplayFileName(
          originalFileName: fileName,
          type: type,
          mimeType: contentType,
        ),
        type: type,
        sizeBytes: receivedBytes,
        isTemporary: true,
        sourceUrl: source.url,
      );
    } on TimeoutException {
      if (sink != null) {
        await sink.close();
      }

      await _deleteSafely(partialFile);

      throw const AppFileResolverException('File download timed out.');
    } catch (_) {
      if (sink != null) {
        await sink.close();
      }

      await _deleteSafely(partialFile);

      rethrow;
    }
  }

  Future<({File finalFile, File partialFile})> _createNetworkTarget({
    required String cacheKey,
    required String extension,
    required bool enableCache,
  }) async {
    if (enableCache) {
      final File finalFile = await _cache.fileFor(
        cacheKey: cacheKey,
        extension: extension,
      );

      final File partialFile = await _cache.partialFileFor(
        cacheKey: cacheKey,
        extension: extension,
      );

      return (finalFile: finalFile, partialFile: partialFile);
    }

    final Directory tempDirectory = await getTemporaryDirectory();

    final File finalFile = File(
      p.join(tempDirectory.path, 'afv_remote_$cacheKey$extension'),
    );

    final File partialFile = File('${finalFile.path}.part');

    return (finalFile: finalFile, partialFile: partialFile);
  }

  String _resolveNetworkFileName({
    required Uri uri,
    required Map<String, String> headers,
  }) {
    final String? contentDisposition = headers['content-disposition'];

    final String? dispositionFileName = _fileNameFromContentDisposition(
      contentDisposition,
    );

    if (dispositionFileName != null && dispositionFileName.isNotEmpty) {
      return _sanitizeFileName(dispositionFileName);
    }

    final String urlName = p.basename(uri.path);

    if (urlName.isNotEmpty && urlName != '/') {
      return _sanitizeFileName(urlName);
    }

    // MIME detection can determine the actual
    // type later when no filename is available.
    return 'remote_file';
  }

  String _resolvedDisplayFileName({
    required String originalFileName,
    required AppFileType type,
    required String? mimeType,
  }) {
    if (detectAppFileType(originalFileName) != null) {
      return originalFileName;
    }

    return '$originalFileName'
        '${extensionForAppFileType(type, mimeType: mimeType)}';
  }

  String? _fileNameFromContentDisposition(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }

    final RegExp utf8Pattern = RegExp(
      r"""filename\*\s*=\s*UTF-8''([^;]+)""",
      caseSensitive: false,
    );

    final Match? utf8Match = utf8Pattern.firstMatch(value);

    if (utf8Match != null) {
      final String raw = utf8Match.group(1) ?? '';

      try {
        return Uri.decodeComponent(raw.trim());
      } catch (_) {
        return raw.trim();
      }
    }

    final RegExp normalPattern = RegExp(
      r'''filename\s*=\s*"([^"]+)"|filename\s*=\s*([^;]+)''',
      caseSensitive: false,
    );

    final Match? match = normalPattern.firstMatch(value);

    return match?.group(1)?.trim() ?? match?.group(2)?.trim();
  }

  String _networkIdentity(AppNetworkFileSource source) {
    final String? explicitCacheKey = source.cacheKey;

    if (explicitCacheKey != null && explicitCacheKey.isNotEmpty) {
      return 'cache:$explicitCacheKey';
    }

    final List<String> keys = source.headers.keys.toList()..sort();

    final StringBuffer buffer = StringBuffer(source.url);

    for (final String key in keys) {
      buffer
        ..write('|')
        ..write(key.toLowerCase())
        ..write('=')
        ..write(source.headers[key]);
    }

    return buffer.toString();
  }

  String _sanitizeFileName(String value) {
    final String fileName = p.basename(value);

    return fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
  }

  String _safeExtension(String extension) {
    if (extension.isEmpty) {
      return '';
    }

    final String normalized = extension.startsWith('.')
        ? extension.toLowerCase()
        : '.${extension.toLowerCase()}';

    return RegExp(r'^\.[a-z0-9]{1,10}$').hasMatch(normalized) ? normalized : '';
  }

  void _validateSize(int actualBytes, int maximumBytes) {
    if (actualBytes > maximumBytes) {
      throw AppFileResolverException(
        'File is too large. Maximum allowed '
        'size is $maximumBytes bytes, '
        'received $actualBytes bytes.',
      );
    }
  }

  Future<void> _writeBytesAtomically({
    required File file,
    required Uint8List bytes,
  }) async {
    final File partialFile = File('${file.path}.part');

    await _deleteSafely(partialFile);

    try {
      await partialFile.writeAsBytes(bytes, flush: true);

      await _deleteSafely(file);

      await partialFile.rename(file.path);
    } catch (_) {
      await _deleteSafely(partialFile);

      rethrow;
    }
  }

  int _fastBytesFingerprint(Uint8List bytes) {
    if (bytes.isEmpty) {
      return 0;
    }

    int hash = bytes.lengthInBytes;

    const int sampleCount = 64;

    final int step = bytes.lengthInBytes <= sampleCount
        ? 1
        : bytes.lengthInBytes ~/ sampleCount;

    for (int index = 0; index < bytes.lengthInBytes; index += step) {
      hash = 0x1fffffff & (hash * 31 + bytes[index]);
    }

    return hash;
  }

  String _stableHash(String value) {
    int hash = 0x811c9dc5;

    for (final int byte in utf8.encode(value)) {
      hash ^= byte;

      hash = (hash * 0x01000193) & 0xffffffff;
    }

    return hash.toRadixString(16);
  }

  Future<void> _deleteSafely(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Cleanup failure must not hide
      // the actual viewer error.
    }
  }

  void _ensureNotDisposed() {
    if (_disposed) {
      throw StateError(
        'AppFileResolver has already '
        'been disposed.',
      );
    }
  }

  void dispose() {
    if (_disposed) {
      return;
    }

    _disposed = true;

    if (_ownsClient) {
      _client.close();
    }
  }
}

class AppFileResolverException implements Exception {
  const AppFileResolverException(this.message);

  final String message;

  @override
  String toString() => message;
}
