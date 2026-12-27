// lib/data/services/spotify_importer_service.dart
import 'dart:async';
import 'dart:convert';
import 'package:drift/drift.dart' show Value, InsertMode;
import 'package:http/http.dart' as http;
import 'package:injectable/injectable.dart';
import '../../core/di/injection.dart';
import '../../core/network/network_access_guard.dart';
import '../../core/services/ytm_service.dart';
import '../../core/utils/error_logger.dart';
import '../../domain/models/ytm_track.dart';
import '../../domain/usecases/playlist_usecases.dart';
import '../db/app_database.dart';

/// Single track metadata extracted from a Spotify playlist.
class SpotifyImportTrack {
  final String title;
  final String artist;

  const SpotifyImportTrack({
    required this.title,
    required this.artist,
  });

  @override
  String toString() => '$title - $artist';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SpotifyImportTrack &&
          other.title == title &&
          other.artist == artist;

  @override
  int get hashCode => Object.hash(title, artist);
}

/// The result of importing and resolving a Spotify playlist.
class SpotifyImportResult {
  final int playlistId;
  final String playlistTitle;
  final int totalTracks;
  final List<YtmTrack> resolvedTracks;
  final List<SpotifyImportTrack> unmatchedTracks;
  final bool truncated;

  const SpotifyImportResult({
    required this.playlistId,
    required this.playlistTitle,
    required this.totalTracks,
    required this.resolvedTracks,
    required this.unmatchedTracks,
    this.truncated = false,
  });

  int get matchedCount => resolvedTracks.length;
  int get unmatchedCount => unmatchedTracks.length;
}

@lazySingleton
class SpotifyImporterService {
  static const String userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

  static final RegExp _playlistIdRegex = RegExp(r'^[A-Za-z0-9]{22}$');
  static const int _embedTrackLimit = 100;
  static const String _pathfinderUrl =
      'https://api-partner.spotify.com/pathfinder/v1/query';
  static const String _fetchPlaylistHash =
      '19ff1327c29e99c208c86d7a9d8f1929cfdf3d3202a0ff4253c821f1901aa94d';

  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final YtmService? _ytmService;
  YtmService? _fallbackYtmService;
  final PlaylistUseCases? _playlistUseCases;
  final AppDatabase? _db;

  SpotifyImporterService({
    http.Client? httpClient,
    YtmService? ytmService,
    PlaylistUseCases? playlistUseCases,
    AppDatabase? db,
  })  : _httpClient = httpClient ?? http.Client(),
        _ownsHttpClient = httpClient == null,
        _ytmService = ytmService,
        _playlistUseCases = playlistUseCases,
        _db = db;

  void dispose() {
    if (_ownsHttpClient) {
      _httpClient.close();
    }
    _fallbackYtmService?.dispose();
    _fallbackYtmService = null;
  }

  YtmService get _effectiveYtmService {
    if (_ytmService != null) return _ytmService!;
    if (getIt.isRegistered<YtmService>()) return getIt<YtmService>();
    return _fallbackYtmService ??= YtmService();
  }

  PlaylistUseCases get _effectivePlaylistUseCases =>
      _playlistUseCases ?? getIt<PlaylistUseCases>();

  AppDatabase get _effectiveDb => _db ?? getIt<AppDatabase>();

  /// Parses a user input string or URL into a 22-character Spotify playlist ID.
  /// Supports:
  /// - `https://open.spotify.com/playlist/{id}` (with or without query parameters)
  /// - `spotify:playlist:{id}`
  /// - Raw 22-character base-62 playlist ID
  static String? extractPlaylistId(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    if (_playlistIdRegex.hasMatch(trimmed)) {
      return trimmed;
    }

    if (trimmed.startsWith('spotify:playlist:')) {
      final stripped = trimmed.replaceFirst('spotify:playlist:', '');
      final id = stripped.split('?').first.split('/').first;
      return _playlistIdRegex.hasMatch(id) ? id : null;
    }

    try {
      final uri = Uri.parse(trimmed);
      final host = uri.host.toLowerCase();
      if (host != 'spotify.com' && !host.endsWith('.spotify.com')) {
        return null;
      }
      final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      final playlistIdx = segments.indexOf('playlist');
      if (playlistIdx != -1 && playlistIdx + 1 < segments.length) {
        final id = segments[playlistIdx + 1];
        return _playlistIdRegex.hasMatch(id) ? id : null;
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  /// Fetches track listing and metadata from Spotify's public embed page and oEmbed.
  Future<({String title, List<SpotifyImportTrack> tracks, bool truncated})>
      fetchPlaylistTracks(String playlistId) async {
    if (!_playlistIdRegex.hasMatch(playlistId)) {
      throw const FormatException('Invalid Spotify playlist ID.');
    }
    if (await NetworkAccessGuard.isBlocked(category: 'SpotifyImporter')) {
      throw Exception(
          'Network access is disabled in Pure / Offline-only mode.');
    }
    final embedUrl =
        Uri.parse('https://open.spotify.com/embed/playlist/$playlistId');
    http.Response response;
    try {
      response = await _httpClient.get(embedUrl, headers: {
        'User-Agent': userAgent,
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      }).timeout(const Duration(seconds: 12));
    } catch (e, st) {
      ErrorLogger.log('Failed to fetch Spotify embed page: $playlistId',
          error: e, stackTrace: st, category: 'SpotifyImporter');
      throw Exception('Network error loading Spotify playlist: $e');
    }

    final html = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode != 200 || html.trim().isEmpty) {
      throw Exception(
          'Failed to load Spotify playlist (HTTP ${response.statusCode})');
    }

    // Extract NEXT_DATA script JSON
    final scriptRegex = RegExp(
      r'<script id="__NEXT_DATA__" type="application/json">(.*?)</script>',
      dotAll: true,
    );
    final match = scriptRegex.firstMatch(html);

    String? playlistTitle;
    final tracks = <SpotifyImportTrack>[];
    String? accessToken;

    if (match != null) {
      try {
        final jsonString = match.group(1)!;
        final root = jsonDecode(jsonString) as Map<String, dynamic>;
        final props = root['props'] as Map<String, dynamic>?;
        final pageProps = props?['pageProps'] as Map<String, dynamic>?;
        final state = pageProps?['state'] as Map<String, dynamic>?;
        final data = state?['data'] as Map<String, dynamic>?;
        final entity =
            (data?['entity'] ?? pageProps?['entity']) as Map<String, dynamic>?;

        playlistTitle = (entity?['name'] ?? entity?['title']) as String?;

        final rawTrackList =
            (entity?['trackList'] ?? entity?['tracks']) as List<dynamic>?;
        if (rawTrackList != null) {
          for (final item in rawTrackList) {
            if (item is Map<String, dynamic>) {
              final title = (item['title'] ?? item['name']) as String?;
              var subtitle = (item['subtitle']) as String?;
              if (subtitle == null && item['artists'] is List) {
                final artistList = (item['artists'] as List)
                    .whereType<Map<String, dynamic>>()
                    .map((a) => (a['name'] as String?)?.trim())
                    .where((n) => n != null && n.isNotEmpty)
                    .join(', ');
                subtitle = artistList;
              }
              if (title != null && title.trim().isNotEmpty) {
                tracks.add(SpotifyImportTrack(
                  title: title.trim(),
                  artist: (subtitle ?? '').trim(),
                ));
              }
            }
          }
        }

        // Check if access token is available for pagination beyond 100 tracks
        final settings = state?['settings'] as Map<String, dynamic>?;
        final session = settings?['session'] as Map<String, dynamic>?;
        accessToken = session?['accessToken'] as String?;
      } catch (e, st) {
        ErrorLogger.log('Error parsing Spotify __NEXT_DATA__: $playlistId',
            error: e, stackTrace: st, category: 'SpotifyImporter');
      }
    }

    // Try oEmbed as enhancement/fallback if title wasn't found
    if (playlistTitle == null || playlistTitle.isEmpty) {
      try {
        final oembedUrl = Uri.parse(
            'https://open.spotify.com/oembed?url=https://open.spotify.com/playlist/$playlistId');
        final oembedResp = await _httpClient.get(oembedUrl, headers: {
          'User-Agent': userAgent
        }).timeout(const Duration(seconds: 6));
        if (oembedResp.statusCode == 200) {
          final oembedBody =
              utf8.decode(oembedResp.bodyBytes, allowMalformed: true);
          final oembedData = jsonDecode(oembedBody) as Map<String, dynamic>;
          playlistTitle = oembedData['title'] as String?;
        }
      } catch (e, st) {
        ErrorLogger.logSwallowed(
            'SpotifyImporterService.fetchPlaylistTracks.oembed', e, st);
      }
    }

    playlistTitle ??= 'Imported Spotify Playlist';

    var isTruncated = false;
    // Page remaining tracks if playlist has 100+ tracks and access token was provided
    if (tracks.length >= _embedTrackLimit) {
      if (accessToken != null && accessToken.isNotEmpty) {
        try {
          final res = await _fetchRemainingTracks(
            playlistId: playlistId,
            token: accessToken,
            startOffset: tracks.length,
          );
          tracks.addAll(res.tracks);
          if (res.truncated) isTruncated = true;
        } catch (e) {
          isTruncated = true;
          ErrorLogger.log('Could not fetch remaining Spotify tracks: $e',
              category: 'SpotifyImporter');
        }
      } else {
        isTruncated = true;
      }
    }

    if (tracks.isEmpty) {
      throw Exception(
          'No tracks found in Spotify playlist. Ensure the playlist is public.');
    }

    return (title: playlistTitle, tracks: tracks, truncated: isTruncated);
  }

  /// Paginates remaining tracks via Spotify Partner Pathfinder API.
  Future<({List<SpotifyImportTrack> tracks, bool truncated})>
      _fetchRemainingTracks({
    required String playlistId,
    required String token,
    required int startOffset,
  }) async {
    final out = <SpotifyImportTrack>[];
    var offset = startOffset;
    const pageSize = 100;
    const maxPages = 50;
    const maxTracks = 5000;
    var pages = 0;
    var truncated = false;

    while (pages < maxPages && out.length < maxTracks) {
      if (await NetworkAccessGuard.isBlocked(category: 'SpotifyImporter')) {
        truncated = true;
        break;
      }
      pages++;
      final variables = jsonEncode({
        'uri': 'spotify:playlist:$playlistId',
        'offset': offset,
        'limit': pageSize,
        'enableWatchFeedEntrypoint': false,
      });
      final extensions = jsonEncode({
        'persistedQuery': {
          'version': 1,
          'sha256Hash': _fetchPlaylistHash,
        }
      });

      final uri = Uri.parse(_pathfinderUrl).replace(queryParameters: {
        'operationName': 'fetchPlaylist',
        'variables': variables,
        'extensions': extensions,
      });

      final resp = await _httpClient.get(uri, headers: {
        'User-Agent': userAgent,
        'Authorization': 'Bearer $token',
        'App-platform': 'WebPlayer',
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 10));

      if (resp.statusCode != 200) {
        truncated = true;
        break;
      }

      final bodyStr = utf8.decode(resp.bodyBytes, allowMalformed: true);
      final data = jsonDecode(bodyStr) as Map<String, dynamic>;
      final playlistV2 = data['data']?['playlistV2'] as Map<String, dynamic>?;
      final content = playlistV2?['content'] as Map<String, dynamic>?;
      final items = content?['items'] as List<dynamic>?;
      if (items == null || items.isEmpty) break;

      for (final item in items) {
        if (out.length >= maxTracks) {
          truncated = true;
          break;
        }
        if (item is Map<String, dynamic>) {
          final itemData = item['itemV2']?['data'] as Map<String, dynamic>?;
          final name = itemData?['name'] as String?;
          if (name == null || name.trim().isEmpty) continue;

          final artistItems = itemData?['artists']?['items'] as List<dynamic>?;
          final artistNames = artistItems
                  ?.whereType<Map<String, dynamic>>()
                  .map((a) => a['profile']?['name'] as String?)
                  .where((n) => n != null && n.isNotEmpty)
                  .join(', ') ??
              '';

          out.add(SpotifyImportTrack(
            title: name.trim(),
            artist: artistNames.trim(),
          ));
        }
      }

      final prevOffset = offset;
      final total = (content?['totalCount'] as num?)?.toInt();
      offset += items.length;
      if (offset <= prevOffset) {
        break;
      }
      if (total == null || offset >= total) break;
      if (out.length >= maxTracks || pages >= maxPages) {
        if (offset < total) {
          truncated = true;
        }
        break;
      }
    }

    return (tracks: out, truncated: truncated);
  }

  /// Resolves Spotify tracks to YouTube Music tracks with bounded concurrency.
  Future<({List<YtmTrack> resolved, List<SpotifyImportTrack> unmatched})>
      resolveTracks(
    List<SpotifyImportTrack> tracks, {
    void Function(int completed, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final ytm = _effectiveYtmService;
    final total = tracks.length;
    var completedCount = 0;

    final resolved = <YtmTrack>[];
    final unmatched = <SpotifyImportTrack>[];

    // Process in batches of 3 to avoid hammering YTM and triggering rate limits
    const concurrency = 3;
    var backoffDelayMs = 0;

    for (var i = 0; i < tracks.length; i += concurrency) {
      if (isCancelled?.call() == true) {
        for (var j = i; j < tracks.length; j++) {
          unmatched.add(tracks[j]);
        }
        break;
      }

      if (backoffDelayMs > 0) {
        await Future<void>.delayed(Duration(milliseconds: backoffDelayMs));
      }

      final chunk = tracks.skip(i).take(concurrency).toList();
      var hitRateLimit = false;

      final futures = chunk.map((track) async {
        if (isCancelled?.call() == true) {
          return (track: track, match: null, rateLimited: false);
        }
        try {
          final query = '${track.title} ${track.artist}'.trim();
          final results = await ytm
              .search(query, limit: 5)
              .timeout(const Duration(seconds: 10));
          final match = _findBestMatch(track, results);
          return (track: track, match: match, rateLimited: false);
        } catch (e, st) {
          final err = e.toString().toLowerCase();
          final is429 = err.contains('429') ||
              err.contains('rate limit') ||
              err.contains('too many requests');
          ErrorLogger.log('Error resolving track "${track.title}" on YTM',
              error: e, stackTrace: st, category: 'SpotifyImporter');
          return (track: track, match: null, rateLimited: is429);
        }
      });

      final chunkResults = await Future.wait(futures);
      for (final r in chunkResults) {
        completedCount++;
        onProgress?.call(completedCount, total);
        if (r.match != null) {
          resolved.add(r.match!);
        } else {
          unmatched.add(r.track);
        }
        if (r.rateLimited) {
          hitRateLimit = true;
        }
      }

      if (hitRateLimit) {
        backoffDelayMs = (backoffDelayMs == 0)
            ? 1000
            : (backoffDelayMs * 2).clamp(1000, 8000);
      } else if (backoffDelayMs > 0) {
        backoffDelayMs = backoffDelayMs ~/ 2;
      }
    }

    return (resolved: resolved, unmatched: unmatched);
  }

  /// Finds the best matching YtmTrack based on title and artist similarity.
  YtmTrack? _findBestMatch(
      SpotifyImportTrack target, List<YtmTrack> candidates) {
    if (candidates.isEmpty) return null;

    final targetTitle = target.title.toLowerCase().trim();
    final targetArtist = target.artist.toLowerCase().trim();

    bool artistMatches(String cArtist) {
      if (targetArtist.isEmpty) return true;
      if (cArtist.isEmpty) return false;
      if (cArtist.contains(targetArtist) || targetArtist.contains(cArtist)) {
        return true;
      }
      final targetTokens = targetArtist
          .split(RegExp(r'[,&/\s]+'))
          .where((t) => t.length >= 2)
          .toSet();
      final cTokens = cArtist
          .split(RegExp(r'[,&/\s]+'))
          .where((t) => t.length >= 2)
          .toSet();
      return targetTokens.any(cTokens.contains);
    }

    // 1. Exact match on title and artist contains
    for (final c in candidates) {
      final cTitle = c.title.toLowerCase().trim();
      final cArtist = c.artist.toLowerCase().trim();
      if (cTitle == targetTitle && artistMatches(cArtist)) {
        return c;
      }
    }

    // 2. Title contains / contained - requires artist similarity when targetArtist is non-empty
    for (final c in candidates) {
      final cTitle = c.title.toLowerCase().trim();
      final cArtist = c.artist.toLowerCase().trim();
      final titleMatch =
          cTitle.contains(targetTitle) || targetTitle.contains(cTitle);
      if (titleMatch && (targetArtist.isEmpty || artistMatches(cArtist))) {
        return c;
      }
    }

    // 3. Fallback only when significant token overlap exists
    final targetTitleTokens =
        targetTitle.split(RegExp(r'\s+')).where((t) => t.length >= 3).toSet();

    if (targetArtist.isNotEmpty) {
      for (final c in candidates) {
        final cTitle = c.title.toLowerCase();
        final cArtist = c.artist.toLowerCase();
        final titleOverlaps =
            targetTitleTokens.isEmpty || targetTitleTokens.any(cTitle.contains);
        if (titleOverlaps && artistMatches(cArtist)) {
          return c;
        }
      }
      return null;
    } else {
      if (targetTitleTokens.isNotEmpty) {
        for (final c in candidates) {
          final cLower = '${c.title} ${c.artist}'.toLowerCase();
          if (targetTitleTokens.any(cLower.contains)) {
            return c;
          }
        }
        return null;
      }
      return candidates.first;
    }
  }

  /// Executes full import flow:
  /// 1. Extracts ID
  /// 2. Fetches playlist tracks
  /// 3. Resolves tracks on YouTube Music
  /// 4. Creates a local Pulsr playlist
  /// 5. Saves resolved tracks into songs table
  /// 6. Adds songs to playlist
  Future<SpotifyImportResult> importPlaylist(
    String input, {
    void Function(int completed, int total)? onProgress,
  }) async {
    final playlistId = extractPlaylistId(input);
    if (playlistId == null) {
      throw const FormatException('Invalid Spotify playlist URL or ID.');
    }

    final playlistData = await fetchPlaylistTracks(playlistId);
    final matchResult = await resolveTracks(
      playlistData.tracks,
      onProgress: onProgress,
    );

    if (matchResult.resolved.isEmpty) {
      throw Exception('Could not match any tracks on YouTube Music.');
    }

    // Persist playlist, tracks, and playlist entries atomically in one transaction
    final db = _effectiveDb;
    final createdPlaylistId = await db.transaction<int>(() async {
      final createRes =
          await _effectivePlaylistUseCases.createPlaylist(playlistData.title);
      final playlistRowId = createRes.fold(
        (f) => throw Exception('Failed to create playlist: ${f.message}'),
        (id) => id,
      );

      final songIds = <int>[];
      final minRow = await db
          .customSelect('SELECT MIN(id) AS min_id FROM songs')
          .getSingleOrNull();
      final minId = minRow?.readNullable<int>('min_id') ?? 0;
      var nextFallbackId = minId < 0 ? minId - 1 : -1;

      final takenIds = <int>{};
      final preferredIds =
          matchResult.resolved.map((t) => t.toSongData().id).toSet().toList();
      const chunkSize = 400;
      for (var i = 0; i < preferredIds.length; i += chunkSize) {
        final chunk = preferredIds.sublist(
          i,
          (i + chunkSize).clamp(0, preferredIds.length),
        );
        final rows = await (db.selectOnly(db.songsTable)
              ..addColumns([db.songsTable.id])
              ..where(db.songsTable.id.isIn(chunk)))
            .get();
        for (final row in rows) {
          final id = row.read(db.songsTable.id);
          if (id != null) takenIds.add(id);
        }
      }

      int allocateFreeSongId(int preferred) {
        if (!takenIds.contains(preferred)) {
          takenIds.add(preferred);
          return preferred;
        }
        while (takenIds.contains(nextFallbackId)) {
          nextFallbackId -= 1;
        }
        final id = nextFallbackId;
        nextFallbackId -= 1;
        takenIds.add(id);
        return id;
      }

      final existingByRemoteId = <String, int>{};
      final remoteIds = matchResult.resolved
          .map((t) => t.videoId)
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();
      for (var i = 0; i < remoteIds.length; i += chunkSize) {
        final chunk = remoteIds.sublist(
          i,
          (i + chunkSize).clamp(0, remoteIds.length),
        );
        final rows = await (db.selectOnly(db.songsTable)
              ..addColumns([db.songsTable.id, db.songsTable.remoteId])
              ..where(db.songsTable.remoteId.isIn(chunk)))
            .get();
        for (final row in rows) {
          final id = row.read(db.songsTable.id);
          final remoteId = row.read(db.songsTable.remoteId);
          if (id != null && remoteId != null) {
            existingByRemoteId[remoteId] = id;
          }
        }
      }

      for (final track in matchResult.resolved) {
        final existingId = existingByRemoteId[track.videoId];

        if (existingId != null) {
          songIds.add(existingId);
        } else {
          final songData = track.toSongData();
          final id = allocateFreeSongId(songData.id);
          final inserted = await db.into(db.songsTable).insert(
                SongsTableCompanion(
                  id: Value(id),
                  title: Value(songData.title),
                  artist: Value(songData.artist),
                  album: Value(songData.album),
                  durationMs: Value(songData.durationMs),
                  path: Value(songData.path),
                  source: const Value(SongSource.youtube),
                  remoteId: Value(track.videoId),
                  remoteArtworkUrl: Value(track.artworkUrl),
                  isFavorite: const Value(false),
                  isMissing: const Value(false),
                  dateAdded: Value(DateTime.now().millisecondsSinceEpoch),
                ),
                mode: InsertMode.insertOrIgnore,
              );
          if (inserted == 0) {
            final reQueried = await (db.select(db.songsTable)
                  ..where((t) => t.remoteId.equals(track.videoId))
                  ..limit(1))
                .getSingleOrNull();
            if (reQueried != null) {
              existingByRemoteId[track.videoId] = reQueried.id;
              songIds.add(reQueried.id);
            }
          } else {
            existingByRemoteId[track.videoId] = id;
            songIds.add(id);
          }
        }
      }

      if (songIds.isNotEmpty) {
        final addRes = await _effectivePlaylistUseCases.addSongsToPlaylist(
          playlistRowId,
          songIds,
        );
        addRes.fold(
          (f) {
            ErrorLogger.log(
              'Failed to add songs to imported playlist: ${f.message}',
              category: 'SpotifyImporter',
            );
            throw Exception('Failed to add songs to playlist: ${f.message}');
          },
          (_) => null,
        );
      }

      return playlistRowId;
    });

    return SpotifyImportResult(
      playlistId: createdPlaylistId,
      playlistTitle: playlistData.title,
      totalTracks: playlistData.tracks.length,
      resolvedTracks: matchResult.resolved,
      unmatchedTracks: matchResult.unmatched,
      truncated: playlistData.truncated,
    );
  }
}
