import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class RemoteFileCache {
  RemoteFileCache({
    this.maxCacheBytes = 250 * 1024 * 1024,
    this.maxCacheAge = const Duration(days: 7),
  }) : assert(maxCacheBytes > 0);

  static const String _cacheDirectoryName = 'app_file_viewer_remote_cache';

  final int maxCacheBytes;
  final Duration maxCacheAge;

  Directory? _directory;

  Future<Directory> get directory async {
    final Directory? cachedDirectory = _directory;

    if (cachedDirectory != null) {
      return cachedDirectory;
    }

    final Directory tempDirectory = await getTemporaryDirectory();

    final Directory cacheDirectory = Directory(
      p.join(tempDirectory.path, _cacheDirectoryName),
    );

    if (!await cacheDirectory.exists()) {
      await cacheDirectory.create(recursive: true);
    }

    _directory = cacheDirectory;

    return cacheDirectory;
  }

  Future<File?> get({
    required String cacheKey,
    required String extension,
  }) async {
    final File file = await fileFor(cacheKey: cacheKey, extension: extension);

    return _validateCachedFile(file);
  }

  /// Finds a cached file by cache key regardless
  /// of its extension.
  ///
  /// This is required for network URLs such as:
  ///
  /// /download/123
  ///
  /// where the real extension is learned later
  /// from Content-Disposition or Content-Type.
  Future<File?> find({required String cacheKey}) async {
    final Directory cacheDirectory = await directory;

    await for (final FileSystemEntity entity in cacheDirectory.list(
      followLinks: false,
    )) {
      if (entity is! File) {
        continue;
      }

      final String fileName = p.basename(entity.path);

      if (fileName.endsWith('.part')) {
        continue;
      }

      final String nameWithoutExtension = p.basenameWithoutExtension(fileName);

      if (nameWithoutExtension != cacheKey) {
        continue;
      }

      final File? validFile = await _validateCachedFile(entity);

      if (validFile != null) {
        return validFile;
      }
    }

    return null;
  }

  Future<File> fileFor({
    required String cacheKey,
    required String extension,
  }) async {
    final Directory cacheDirectory = await directory;

    final String safeExtension = _sanitizeExtension(extension);

    return File(p.join(cacheDirectory.path, '$cacheKey$safeExtension'));
  }

  Future<File> partialFileFor({
    required String cacheKey,
    required String extension,
  }) async {
    final File finalFile = await fileFor(
      cacheKey: cacheKey,
      extension: extension,
    );

    return File('${finalFile.path}.part');
  }

  Future<File?> _validateCachedFile(File file) async {
    try {
      if (!await file.exists()) {
        return null;
      }

      final FileStat stat = await file.stat();

      if (stat.type != FileSystemEntityType.file) {
        await _deleteSafely(file);
        return null;
      }

      if (stat.size <= 0) {
        await _deleteSafely(file);
        return null;
      }

      if (maxCacheAge > Duration.zero) {
        final Duration age = DateTime.now().difference(stat.modified);

        if (age > maxCacheAge) {
          await _deleteSafely(file);
          return null;
        }
      }

      // Modified time is used as an approximate
      // last-access timestamp for LRU cleanup.
      try {
        await file.setLastModified(DateTime.now());
      } catch (_) {
        // A valid cache hit should not fail only
        // because touching metadata failed.
      }

      return file;
    } catch (_) {
      await _deleteSafely(file);
      return null;
    }
  }

  Future<void> cleanup() async {
    final Directory cacheDirectory = await directory;

    final List<File> files = <File>[];

    await for (final FileSystemEntity entity in cacheDirectory.list(
      followLinks: false,
    )) {
      if (entity is! File) {
        continue;
      }

      if (entity.path.endsWith('.part')) {
        await _deleteSafely(entity);
        continue;
      }

      try {
        final FileStat stat = await entity.stat();

        if (stat.type != FileSystemEntityType.file) {
          await _deleteSafely(entity);
          continue;
        }

        if (stat.size <= 0) {
          await _deleteSafely(entity);
          continue;
        }

        if (maxCacheAge > Duration.zero) {
          final Duration age = DateTime.now().difference(stat.modified);

          if (age > maxCacheAge) {
            await _deleteSafely(entity);
            continue;
          }
        }

        files.add(entity);
      } catch (_) {
        await _deleteSafely(entity);
      }
    }

    if (files.isEmpty) {
      return;
    }

    final List<_CacheEntry> entries = <_CacheEntry>[];

    int totalBytes = 0;

    for (final File file in files) {
      try {
        final FileStat stat = await file.stat();

        totalBytes += stat.size;

        entries.add(
          _CacheEntry(file: file, size: stat.size, modified: stat.modified),
        );
      } catch (_) {
        await _deleteSafely(file);
      }
    }

    if (totalBytes <= maxCacheBytes) {
      return;
    }

    entries.sort(
      (_CacheEntry first, _CacheEntry second) =>
          first.modified.compareTo(second.modified),
    );

    for (final _CacheEntry entry in entries) {
      if (totalBytes <= maxCacheBytes) {
        break;
      }

      try {
        await entry.file.delete();

        totalBytes -= entry.size;
      } catch (_) {
        // Cache cleanup must never crash
        // the viewer.
      }
    }
  }

  Future<void> clear() async {
    final Directory cacheDirectory = await directory;

    if (await cacheDirectory.exists()) {
      await cacheDirectory.delete(recursive: true);
    }

    _directory = null;
  }

  Future<void> remove({
    required String cacheKey,
    required String extension,
  }) async {
    final File file = await fileFor(cacheKey: cacheKey, extension: extension);

    await _deleteSafely(file);

    final File partialFile = File('${file.path}.part');

    await _deleteSafely(partialFile);
  }

  String _sanitizeExtension(String extension) {
    if (extension.isEmpty) {
      return '';
    }

    String value = extension.toLowerCase();

    if (!value.startsWith('.')) {
      value = '.$value';
    }

    final bool valid = RegExp(r'^\.[a-z0-9]{1,10}$').hasMatch(value);

    return valid ? value : '';
  }

  Future<void> _deleteSafely(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Cache failures must not crash
      // file viewing.
    }
  }
}

class _CacheEntry {
  const _CacheEntry({
    required this.file,
    required this.size,
    required this.modified,
  });

  final File file;
  final int size;
  final DateTime modified;
}
