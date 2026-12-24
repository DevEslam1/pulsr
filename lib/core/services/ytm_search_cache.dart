// lib/core/services/ytm_search_cache.dart
import 'dart:convert';

import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models/ytm_track.dart';
import '../utils/error_logger.dart';
import '../utils/ytm_rate_limiter.dart' show AsyncMutex;

/// Last successful results for a query, so an offline search is not a dead end.
///
/// This is intentionally a small, bounded, best-effort cache: the point is the
/// query the user just repeated while the network dropped, not a complete
/// offline index. A miss, corrupt payload or expired entry is always a normal
/// cache miss — search itself must never fail because of this store.
@lazySingleton
class YtmSearchCache {
  static const String prefsKey = 'ytm_search_cache_v1';
  static const int maxEntries = 30;
  static const int maxResultsPerEntry = 40;
  static const Duration ttl = Duration(days: 14);

  final AsyncMutex _mutex = AsyncMutex();
  Map<String, _CacheEntry>? _lru;

  static String normalize(String query) => query.trim().toLowerCase();

  Future<Map<String, _CacheEntry>> _ensureLoaded() async {
    final existing = _lru;
    if (existing != null) return existing;
    final map = <String, _CacheEntry>{};
    try {
      final prefs = await SharedPreferences.getInstance();
      final entries = _decode(prefs.getString(prefsKey));
      // Stored newest-first on disk; insert oldest-first so the last key is MRU.
      for (final entry in entries.reversed) {
        map[entry.query] = entry;
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to load the YTM search cache',
          error: e, stackTrace: st, category: 'YtmSearchCache');
    }
    _lru = map;
    return map;
  }

  Future<void> _persistLocked(Map<String, _CacheEntry> map) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Persist newest-first to match the existing on-disk schema.
      final entries = map.values.toList().reversed;
      await prefs.setString(
        prefsKey,
        jsonEncode([
          for (final entry in entries)
            {
              'q': entry.query,
              'at': entry.savedAt.toIso8601String(),
              'results': [for (final track in entry.results) track.toJson()],
            },
        ]),
      );
    } catch (e, st) {
      ErrorLogger.log('Failed to write the YTM search cache',
          error: e, stackTrace: st, category: 'YtmSearchCache');
    }
  }

  Future<List<YtmTrack>> read(String query, {DateTime? now}) =>
      _mutex.run(() async {
        final key = normalize(query);
        if (key.isEmpty) return const [];
        try {
          final map = await _ensureLoaded();
          final entry = map[key];
          if (entry == null) return const [];
          final at = now ?? DateTime.now();
          if (at.difference(entry.savedAt) > ttl) {
            map.remove(key);
            await _persistLocked(map);
            return const [];
          }
          // Promote to MRU position (end of LinkedHashMap).
          map.remove(key);
          map[key] = entry;
          return List<YtmTrack>.unmodifiable(entry.results);
        } catch (e, st) {
          ErrorLogger.log('Failed to read the YTM search cache',
              error: e, stackTrace: st, category: 'YtmSearchCache');
        }
        return const [];
      });

  Future<void> write(
    String query,
    List<YtmTrack> results, {
    DateTime? now,
  }) =>
      _mutex.run(() async {
        final key = normalize(query);
        if (key.isEmpty || results.isEmpty) return;
        try {
          final map = await _ensureLoaded();
          final at = now ?? DateTime.now();
          // Prune expired entries on write.
          map.removeWhere((_, entry) => at.difference(entry.savedAt) > ttl);
          map.remove(key);
          map[key] = _CacheEntry(
            query: key,
            savedAt: at,
            results: List<YtmTrack>.unmodifiable(
              results
                  .where((track) => track.videoId.isNotEmpty)
                  .take(maxResultsPerEntry),
            ),
          );
          while (map.length > maxEntries) {
            map.remove(map.keys.first);
          }
          await _persistLocked(map);
        } catch (e, st) {
          ErrorLogger.log('Failed to write the YTM search cache',
              error: e, stackTrace: st, category: 'YtmSearchCache');
        }
      });

  Future<void> clear() => _mutex.run(() async {
        _lru = <String, _CacheEntry>{};
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove(prefsKey);
        } catch (e, st) {
          ErrorLogger.log('Failed to clear the YTM search cache',
              error: e, stackTrace: st, category: 'YtmSearchCache');
        }
      });

  static List<_CacheEntry> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return [];
    }
    if (decoded is! List) return [];
    final entries = <_CacheEntry>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      final map = item.cast<String, dynamic>();
      final query = (map['q'] as String?)?.trim() ?? '';
      final at = DateTime.tryParse(map['at'] as String? ?? '');
      final rawResults = map['results'];
      if (query.isEmpty || at == null || rawResults is! List) continue;
      final results = <YtmTrack>[];
      for (final result in rawResults) {
        if (result is! Map) continue;
        final track = YtmTrack.fromJson(result.cast<String, dynamic>());
        if (track.videoId.isNotEmpty) results.add(track);
      }
      if (results.isEmpty) continue;
      entries.add(_CacheEntry(query: query, savedAt: at, results: results));
    }
    return entries;
  }
}

class _CacheEntry {
  const _CacheEntry({
    required this.query,
    required this.savedAt,
    required this.results,
  });

  final String query;
  final DateTime savedAt;
  final List<YtmTrack> results;
}
