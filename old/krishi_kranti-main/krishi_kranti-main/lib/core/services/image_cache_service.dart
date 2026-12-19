import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Global singleton that caches decoded base64 image bytes in memory (LRU)
/// and on disk so images survive navigation and cold starts.
class ImageCacheService {
  ImageCacheService._();
  static final instance = ImageCacheService._();

  static const int _maxMemoryItems = 150;

  final Map<String, Uint8List> _memory = {};
  final List<String> _lru = [];
  Directory? _diskDir;

  /// Call once at app startup (before runApp or right after).
  Future<void> init() async {
    final root = await getTemporaryDirectory();
    _diskDir = Directory('${root.path}/b64_img_cache');
    if (!_diskDir!.existsSync()) {
      _diskDir!.createSync(recursive: true);
    }
  }

  /// Build a cache key from the base64 string.
  String _key(String b64) {
    final len = b64.length;
    final head = b64.length > 64 ? b64.substring(0, 64) : b64;
    // strip non-alphanumeric for filename safety
    return '${len}_${head.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')}';
  }

  /// Synchronous get — checks memory, falls back to decode. Disk read is async
  /// and will warm memory for next access.
  Uint8List getSync(String b64) {
    final key = _key(b64);

    // 1. Memory hit
    final cached = _memory[key];
    if (cached != null) {
      _touch(key);
      return cached;
    }

    // 2. Decode
    final bytes = base64Decode(b64);
    _putMemory(key, bytes);

    // 3. Write to disk in background
    _writeDisk(key, bytes);

    return bytes;
  }

  /// Async get — checks memory → disk → decode.
  Future<Uint8List> get(String b64) async {
    final key = _key(b64);

    // 1. Memory hit
    final cached = _memory[key];
    if (cached != null) {
      _touch(key);
      return cached;
    }

    // 2. Disk hit
    if (_diskDir != null) {
      final file = File('${_diskDir!.path}/$key');
      if (file.existsSync()) {
        final bytes = await file.readAsBytes();
        _putMemory(key, bytes);
        return bytes;
      }
    }

    // 3. Decode
    final bytes = await compute(_decodeBase64, b64);
    _putMemory(key, bytes);
    _writeDisk(key, bytes);
    return bytes;
  }

  static Uint8List _decodeBase64(String b64) => base64Decode(b64);

  void _putMemory(String key, Uint8List bytes) {
    // Evict oldest if at capacity
    while (_memory.length >= _maxMemoryItems && _lru.isNotEmpty) {
      _memory.remove(_lru.removeAt(0));
    }
    _memory[key] = bytes;
    _lru.add(key);
  }

  void _touch(String key) {
    _lru.remove(key);
    _lru.add(key);
  }

  void _writeDisk(String key, Uint8List bytes) {
    if (_diskDir == null) return;
    final file = File('${_diskDir!.path}/$key');
    file.writeAsBytes(bytes).catchError((_) => file);
  }

  void clearAll() {
    _memory.clear();
    _lru.clear();
    if (_diskDir != null) {
      _diskDir!.delete(recursive: true).catchError((_) => _diskDir!);
    }
  }
}
