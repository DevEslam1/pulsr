// lib/core/services/ytm_entity_browse_service.dart
import 'dart:collection';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:injectable/injectable.dart';

import '../../domain/models/ytm_track.dart';
import '../network/network_access_guard.dart';
import '../utils/error_logger.dart';
import '../utils/ytm_locale.dart';
import '../utils/ytm_rate_limiter.dart';
import 'ytm_browse_service.dart';
import 'ytm_client_version_resolver.dart';

class YtmAlbumSummary {
  const YtmAlbumSummary({
    required this.browseId,
    required this.title,
    required this.subtitle,
    this.artworkUrl,
    this.year,
  });

  final String browseId;
  final String title;
  final String subtitle;
  final String? artworkUrl;
  final String? year;
}

class YtmArtistSummary {
  const YtmArtistSummary({
    required this.channelId,
    required this.name,
    this.subtitle,
    this.artworkUrl,
  });

  final String channelId;
  final String name;
  final String? subtitle;
  final String? artworkUrl;
}

class YtmArtistDetails {
  const YtmArtistDetails({
    required this.channelId,
    required this.name,
    this.description,
    this.subscribersText,
    this.artworkUrl,
    this.topSongs = const [],
    this.albums = const [],
    this.singles = const [],
    this.relatedArtists = const [],
    this.isSubscribed = false,
  });

  final String channelId;
  final String name;
  final String? description;
  final String? subscribersText;
  final String? artworkUrl;
  final List<YtmTrack> topSongs;
  final List<YtmAlbumSummary> albums;
  final List<YtmAlbumSummary> singles;
  final List<YtmArtistSummary> relatedArtists;
  final bool isSubscribed;
}

class YtmAlbumDetails {
  const YtmAlbumDetails({
    required this.browseId,
    required this.title,
    required this.artist,
    this.artistChannelId,
    this.year,
    this.subtitle,
    this.artworkUrl,
    this.playlistId,
    this.tracks = const [],
  });

  final String browseId;
  final String title;
  final String artist;
  final String? artistChannelId;
  final String? year;
  final String? subtitle;
  final String? artworkUrl;
  final String? playlistId;
  final List<YtmTrack> tracks;
}

class YtmMoodCategory {
  const YtmMoodCategory({
    required this.title,
    required this.browseId,
    required this.params,
    this.stripeColorValue,
  });

  final String title;
  final String browseId;
  final String params;
  final int? stripeColorValue;
}

/// Fetches rich YouTube Music entity pages (Artist, Album, Mood Categories)
/// directly via InnerTube `browse`, gated by [NetworkAccessGuard].
@lazySingleton
class YtmEntityBrowseService {
  YtmEntityBrowseService(
    this._versionResolver, {
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  static const String _browseUrl =
      'https://music.youtube.com/youtubei/v1/browse';
  static const Duration _cacheTtl = Duration(minutes: 15);
  static const int _maxCacheEntries = 60;

  final YtmClientVersionResolver _versionResolver;
  final http.Client _http;
  final LinkedHashMap<String, ({Map<String, dynamic> data, DateTime at})>
      _cache = LinkedHashMap();

  void clearCache() => _cache.clear();

  @disposeMethod
  void dispose() => _http.close();

  Future<YtmArtistDetails?> fetchArtist(String channelId) async {
    final cleanId = channelId.trim();
    if (cleanId.isEmpty) return null;
    if (await NetworkAccessGuard.isBlocked(category: 'YtmEntityBrowse')) {
      return null;
    }

    final json = await _postBrowse(browseId: cleanId);
    if (json == null) return null;

    final header = json['header']?['musicImmersiveHeaderRenderer'] ??
        json['header']?['musicVisualHeaderRenderer'];
    final name = _runsText(header?['title']?['runs']) ?? 'Artist';
    final description = _runsText(header?['description']?['runs']);
    final subBtn = header?['subscriptionButton']?['subscribeButtonRenderer'];
    final subscribersText =
        _runsText(subBtn?['subscriberCountText']?['runs']) ??
            _runsText(subBtn?['longSubscriberCountText']?['runs']);
    final isSubscribed = subBtn?['subscribed'] == true;
    final artwork = _bestThumb(
      header?['thumbnail']?['musicThumbnailRenderer']?['thumbnail']
          ?['thumbnails'] as List?,
    );

    final topSongs = <YtmTrack>[];
    final albums = <YtmAlbumSummary>[];
    final singles = <YtmAlbumSummary>[];
    final relatedArtists = <YtmArtistSummary>[];

    final sections = _findSectionListContents(json);
    for (final section in sections) {
      if (section is! Map<String, dynamic>) continue;

      final shelf = section['musicShelfRenderer'];
      if (shelf is Map<String, dynamic>) {
        final contents = shelf['contents'] as List? ?? const [];
        for (final entry in contents) {
          final track = _parseTrackFromListItem(
            entry?['musicResponsiveListItemRenderer'] as Map<String, dynamic>?,
            fallbackArtist: name,
          );
          if (track != null) topSongs.add(track);
        }
        continue;
      }

      final carousel = section['musicCarouselShelfRenderer'];
      if (carousel is Map<String, dynamic>) {
        final headerTitle = (_runsText(
                  carousel['header']?['musicCarouselShelfBasicHeaderRenderer']
                      ?['title']?['runs'],
                ) ??
                '')
            .toLowerCase();
        final contents = carousel['contents'] as List? ?? const [];
        for (final entry in contents) {
          final twoRow =
              entry?['musicTwoRowItemRenderer'] as Map<String, dynamic>?;
          if (twoRow == null) continue;
          final title = _runsText(twoRow['title']?['runs']);
          final sub = _runsText(twoRow['subtitle']?['runs']) ?? '';
          final bid = twoRow['navigationEndpoint']?['browseEndpoint']
              ?['browseId'] as String?;
          if (title == null || bid == null || bid.isEmpty) continue;
          final thumb = _bestThumb(
            twoRow['thumbnailRenderer']?['musicThumbnailRenderer']?['thumbnail']
                ?['thumbnails'] as List?,
          );

          if (bid.startsWith('UC') || headerTitle.contains('might also like')) {
            relatedArtists.add(YtmArtistSummary(
              channelId: bid,
              name: title,
              subtitle: sub,
              artworkUrl: thumb,
            ));
          } else if (headerTitle.contains('single')) {
            singles.add(YtmAlbumSummary(
              browseId: bid,
              title: title,
              subtitle: sub,
              artworkUrl: thumb,
            ));
          } else if (bid.startsWith('MPREb_') ||
              headerTitle.contains('album')) {
            albums.add(YtmAlbumSummary(
              browseId: bid,
              title: title,
              subtitle: sub,
              artworkUrl: thumb,
            ));
          }
        }
      }
    }

    return YtmArtistDetails(
      channelId: cleanId,
      name: name,
      description: description,
      subscribersText: subscribersText,
      artworkUrl: artwork,
      topSongs: List.unmodifiable(topSongs),
      albums: List.unmodifiable(albums),
      singles: List.unmodifiable(singles),
      relatedArtists: List.unmodifiable(relatedArtists),
      isSubscribed: isSubscribed,
    );
  }

  Future<YtmAlbumDetails?> fetchAlbum(String browseId) async {
    final cleanId = browseId.trim();
    if (cleanId.isEmpty) return null;
    if (await NetworkAccessGuard.isBlocked(category: 'YtmEntityBrowse')) {
      return null;
    }

    final json = await _postBrowse(browseId: cleanId);
    if (json == null) return null;

    final header = _findAlbumHeader(json);
    final title = _runsText(header?['title']?['runs']) ?? 'Album';
    final subtitleRuns = header?['subtitle']?['runs'] as List?;
    final subtitle = _runsText(subtitleRuns);
    final artist = _extractFirstLinkedText(subtitleRuns) ??
        (subtitle?.split('•').first.trim() ?? 'Unknown Artist');
    final artistChannelId = _extractArtistChannelId(subtitleRuns);
    final year =
        RegExp(r'\b(19|20)\d{2}\b').firstMatch(subtitle ?? '')?.group(0);
    final artwork = _bestThumb(
      header?['thumbnail']?['musicThumbnailRenderer']?['thumbnail']
          ?['thumbnails'] as List?,
    );

    final tracks = <YtmTrack>[];
    void walk(dynamic node) {
      if (node is Map<String, dynamic>) {
        final item = node['musicResponsiveListItemRenderer'];
        if (item is Map<String, dynamic>) {
          final track = _parseTrackFromListItem(
            item,
            fallbackArtist: artist,
            fallbackArtwork: artwork,
          );
          if (track != null) tracks.add(track);
          return;
        }
        for (final v in node.values) {
          walk(v);
        }
      } else if (node is List) {
        for (final v in node) {
          walk(v);
        }
      }
    }

    walk(json['contents']);

    return YtmAlbumDetails(
      browseId: cleanId,
      title: title,
      artist: artist,
      artistChannelId: artistChannelId,
      year: year,
      subtitle: subtitle,
      artworkUrl: artwork,
      tracks: List.unmodifiable(tracks),
    );
  }

  /// Returns real clickable Mood & Genre category tiles from `FEmusic_moods_and_genres`.
  Future<List<YtmMoodCategory>> fetchMoodCategories() async {
    if (await NetworkAccessGuard.isBlocked(category: 'YtmEntityBrowse')) {
      return const [];
    }
    final json = await _postBrowse(browseId: 'FEmusic_moods_and_genres');
    if (json == null) return const [];

    final categories = <YtmMoodCategory>[];
    void walk(dynamic node) {
      if (node is Map<String, dynamic>) {
        final btn = node['musicNavigationButtonRenderer'];
        if (btn is Map<String, dynamic>) {
          final title = _runsText(btn['buttonText']?['runs']);
          final ep = btn['clickCommand']?['browseEndpoint'];
          final browseId = ep?['browseId'] as String?;
          final params = ep?['params'] as String?;
          final stripe = (btn['solid']?['leftStripeColor'] as num?)?.toInt();
          if (title != null &&
              browseId != null &&
              params != null &&
              params.isNotEmpty) {
            categories.add(YtmMoodCategory(
              title: title,
              browseId: browseId,
              params: params,
              stripeColorValue: stripe,
            ));
          }
          return;
        }
        for (final v in node.values) {
          walk(v);
        }
      } else if (node is List) {
        for (final v in node) {
          walk(v);
        }
      }
    }

    walk(json['contents']);
    return List.unmodifiable(categories);
  }

  /// Fetches browse sections for a tapped [YtmMoodCategory].
  Future<List<YtmBrowseSection>> fetchMoodCategorySections(
    YtmMoodCategory category,
  ) async {
    if (await NetworkAccessGuard.isBlocked(category: 'YtmEntityBrowse')) {
      return const [];
    }
    final json = await _postBrowse(
      browseId: category.browseId,
      params: category.params,
    );
    if (json == null) return const [];

    final sections = <YtmBrowseSection>[];
    for (final raw in _findSectionListContents(json)) {
      if (raw is! Map<String, dynamic>) continue;
      final carousel = raw['musicCarouselShelfRenderer'];
      if (carousel is! Map<String, dynamic>) continue;
      final title = _runsText(
        carousel['header']?['musicCarouselShelfBasicHeaderRenderer']?['title']
            ?['runs'],
      );
      final items = <YtmBrowseItem>[];
      for (final c in (carousel['contents'] as List? ?? const [])) {
        final twoRow = c?['musicTwoRowItemRenderer'] as Map<String, dynamic>?;
        if (twoRow == null) continue;
        final itemTitle = _runsText(twoRow['title']?['runs']);
        final itemSub = _runsText(twoRow['subtitle']?['runs']) ?? '';
        final bid = twoRow['navigationEndpoint']?['browseEndpoint']?['browseId']
            as String?;
        final vid = twoRow['navigationEndpoint']?['watchEndpoint']?['videoId']
            as String?;
        final id = vid ?? bid;
        if (itemTitle == null || id == null || id.isEmpty) continue;
        final thumb = _bestThumb(
          twoRow['thumbnailRenderer']?['musicThumbnailRenderer']?['thumbnail']
              ?['thumbnails'] as List?,
        );
        items.add(YtmBrowseItem(
          id: id,
          title: itemTitle,
          subtitle: itemSub,
          artworkUrl: thumb,
          type: vid != null
              ? 'song'
              : (id.startsWith('MPREb_') ? 'album' : 'playlist'),
        ));
      }
      if (items.isNotEmpty) {
        sections.add(YtmBrowseSection(
          id: '${category.params}_${sections.length}',
          title: title ?? category.title,
          items: List.unmodifiable(items),
        ));
      }
    }
    return List.unmodifiable(sections);
  }

  Future<Map<String, dynamic>?> _postBrowse({
    required String browseId,
    String? params,
  }) async {
    final cacheKey =
        params != null && params.isNotEmpty ? '$browseId|$params' : browseId;
    final cached = _cache[cacheKey];
    if (cached != null && DateTime.now().difference(cached.at) < _cacheTtl) {
      _cache.remove(cacheKey);
      _cache[cacheKey] = cached;
      return cached.data;
    }

    try {
      final uri = Uri.parse(
        '$_browseUrl?prettyPrint=false&key=${_versionResolver.apiKey}',
      );
      final res = await _http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Origin': 'https://music.youtube.com',
              'Referer': 'https://music.youtube.com/',
              'X-YouTube-Client-Name': '67',
              'X-YouTube-Client-Version': _versionResolver.clientVersion,
            },
            body: jsonEncode({
              'context': {
                'client': {
                  'clientName': 'WEB_REMIX',
                  'clientVersion': _versionResolver.clientVersion,
                  'hl': YtmLocale.hl(),
                  'gl': YtmLocale.gl(),
                },
              },
              'browseId': browseId,
              if (params != null && params.isNotEmpty) 'params': params,
            }),
          )
          .timeout(const Duration(seconds: 14));
      if (res.statusCode == 429) {
        final retryAfter = int.tryParse(res.headers['retry-after'] ?? '');
        YtmRateLimiter.shared.onRateLimited(retryAfter);
        ErrorLogger.log(
          'YtmEntityBrowseService _postBrowse($browseId) rate-limited (HTTP 429)',
          category: 'YtmEntityBrowse',
        );
        return null;
      }
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(res.body);
      if (decoded is! Map<String, dynamic>) return null;
      _cache.remove(cacheKey);
      if (_cache.length >= _maxCacheEntries) {
        _cache.remove(_cache.keys.first);
      }
      _cache[cacheKey] = (data: decoded, at: DateTime.now());
      return decoded;
    } catch (e, st) {
      ErrorLogger.log(
        'YtmEntityBrowseService _postBrowse($browseId) failed',
        error: e,
        stackTrace: st,
        category: 'YtmEntityBrowse',
      );
      return null;
    }
  }

  static List<dynamic> _findSectionListContents(Map<String, dynamic> root) {
    final result = <dynamic>[];
    void walk(dynamic node) {
      if (node is Map<String, dynamic>) {
        final sl = node['sectionListRenderer'];
        if (sl is Map<String, dynamic> && sl['contents'] is List) {
          result.addAll(sl['contents'] as List);
          return;
        }
        for (final v in node.values) {
          walk(v);
        }
      } else if (node is List) {
        for (final v in node) {
          walk(v);
        }
      }
    }

    walk(root['contents']);
    return result;
  }

  static Map<String, dynamic>? _findAlbumHeader(Map<String, dynamic> root) {
    final direct = root['header']?['musicDetailHeaderRenderer'];
    if (direct is Map<String, dynamic>) return direct;
    Map<String, dynamic>? found;
    void walk(dynamic node) {
      if (found != null) return;
      if (node is Map<String, dynamic>) {
        final responsive = node['musicResponsiveHeaderRenderer'];
        if (responsive is Map<String, dynamic>) {
          found = responsive;
          return;
        }
        for (final v in node.values) {
          walk(v);
        }
      } else if (node is List) {
        for (final v in node) {
          walk(v);
        }
      }
    }

    walk(root['contents']);
    return found;
  }

  static YtmTrack? _parseTrackFromListItem(
    Map<String, dynamic>? renderer, {
    required String fallbackArtist,
    String? fallbackArtwork,
  }) {
    if (renderer == null) return null;
    final videoId = renderer['playlistItemData']?['videoId'] as String? ??
        renderer['overlay']?['musicItemThumbnailOverlayRenderer']?['content']
                ?['musicPlayButtonRenderer']?['playNavigationEndpoint']
            ?['watchEndpoint']?['videoId'] as String?;
    if (videoId == null || videoId.isEmpty) return null;

    final cols = renderer['flexColumns'] as List?;
    if (cols == null || cols.isEmpty) return null;
    final title = _runsText(
      cols[0]?['musicResponsiveListItemFlexColumnRenderer']?['text']?['runs']
          as List?,
    );
    if (title == null || title.isEmpty) return null;

    final artistText = cols.length > 1
        ? _runsText(cols[1]?['musicResponsiveListItemFlexColumnRenderer']
            ?['text']?['runs'] as List?)
        : null;
    final fixedCols = renderer['fixedColumns'] as List?;
    final durText = fixedCols != null && fixedCols.isNotEmpty
        ? _runsText(fixedCols[0]?['musicResponsiveListItemFixedColumnRenderer']
            ?['text']?['runs'] as List?)
        : null;

    final artwork = _bestThumb(
          renderer['thumbnail']?['musicThumbnailRenderer']?['thumbnail']
              ?['thumbnails'] as List?,
        ) ??
        fallbackArtwork;

    return YtmTrack(
      videoId: videoId,
      title: title,
      artist: (artistText != null && artistText.isNotEmpty)
          ? artistText.split('•').first.trim()
          : fallbackArtist,
      duration: _parseDuration(durText),
      artworkUrl: artwork,
    );
  }

  static Duration _parseDuration(String? raw) {
    if (raw == null || raw.isEmpty) return Duration.zero;
    final parts = raw.trim().split(':').map(int.tryParse).toList();
    if (parts.any((p) => p == null)) return Duration.zero;
    if (parts.length == 2) {
      return Duration(minutes: parts[0]!, seconds: parts[1]!);
    }
    if (parts.length == 3) {
      return Duration(hours: parts[0]!, minutes: parts[1]!, seconds: parts[2]!);
    }
    return Duration.zero;
  }

  static String? _runsText(List? runs) {
    if (runs == null || runs.isEmpty) return null;
    final buf = StringBuffer();
    for (final r in runs) {
      if (r is Map && r['text'] is String) buf.write(r['text'] as String);
    }
    final res = buf.toString().trim();
    return res.isEmpty ? null : res;
  }

  static String? _extractFirstLinkedText(List? runs) {
    if (runs == null) return null;
    for (final r in runs) {
      if (r is Map &&
          r['navigationEndpoint'] != null &&
          r['text'] is String &&
          (r['text'] as String).trim().isNotEmpty) {
        return (r['text'] as String).trim();
      }
    }
    return null;
  }

  static String? _extractArtistChannelId(List? runs) {
    if (runs == null) return null;
    for (final r in runs) {
      if (r is! Map) continue;
      final id =
          r['navigationEndpoint']?['browseEndpoint']?['browseId'] as String?;
      if (id != null && id.startsWith('UC')) return id;
    }
    return null;
  }

  static String? _bestThumb(List? thumbnails) {
    if (thumbnails == null || thumbnails.isEmpty) return null;
    final last = thumbnails.last;
    if (last is Map && last['url'] is String) {
      return (last['url'] as String)
          .replaceAll(RegExp(r'=w\d+-h\d+'), '=w720-h720');
    }
    return null;
  }
}
