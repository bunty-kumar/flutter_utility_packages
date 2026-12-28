import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

abstract final class NativePdfMemoryService {
  static final Map<String, Future<File>> _cache = <String, Future<File>>{};

  static Future<File> resolve({required Uint8List bytes, String? cacheKey}) {
    final String key =
        cacheKey ?? 'memory_${identityHashCode(bytes)}_${bytes.length}';

    return _cache.putIfAbsent(key, () => _write(bytes: bytes, key: key));
  }

  static Future<File> _write({
    required Uint8List bytes,
    required String key,
  }) async {
    if (bytes.length <= 4) {
      throw const FormatException('PDF bytes are empty.');
    }

    final Directory directory = await getTemporaryDirectory();

    final String safeKey = key.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

    final File file = File(
      p.join(directory.path, 'native_pdf_memory_$safeKey.pdf'),
    );

    if (await file.exists()) {
      final int existingLength = await file.length();

      if (existingLength == bytes.length) {
        return file;
      }
    }

    final File tempFile = File('${file.path}.tmp');

    await tempFile.writeAsBytes(bytes, flush: true);

    if (await file.exists()) {
      await file.delete();
    }

    return tempFile.rename(file.path);
  }

  static void clearMemoryReferences() {
    _cache.clear();
  }
}
