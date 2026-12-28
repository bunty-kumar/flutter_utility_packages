import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

class NativePdfNetworkException implements Exception {
  const NativePdfNetworkException(this.message);

  final String message;

  @override
  String toString() => message;
}

class NativePdfNetworkService {
  NativePdfNetworkService._();

  static const int _maximumBytes = 100 * 1024 * 1024;

  static const Duration _connectionTimeout = Duration(seconds: 30);

  static final Map<String, Future<File>> _pendingDownloads =
      <String, Future<File>>{};

  static Future<File> download({
    required String url,
    required Map<String, String> headers,
  }) {
    final String cacheKey = _createCacheKey(url, headers);

    final Future<File>? pending = _pendingDownloads[cacheKey];

    if (pending != null) {
      return pending;
    }

    final Future<File> future = _downloadInternal(
      url: url,
      headers: headers,
      cacheKey: cacheKey,
    );

    _pendingDownloads[cacheKey] = future;

    future.whenComplete(() {
      if (identical(_pendingDownloads[cacheKey], future)) {
        _pendingDownloads.remove(cacheKey);
      }
    });

    return future;
  }

  static Future<File> _downloadInternal({
    required String url,
    required Map<String, String> headers,
    required String cacheKey,
  }) async {
    final Uri? uri = Uri.tryParse(url);

    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw const NativePdfNetworkException('Invalid PDF URL.');
    }

    final Directory cacheDirectory = Directory(
      p.join(Directory.systemTemp.path, 'native_pdf_viewer'),
    );

    if (!await cacheDirectory.exists()) {
      await cacheDirectory.create(recursive: true);
    }

    final File cachedFile = File(p.join(cacheDirectory.path, '$cacheKey.pdf'));

    final File partialFile = File('${cachedFile.path}.download');

    if (await _isValidCachedPdf(cachedFile)) {
      return cachedFile;
    }

    await _safeDelete(cachedFile);
    await _safeDelete(partialFile);

    final http.Client client = http.Client();

    IOSink? sink;

    try {
      final http.Request request = http.Request('GET', uri);

      request.headers.addAll(headers);

      final http.StreamedResponse response = await client
          .send(request)
          .timeout(_connectionTimeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw NativePdfNetworkException(
          'PDF download failed '
          '(${response.statusCode}).',
        );
      }

      final int? contentLength = response.contentLength;

      if (contentLength != null && contentLength > _maximumBytes) {
        throw const NativePdfNetworkException('PDF file is too large.');
      }

      sink = partialFile.openWrite();

      int receivedBytes = 0;

      await for (final List<int> chunk in response.stream) {
        receivedBytes += chunk.length;

        if (receivedBytes > _maximumBytes) {
          throw const NativePdfNetworkException('PDF file is too large.');
        }

        sink.add(chunk);
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (receivedBytes < 5) {
        throw const NativePdfNetworkException('Downloaded PDF is empty.');
      }

      final bool validPdf = await _hasPdfSignature(partialFile);

      if (!validPdf) {
        throw const NativePdfNetworkException(
          'Downloaded file is not a valid PDF.',
        );
      }

      await _safeDelete(cachedFile);

      return await partialFile.rename(cachedFile.path);
    } on TimeoutException {
      await _safeDelete(partialFile);

      throw const NativePdfNetworkException('PDF download timed out.');
    } on SocketException catch (error) {
      await _safeDelete(partialFile);

      throw NativePdfNetworkException(
        'Network error while downloading PDF: '
        '${error.message}',
      );
    } on http.ClientException catch (error) {
      await _safeDelete(partialFile);

      throw NativePdfNetworkException(
        'Unable to download PDF: '
        '${error.message}',
      );
    } catch (_) {
      await _safeDelete(partialFile);
      rethrow;
    } finally {
      if (sink != null) {
        try {
          await sink.close();
        } catch (_) {
          // Ignore cleanup failure.
        }
      }

      client.close();
    }
  }

  static Future<bool> _isValidCachedPdf(File file) async {
    try {
      if (!await file.exists()) {
        return false;
      }

      final int length = await file.length();

      if (length < 5) {
        return false;
      }

      return _hasPdfSignature(file);
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _hasPdfSignature(File file) async {
    RandomAccessFile? reader;

    try {
      reader = await file.open(mode: FileMode.read);

      final List<int> signature = await reader.read(5);

      if (signature.length < 5) {
        return false;
      }

      return signature[0] == 0x25 &&
          signature[1] == 0x50 &&
          signature[2] == 0x44 &&
          signature[3] == 0x46 &&
          signature[4] == 0x2D;
    } catch (_) {
      return false;
    } finally {
      if (reader != null) {
        try {
          await reader.close();
        } catch (_) {
          // Ignore cleanup failure.
        }
      }
    }
  }

  static Future<void> _safeDelete(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Cache cleanup failure must not crash viewer.
    }
  }

  static String _createCacheKey(String url, Map<String, String> headers) {
    final List<String> entries =
        headers.entries
            .map(
              (MapEntry<String, String> entry) =>
                  '${entry.key.toLowerCase()}:${entry.value}',
            )
            .toList()
          ..sort();

    final String input = <String>[url, ...entries].join('|');

    return _fnv1a64(input);
  }

  static String _fnv1a64(String input) {
    const int offsetBasis = 0x811c9dc5;
    const int prime = 0x01000193;
    const int mask = 0xFFFFFFFF;

    int hash = offsetBasis;

    for (final int byte in input.codeUnits) {
      hash ^= byte;
      hash = (hash * prime) & mask;
    }

    return hash.toUnsigned(32).toRadixString(16).padLeft(8, '0');
  }

  static Future<void> clearCache() async {
    final Directory cacheDirectory = Directory(
      p.join(Directory.systemTemp.path, 'native_pdf_viewer'),
    );

    try {
      if (await cacheDirectory.exists()) {
        await cacheDirectory.delete(recursive: true);
      }
    } catch (_) {
      // Cache cleanup must not crash application.
    }
  }
}
