// lib/core/services/ytm_search_suggestions_service.dart
import 'dart:collection';
import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:http/http.dart' as http;
import 'package:injectable/injectable.dart';

import '../../domain/models/ytm_track.dart';
import '../network/network_access_guard.dart';
import '../utils/error_logger.dart';
import 'ytm_client_version_resolver.dart';

/// InnerTube YouTube Music search category filter.
enum YtmSearchFilter {
  all(null),
  songs('EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D'),
  videos('EgWKAQIQAWoKEAkQChAFEAMQBA%3D%3D'),
  albums('EgWKAQIYAWoKEAkQChAFEAMQBA%3D%3D'),
  artists('EgWKAQIgAWoKEAkQChAFEAMQBA%3D%3D'),
  playlists('EgWKAQIoAWoKEAkQChAFEAMQBA%3D%3D');

  const YtmSearchFilter(this.innertubeParams);

  /// Encoded InnerTube `params` token for `youtubei/v1/search`.
  final String? innertubeParams;
}

enum YtmSearchEntityType { song, video, album, artist, playlist }

/// Typed search result supporting songs, videos, albums, artists, and playlists.
class YtmSearchEntityResult {
  const YtmSearchEntityResult({
    required this.type,
    required this.id,
    required this.title,
    required this.subtitle,
    this.artworkUrl,
    this.duration = Duration.zero,
    this.browseId,
    this.artistChannelId,
  });

  final YtmSearchEntityType type;
  final String id;
  final String title;
  final String subtitle;
  final String? artworkUrl;
  final Duration duration;
  final String? browseId;
  final String? artistChannelId;

  YtmTrack? toYtmTrack() {
    if (type != YtmSearchEntityType.song && type != YtmSearchEntityType.video) {
      return null;
    }
    return YtmTrack(
      videoId: id,
      title: title,
      artist: subtitle,
      duration: duration,
      artworkUrl: artworkUrl,
    );
  }
}

/// Paginated search page carrying a real InnerTube continuation token.
class YtmFilteredSearchPage {
  const YtmFilteredSearchPage({
    required this.items,
    this.continuationToken,
    this.errorMessage,
    this.error,
  });

  final List<YtmSearchEntityResult> items;
  final String? continuationToken;
  final String? errorMessage;
  final Object? error;

  bool get hasError => errorMessage != null || error != null;

  bool get hasMore =>
      continuationToken != null && continuationToken!.trim().isNotEmpty;
}

/// Provides live YouTube Music autocomplete suggestions (`music/get_search_suggestions`)
/// and typed entity search with real InnerTube continuation pagination.
@lazySingleton
class YtmSearchSuggestionsService {
  YtmSearchSuggestionsService(
    this._versionResolver, {
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  static const String _apiBase = 'https://music.youtube.com/youtubei/v1';
  static const int _maxCacheEntries = 60;
  static const Duration _cacheTtl = Duration(minutes: 15);

  final YtmClientVersionResolver _versionResolver;
  final http.Client _http;
  final LinkedHashMap<String, ({List<String> items, DateTime at})> _cache =
      LinkedHashMap();

  /// Returns up to 8 live search suggestions for [query].
  Future<List<String>> getSuggestions(String query) async {
    final normalized = query.trim();
    if (normalized.length < 2) return const [];
    if (await NetworkAccessGuard.isBlocked(category: 'YtmSuggestions')) {
      return const [];
    }

    final key = normalized.toLowerCase();
    final cached = _cache[key];
    if (cached != null && DateTime.now().difference(cached.at) < _cacheTtl) {
      _cache.remove(key);
      _cache[key] = cached;
      return cached.items;
    }

    try {
      final uri = Uri.parse(
        '$_apiBase/music/get_search_suggestions?prettyPrint=false&key=${_versionResolver.apiKey}',
      );
      final response = await _http
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({
              'context': _context(),
              'input': normalized,
            }),
          )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode != 200) return const [];
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return const [];

      final suggestions = _parseSuggestions(decoded);
      if (suggestions.isNotEmpty) {
        _cache.remove(key);
        if (_cache.length >= _maxCacheEntries) {
          _cache.remove(_cache.keys.first);
        }
        _cache[key] = (items: suggestions, at: DateTime.now());
      }
      return suggestions;
    } catch (e, st) {
      ErrorLogger.log(
        'YTM search suggestions fetch failed',
        error: e,
        stackTrace: st,
        category: 'YtmSuggestions',
      );
      return const [];
    }
  }

  /// Searches YouTube Music with an entity [filter] and optional [continuationToken].
  Future<YtmFilteredSearchPage> searchFiltered(
    String query, {
    YtmSearchFilter filter = YtmSearchFilter.all,
    String? continuationToken,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty &&
        (continuationToken == null || continuationToken.isEmpty)) {
      return const YtmFilteredSearchPage(items: []);
    }
    if (await NetworkAccessGuard.isBlocked(category: 'YtmFilteredSearch')) {
      return const YtmFilteredSearchPage(
        items: [],
        errorMessage: 'Network access is blocked (offline or Wi-Fi only mode).',
        error: 'NETWORK_BLOCKED',
      );
    }

    final uri = Uri.parse(
      '$_apiBase/search?prettyPrint=false&key=${_versionResolver.apiKey}',
    );
    final payload = <String, dynamic>{
      'context': _context(),
      if (continuationToken != null && continuationToken.isNotEmpty)
        'continuation': continuationToken
      else ...{
        'query': trimmed,
        if (filter.innertubeParams != null) 'params': filter.innertubeParams,
      },
    };

    http.Response response;
    try {
      response = await _http
          .post(uri, headers: _headers(), body: jsonEncode(payload))
          .timeout(const Duration(seconds: 12));
    } catch (e, st) {
      ErrorLogger.log(
        'YTM filtered search request failed',
        error: e,
        stackTrace: st,
        category: 'YtmSearchSuggestions',
      );
      return YtmFilteredSearchPage(
        items: const [],
        errorMessage: e.toString(),
        error: e,
      );
    }

    if (response.statusCode != 200) {
      ErrorLogger.log(
        'YTM filtered search returned HTTP ${response.statusCode}',
        category: 'YtmSearchSuggestions',
      );
      return YtmFilteredSearchPage(
        items: const [],
        errorMessage: 'HTTP ${response.statusCode}',
        error: 'HTTP ${response.statusCode}',
      );
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (e, st) {
      ErrorLogger.log(
        'YTM filtered search returned malformed JSON',
        error: e,
        stackTrace: st,
        category: 'YtmSearchSuggestions',
      );
      return YtmFilteredSearchPage(
        items: const [],
        errorMessage: 'Malformed search response',
        error: e,
      );
    }
    if (decoded is! Map<String, dynamic>) {
      return const YtmFilteredSearchPage(
        items: [],
        errorMessage: 'Unexpected search response format',
      );
    }

    final items = <YtmSearchEntityResult>[];
    String? nextToken;
    _extractItemsAndContinuation(decoded, filter, items, (t) {
      nextToken ??= t;
    });

    return YtmFilteredSearchPage(
      items: List.unmodifiable(items),
      continuationToken: nextToken,
    );
  }

  void clearCache() => _cache.clear();

  @disposeMethod
  void dispose() => _http.close();

  Map<String, String> _headers() => {
        'Content-Type': 'application/json',
        'Origin': 'https://music.youtube.com',
        'Referer': 'https://music.youtube.com/',
        'X-YouTube-Client-Name': '67',
        'X-YouTube-Client-Version': _versionResolver.clientVersion,
      };

  Map<String, dynamic> _context() {
    final locale = PlatformDispatcher.instance.locale;
    final hl = locale.languageCode.trim().isNotEmpty
        ? locale.languageCode.trim()
        : 'en';
    final gl = (locale.countryCode ?? '').trim().isNotEmpty
        ? locale.countryCode!.trim().toUpperCase()
        : 'US';
    return {
      'client': {
        'clientName': 'WEB_REMIX',
        'clientVersion': _versionResolver.clientVersion,
        'hl': hl,
        'gl': gl,
      },
    };
  }

  static List<String> _parseSuggestions(Map<String, dynamic> root) {
    final out = <String>[];
    final seen = <String>{};

    void walk(dynamic node) {
      if (out.length >= 8) return;
      if (node is Map<String, dynamic>) {
        final suggestion = node['searchSuggestionRenderer'];
        if (suggestion is Map<String, dynamic>) {
          final text = suggestion['navigationEndpoint']?['searchEndpoint']
                  ?['query'] as String? ??
              _runsText(suggestion['suggestion']?['runs']);
          if (text != null && text.trim().isNotEmpty) {
            final clean = text.trim();
            if (seen.add(clean.toLowerCase())) {
              out.add(clean);
            }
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

    walk(root['contents']);
    return List.unmodifiable(out);
  }

  static void _extractItemsAndContinuation(
    dynamic node,
    YtmSearchFilter filter,
    List<YtmSearchEntityResult> out,
    void Function(String token) onContinuation,
  ) {
    if (node is Map<String, dynamic>) {
      final nextCont = node['nextContinuationData']?['continuation'] as String?;
      if (nextCont != null && nextCont.isNotEmpty) {
        onContinuation(nextCont);
      }

      final renderer = node['musicResponsiveListItemRenderer'];
      if (renderer is Map<String, dynamic>) {
        final parsed = _parseResponsiveItem(renderer, filter);
        if (parsed != null) out.add(parsed);
        return;
      }

      for (final value in node.values) {
        _extractItemsAndContinuation(value, filter, out, onContinuation);
      }
    } else if (node is List) {
      for (final item in node) {
        _extractItemsAndContinuation(item, filter, out, onContinuation);
      }
    }
  }

  static YtmSearchEntityResult? _parseResponsiveItem(
    Map<String, dynamic> renderer,
    YtmSearchFilter filter,
  ) {
    final flexColumns = renderer['flexColumns'] as List?;
    if (flexColumns == null || flexColumns.isEmpty) return null;

    final titleRuns = flexColumns[0]
            ?['musicResponsiveListItemFlexColumnRenderer']?['text']?['runs']
        as List?;
    List? subtitleRuns;
    if (flexColumns.length > 1) {
      subtitleRuns = flexColumns[1]
              ?['musicResponsiveListItemFlexColumnRenderer']?['text']?['runs']
          as List?;
    }

    final title = _runsText(titleRuns);
    if (title == null || title.isEmpty) return null;

    final subtitle = _runsText(subtitleRuns) ?? '';
    final videoId = renderer['playlistItemData']?['videoId'] as String? ??
        renderer['overlay']?['musicItemThumbnailOverlayRenderer']?['content']
                ?['musicPlayButtonRenderer']?['playNavigationEndpoint']
            ?['watchEndpoint']?['videoId'] as String?;

    final browseEndpoint = renderer['navigationEndpoint']?['browseEndpoint']
        as Map<String, dynamic>?;
    final browseId = browseEndpoint?['browseId'] as String?;
    final pageType = browseEndpoint?['browseEndpointContextSupportedConfigs']
            ?['browseEndpointContextMusicConfig']?['pageType'] as String? ??
        '';

    final artwork = _bestThumbnail(
      renderer['thumbnail']?['musicThumbnailRenderer']?['thumbnail']
          ?['thumbnails'] as List?,
    );

    final duration = _parseDurationFromRuns(subtitleRuns);
    final artistChannelId = _extractArtistChannelId(subtitleRuns);

    if (videoId != null && videoId.isNotEmpty) {
      return YtmSearchEntityResult(
        type: filter == YtmSearchFilter.videos
            ? YtmSearchEntityType.video
            : YtmSearchEntityType.song,
        id: videoId,
        title: title,
        subtitle: _cleanArtistSubtitle(subtitle),
        artworkUrl: artwork,
        duration: duration,
        artistChannelId: artistChannelId,
      );
    }

    if (browseId == null || browseId.isEmpty) return null;

    final YtmSearchEntityType type;
    if (pageType == 'MUSIC_PAGE_TYPE_ARTIST' ||
        browseId.startsWith('UC') ||
        filter == YtmSearchFilter.artists) {
      type = YtmSearchEntityType.artist;
    } else if (pageType == 'MUSIC_PAGE_TYPE_ALBUM' ||
        browseId.startsWith('MPREb_') ||
        filter == YtmSearchFilter.albums) {
      type = YtmSearchEntityType.album;
    } else {
      type = YtmSearchEntityType.playlist;
    }

    return YtmSearchEntityResult(
      type: type,
      id: browseId,
      browseId: browseId,
      title: title,
      subtitle: subtitle,
      artworkUrl: artwork,
      artistChannelId:
          type == YtmSearchEntityType.artist ? browseId : artistChannelId,
    );
  }

  static String? _runsText(List? runs) {
    if (runs == null || runs.isEmpty) return null;
    final buf = StringBuffer();
    for (final r in runs) {
      if (r is Map && r['text'] is String) {
        buf.write(r['text'] as String);
      }
    }
    final res = buf.toString().trim();
    return res.isEmpty ? null : res;
  }

  static String? _extractArtistChannelId(List? runs) {
    if (runs == null) return null;
    for (final r in runs) {
      if (r is! Map) continue;
      final browseId =
          r['navigationEndpoint']?['browseEndpoint']?['browseId'] as String?;
      if (browseId != null && browseId.startsWith('UC')) {
        return browseId;
      }
    }
    return null;
  }

  static Duration _parseDurationFromRuns(List? runs) {
    if (runs == null) return Duration.zero;
    final regex = RegExp(r'^(\d+:)?\d{1,2}:\d{2}$');
    for (final r in runs.reversed) {
      final text = (r is Map ? r['text'] as String? : null)?.trim();
      if (text == null || !regex.hasMatch(text)) continue;
      final parts = text.split(':').map(int.tryParse).toList();
      if (parts.any((p) => p == null)) continue;
      if (parts.length == 2) {
        return Duration(minutes: parts[0]!, seconds: parts[1]!);
      }
      if (parts.length == 3) {
        return Duration(
            hours: parts[0]!, minutes: parts[1]!, seconds: parts[2]!);
      }
    }
    return Duration.zero;
  }

  static String _cleanArtistSubtitle(String raw) {
    final parts =
        raw.split('•').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return raw;
    if (parts.length == 1) return parts.first;
    final firstLower = parts.first.toLowerCase();
    if (firstLower == 'song' || firstLower == 'video') {
      return parts[1];
    }
    return parts.first;
  }

  static String? _bestThumbnail(List? thumbnails) {
    if (thumbnails == null || thumbnails.isEmpty) return null;
    final last = thumbnails.last;
    if (last is Map && last['url'] is String) {
      return (last['url'] as String)
          .replaceAll(RegExp(r'=w\d+-h\d+'), '=w544-h544');
    }
    return null;
  }
}
