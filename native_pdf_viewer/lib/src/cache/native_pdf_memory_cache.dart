import 'dart:collection';
import 'dart:typed_data';

class NativePdfMemoryCache {
  NativePdfMemoryCache({required int maximumPages})
    : _maximumPages = maximumPages;

  final int _maximumPages;

  final LinkedHashMap<String, Uint8List> _cache =
      LinkedHashMap<String, Uint8List>();

  Uint8List? get(String key) {
    final Uint8List? value = _cache.remove(key);

    if (value == null) {
      return null;
    }

    _cache[key] = value;

    return value;
  }

  void put(String key, Uint8List value) {
    _cache.remove(key);
    _cache[key] = value;

    while (_cache.length > _maximumPages) {
      _cache.remove(_cache.keys.first);
    }
  }

  void clear() {
    _cache.clear();
  }
}
