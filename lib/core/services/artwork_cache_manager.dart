import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/prefs_keys.dart';
import '../utils/error_logger.dart';

@singleton
class ArtworkCacheManager {
  static final ArtworkCacheManager _instance = ArtworkCacheManager._internal();
  factory ArtworkCacheManager() => _instance;
  ArtworkCacheManager._internal();

  static const int defaultMaxCacheSizeMb =
      100; // 100 MB default maximum cache size

  final LinkedHashMap<String, Uint8List> _memoryCache =
      LinkedHashMap<String, Uint8List>();
  final Map<String, WeakReference<Uint8List>> _weakMemoryCache = {};
  static const int _maxMemoryItems = 150;
  static const int _maxMemoryBytes = 35 * 1024 * 1024; // 35 MB memory ceiling
  static const int largePayloadThreshold = 512 * 1024; // 512 KB
  int _currentMemoryBytes = 0;

  Directory? _cacheDir;
  int _maxCacheSizeMb = defaultMaxCacheSizeMb;
  bool _isCleaning = false;
  Future<void>? _initFuture;

  int get maxCacheSizeMb => _maxCacheSizeMb;

  Future<void> init() async {
    final inFlight = _initFuture;
    if (inFlight != null) return inFlight;

    final future = _performInit();
    _initFuture = future;
    try {
      await future;
    } finally {
      if (_initFuture == future) {
        _initFuture = null;
      }
    }
  }

  Future<void> _performInit() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final storedMb = prefs.getInt(PrefsKeys.settingMaxCacheSizeMb) ??
          defaultMaxCacheSizeMb;
      _maxCacheSizeMb = storedMb.clamp(10, 2048);
      final tempDir = await getTemporaryDirectory();
      _cacheDir = Directory(p.join(tempDir.path, 'artwork_cache'));
      if (!await _cacheDir!.exists()) {
        await _cacheDir!.create(recursive: true);
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to initialize ArtworkCacheManager',
          error: e, stackTrace: st, category: 'ArtworkCache');
    }
  }

  Future<void> setMaxCacheSizeMb(int mb) async {
    final clampedMb = mb.clamp(10, 2048);
    _maxCacheSizeMb = clampedMb;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(PrefsKeys.settingMaxCacheSizeMb, clampedMb);
    unawaited(_enforceDiskLimit());
  }

  /// Hashes cache key into a safe filesystem name
  String _keyToFileName(String key) {
    final bytes = utf8.encode(key);
    final digest = md5.convert(bytes);
    return 'art_$digest.jpg';
  }

  /// Retrieves artwork bytes from memory cache or persistent disk cache
  Future<Uint8List?> get(String key) async {
    // 1. Check memory cache (strong)
    if (_memoryCache.containsKey(key)) {
      final bytes = _memoryCache.remove(key)!;
      _memoryCache[key] = bytes; // LRU refresh
      return bytes;
    }

    // 2. Check weak memory cache for large payloads
    final weak = _weakMemoryCache[key];
    if (weak != null) {
      final target = weak.target;
      if (target != null && target.isNotEmpty) {
        return target;
      }
      _weakMemoryCache.remove(key);
    }

    // 3. Check disk cache
    try {
      if (_cacheDir == null) await init();
      if (_cacheDir != null && await _cacheDir!.exists()) {
        final file = File(p.join(_cacheDir!.path, _keyToFileName(key)));
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          if (bytes.isNotEmpty) {
            _putMemory(key, bytes);
            // Touch file to update lastModified for LRU eviction only if older than 1 hour
            try {
              final lastMod = await file.lastModified();
              if (DateTime.now().difference(lastMod) >
                  const Duration(hours: 1)) {
                unawaited(file
                    .setLastModified(DateTime.now())
                    .catchError((_) => file));
              }
            } catch (e, st) {
              ErrorLogger.log('Failed to touch artwork cache entry',
                  error: e, stackTrace: st, category: 'ArtworkCache');
            }
            return bytes;
          }
        }
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to read cached artwork',
          error: e, stackTrace: st, category: 'ArtworkCache');
    }
    return null;
  }

  int _putCount = 0;
  static const int _enforceEvery = 20;

  /// Stores artwork bytes in both memory and persistent disk cache
  Future<void> put(String key, Uint8List? bytes) async {
    if (bytes == null || bytes.isEmpty) return;

    _putMemory(key, bytes);

    try {
      if (_cacheDir == null) await init();
      if (_cacheDir != null) {
        final targetPath = p.join(_cacheDir!.path, _keyToFileName(key));
        final tempFile = File(p.join(_cacheDir!.path,
            '${_keyToFileName(key)}.${DateTime.now().microsecondsSinceEpoch}.tmp'));
        try {
          await tempFile.writeAsBytes(bytes, flush: false);
          await tempFile.rename(targetPath);
        } catch (_) {
          if (await tempFile.exists()) {
            await tempFile.delete().catchError((_) => tempFile);
          }
          rethrow;
        }
        _putCount++;
        if (_putCount % _enforceEvery == 0) {
          unawaited(_enforceDiskLimit().catchError((e, st) {
            ErrorLogger.log(
                'Failed to enforce disk limit in ArtworkCacheManager',
                error: e,
                stackTrace: st,
                category: 'ArtworkCacheManager');
          }));
        }
      }
    } catch (e) {
      debugPrint('[ArtworkCache] Write error: $e');
    }
  }

  int _weakPruneCounter = 0;

  void _pruneDeadWeakReferences() {
    _weakMemoryCache.removeWhere((_, ref) => ref.target == null);
  }

  void _putMemory(String key, Uint8List bytes) {
    if (bytes.lengthInBytes > largePayloadThreshold) {
      if (_memoryCache.containsKey(key)) {
        final old = _memoryCache.remove(key)!;
        _currentMemoryBytes =
            math.max(0, _currentMemoryBytes - old.lengthInBytes);
      }
      _weakMemoryCache[key] = WeakReference(bytes);
      _weakPruneCounter++;
      if (_weakPruneCounter % 20 == 0) {
        _pruneDeadWeakReferences();
      }
      return;
    }

    _weakMemoryCache.remove(key);

    if (_memoryCache.containsKey(key)) {
      final old = _memoryCache.remove(key)!;
      _currentMemoryBytes =
          math.max(0, _currentMemoryBytes - old.lengthInBytes);
    }
    while (_memoryCache.isNotEmpty &&
        (_memoryCache.length >= _maxMemoryItems ||
            _currentMemoryBytes + bytes.lengthInBytes > _maxMemoryBytes)) {
      final firstKey = _memoryCache.keys.first;
      final removed = _memoryCache.remove(firstKey);
      if (removed != null) {
        _currentMemoryBytes =
            math.max(0, _currentMemoryBytes - removed.lengthInBytes);
      }
    }
    _memoryCache[key] = bytes;
    _currentMemoryBytes += bytes.lengthInBytes;

    _weakPruneCounter++;
    if (_weakPruneCounter % 50 == 0) {
      _pruneDeadWeakReferences();
    }
  }

  /// Calculates total disk cache size in bytes
  Future<int> getDiskCacheSizeBytes() async {
    try {
      if (_cacheDir == null) await init();
      if (_cacheDir == null || !await _cacheDir!.exists()) return 0;
      int total = 0;
      final entities = await _cacheDir!.list(followLinks: false).toList();
      for (final entity in entities) {
        if (entity is File && !entity.path.endsWith('.tmp')) {
          try {
            total += await entity.length();
          } catch (e, st) {
            ErrorLogger.log('Failed to read artwork file length during scan',
                error: e, stackTrace: st, category: 'ArtworkCache');
          }
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  /// Clears both in-memory and disk cache
  Future<void> clearAllCache() async {
    _memoryCache.clear();
    _weakMemoryCache.clear();
    _currentMemoryBytes = 0;
    try {
      if (_cacheDir == null) await init();
      if (_cacheDir != null && await _cacheDir!.exists()) {
        final entities = await _cacheDir!.list(followLinks: false).toList();
        for (final entity in entities) {
          if (entity is File) {
            await entity.delete().catchError((_) => entity);
          }
        }
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to clear artwork cache',
          error: e, stackTrace: st, category: 'ArtworkCache');
    }
  }

  /// Removes a single key from both the memory and persistent disk caches.
  /// Used when a song's embedded artwork is rewritten in place, so the stale
  /// bitmap is not served back after the file changes.
  Future<void> remove(String key) async {
    final removed = _memoryCache.remove(key);
    if (removed != null) {
      _currentMemoryBytes =
          math.max(0, _currentMemoryBytes - removed.lengthInBytes);
    }
    _weakMemoryCache.remove(key);
    try {
      if (_cacheDir == null) await init();
      if (_cacheDir != null && await _cacheDir!.exists()) {
        final file = File(p.join(_cacheDir!.path, _keyToFileName(key)));
        if (await file.exists()) {
          await file.delete().catchError((_) => file);
        }
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to remove artwork cache entry',
          error: e, stackTrace: st, category: 'ArtworkCache');
    }
  }

  /// Clears only the in-memory caches on transient memory pressure, leaving the
  /// persistent disk cache intact so artwork does not have to be re-fetched and
  /// re-decoded once the pressure subsides.
  void trimMemoryForPressure() {
    _memoryCache.clear();
    _weakMemoryCache.clear();
    _currentMemoryBytes = 0;
  }

  bool _pendingClean = false;

  /// Automatic LRU eviction executed in a background isolate to keep UI frame-rate fluid.
  Future<void> _enforceDiskLimit() async {
    if (_isCleaning) {
      _pendingClean = true;
      return;
    }
    _isCleaning = true;

    try {
      do {
        _pendingClean = false;
        if (_cacheDir == null || !await _cacheDir!.exists()) return;
        final maxBytes = _maxCacheSizeMb * 1024 * 1024;
        final dirPath = _cacheDir!.path;

        final errors = await Isolate.run(() {
          final isolateErrors = <String>[];
          final dir = Directory(dirPath);
          if (!dir.existsSync()) return isolateErrors;
          final entities = dir
              .listSync(followLinks: false)
              .whereType<File>()
              .where((f) => !f.path.endsWith('.tmp'))
              .toList();

          int currentSize = 0;
          final fileList = <({File file, int size, int modifiedMs})>[];
          for (final f in entities) {
            try {
              final stat = f.statSync();
              currentSize += stat.size;
              fileList.add((
                file: f,
                size: stat.size,
                modifiedMs: stat.modified.millisecondsSinceEpoch,
              ));
            } catch (e) {
              isolateErrors.add('Failed to stat artwork cache file: $e');
            }
          }

          if (currentSize > maxBytes) {
            // Sort oldest first
            fileList.sort((a, b) => a.modifiedMs.compareTo(b.modifiedMs));
            final targetBytes = (maxBytes * 0.90).toInt(); // trim down to 90%

            for (final item in fileList) {
              if (currentSize <= targetBytes) break;
              try {
                item.file.deleteSync();
                currentSize -= item.size;
              } catch (e) {
                isolateErrors.add('Failed to evict artwork cache file: $e');
              }
            }
          }
          return isolateErrors;
        });
        for (final message in errors) {
          ErrorLogger.log(message, category: 'ArtworkCache');
        }
      } while (_pendingClean);
    } catch (e, st) {
      ErrorLogger.log('Failed to enforce disk limit in background isolate',
          error: e, stackTrace: st, category: 'ArtworkCacheManager');
    } finally {
      _isCleaning = false;
    }
  }

  /// Warms existing disk-cached artwork entries into the in-memory cache for
  /// up to 50 [keys].
  ///
  /// Disk→memory only: this method never performs remote HTTP fetches (safe in
  /// `AppConfig.isPure` / offline mode); uncached URL keys remain misses until
  /// stored via [put].
  Future<void> prefetch(List<String> keys) async {
    for (final key in keys.take(50)) {
      if (key.isEmpty || _memoryCache.containsKey(key)) continue;
      try {
        await get(key);
      } catch (e, st) {
        ErrorLogger.log('Failed to prefetch artwork cache entry',
            error: e, stackTrace: st, category: 'ArtworkCache');
      }
    }
  }

  /// Returns a low-quality, compressed URL for online artworks (reduces size from 1MB+ down to ~15KB)
  static String toLowQualityArtworkUrl(String url,
      {int width = 200, int height = 200}) {
    final uri = Uri.tryParse(url);
    final host = uri?.host.toLowerCase() ?? '';
    var transformed = url;
    if (host == 'googleusercontent.com' ||
        host.endsWith('.googleusercontent.com') ||
        host == 'ggpht.com' ||
        host.endsWith('.ggpht.com')) {
      final sizePattern = RegExp(r'=(?:w\d+-h\d+|s\d+)[^?]*');
      if (sizePattern.hasMatch(transformed)) {
        transformed =
            transformed.replaceAll(sizePattern, '=w$width-h$height-l80-rj');
      } else {
        final queryIndex = transformed.indexOf('?');
        if (queryIndex != -1) {
          final base = transformed.substring(0, queryIndex);
          final query = transformed.substring(queryIndex);
          transformed = '$base=w$width-h$height-l80-rj$query';
        } else {
          transformed = '$transformed=w$width-h$height-l80-rj';
        }
      }
    } else if (host == 'ytimg.com' || host.endsWith('.ytimg.com')) {
      // Use standard default/hqdefault thumbnail instead of maxresdefault for low memory
      transformed =
          transformed.replaceAll('maxresdefault.jpg', 'hqdefault.jpg');
    }
    return transformed;
  }
}
