// lib/core/services/ytm_browse_disk_cache.dart
import 'dart:convert';
import 'dart:io';

import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../utils/error_logger.dart';
import 'ytm_browse_service.dart';

/// Snapshot loaded from disk for Stale-While-Revalidate rendering of Explore.
class YtmBrowseCacheSnapshot {
  const YtmBrowseCacheSnapshot({
    required this.sections,
    required this.fetchedAt,
    required this.isStale,
  });

  final List<YtmBrowseSection> sections;
  final DateTime fetchedAt;
  final bool isStale;
}

/// Persists [YtmBrowseService] sections on disk so the Explore feed renders
/// immediately on cold launch instead of blocking on a full-screen skeleton.
@lazySingleton
class YtmBrowseDiskCache {
  static const String _fileName = 'ytm_browse_feed_v1.json';
  static const Duration _freshTtl = Duration(hours: 6);
  static const Duration _maxRetention = Duration(days: 7);

  Future<File> _cacheFile() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, _fileName));
  }

  Future<YtmBrowseCacheSnapshot?> load() async {
    try {
      final file = await _cacheFile();
      if (!await file.exists()) return null;

      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) return null;

      final fetchedMs = (decoded['fetchedAtMs'] as num?)?.toInt();
      if (fetchedMs == null || fetchedMs <= 0) return null;
      final fetchedAt = DateTime.fromMillisecondsSinceEpoch(fetchedMs);
      final age = DateTime.now().difference(fetchedAt);
      if (age > _maxRetention) {
        await clear();
        return null;
      }

      final rawSections = decoded['sections'] as List? ?? const [];
      final sections = <YtmBrowseSection>[];
      for (final s in rawSections) {
        if (s is! Map<String, dynamic>) continue;
        final rawItems = s['items'] as List? ?? const [];
        final items = <YtmBrowseItem>[];
        for (final it in rawItems) {
          if (it is! Map<String, dynamic>) continue;
          final id = it['id'] as String?;
          final title = it['title'] as String?;
          if (id == null || id.isEmpty || title == null || title.isEmpty) {
            continue;
          }
          items.add(YtmBrowseItem(
            id: id,
            title: title,
            subtitle: (it['subtitle'] as String?) ?? '',
            artworkUrl: it['artworkUrl'] as String?,
            type: (it['type'] as String?) ?? 'song',
            duration: Duration(
              milliseconds: (it['durationMs'] as num?)?.toInt() ?? 0,
            ),
          ));
        }
        if (items.isEmpty) continue;
        sections.add(YtmBrowseSection(
          id: (s['id'] as String?) ?? '',
          title: (s['title'] as String?) ?? '',
          subtitle: s['subtitle'] as String?,
          items: List.unmodifiable(items),
        ));
      }

      if (sections.isEmpty) return null;
      return YtmBrowseCacheSnapshot(
        sections: List.unmodifiable(sections),
        fetchedAt: fetchedAt,
        isStale: age >= _freshTtl,
      );
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to read YtmBrowseDiskCache',
        error: e,
        stackTrace: st,
        category: 'YtmBrowseDiskCache',
      );
      return null;
    }
  }

  Future<void> save(List<YtmBrowseSection> sections, DateTime fetchedAt) async {
    if (sections.isEmpty) return;
    try {
      final file = await _cacheFile();
      final payload = {
        'fetchedAtMs': fetchedAt.millisecondsSinceEpoch,
        'sections': [
          for (final s in sections)
            {
              'id': s.id,
              'title': s.title,
              'subtitle': s.subtitle,
              'items': [
                for (final it in s.items)
                  {
                    'id': it.id,
                    'title': it.title,
                    'subtitle': it.subtitle,
                    'artworkUrl': it.artworkUrl,
                    'type': it.type,
                    'durationMs': it.duration.inMilliseconds,
                  },
              ],
            },
        ],
      };
      final uniqueSuffix = DateTime.now().microsecondsSinceEpoch;
      final temp = File('${file.path}.$uniqueSuffix.tmp');
      await temp.writeAsString(jsonEncode(payload), flush: true);
      await temp.rename(file.path);
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to persist YtmBrowseDiskCache',
        error: e,
        stackTrace: st,
        category: 'YtmBrowseDiskCache',
      );
    }
  }

  Future<void> clear() async {
    try {
      final file = await _cacheFile();
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e, st) {
      ErrorLogger.logSwallowed('YtmBrowseDiskCache.clear', e, st);
    }
  }
}
