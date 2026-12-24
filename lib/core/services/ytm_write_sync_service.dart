// lib/core/services/ytm_write_sync_service.dart
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../errors/ytm_error_classifier.dart';
import '../network/network_access_guard.dart';
import '../utils/error_logger.dart';
import '../utils/ytm_locale.dart';
import 'ytm_account_service.dart';
import 'ytm_client_version_resolver.dart';
import 'ytm_oauth_service.dart';

/// Privacy status for newly created YouTube Music playlists.
enum YtmPlaylistPrivacy {
  private('PRIVATE'),
  unlisted('UNLISTED'),
  public('PUBLIC');

  const YtmPlaylistPrivacy(this.apiValue);
  final String apiValue;
}

/// Two-way write synchronization with the user's YouTube Music account.
///
/// Covers mutations that [YtmAccountService] intentionally leaves read-only:
/// - Like / unlike / clear rating (`like/like`, `like/removelike`)
/// - Create playlist & add/remove tracks (`playlist/create`, `browse/edit_playlist`)
/// - Subscribe / unsubscribe to artists (`subscription/subscribe`, `unsubscribe`)
/// - Opt-in playback history reporting (`stats/playback` / `player` heartbeat)
///
/// Every outbound request is fail-closed gated by [NetworkAccessGuard.isBlocked].
@lazySingleton
class YtmWriteSyncService {
  YtmWriteSyncService(
    this._account,
    this._versionResolver, {
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  static const String prefWatchHistorySync = 'setting_ytm_watch_history_sync';
  static const String _ytmOrigin = 'https://music.youtube.com';
  static const String _apiBase = 'https://music.youtube.com/youtubei/v1';

  final YtmAccountService _account;
  final YtmClientVersionResolver _versionResolver;
  final http.Client _http;

  bool get canMutate => _account.isLoggedIn;

  Future<bool> isWatchHistorySyncEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(prefWatchHistorySync) ?? false;
  }

  Future<void> setWatchHistorySyncEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefWatchHistorySync, enabled);
  }

  /// Marks [videoId] as Liked in the user's YouTube Music library.
  Future<bool> likeTrack(String videoId) =>
      _setTrackRating(videoId, endpoint: 'like/like');

  /// Removes a Like / Dislike rating from [videoId].
  Future<bool> unlikeTrack(String videoId) =>
      _setTrackRating(videoId, endpoint: 'like/removelike');

  Future<bool> _setTrackRating(
    String videoId, {
    required String endpoint,
  }) async {
    final cleanId = videoId.trim();
    if (cleanId.isEmpty) return false;
    if (await NetworkAccessGuard.isBlocked(category: 'YtmWriteSync')) {
      return false;
    }
    if (!_account.isLoggedIn) return false;

    final body = <String, dynamic>{
      'context': _buildContext(),
      'target': {'videoId': cleanId},
    };
    final json = await _postAuthorized(endpoint, body);
    return json != null;
  }

  /// Creates a new YouTube Music playlist and returns its playlist ID on success.
  Future<String?> createPlaylist({
    required String title,
    String description = '',
    YtmPlaylistPrivacy privacy = YtmPlaylistPrivacy.private,
    List<String> initialVideoIds = const [],
  }) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) return null;
    if (await NetworkAccessGuard.isBlocked(category: 'YtmWriteSync')) {
      return null;
    }
    if (!_account.isLoggedIn) return null;

    final body = <String, dynamic>{
      'context': _buildContext(),
      'title': trimmedTitle,
      'description': description.trim(),
      'privacyStatus': privacy.apiValue,
      if (initialVideoIds.isNotEmpty) 'videoIds': initialVideoIds,
    };

    final json = await _postAuthorized('playlist/create', body);
    final playlistId = json?['playlistId'] as String?;
    return (playlistId != null && playlistId.isNotEmpty) ? playlistId : null;
  }

  /// Appends [videoIds] to an existing YouTube Music playlist.
  Future<bool> addTracksToPlaylist(
    String playlistId,
    List<String> videoIds,
  ) async {
    final cleanPlaylistId = _stripVlPrefix(playlistId);
    final ids = videoIds.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (cleanPlaylistId.isEmpty || ids.isEmpty) return false;
    if (await NetworkAccessGuard.isBlocked(category: 'YtmWriteSync')) {
      return false;
    }
    if (!_account.isLoggedIn) return false;

    final body = <String, dynamic>{
      'context': _buildContext(),
      'playlistId': cleanPlaylistId,
      'actions': [
        for (final id in ids)
          {
            'action': 'ACTION_ADD_VIDEO',
            'addedVideoId': id,
          },
      ],
    };
    final json = await _postAuthorized('browse/edit_playlist', body);
    return json != null && json['status'] == 'STATUS_SUCCEEDED';
  }

  /// Removes a single track entry from a YouTube Music playlist.
  /// [setVideoId] is the playlist-entry token returned when browsing the playlist.
  Future<bool> removeTrackFromPlaylist({
    required String playlistId,
    required String videoId,
    required String setVideoId,
  }) async {
    final cleanPlaylistId = _stripVlPrefix(playlistId);
    if (cleanPlaylistId.isEmpty || videoId.isEmpty || setVideoId.isEmpty) {
      return false;
    }
    if (await NetworkAccessGuard.isBlocked(category: 'YtmWriteSync')) {
      return false;
    }
    if (!_account.isLoggedIn) return false;

    final body = <String, dynamic>{
      'context': _buildContext(),
      'playlistId': cleanPlaylistId,
      'actions': [
        {
          'action': 'ACTION_REMOVE_VIDEO',
          'removedVideoId': videoId,
          'setVideoId': setVideoId,
        },
      ],
    };
    final json = await _postAuthorized('browse/edit_playlist', body);
    return json != null && json['status'] == 'STATUS_SUCCEEDED';
  }

  /// Subscribes to or unsubscribes from a YouTube Music artist channel.
  Future<bool> setArtistSubscription(
    String channelId, {
    required bool subscribe,
  }) async {
    final cleanChannel = channelId.trim();
    if (cleanChannel.isEmpty) return false;
    if (await NetworkAccessGuard.isBlocked(category: 'YtmWriteSync')) {
      return false;
    }
    if (!_account.isLoggedIn) return false;

    final endpoint = subscribe
        ? 'subscription/subscribe'
        : 'subscription/unsubscribe';
    final body = <String, dynamic>{
      'context': _buildContext(),
      'channelIds': [cleanChannel],
    };
    final json = await _postAuthorized(endpoint, body);
    return json != null;
  }

  /// Reports a played track to YouTube Music watch history when opt-in sync is enabled.
  ///
  /// Uses the lightweight `player` endpoint with `contentCheckOk` + playback
  /// context so YouTube Music's recommendation algorithm learns from plays in Pulsr.
  Future<void> reportPlaybackHistory(
    String videoId, {
    int playbackSeconds = 30,
  }) async {
    if (playbackSeconds < 15) return;
    if (!await isWatchHistorySyncEnabled()) return;
    if (await NetworkAccessGuard.isBlocked(category: 'YtmWriteSync')) return;
    if (!_account.isLoggedIn) return;

    final cleanId = videoId.trim();
    if (!RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(cleanId)) return;

    try {
      final json = await _postAuthorized('player', {
        'context': _buildContext(),
        'videoId': cleanId,
        'contentCheckOk': true,
        'racyCheckOk': true,
      });
      final trackingUrl =
          json?['playbackTracking']?['videostatsPlaybackUrl']?['baseUrl']
              as String?;
      if (trackingUrl == null || trackingUrl.isEmpty) return;

      final uri = Uri.tryParse(trackingUrl);
      if (uri == null || !_isAllowedTrackingUri(uri)) {
        ErrorLogger.log(
          'Blocked untrusted YTM playback tracking URL host: ${uri?.host}',
          category: 'YtmWriteSync',
        );
        return;
      }
      final pingUri = uri.replace(
        queryParameters: {
          ...uri.queryParameters,
          'cpn': _generateCpn(cleanId),
          'ver': '2',
          'c': 'WEB_REMIX',
          'cver': _versionResolver.clientVersion,
          'rt': playbackSeconds.toString(),
        },
      );
      final req = http.Request('GET', pingUri)..followRedirects = false;
      final isGoogleVideo = pingUri.host.toLowerCase() == 'googlevideo.com' ||
          pingUri.host.toLowerCase().endsWith('.googlevideo.com');
      if (!isGoogleVideo) {
        final headers = await _buildAuthHeaders();
        if (headers == null) return;
        req.headers.addAll(headers);
      }
      final streamed = await _http.send(req).timeout(const Duration(seconds: 8));
      await streamed.stream.drain<void>();
    } catch (e, st) {
      ErrorLogger.log(
        'Non-critical YTM watch history report failed for $cleanId',
        error: e,
        stackTrace: st,
        category: 'YtmWriteSync',
      );
    }
  }

  Map<String, dynamic> _buildContext() {
    return <String, dynamic>{
      'client': <String, dynamic>{
        'clientName': 'WEB_REMIX',
        'clientVersion': _versionResolver.clientVersion,
        'hl': YtmLocale.hl(),
        'gl': YtmLocale.gl(),
        if (_account.sessionVisitorData != null &&
            _account.sessionVisitorData!.isNotEmpty)
          'visitorData': _account.sessionVisitorData,
      },
      if (_account.dataSyncId != null && _account.dataSyncId!.isNotEmpty)
        'user': <String, dynamic>{
          'onBehalfOfUser': _account.dataSyncId!.split('||').first,
        },
    };
  }

  static bool _isAllowedTrackingUri(Uri uri) {
    if (uri.scheme != 'https') return false;
    final host = uri.host.toLowerCase();
    return host == 's.youtube.com' ||
        host == 'music.youtube.com' ||
        host == 'www.youtube.com';
  }

  Future<Map<String, dynamic>?> _postAuthorized(
    String endpoint,
    Map<String, dynamic> body, {
    bool isRetry = false,
  }) async {
    final headers = await _buildAuthHeaders();
    if (headers == null) {
      throw const YtmException(
        'YTM_AUTH_REQUIRED',
        'Sign in to YouTube Music to sync library changes.',
      );
    }

    final uri = Uri.parse(
      '$_apiBase/$endpoint?prettyPrint=false&key=${_versionResolver.apiKey}',
    );

    try {
      final response = await _http
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 401) {
        if (!isRetry && _account.isOAuthSession) {
          final refreshed = await YtmOAuthService.shared.refresh();
          if (refreshed) {
            return await _postAuthorized(endpoint, body, isRetry: true);
          }
        }
        throw const YtmException(
          'YTM_AUTH_EXPIRED',
          'YouTube Music session expired. Please sign in again.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        ErrorLogger.log(
          'YTM write sync $endpoint failed with HTTP ${response.statusCode}',
          category: 'YtmWriteSync',
        );
        return null;
      }

      if (response.statusCode == 204 || response.body.trim().isEmpty) {
        return const <String, dynamic>{};
      }
      final decoded = jsonDecode(response.body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (e, st) {
      if (e is YtmException) rethrow;
      ErrorLogger.log(
        'YTM write sync $endpoint exception',
        error: e,
        stackTrace: st,
        category: 'YtmWriteSync',
      );
      return null;
    }
  }

  Future<Map<String, String>?> _buildAuthHeaders() async {
    final base = <String, String>{
      'Content-Type': 'application/json',
      'Origin': _ytmOrigin,
      'Referer': '$_ytmOrigin/',
      'X-Origin': _ytmOrigin,
      'X-YouTube-Client-Name': '67',
      'X-YouTube-Client-Version': _versionResolver.clientVersion,
      if (_account.sessionVisitorData != null &&
          _account.sessionVisitorData!.isNotEmpty)
        'X-Goog-Visitor-Id': _account.sessionVisitorData!,
    };

    if (_account.isOAuthSession) {
      final fresh = await YtmOAuthService.shared.ensureFresh();
      final token = YtmOAuthService.shared.accessToken;
      if (!fresh || token == null || token.isEmpty) return null;
      base['Authorization'] = 'Bearer $token';
      return base;
    }

    final cookies = _account.cookies;
    if (cookies == null || cookies.isEmpty) return null;
    final sapisid = _extractCookie(cookies, '__Secure-3PAPISID') ??
        _extractCookie(cookies, 'SAPISID');
    if (sapisid == null || sapisid.isEmpty) return null;

    final epochSeconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final digest =
        sha1.convert(utf8.encode('$epochSeconds $sapisid $_ytmOrigin')).toString();
    base['Cookie'] = cookies;
    base['Authorization'] = 'SAPISIDHASH ${epochSeconds}_$digest';
    base['X-Goog-AuthUser'] = '0';
    return base;
  }

  static String? _extractCookie(String cookieHeader, String name) {
    for (final part in cookieHeader.split(';')) {
      final idx = part.indexOf('=');
      if (idx <= 0) continue;
      if (part.substring(0, idx).trim() == name) {
        return part.substring(idx + 1).trim();
      }
    }
    return null;
  }

  static String _stripVlPrefix(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('VL') && trimmed.length > 2) {
      return trimmed.substring(2);
    }
    return trimmed;
  }

  static String _generateCpn(String seed) {
    const alphabet =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
    final hash = sha1.convert(utf8.encode('$seed:${DateTime.now().microsecondsSinceEpoch}')).bytes;
    final buf = StringBuffer();
    for (var i = 0; i < 16; i++) {
      buf.write(alphabet[hash[i] % alphabet.length]);
    }
    return buf.toString();
  }
}
