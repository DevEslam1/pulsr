import 'dart:collection';
import 'dart:io';
import 'package:just_audio/just_audio.dart';
import 'package:pulsr/core/services/battery_optimization_service.dart';
import 'package:pulsr/core/utils/error_logger.dart';

/// Item stored in preloaded stream head cache.
class PreloadedHead {
  final String key;
  final int sizeBytes;
  final DateTime timestamp;

  PreloadedHead({
    required this.key,
    required this.sizeBytes,
    required this.timestamp,
  });
}

/// Aggressive memory and audio buffer management with strict LRU cleanup
/// and adaptive budget capping for preloaded stream heads.
class AudioMemoryManager {
  static const int maxStreamCacheEntries = 64;
  static int maxPreloadBudgetBytes = 32 * 1024 * 1024;
  static const int defaultHeadSizeBytes = 2 * 1024 * 1024; // 2MB default head

  /// BUG-29: entries older than this are treated as stale and evicted, so the
  /// head cache cannot serve indefinitely-old data.
  static const Duration headEntryTtl = Duration(minutes: 15);

  /// Adapts the preload budget from actual system physical RAM tiers
  /// (<=4GB -> 16MB, <=8GB -> 24MB, >8GB -> 32MB) with fallback to core count.
  static Future<void> adaptBudgetToSystemRam() async {
    try {
      final totalRam = await BatteryOptimizationService.getTotalRamBytes();
      if (totalRam != null && totalRam > 0) {
        maxPreloadBudgetBytes = budgetFromRamBytes(totalRam);
        return;
      }
    } catch (e, st) {
      ErrorLogger.logSwallowed(
          'AudioMemoryManager.adaptBudgetToSystemRam', e, st);
    }
    maxPreloadBudgetBytes = computeAdaptiveBudget();
  }

  /// Sizes preload budget from total RAM bytes.
  static int budgetFromRamBytes(int ramBytes) {
    final ramGb = ramBytes / (1024 * 1024 * 1024);
    if (ramGb <= 4.0) return 16 * 1024 * 1024; // 16MB for <= 4GB
    if (ramGb <= 8.0) return 24 * 1024 * 1024; // 24MB for <= 8GB
    return 32 * 1024 * 1024; // 32MB for > 8GB
  }

  static int computeAdaptiveBudget() {
    try {
      final cores = Platform.numberOfProcessors;
      if (cores <= 4) return 16 * 1024 * 1024; // 16MB
      if (cores <= 6) return 24 * 1024 * 1024; // 24MB
      return 32 * 1024 * 1024; // 32MB
    } catch (_) {
      return 32 * 1024 * 1024;
    }
  }

  final LinkedHashMap<String, PreloadedHead> _headCache = LinkedHashMap();
  int _currentPreloadBytes = 0;

  final void Function()? onEvictOldestCacheRequested;
  final void Function()? onBackgroundReleaseRequested;

  /// BUG-13: invoked when a preload is rejected because a single head exceeds
  /// the whole budget, so the caller can react instead of failing silently.
  final void Function(String key, int sizeBytes)? onPreloadRejected;

  AudioMemoryManager({
    this.onEvictOldestCacheRequested,
    this.onBackgroundReleaseRequested,
    this.onPreloadRejected,
  });

  int get currentPreloadBytes => _currentPreloadBytes;
  int get preloadedHeadCount => _headCache.length;

  /// Calculates stream head size in bytes sized by duration (e.g. 10s) and bitrate.
  static int calculateHeadSize(
      {int? bitrateKbps, int? sampleRate, int? bitDepth}) {
    if (bitrateKbps != null && bitrateKbps > 0) {
      // 10 seconds of compressed stream
      return (bitrateKbps * 1000 ~/ 8) * 10;
    }
    if (sampleRate != null &&
        sampleRate > 0 &&
        bitDepth != null &&
        bitDepth >= 8) {
      // 10 seconds of uncompressed/lossless audio: sampleRate * channels(2) * (bitDepth / 8) * 10
      final bytesPerSec = sampleRate * 2 * (bitDepth ~/ 8);
      return (bytesPerSec * 10).clamp(1 * 1024 * 1024, 4 * 1024 * 1024);
    }
    return defaultHeadSizeBytes;
  }

  bool _isExpired(PreloadedHead entry) =>
      DateTime.now().difference(entry.timestamp) > headEntryTtl;

  /// Determines whether preloading is permitted based on battery status and memory budget.
  bool canPreload(
      {required bool isBatteryConstrained,
      int estimatedBytes = defaultHeadSizeBytes}) {
    if (isBatteryConstrained) return false;
    // Stale heads must not count against the budget.
    evictExpired();
    return (_currentPreloadBytes + estimatedBytes) <= maxPreloadBudgetBytes;
  }

  /// Evicts entries older than [headEntryTtl] (BUG-29).
  void evictExpired() {
    if (_headCache.isEmpty) return;
    final expired = _headCache.entries
        .where((e) => _isExpired(e.value))
        .map((e) => e.key)
        .toList(growable: false);
    for (final key in expired) {
      final entry = _headCache.remove(key);
      if (entry != null) _currentPreloadBytes -= entry.sizeBytes;
    }
  }

  /// Registers a preloaded stream head and evicts oldest items if exceeding the budget.
  void registerPreload(String key, int sizeBytes) {
    if (sizeBytes <= 0) {
      return; // a zero/negative size would corrupt the byte count
    }
    // BUG-29: drop stale heads before applying the budget.
    evictExpired();
    // FIX B2: reject a single item larger than the whole budget. Without this,
    // the eviction loop below drains the cache and then still inserts the
    // oversized entry, leaving _currentPreloadBytes permanently over budget.
    if (sizeBytes > maxPreloadBudgetBytes) {
      // BUG-13: surface the rejection instead of failing silently.
      onPreloadRejected?.call(key, sizeBytes);
      ErrorLogger.log(
        'Preload rejected: "$key" ($sizeBytes bytes) exceeds the '
        '$maxPreloadBudgetBytes-byte budget',
        category: 'AudioMemoryManager',
      );
      return;
    }
    if (_headCache.containsKey(key)) {
      final existing = _headCache.remove(key)!;
      _currentPreloadBytes -= existing.sizeBytes;
    }

    // Evict LRU entries until we fit within the budget
    while (_headCache.isNotEmpty &&
        (_currentPreloadBytes + sizeBytes) > maxPreloadBudgetBytes) {
      final oldestKey = _headCache.keys.first;
      final oldest = _headCache.remove(oldestKey)!;
      _currentPreloadBytes -= oldest.sizeBytes;
      onEvictOldestCacheRequested?.call();
    }

    final entry = PreloadedHead(
      key: key,
      sizeBytes: sizeBytes,
      timestamp: DateTime.now(),
    );
    _headCache[key] = entry;
    _currentPreloadBytes += sizeBytes;
  }

  /// Retrieves a preloaded head from cache, promoting it to Most Recently Used (MRU).
  /// Expired entries are evicted and reported as a miss (BUG-29).
  PreloadedHead? get(String key) {
    final entry = _headCache.remove(key);
    if (entry == null) return null;
    if (_isExpired(entry)) {
      _currentPreloadBytes -= entry.sizeBytes;
      return null;
    }
    _headCache[key] = entry; // Moves to end (MRU)
    return entry;
  }

  /// Marks a preloaded head as accessed, promoting it to Most Recently Used (MRU).
  void touch(String key) {
    get(key);
  }

  /// Returns true if a non-expired preloaded head exists for [key].
  bool containsKey(String key) {
    final entry = _headCache[key];
    return entry != null && !_isExpired(entry);
  }

  /// Peeks at a non-expired preloaded head without updating its LRU position.
  PreloadedHead? peek(String key) {
    final entry = _headCache[key];
    if (entry == null || _isExpired(entry)) return null;
    return entry;
  }

  /// Releases a specific preloaded head from cache.
  void evict(String key) {
    final entry = _headCache.remove(key);
    if (entry != null) _currentPreloadBytes -= entry.sizeBytes;
  }

  /// Releases every preloaded head for [prefix], including the
  /// `prefix:quality` keys prefetch actually registers under.
  void evictByPrefix(String prefix) {
    final keys = _headCache.keys
        .where((k) => k == prefix || k.startsWith('$prefix:'))
        .toList(growable: false);
    for (final key in keys) {
      final entry = _headCache.remove(key);
      if (entry != null) _currentPreloadBytes -= entry.sizeBytes;
    }
  }

  /// Clears all preloaded heads immediately.
  void clearAll() {
    _headCache.clear();
    _currentPreloadBytes = 0;
  }

  /// Called when a track finishes playback. Drops expired heads and asks the
  /// owner to release completed audio buffers. [trackId] is currently unused
  /// (heads are keyed by `prefix:quality`, not by track id).
  void onTrackCompleted(Object trackId) {
    evictExpired();
    onEvictOldestCacheRequested?.call();
  }

  /// Called when the application moves to background state to trim idle buffers.
  void onAppBackgrounded({
    required AudioPlayer inactivePlayer,
    AudioPlayer? prefetchPlayer,
  }) {
    try {
      if (!inactivePlayer.playing) {
        inactivePlayer.stop().catchError((_) {});
      }
      if (prefetchPlayer != null && !prefetchPlayer.playing) {
        prefetchPlayer.stop().catchError((_) {});
      }
    } catch (e, st) {
      ErrorLogger.logSwallowed('AudioMemoryManager.onAppBackgrounded', e, st);
    }
    evictExpired();
    onBackgroundReleaseRequested?.call();
  }

  /// Trims stream cache map to [maxStreamCacheEntries] (oldest-inserted first).
  /// Typed as [LinkedHashMap] because the eviction relies on insertion-order
  /// iteration; a plain [Map] gives no ordering guarantee.
  static void trimStreamCache<T>(LinkedHashMap<String, T> cache) {
    if (cache.length > maxStreamCacheEntries) {
      final excess = cache.length - maxStreamCacheEntries;
      final keysToRemove = cache.keys.take(excess).toList();
      for (final key in keysToRemove) {
        cache.remove(key);
      }
    }
  }
}
