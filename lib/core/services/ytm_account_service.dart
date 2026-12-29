// lib/core/services/ytm_account_service.dart
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:injectable/injectable.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pulsr/core/di/injection.dart';
import 'package:pulsr/core/services/ytm_client_version_resolver.dart';
import 'package:pulsr/core/services/ytm_oauth_service.dart';
import 'package:pulsr/core/services/ytm_account_models.dart';
import 'package:pulsr/core/services/ytm_browse_service.dart';
import 'package:pulsr/core/services/ytm_service.dart';
import 'package:pulsr/core/services/ytm_url_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

export 'ytm_account_models.dart';

import '../../domain/models/lyrics_line.dart';
import '../../domain/models/ytm_track.dart';
import '../constants/channels.dart';
import '../constants/embedded_browser_ua.dart';
import '../errors/ytm_error_classifier.dart';
import '../utils/error_logger.dart';
import '../utils/l10n_holder.dart';
import '../utils/input_sanitizer.dart';
import '../utils/lrc_parser.dart';
import '../utils/ytm_locale.dart';
import '../utils/ytm_rate_limiter.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart'
    hide AndroidOptions;
import 'ytm_cookie_codec.dart';
import 'ytm_media_helpers.dart';

part 'ytm_account_service_parsing.dart';
part 'ytm_account_service_datasync.dart';
part 'ytm_account_service_request.dart';
part 'ytm_account_service_playlists.dart';
part 'ytm_account_service_player.dart';

enum SessionValidationResult {
  valid,
  invalid,
  unknown,
}

@lazySingleton
class YtmAccountService {
  String? _cachedLikedSongsBrowseId;
  bool _isFetchingLikedSongs = false;
  Future<List<YtmTrack>>? _likedSongsInFlight;
  int _sessionGeneration = 0;
  bool _disposed = false;
  Future<void>? _initFuture;

  YtmService? get _ytmService =>
      getIt.isRegistered<YtmService>() ? getIt<YtmService>() : null;

  /// Session cookies are full Google auth credentials — stored in
  /// Keystore/Keychain-backed secure storage, never as plaintext prefs. (BUG-023)
  static const String _cookieSecureKey = 'ytm_session_cookies_secure';
  static FlutterSecureStorage _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(
      resetOnError: true,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock,
    ),
  );

  @visibleForTesting
  static void setSecureStorageForTesting(FlutterSecureStorage storage) {
    _secureStorage = storage;
  }

  static const String _accountNamePrefKey = 'ytm_account_name';
  static const String _accountAvatarPrefKey = 'ytm_account_avatar';
  static const String _dataSyncIdPrefKey = 'ytm_data_sync_id';
  static const String _innertubeBrowseUrl =
      'https://music.youtube.com/youtubei/v1/browse?prettyPrint=false';
  static const Map<String, String> _clientNameIds = {
    'ANDROID_MUSIC': '21',
    'IOS_MUSIC': '26',
    'ANDROID_VR': '28',
    'ANDROID_TESTSUITE': '30',
    'WEB_EMBEDDED_PLAYER': '56',
    'ANDROID_CREATOR': '62',
    'MWEB': '65',
    'WEB_REMIX': '67',
    'TVHTML5_SIMPLY_EMBEDDED_PLAYER': '85',
  };

  final YtmClientVersionResolver _versionResolver;

  YtmAccountService(this._versionResolver);

  /// Shared persistent HTTP client for the Dart Innertube chain (login-state
  http.Client? _innertubeClient;
  http.Client get _http => _innertubeClient ??= http.Client();

  /// Swaps in a scripted client so tests can drive the Tier-1 player chain's
  /// timing without touching the network.
  @visibleForTesting
  set debugInnertubeClient(http.Client client) {
    if (!identical(_innertubeClient, client)) {
      _innertubeClient?.close();
    }
    _innertubeClient = client;
  }

  String? _cookies;
  String? _accountName;
  String? _accountAvatar;
  bool _isInitialized = false;

  /// Raw `datasyncId` of the authenticated account (e.g. "userSessionId||"), harvested from any
  /// authenticated Innertube response. Used as the account-bound poToken content-binding.
  String? _dataSyncId;
  Timer? _sessionHarvestDebounce;
  DateTime? _lastDataSyncBootstrapAttempt;
  bool _dataSyncBootstrapInFlight = false;

  /// `visitorData` harvested from an authenticated response; sent in the WEB_REMIX player context.
  String? _sessionVisitorData;

  /// Bearer token from the Google TV OAuth device flow (captcha-free login).
  /// Mutually exclusive with [_cookies] in practice: OAuth sessions carry no
  /// cookie jar, and cookie sessions carry no bearer.
  String? _oauthAccessToken;

  /// Clients whose formats had no playable URLs (SABR enforcement).
  /// Demoted to tail of resolution chain for 10 minutes.
  final Map<String, DateTime> _sabrDemotedUntil = {};

  void _markSabrDemoted(String client) {
    _sabrDemotedUntil[client] = DateTime.now().add(const Duration(minutes: 10));
    debugPrint(
        '[YTM_ACCOUNT] Client $client marked SABR demoted for 10 minutes');
  }

  bool _isSabrDemoted(String client) {
    final until = _sabrDemotedUntil[client];
    if (until == null) return false;
    if (DateTime.now().isAfter(until)) {
      _sabrDemotedUntil.remove(client);
      return false;
    }
    return true;
  }

  static const _botSubstrings = [
    'not a bot',
    'robot',
    'recaptcha',
    'confirm you\'re not a bot',
    'confirm that you\'re not a bot',
    'automated queries',
    'unusual traffic',
    'botguard',
    'verification required',
  ];

  /// Wording of YouTube's age wall, whatever client answered it.
  ///
  /// Kept next to [_botSubstrings] because the two were confused: an age wall
  /// says "sign in to confirm your age", which contains the bot phrase
  /// "sign in to confirm", so a +18 track used to count as an egress/bot
  /// verdict against the very chain that was trying to resolve it.
  static const _ageGateSubstrings = [
    'confirm your age',
    'confirm you are 18',
    "confirm you're 18",
    'age-restricted',
    'age restricted',
    'age verification',
    'inappropriate for some users',
    'mature content',
    'over 18',
  ];

  /// Notifies listeners whenever the YTM login state changes (login/logout).
  final loginState = ValueNotifier<bool>(false);

  bool get isLoggedIn =>
      (_cookies != null && _cookies!.isNotEmpty) ||
      (_oauthAccessToken != null && _oauthAccessToken!.isNotEmpty);

  /// True when the active session is an OAuth bearer rather than a cookie jar.
  bool get isOAuthSession =>
      (_cookies == null || _cookies!.isEmpty) &&
      _oauthAccessToken != null &&
      _oauthAccessToken!.isNotEmpty;
  String? get cookies => _cookies;
  String? get accountName => _accountName;
  String? get accountAvatar => _accountAvatar;
  bool get isFetchingLikedSongs => _isFetchingLikedSongs;

  /// Raw datasyncId of the authenticated account — null until the first authenticated
  /// Innertube response is harvested. Used externally to gate account-bound poToken minting.
  String? get dataSyncId => _dataSyncId;
  String? get sessionVisitorData => _sessionVisitorData;

  String get _clientVersion => _versionResolver.clientVersion;
  String get _apiKey => _versionResolver.apiKey;

  Future<void> init() {
    if (_isInitialized) return Future.value();
    return _initFuture ??= _initImpl().whenComplete(() {
      _initFuture = null;
    });
  }

  Future<void> _initImpl() async {
    final initGen = _sessionGeneration;
    try {
      await _versionResolver.init();
      final rawNative = await getNativeCookiesFromDomains();
      if (_disposed || initGen != _sessionGeneration) return;
      // The native store answers for several domains at once, so the same
      // `SAPISID` can appear twice with different values. Un-deduplicated, the
      // header carries both while buildAuthorizationHeader hashes only the first
      // — the signature then belongs to an account the request is not making.
      final nativeCookies =
          rawNative == null ? null : scopeCookiesForYouTube(rawNative);
      if (nativeCookies != null &&
          nativeCookies.isNotEmpty &&
          looksLikeSignedInCookies(nativeCookies)) {
        _cookies = nativeCookies;
        await _persistCookies(nativeCookies);
      } else {
        final stored = await _readStoredCookies();
        if (_disposed || initGen != _sessionGeneration) return;
        _cookies = stored;
      }
      final prefs = await SharedPreferences.getInstance();
      if (_disposed || initGen != _sessionGeneration) return;
      _accountName = prefs.getString(_accountNamePrefKey);
      _accountAvatar = prefs.getString(_accountAvatarPrefKey);
      _dataSyncId ??= prefs.getString(_dataSyncIdPrefKey);

      if (_cookies != null && _cookies!.isNotEmpty) {
        final ytmService = _ytmService;
        if (ytmService != null) {
          unawaited(ytmService.syncCookies(_cookies!));
          final dsid = _dataSyncId;
          if (dsid != null && dsid.isNotEmpty) {
            unawaited(ytmService.setDataSyncId(dsid));
          }
        }

        // Validate session asynchronously off the startup critical path so init() does
        // not block app launch or hit the 8-second startup timeout.
        final cookiesUnderValidation = _cookies;
        unawaited(() async {
          try {
            var ok = await validateSession();
            // Before wiping a user's persisted cookie jar on boot, confirm a
            // negative www.youtube.com/account_menu verdict against
            // music.youtube.com/browse so a transient VPN/consent/origin quirk
            // on www.youtube.com cannot log the user out on every restart.
            if (!ok &&
                !isOAuthSession &&
                !_disposed &&
                initGen == _sessionGeneration &&
                _cookies == cookiesUnderValidation) {
              ok = await _confirmCookieSessionWithMusicBrowse();
            }
            // A login/sign-out completed while the old jar was being checked:
            // never apply the stale verdict to the new session.
            if (_disposed ||
                initGen != _sessionGeneration ||
                _cookies != cookiesUnderValidation) {
              return;
            }
            if (!ok) {
              await _deleteStoredCookies(); // dead session: wipe, don't poison WebView
              _cookies = null;
              _accountName = null;
              _accountAvatar = null;
              _clearAccountScopedCaches();
              try {
                final p = await SharedPreferences.getInstance();
                await p.remove(_accountNamePrefKey);
                await p.remove(_accountAvatarPrefKey);
                await p.remove(_dataSyncIdPrefKey);
              } catch (e, st) {
                ErrorLogger.log(
                  'Failed clearing cached YTM account prefs',
                  error: e,
                  stackTrace: st,
                  category: 'YTM_ACCOUNT',
                );
              }
              loginState.value = isLoggedIn;
              await _deleteSessionWebViewCookies();
              final service = _ytmService;
              if (service != null) {
                try {
                  await service.clearNativeSession();
                  await service.syncCookies('');
                } catch (e, st) {
                  ErrorLogger.log(
                    'Failed clearing native YTM session after invalid boot check',
                    error: e,
                    stackTrace: st,
                    category: 'YTM_ACCOUNT',
                  );
                }
              }
            } else {
              final freshDsid = _dataSyncId;
              if (freshDsid != null && freshDsid.isNotEmpty) {
                await _ytmService?.setDataSyncId(freshDsid);
              }
              if (_cookies != null && _cookies!.isNotEmpty) {
                await _persistCookies(_cookies!);
              }
            }
          } catch (e) {
            debugPrint('[YTM_ACCOUNT] Background session validation error: $e');
          }
        }());
      }

      // Adopt a Google TV OAuth session when no cookie jar is present. This is
      // the captcha-free login path: library/browse/playlist calls use the
      // bearer, while playback still rides the guest engine chain (it needs a
      // datasync-bound poToken, which OAuth does not provide).
      if (_cookies == null || _cookies!.isEmpty) {
        try {
          final oauth = YtmOAuthService.shared;
          await oauth.init();
          if (_disposed || initGen != _sessionGeneration) return;
          if (oauth.isSignedIn) {
            _oauthAccessToken = oauth.accessToken;
            _accountName ??= 'Google TV';
            unawaited(() async {
              try {
                final refreshed = await oauth.ensureFresh();
                if (_disposed || initGen != _sessionGeneration) return;
                if (refreshed) {
                  _oauthAccessToken = oauth.accessToken;
                } else if (oauth.lastRefreshFailedTerminally ||
                    !oauth.isSignedIn) {
                  await logout();
                }
              } catch (e, st) {
                ErrorLogger.log(
                  'Failed auto-logout during boot session check',
                  error: e,
                  stackTrace: st,
                  category: 'YTM_ACCOUNT',
                );
              }
            }());
          }
        } catch (e) {
          debugPrint('[YTM_ACCOUNT] OAuth session restore failed: $e');
        }
      }

      if (_disposed || initGen != _sessionGeneration) return;
      _isInitialized = true;
      loginState.value = isLoggedIn;

      // A session restored from storage may have no dataSyncId (validation was
      // transiently blocked, or the harvest response lacked it). Bootstrap it in
      // the background so signed-in resolves can mint an account-bound poToken
      // instead of endlessly falling through to the guest chain.
      if (isLoggedIn &&
          !isOAuthSession &&
          (_dataSyncId == null || _dataSyncId!.isEmpty)) {
        unawaited(ensureDataSyncId());
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to initialize YtmAccountService',
          error: e, stackTrace: st, category: 'YTM_ACCOUNT');
    }
  }

  /// Returns [SessionValidationResult] indicating if the session is valid, invalid, or unknown (network error).
  Future<SessionValidationResult> validateSessionDetailed() async {
    if (!isLoggedIn) return SessionValidationResult.invalid;
    try {
      final res = isOAuthSession
          ? await _postWithRetry(
              Uri.parse('$_innertubeBrowseUrl&key=$_apiKey'),
              headers: _buildHeaders(),
              body: jsonEncode({
                'context': _buildClientContext('WEB_REMIX'),
                'browseId': 'FEmusic_library_playlists',
              }),
              baseTimeoutSeconds: 5,
              maxAttempts: 1,
            )
          : await _postWithRetry(
              Uri.parse(
                  'https://www.youtube.com/youtubei/v1/account/account_menu?prettyPrint=false&key=$_apiKey'),
              headers: _buildHeaders(origin: 'https://www.youtube.com')
                ..['x-youtube-client-name'] = '1'
                ..['x-youtube-client-version'] =
                    _versionResolver.webClientVersion,
              body: jsonEncode({
                'context': {
                  'client': {
                    'clientName': 'WEB',
                    'clientVersion': _versionResolver.webClientVersion,
                  },
                },
              }),
              baseTimeoutSeconds: 5,
              maxAttempts: 1,
            );
      // A 401 is Innertube rejecting the credential itself, which is as
      // definitive as a logged-out body; answering `unknown` for it kept a dead
      // session installed so every later request failed with no way back to the
      // login sheet. A 403 is the opposite case — far more often an IP or bot
      // block than a bad cookie — and init() wipes the jar on any `false`, so it
      // only counts as invalid when the body itself agrees.
      if (res.statusCode == 401) {
        return SessionValidationResult.invalid;
      }
      if (res.statusCode != 200) {
        if (res.statusCode == 403) {
          try {
            final body = jsonDecode(res.body) as Map<String, dynamic>;
            if (_isUnauthenticatedResponse(body)) {
              return SessionValidationResult.invalid;
            }
          } catch (e, st) {
            // Not JSON (an HTML interstitial): a block, not a verdict.
            ErrorLogger.log(
              'Non-JSON session validation response',
              error: e,
              stackTrace: st,
              category: 'YTM_ACCOUNT',
            );
          }
        }
        return SessionValidationResult.unknown; // transient, don't kill session
      }
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      if (_isUnauthenticatedResponse(json)) {
        return SessionValidationResult.invalid; // definitive
      }
      _harvestSessionState(json);
      final hasIdentity = _extractDataSyncId(json) != null ||
          _findShelfNode(json, 'activeAccountHeaderRenderer') != null;
      if (hasIdentity) {
        return SessionValidationResult.valid;
      }
      if (isOAuthSession &&
          (json.containsKey('contents') || json.containsKey('header'))) {
        return SessionValidationResult.valid;
      }
      // Ambiguous 200 payload (e.g. VPN consent/challenge interstitial or
      // minimal browse stub without loggedOut:true or signInEndpoint) stays
      // unknown so non-definitive responses never wipe a live session.
      return SessionValidationResult.unknown;
    } on YtmException catch (e) {
      return e.isAuth
          ? SessionValidationResult.invalid
          : SessionValidationResult.unknown;
    } catch (_) {
      return SessionValidationResult.unknown; // network failure
    }
  }

  /// Secondary confirmation against music.youtube.com before boot-time wipe.
  /// Returns false ONLY when music.youtube.com also definitively rejects the jar.
  Future<bool> _confirmCookieSessionWithMusicBrowse() async {
    if (!isLoggedIn || isOAuthSession) return false;
    try {
      final res = await _postWithRetry(
        Uri.parse('$_innertubeBrowseUrl&key=$_apiKey'),
        headers: _buildHeaders(origin: 'https://music.youtube.com'),
        body: jsonEncode({
          'context': _buildClientContext('WEB_REMIX'),
          'browseId': 'FEmusic_library_playlists',
        }),
        baseTimeoutSeconds: 5,
        maxAttempts: 1,
      );
      if (res.statusCode == 401) return false;
      if (res.statusCode != 200) return true;
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      if (_isUnauthenticatedResponse(json)) return false;
      _harvestSessionState(json);
      return true;
    } on YtmException catch (e) {
      return !e.isAuth;
    } catch (_) {
      return true; // transient network/VPN failure: keep session
    }
  }

  /// Convenience wrapper returning false only when session is definitively invalid.
  Future<bool> validateSession() async {
    final res = await validateSessionDetailed();
    return res != SessionValidationResult.invalid;
  }

  /// Returns cookies from all YouTube Music / Google domains via native CookieManager.
  Future<String?> getNativeCookiesFromDomains() async {
    const channel = MethodChannel(PulsrChannels.ytm);
    try {
      final cookies = await channel.invokeMethod<String>('getCookies');
      return cookies;
    } catch (_) {
      return null;
    }
  }

  /// Reads session cookies exclusively from Keystore/Keychain secure storage. (BUG-023)
  Future<String?> _readStoredCookies() async {
    try {
      final secure = await _secureStorage.read(key: _cookieSecureKey);
      if (secure != null && secure.isNotEmpty) return secure;

      // Migration: check legacy plaintext pref key, migrate to secure storage, and remove from prefs
      final prefs = await SharedPreferences.getInstance();
      final legacy = prefs.getString('ytm_session_cookies');
      if (legacy != null && legacy.isNotEmpty) {
        await _secureStorage.write(key: _cookieSecureKey, value: legacy);
        await prefs.remove('ytm_session_cookies');
        return legacy;
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to read cookies from secure storage',
          error: e, stackTrace: st, category: 'YTM_ACCOUNT');
    }
    return null;
  }

  /// Persists session cookies exclusively to secure storage. (BUG-023)
  Future<void> _persistCookies(String rawCookies) async {
    if (!InputSanitizer.isValidCookie(rawCookies)) {
      debugPrint('[YTM_ACCOUNT] Refusing to persist malformed cookie string');
      return;
    }
    try {
      await _secureStorage.write(key: _cookieSecureKey, value: rawCookies);
      // Ensure plaintext legacy store is purged
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('ytm_session_cookies');
    } catch (e, st) {
      ErrorLogger.log('Failed to persist cookies to secure storage',
          error: e, stackTrace: st, category: 'YTM_ACCOUNT');
      _cookies = rawCookies;
    }
  }

  Future<void> _deleteStoredCookies() async {
    try {
      await _secureStorage.delete(key: _cookieSecureKey);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('ytm_session_cookies');
    } catch (e, st) {
      ErrorLogger.log('Failed to delete stored YTM cookies',
          error: e, stackTrace: st, category: 'YTM_ACCOUNT');
    }
  }

  static String normalizeCookieHeader(String raw) =>
      YtmCookieCodec.normalizeCookieHeader(raw);

  static String scopeCookiesForYouTube(String raw) =>
      YtmCookieCodec.scopeCookiesForYouTube(raw);

  void _clearAccountScopedCaches() {
    _dataSyncId = null;
    _sessionVisitorData = null;
    _cachedLikedSongsBrowseId = null;
    try {
      if (getIt.isRegistered<YtmUrlCache>()) {
        getIt<YtmUrlCache>().clear();
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to clear YtmUrlCache',
          error: e, stackTrace: st, category: 'YTM_ACCOUNT');
    }
    try {
      if (getIt.isRegistered<YtmBrowseService>()) {
        getIt<YtmBrowseService>().clearCache();
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to clear YtmBrowseService cache',
          error: e, stackTrace: st, category: 'YTM_ACCOUNT');
    }
  }

  void _notifyLoginState(bool loggedIn) {
    if (loginState.value == loggedIn && loggedIn) {
      // Force notification on re-login / account switch while already marked logged in.
      loginState.value = false;
    }
    loginState.value = loggedIn;
  }

  /// Saves extracted web cookies, warms the session, and triggers fresh attestation.
  Future<bool> saveSession(String rawCookies) async {
    final jar = scopeCookiesForYouTube(rawCookies);
    // A blob with no SAPISID-family cookie and no PSID is not a session. Saving
    // one flipped `loginState` to true, pushed it into the native cookie store
    // and invalidated a working poToken, leaving the UI showing a signed-in
    // account whose every request comes back unauthenticated — and since no
    // caller reads this return value, the only visible symptom was breakage.
    if (!looksLikeSignedInCookies(jar)) {
      debugPrint(
          '[YTM_ACCOUNT] Refusing to save a cookie jar with no session cookies');
      return false;
    }
    final gen = ++_sessionGeneration;
    _oauthAccessToken = null;
    _accountAvatar = null;
    _clearAccountScopedCaches();
    _cookies = jar;
    await _persistCookies(jar);
    if (_disposed || gen != _sessionGeneration) return false;

    // Sync to native CookieManager and invalidate stale poTokens
    final ytmService = _ytmService;
    if (ytmService != null) {
      await ytmService.syncCookies(jar);
      await ytmService.invalidatePoToken();
      ytmService.resetBlockStateForSessionChange();
    }

    // ACCOUNT_CHOOSER / LOGIN_INFO hold opaque base64 blobs, not human names.
    // Use a stable honest label; real account metadata is harvested later.
    const name = 'YouTube Music Account';
    _accountName = name;
    final prefs = await SharedPreferences.getInstance();
    if (_disposed || gen != _sessionGeneration) return false;
    await prefs.setString(_accountNamePrefKey, name);
    await prefs.remove(_accountAvatarPrefKey);
    await prefs.remove(_dataSyncIdPrefKey);

    _notifyLoginState(true);

    // Eagerly bootstrap session state in the background so dataSyncId is ready
    // before the first playSong call. Run in unawaited block so saveSession
    // returns immediately to the login UI without hanging for up to 45s.
    unawaited(() async {
      try {
        await _warmSession();
      } catch (e) {
        debugPrint('[YTM_ACCOUNT] Session warming failed (non-fatal): $e');
      }
      if (_disposed || gen != _sessionGeneration) return;
      // If _warmSession didn't harvest a dataSyncId (e.g. home browse returned
      // an unexpected shape), do an explicit lightweight bootstrap fetch.
      if (_dataSyncId == null || _dataSyncId!.isEmpty) {
        debugPrint(
            '[YTM_ACCOUNT] dataSyncId not yet available after warm, bootstrapping...');
        await _bootstrapDataSyncId();
      }
      if (_dataSyncId != null && _dataSyncId!.isNotEmpty) {
        debugPrint('[YTM_ACCOUNT] dataSyncId ready after login');
      } else {
        debugPrint('[YTM_ACCOUNT] dataSyncId still null after bootstrap — '
            'Tier-1 will resolve as a guest until populated');
      }
    }());

    return true;
  }

  /// Adopts a freshly-completed Google TV OAuth device-flow session and
  Future<void> adoptOAuthSession() async {
    final gen = ++_sessionGeneration;
    final oauth = YtmOAuthService.shared;
    await oauth.init();
    if (!await oauth.ensureFresh()) return;
    if (_disposed || gen != _sessionGeneration) return;
    _cookies = null;
    _clearAccountScopedCaches();
    _oauthAccessToken = oauth.accessToken;
    _accountName = 'Google TV';
    _accountAvatar = null;
    final prefs = await SharedPreferences.getInstance();
    if (_disposed || gen != _sessionGeneration) return;
    await prefs.setString(_accountNamePrefKey, _accountName!);
    await prefs.remove(_accountAvatarPrefKey);
    await prefs.remove(_dataSyncIdPrefKey);
    _ytmService?.resetBlockStateForSessionChange();
    _notifyLoginState(isLoggedIn);
    // Warm session state (visitorData) off the critical path.
    unawaited(() async {
      try {
        if (_disposed || gen != _sessionGeneration) return;
        await _warmSession();
      } catch (e, st) {
        ErrorLogger.log('Failed to warm YTM session',
            error: e, stackTrace: st, category: 'YTM_ACCOUNT');
      }
    }());
  }

  Future<void> logout() async {
    _sessionGeneration++;
    _cookies = null;
    _oauthAccessToken = null;
    _accountName = null;
    _accountAvatar = null;
    // Account-scoped browse and stream caches: must not leak into the next
    // account's library fetch or playback after a switch.
    _clearAccountScopedCaches();
    await _deleteStoredCookies();
    try {
      await YtmOAuthService.shared.signOut();
    } catch (e, st) {
      ErrorLogger.log('Failed to sign out YtmOAuthService',
          error: e, stackTrace: st, category: 'YTM_ACCOUNT');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accountNamePrefKey);
    await prefs.remove(_accountAvatarPrefKey);
    await prefs.remove(_dataSyncIdPrefKey);
    loginState.value = false;

    // The WebView jar first: the native store re-reads it whenever its own prefs
    // are empty, so clearing native before the jar leaves a window (and, if the
    // jar survives, a cold start) in which the session comes straight back.
    try {
      await _deleteSessionWebViewCookies();
    } catch (e, st) {
      ErrorLogger.log('Failed to delete WebView session cookies',
          error: e, stackTrace: st, category: 'YTM_ACCOUNT');
    }
    try {
      final ytmService = _ytmService;
      if (ytmService != null) {
        // Marks the native store signed out, expires the tracked cookie names in
        // CookieManager, and drops the account-bound poToken + dataSyncId. Plain
        // `syncCookies('')` does none of the last three.
        await ytmService.clearNativeSession();
        await ytmService.syncCookies('');
        await ytmService.invalidatePoToken();
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to clear native YTM cookies/poToken',
          error: e, stackTrace: st, category: 'YTM_ACCOUNT');
    }
  }

  /// Cookie scopes owned by the YTM sign-in flow, as `(url, domain)` pairs.
  static const List<(String, String?)> _sessionCookieScopes = [
    ('https://youtube.com', '.youtube.com'),
    ('https://youtube.com', null),
    ('https://www.youtube.com', null),
    ('https://music.youtube.com', null),
    ('https://m.youtube.com', null),
    ('https://accounts.youtube.com', null),
    ('https://google.com', '.google.com'),
    ('https://google.com', null),
    ('https://accounts.google.com', null),
    ('https://myaccount.google.com', null),
  ];

  /// Deletes only YTM/Google session cookies from the WebView cookie store.
  /// Public so the login sheet's manual "clear cookies" action stays scoped.
  Future<void> clearSessionWebViewCookies() => _deleteSessionWebViewCookies();

  Future<void> _deleteSessionWebViewCookies() async {
    var deletedAny = false;
    try {
      final cookieManager = CookieManager.instance();
      for (final (url, domain) in _sessionCookieScopes) {
        try {
          await cookieManager.deleteCookies(
            url: WebUri(url),
            domain: domain ?? '',
            path: '/',
          );
          deletedAny = true;
        } catch (e, st) {
          // One bad scope must not abandon the rest.
          ErrorLogger.log('Failed to delete cookie for scope',
              error: e, stackTrace: st, category: 'YTM_ACCOUNT');
        }
      }
    } catch (e, st) {
      ErrorLogger.log('Failed deleting scoped WebView cookies',
          error: e, stackTrace: st, category: 'YTM_ACCOUNT');
    }
    if (deletedAny) return;
    // Scoped deletion unsupported on this platform — fall back to a full wipe
    // rather than leaving session cookies behind.
    try {
      await CookieManager.instance().deleteAllCookies();
    } catch (e, st) {
      ErrorLogger.log('Failed to delete all WebView cookies',
          error: e, stackTrace: st, category: 'YTM_ACCOUNT');
    }
  }

  Future<void> _warmSession() async {
    try {
      final headers = _buildHeaders();
      final body = jsonEncode({
        'context': _buildClientContext('WEB_REMIX'),
        'browseId': 'FEmusic_home',
      });

      final res = await _postWithRetry(
        Uri.parse('$_innertubeBrowseUrl&key=$_apiKey'),
        headers: headers,
        body: body,
      );

      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        if (_isUnauthenticatedResponse(json)) {
          debugPrint(
              '[YTM_ACCOUNT] Warmed session returned unauthenticated — keeping session, notifying expiry check');
          _ytmService?.notifyAuthExpired();
          return;
        }
        try {
          _harvestSessionState(json);
        } catch (e, st) {
          ErrorLogger.log('Failed to harvest YTM session state',
              error: e, stackTrace: st, category: 'YTM_ACCOUNT');
        }
        // Set-Cookie is now ingested for every 2xx in _postWithRetry, so this
        // path no longer needs its own copy.
        debugPrint('[YTM_ACCOUNT] Session warmed successfully');
      }
    } catch (e) {
      debugPrint('[YTM_ACCOUNT] Session warming error (non-fatal): $e');
    }
  }

  static List<String> splitSetCookies(String header) =>
      YtmCookieCodec.splitSetCookies(header);

  static String mergeSetCookieInto(String current, String setCookieHeader) =>
      YtmCookieCodec.mergeSetCookieInto(current, setCookieHeader);

  void _ingestSetCookies(String setCookieHeader) {
    final current = _cookies ?? '';
    final merged = mergeSetCookieInto(current, setCookieHeader);
    if (merged.isEmpty || merged == current) return;

    _cookies = merged;
    // Persist via the secure-storage path — never a plaintext prefs copy.
    unawaited(_persistCookies(merged));
    // Keep the native cookie store (used by the extractor) in sync with the
    // refreshed jar so the two layers never drift apart.
    final ytm = _ytmService;
    if (ytm != null) {
      unawaited(ytm.syncCookies(merged));
    }
  }

  /// Hydrates cookie jar from native CookieManager only when no OAuth session
  /// or in-memory cookie jar is active, so background/native cookies never
  /// overwrite an OAuth session or rotated session cookies.
  Future<void> _maybeHydrateNativeCookies() async {
    if (isOAuthSession || (_cookies != null && _cookies!.isNotEmpty)) return;
    try {
      final rawNative = await getNativeCookiesFromDomains();
      final nativeCookies =
          rawNative == null ? null : scopeCookiesForYouTube(rawNative);
      if (nativeCookies != null &&
          nativeCookies.isNotEmpty &&
          looksLikeSignedInCookies(nativeCookies) &&
          !isOAuthSession &&
          (_cookies == null || _cookies!.isEmpty)) {
        _cookies = nativeCookies;
        unawaited(_persistCookies(nativeCookies));
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to refresh cookies from native jar',
          error: e, stackTrace: st, category: 'YTM_ACCOUNT');
    }
  }

  /// Builds authenticated Innertube request headers with timestamped SAPISIDHASH, SAPISID3PHASH, or SAPISID1PHASH.

  /// Builds the proper Authorization header for YouTube / Google InnerTube requests.
  /// Supports SAPISID (SAPISIDHASH), __Secure-3PAPISID (SAPISID3PHASH), and __Secure-1PAPISID (SAPISID1PHASH).
  static String? buildAuthorizationHeader(String cookies,
      {String origin = 'https://music.youtube.com'}) {
    final timestamp =
        (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();

    final sapisid = _extractCookieValue(cookies, 'SAPISID');
    if (sapisid != null && sapisid.isNotEmpty) {
      final toHash = '$timestamp $sapisid $origin';
      final digest = sha1.convert(utf8.encode(toHash)).toString();
      return 'SAPISIDHASH ${timestamp}_$digest';
    }

    final sapisid3p = _extractCookieValue(cookies, '__Secure-3PAPISID');
    if (sapisid3p != null && sapisid3p.isNotEmpty) {
      final toHash = '$timestamp $sapisid3p $origin';
      final digest = sha1.convert(utf8.encode(toHash)).toString();
      return 'SAPISID3PHASH ${timestamp}_$digest';
    }

    final sapisid1p = _extractCookieValue(cookies, '__Secure-1PAPISID');
    if (sapisid1p != null && sapisid1p.isNotEmpty) {
      final toHash = '$timestamp $sapisid1p $origin';
      final digest = sha1.convert(utf8.encode(toHash)).toString();
      return 'SAPISID1PHASH ${timestamp}_$digest';
    }

    return null;
  }

  static String? _extractCookieValue(String cookieString, String key) {
    for (final pair in cookieString.split(';')) {
      final parts = pair.trim().split('=');
      if (parts.length >= 2 && parts[0].trim() == key) {
        return parts.sublist(1).join('=').trim();
      }
    }
    return null;
  }

  static bool looksLikeSignedInCookies(String rawCookies) =>
      YtmCookieCodec.looksLikeSignedInCookies(rawCookies);

  /// Fetches library playlists from YouTube Music.
  Future<List<YtmAccountPlaylist>> fetchAccountPlaylists() async {
    if (!isLoggedIn) {
      throw const YtmException('YTM_AUTH', 'Not signed in to YouTube Music');
    }

    final headers = _buildHeaders();
    final browseIds = [
      'FEmusic_library_playlists',
      'FEmusic_liked_playlists',
      'FEmusic_library_landing',
    ];

    for (final bId in browseIds) {
      try {
        final body = jsonEncode({
          'context': _buildClientContext('WEB_REMIX'),
          'browseId': bId,
        });

        final response = await _postWithRetry(
          Uri.parse('$_innertubeBrowseUrl&key=$_apiKey'),
          headers: headers,
          body: body,
        );

        if (response.statusCode == 200) {
          final json = jsonDecode(response.body) as Map<String, dynamic>;
          if (_isUnauthenticatedResponse(json)) {
            debugPrint(
                '[YTM_ACCOUNT] Unauthenticated response detected on $bId');
            // `_isUnauthenticatedResponse` is a shape heuristic — a library
            // browse that legitimately answers with a bare shell trips it too —
            // and logout() wipes the cookie jar and the WebView. Signing people
            // out on one odd response is the wrong trade, so get a second,
            // independent verdict from the canonical home browse and only tear
            // the session down when that agrees.
            final verdict = await validateSessionDetailed();
            if (verdict == SessionValidationResult.invalid) {
              await logout();
              throw const YtmException('YTM_AUTH', 'Session expired');
            }
            _ytmService?.notifyAuthExpired();
            continue;
          }

          _harvestSessionState(json);
          final playlists = _parseInnertubeAccountPlaylists(json);
          var currentJson = json;
          final seenTokens = <String>{};

          if (playlists.isEmpty) {
            final initToken = _extractContinuationToken(json);
            if (initToken != null &&
                initToken.isNotEmpty &&
                seenTokens.add(initToken)) {
              final contRes = await _postWithRetry(
                Uri.parse('$_innertubeBrowseUrl&key=$_apiKey'),
                headers: headers,
                body: jsonEncode({
                  'context': _buildClientContext('WEB_REMIX'),
                  'continuation': initToken,
                }),
              );
              if (contRes.statusCode == 200) {
                final contJson =
                    jsonDecode(contRes.body) as Map<String, dynamic>;
                _harvestSessionState(contJson);
                final contPlaylists = _parseInnertubeAccountPlaylists(contJson);
                if (contPlaylists.isNotEmpty) {
                  playlists.addAll(contPlaylists);
                  currentJson = contJson;
                }
              }
            }
          }

          if (playlists.isNotEmpty) {
            final seenIds = {for (final p in playlists) p.playlistId};
            var pageCount = 0;
            const maxPages = 10;
            while (pageCount < maxPages) {
              pageCount++;
              final ctoken = _extractContinuationToken(currentJson);
              if (ctoken == null || ctoken.isEmpty || !seenTokens.add(ctoken)) {
                break;
              }
              try {
                final contRes = await _postWithRetry(
                  Uri.parse('$_innertubeBrowseUrl&key=$_apiKey'),
                  headers: headers,
                  body: jsonEncode({
                    'context': _buildClientContext('WEB_REMIX'),
                    'continuation': ctoken,
                  }),
                );
                if (contRes.statusCode != 200) break;
                currentJson = jsonDecode(contRes.body) as Map<String, dynamic>;
                _harvestSessionState(currentJson);
                final more = _parseInnertubeAccountPlaylists(currentJson);
                final added =
                    more.where((p) => seenIds.add(p.playlistId)).toList();
                if (added.isEmpty) break;
                playlists.addAll(added);
              } catch (e) {
                debugPrint(
                    '[YTM_ACCOUNT] Account playlists continuation error on page $pageCount: $e');
                break;
              }
            }
            return playlists;
          }
        }
      } catch (e) {
        if (e is YtmException && e.isAuth) rethrow;
        debugPrint(
            '[YTM_ACCOUNT] Failed fetching account playlists ($bId): $e');
        if (e is YtmException &&
            (e.isBotBlocked || e.isThrottled || e.isIpBlocked)) {
          break;
        }
      }
    }
    return [];
  }

  /// Fetches private Liked Music playlist (VLLM, FEmusic_liked_videos, LM).
  Future<List<YtmTrack>> fetchLikedSongs(
      {int maxTracks = kYtmMaxPlaylistTracks}) {
    if (!isLoggedIn) {
      return Future.error(
        const YtmException('YTM_AUTH', 'Not signed in to YouTube Music'),
      );
    }
    final existing = _likedSongsInFlight;
    if (existing != null) {
      return existing.then((tracks) => tracks.take(maxTracks).toList());
    }
    _isFetchingLikedSongs = true;
    late final Future<List<YtmTrack>> future;
    future = _fetchLikedSongsImpl(maxTracks: maxTracks).whenComplete(() {
      if (identical(_likedSongsInFlight, future)) {
        _likedSongsInFlight = null;
        _isFetchingLikedSongs = false;
      }
    });
    _likedSongsInFlight = future;
    return future;
  }

  /// Fetches details and tracks for any YouTube / YouTube Music playlist by URL or ID.
  Future<YtmPlaylistDetails?> fetchPlaylistDetails(
    String urlOrId, {
    int maxTracks = kYtmMaxPlaylistTracks,
  }) async {
    final rawInput = urlOrId.trim();
    if (rawInput.isEmpty) return null;

    // 1. Extract playlist ID from URL if provided as URL
    String playlistId = rawInput;
    if (playlistId.contains('list=')) {
      final uri = Uri.tryParse(playlistId);
      final listParam = uri?.queryParameters['list'];
      if (listParam != null && listParam.isNotEmpty) {
        playlistId = listParam;
      }
    }

    // Liked songs special handling
    if (playlistId == 'LM' ||
        playlistId == 'VLLM' ||
        playlistId == 'LL' ||
        playlistId == 'FEmusic_liked_videos' ||
        playlistId == 'FEmusic_liked_tracks' ||
        playlistId == 'VLSE') {
      final likedTracks = await fetchLikedSongs(maxTracks: maxTracks);
      return YtmPlaylistDetails(
        id: playlistId,
        title: L10nHolder.current?.likedMusic ?? 'Liked Music',
        author: L10nHolder.current?.ytmAutoPlaylistAuthor ?? 'Auto Playlist',
        artworkUrl: likedTracks.firstOrNull?.artworkUrl,
        tracks: likedTracks,
      );
    }

    await _maybeHydrateNativeCookies();

    final headers = _buildHeaders();
    final cleanRawId =
        playlistId.startsWith('VL') ? playlistId.substring(2) : playlistId;

    // Candidate browse IDs to try:
    // YouTube Music browse API expects 'VL' prefix for most playlists (e.g. VLPL..., VLRDCLAK...)
    final candidateBrowseIds = <String>[
      if (playlistId.startsWith('VL')) playlistId else 'VL$playlistId',
      if (!playlistId.startsWith('VL')) playlistId else playlistId.substring(2),
    ];

    String playlistTitle = 'YouTube Playlist';
    String playlistAuthor = 'YouTube Music';
    String? playlistArtwork;

    for (final bId in candidateBrowseIds) {
      try {
        final body = jsonEncode({
          'context': _buildClientContext('WEB_REMIX'),
          'browseId': bId,
        });

        final response = await _postWithRetry(
          Uri.parse('$_innertubeBrowseUrl&key=$_apiKey'),
          headers: headers,
          body: body,
          baseTimeoutSeconds: 10,
        );

        if (response.statusCode == 200) {
          var json = jsonDecode(response.body) as Map<String, dynamic>;
          if (_isUnauthenticatedResponse(json) && isLoggedIn) {
            debugPrint(
                '[YTM_ACCOUNT] Playlist browse returned unauthenticated on $bId');
            continue;
          }

          _harvestSessionState(json);
          final headerInfo = _extractPlaylistHeaderInfo(json);
          if (headerInfo['title'] != null && headerInfo['title']!.isNotEmpty) {
            playlistTitle = headerInfo['title']!;
          }
          if (headerInfo['author'] != null &&
              headerInfo['author']!.isNotEmpty) {
            playlistAuthor = headerInfo['author']!;
          }
          if (headerInfo['artwork'] != null &&
              headerInfo['artwork']!.isNotEmpty) {
            playlistArtwork = headerInfo['artwork'];
          }

          final tracks = _parsePlaylistTracks(json);
          debugPrint(
              '[YTM_ACCOUNT] Playlist browse $bId parsed ${tracks.length} tracks (title: $playlistTitle)');

          // Check if initial response was a header shell with continuation
          if (tracks.isEmpty) {
            final initToken = _extractPlaylistContinuationToken(json);
            if (initToken != null && initToken.isNotEmpty) {
              final contBody = jsonEncode({
                'context': _buildClientContext('WEB_REMIX'),
                'continuation': initToken,
              });
              final contRes = await _postWithRetry(
                Uri.parse('$_innertubeBrowseUrl&key=$_apiKey'),
                headers: headers,
                body: contBody,
                baseTimeoutSeconds: 10,
              );
              if (contRes.statusCode == 200) {
                final contJson =
                    jsonDecode(contRes.body) as Map<String, dynamic>;
                final contTracks = _parsePlaylistTracks(contJson);
                if (contTracks.isNotEmpty) {
                  tracks.addAll(contTracks);
                  // Continue pagination from the continuation response,
                  // not the header shell (its token is already consumed).
                  json = contJson;
                }
              }
            }
          }

          if (tracks.isNotEmpty) {
            final seenVideoIds = tracks.map((t) => t.videoId).toSet();
            final allTracks = List<YtmTrack>.from(tracks);
            var currentJson = json;

            // Follow continuation pages up to maxTracks. The page cap mirrors
            // fetchLikedSongs so a full 5,000-item playlist is reachable.
            var pageCount = 0;
            const maxPages = 100;
            var consecutiveEmpty = 0;
            while (allTracks.length < maxTracks && pageCount < maxPages) {
              pageCount++;
              final ctoken = _extractPlaylistContinuationToken(currentJson);
              if (ctoken == null || ctoken.isEmpty) break;

              final contBody = jsonEncode({
                'context': _buildClientContext('WEB_REMIX'),
                'continuation': ctoken,
              });

              final contRes = await _postWithRetry(
                Uri.parse('$_innertubeBrowseUrl&key=$_apiKey'),
                headers: headers,
                body: contBody,
                baseTimeoutSeconds: 10,
              );

              if (contRes.statusCode == 200) {
                currentJson = jsonDecode(contRes.body) as Map<String, dynamic>;
                final contTracks = _parsePlaylistTracks(currentJson);
                final newTracks = contTracks
                    .where((t) => seenVideoIds.add(t.videoId))
                    .toList();
                if (newTracks.isEmpty) {
                  consecutiveEmpty++;
                  if (consecutiveEmpty >= 2) break;
                  continue;
                }
                consecutiveEmpty = 0;
                allTracks.addAll(newTracks);
              } else {
                break;
              }
            }

            final uniqueTracks = allTracks;

            playlistArtwork ??= uniqueTracks.firstOrNull?.artworkUrl;

            return YtmPlaylistDetails(
              id: cleanRawId,
              title: playlistTitle,
              author: playlistAuthor,
              artworkUrl: playlistArtwork,
              tracks: uniqueTracks.take(maxTracks).toList(),
            );
          }
        }
      } catch (e) {
        debugPrint('[YTM_ACCOUNT] Failed fetching playlist browse ($bId): $e');
      }
    }

    // 2. Fallback: InnerTube /next endpoint with playlistId
    // Resolves mixes, radios, or playlists whose browse endpoint is unavailable
    try {
      final nextBody = jsonEncode({
        'context': _buildClientContext('WEB_REMIX'),
        'playlistId': cleanRawId,
        'enablePersistentPlaylistPanel': true,
        'isAudioOnly': true,
      });

      final nextRes = await _postWithRetry(
        Uri.parse(
            'https://music.youtube.com/youtubei/v1/next?prettyPrint=false&key=$_apiKey'),
        headers: headers,
        body: nextBody,
        baseTimeoutSeconds: 10,
      );

      if (nextRes.statusCode == 200) {
        final json = jsonDecode(nextRes.body) as Map<String, dynamic>;
        final contents = json['contents'];
        final singleColumn = contents is Map<String, dynamic>
            ? contents['singleColumnMusicWatchNextResultsRenderer']
            : null;
        final playlistNode = singleColumn is Map<String, dynamic>
            ? singleColumn['playlist']
            : null;
        final panel = playlistNode is Map<String, dynamic>
            ? playlistNode['playlistPanelRenderer']
            : null;
        if (panel is Map<String, dynamic>) {
          if (panel['title'] is String &&
              (panel['title'] as String).trim().isNotEmpty) {
            playlistTitle = (panel['title'] as String).trim();
          } else if (panel['title']?['runs'] is List) {
            final t = (panel['title']['runs'] as List)
                .map((r) => r['text']?.toString() ?? '')
                .join()
                .trim();
            if (t.isNotEmpty) playlistTitle = t;
          } else if (panel['title']?['simpleText'] != null) {
            final t = panel['title']['simpleText'].toString().trim();
            if (t.isNotEmpty) playlistTitle = t;
          }
        }
        final headerInfo = _extractPlaylistHeaderInfo(json);
        if (headerInfo['title'] != null &&
            headerInfo['title']!.isNotEmpty &&
            headerInfo['title'] != 'YouTube Playlist' &&
            !headerInfo['title']!.startsWith('Playlist (')) {
          playlistTitle = headerInfo['title']!;
        }
        if (headerInfo['author'] != null && headerInfo['author']!.isNotEmpty) {
          playlistAuthor = headerInfo['author']!;
        }

        final tracks = _parsePlaylistTracks(json);
        if (tracks.isNotEmpty) {
          final seen = <String>{};
          final uniqueTracks =
              tracks.where((t) => seen.add(t.videoId)).take(maxTracks).toList();
          return YtmPlaylistDetails(
            id: cleanRawId,
            title: playlistTitle != 'YouTube Playlist'
                ? playlistTitle
                : 'Playlist ($cleanRawId)',
            author: playlistAuthor,
            artworkUrl: playlistArtwork ?? uniqueTracks.firstOrNull?.artworkUrl,
            tracks: uniqueTracks,
          );
        }
      }
    } catch (e) {
      debugPrint('[YTM_ACCOUNT] Next endpoint failed for $cleanRawId: $e');
    }

    return null;
  }

  /// Convenience method to fetch only tracks for a playlist by URL or ID.
  Future<List<YtmTrack>> fetchPlaylistTracks(
    String urlOrId, {
    int maxTracks = kYtmMaxPlaylistTracks,
  }) async {
    final details = await fetchPlaylistDetails(urlOrId, maxTracks: maxTracks);
    return details?.tracks ?? const [];
  }

  /// Fetches radio / autoplay tracks for a given videoId via the InnerTube /next endpoint.
  Future<List<YtmTrack>> fetchRadioTracks(
    String videoId, {
    int maxTracks = 25,
  }) async {
    if (videoId.isEmpty) return const [];
    try {
      final headers = _buildHeaders();
      final body = jsonEncode({
        'context': _buildClientContext('WEB_REMIX'),
        'videoId': videoId,
        'playlistId': 'RDAMVM$videoId',
        'isAudioOnly': true,
        'enablePersistentPlaylistPanel': true,
      });
      final response = await _postWithRetry(
        Uri.parse(
            'https://music.youtube.com/youtubei/v1/next?prettyPrint=false&key=$_apiKey'),
        headers: headers,
        body: body,
        baseTimeoutSeconds: 10,
      );
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final tracks = _parseInnertubePlaylistTracks(json);
        if (tracks.isNotEmpty) {
          final seen = <String>{};
          final unique = <YtmTrack>[];
          for (final t in tracks) {
            if (t.videoId != videoId && seen.add(t.videoId)) {
              unique.add(t);
              if (unique.length >= maxTracks) break;
            }
          }
          if (unique.isNotEmpty) return unique;
        }
      }
    } catch (e) {
      debugPrint('[YTM_ACCOUNT] fetchRadioTracks error for $videoId: $e');
    }

    // Fallback: try playlist fetch with RDAMVM$videoId
    try {
      final fallbackTracks =
          await fetchPlaylistTracks('RDAMVM$videoId', maxTracks: maxTracks);
      return fallbackTracks.where((t) => t.videoId != videoId).toList();
    } catch (_) {
      return const [];
    }
  }

  /// Fetches personalized recommendations and home feed from YouTube Music (`FEmusic_home`).
  Future<List<YtmTrack>> fetchHomeRecommendations({int maxTracks = 50}) async {
    if (!isLoggedIn) return [];

    await _maybeHydrateNativeCookies();

    final headers = _buildHeaders();

    try {
      final body = jsonEncode({
        'context': _buildClientContext('WEB_REMIX'),
        'browseId': 'FEmusic_home',
      });

      final response = await _postWithRetry(
        Uri.parse('$_innertubeBrowseUrl&key=$_apiKey'),
        headers: headers,
        body: body,
      );

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        if (!_isUnauthenticatedResponse(json)) {
          _harvestSessionState(json);
          final tracks = _parseInnertubePlaylistTracks(json);

          if (tracks.isEmpty) {
            final initToken = _extractContinuationToken(json);
            if (initToken != null && initToken.isNotEmpty) {
              final contBody = jsonEncode({
                'context': _buildClientContext('WEB_REMIX'),
                'continuation': initToken,
              });
              final contRes = await _postWithRetry(
                Uri.parse('$_innertubeBrowseUrl&key=$_apiKey'),
                headers: headers,
                body: contBody,
              );
              if (contRes.statusCode == 200) {
                final contJson =
                    jsonDecode(contRes.body) as Map<String, dynamic>;
                final contTracks = _parseInnertubePlaylistTracks(contJson);
                if (contTracks.isNotEmpty) {
                  tracks.addAll(contTracks);
                }
              }
            }
          }

          if (tracks.isNotEmpty) {
            final seen = <String>{};
            final unique = <YtmTrack>[];
            for (final t in tracks) {
              if (seen.add(t.videoId)) {
                unique.add(t);
              }
            }
            return unique.take(maxTracks).toList();
          }
        }
      }
    } catch (e) {
      debugPrint('[YTM_ACCOUNT] Failed to fetch personalized home feed: $e');
    }
    return [];
  }

  /// Fetches native lyrics from YouTube Music for a given [videoId].
  Future<LyricsResult?> fetchYtmLyrics(String videoId) async {
    if (videoId.isEmpty) return null;
    final headers = _buildHeaders();

    try {
      final nextBody = jsonEncode({
        'context': _buildClientContext('WEB_REMIX'),
        'videoId': videoId,
      });

      final nextRes = await _postWithRetry(
        Uri.parse(
            'https://music.youtube.com/youtubei/v1/next?prettyPrint=false&key=$_apiKey'),
        headers: headers,
        body: nextBody,
        baseTimeoutSeconds: 8,
      );

      if (nextRes.statusCode != 200) return null;
      final nextJson = jsonDecode(nextRes.body) as Map<String, dynamic>;

      String? lyricsBrowseId;
      void findLyricsBrowseId(dynamic node) {
        if (lyricsBrowseId != null) return;
        if (node is Map<String, dynamic>) {
          if (node.containsKey('tabRenderer')) {
            final tab = node['tabRenderer'] as Map<String, dynamic>;
            final title = tab['title'] as String? ?? '';
            final endpoint =
                tab['endpoint']?['browseEndpoint'] as Map<String, dynamic>?;
            final bId = endpoint?['browseId'] as String?;
            if (title.toLowerCase().contains('lyric') ||
                (bId != null && bId.startsWith('MPLYt'))) {
              lyricsBrowseId = bId;
              return;
            }
          }
          for (final val in node.values) {
            findLyricsBrowseId(val);
          }
        } else if (node is List) {
          for (final item in node) {
            findLyricsBrowseId(item);
          }
        }
      }

      findLyricsBrowseId(nextJson);
      final id = lyricsBrowseId;
      if (id == null || !id.startsWith('MPLYt')) return null;

      final browseBody = jsonEncode({
        'context': _buildClientContext('WEB_REMIX'),
        'browseId': lyricsBrowseId,
      });

      final browseRes = await _postWithRetry(
        Uri.parse('$_innertubeBrowseUrl&key=$_apiKey'),
        headers: headers,
        body: browseBody,
        baseTimeoutSeconds: 8,
      );

      if (browseRes.statusCode != 200) return null;
      final browseJson = jsonDecode(browseRes.body) as Map<String, dynamic>;

      final List<LyricsLine> lines = [];
      void parseLyrics(dynamic node) {
        if (node is Map<String, dynamic>) {
          if (node.containsKey('musicTimedLyricsRenderer')) {
            final timedShelf =
                node['musicTimedLyricsRenderer'] as Map<String, dynamic>;
            final dataList = timedShelf['timedLyricsData'] as List<dynamic>?;
            if (dataList != null && dataList.isNotEmpty) {
              for (final item in dataList) {
                if (item is Map<String, dynamic>) {
                  String text = '';
                  final lyricLine = item['lyricLine'];
                  if (lyricLine is String) {
                    text = lyricLine;
                  } else if (lyricLine is Map &&
                      lyricLine.containsKey('runs')) {
                    final runs = lyricLine['runs'] as List<dynamic>;
                    text = runs.map((r) => r['text'] as String? ?? '').join();
                  }
                  final cueRange = item['cueRange'] as Map<String, dynamic>?;
                  final startMs = int.tryParse(
                          cueRange?['startTimeMilliseconds']?.toString() ??
                              '0') ??
                      0;
                  lines.add(LyricsLine(
                    timestamp: Duration(milliseconds: startMs),
                    text: text.trim(),
                    source: LyricsSource.ytmusic,
                  ));
                }
              }
              if (lines.isNotEmpty) return;
            }
          }

          if (node.containsKey('musicDescriptionShelfRenderer')) {
            final shelf =
                node['musicDescriptionShelfRenderer'] as Map<String, dynamic>;
            final desc = shelf['description'];
            String plainText = '';
            if (desc is Map && desc.containsKey('runs')) {
              final runs = desc['runs'] as List<dynamic>;
              plainText = runs.map((r) => r['text'] as String? ?? '').join();
            } else if (desc is String) {
              plainText = desc;
            }
            if (plainText.isNotEmpty) {
              lines.addAll(LrcParser.parsePlainText(plainText,
                  source: LyricsSource.ytmusic));
            }
            return;
          }
          for (final val in node.values) {
            parseLyrics(val);
          }
        } else if (node is List) {
          for (final item in node) {
            parseLyrics(item);
          }
        }
      }

      parseLyrics(browseJson);
      if (lines.isNotEmpty) {
        return LyricsResult(lines: lines, source: LyricsSource.ytmusic);
      }
    } catch (e) {
      debugPrint('[YTM_LYRICS] Error fetching YTM lyrics: $e');
    }
    return null;
  }

  /// Resolves an audio stream using multi-client priority fallback:
  Future<String?> _mintPlayerPoToken(String videoId) async {
    final ytm = _ytmService;
    if (ytm == null) return null;
    try {
      return await ytm
          .getPlayerPoToken(videoId)
          .timeout(const Duration(seconds: 4));
    } catch (e, st) {
      ErrorLogger.log('Failed to mint content-bound player poToken',
          error: e, stackTrace: st, category: 'YTM_ACCOUNT');
      return null;
    }
  }

  /// [guestClientsEnabled] false restricts the chain to the clients that accept
  /// the signed-in session (WEB_REMIX), skipping the guest client sweep. The
  /// guest sweep duplicates the native extractor request for request and cannot
  /// decipher a ciphered format, so the player passes `false` when it already
  /// knows the pass is a guest one and the native chain is running alongside.
  /// Defaults to true: the age-gate rescue and the alternate-stream search must
  /// keep walking the full chain.
  Future<YtmStream?> resolvePlayerStream(String videoId,
      {String quality = 'high', bool guestClientsEnabled = true}) async {
    try {
      return await _resolvePlayerStreamInternal(videoId,
              quality: quality, guestClientsEnabled: guestClientsEnabled)
          .timeout(const Duration(seconds: 50));
    } on TimeoutException {
      debugPrint(
          '[YTM_ACCOUNT] Global stream resolution timed out after 50s for $videoId');
      return null;
    }
  }

  /// Searches for a map containing [key] in the InnerTube JSON tree.
  Map<String, dynamic>? _findShelfNode(dynamic node, String key,
      [int depth = 0]) {
    if (depth > 25 || node == null) return null;
    if (node is Map<String, dynamic>) {
      if (node.containsKey(key) && node[key] is Map<String, dynamic>) {
        return node[key] as Map<String, dynamic>;
      }
      for (final val in node.values) {
        final found = _findShelfNode(val, key, depth + 1);
        if (found != null) return found;
      }
    } else if (node is List) {
      for (final item in node) {
        final found = _findShelfNode(item, key, depth + 1);
        if (found != null) return found;
      }
    }
    return null;
  }

  /// Extracts the continuation token strictly from a playlist shelf or continuation.
  /// Never extracts from Suggestions or unrelated shelves.
  String? _extractPlaylistContinuationToken(Map<String, dynamic> root) {
    // 1. Continuation response: continuationContents.musicPlaylistShelfContinuation or musicShelfContinuation
    final contContents = root['continuationContents'] as Map<String, dynamic>?;
    final playlistCont = contContents?['musicPlaylistShelfContinuation']
            as Map<String, dynamic>? ??
        contContents?['musicShelfContinuation'] as Map<String, dynamic>? ??
        _findShelfNode(root, 'musicPlaylistShelfContinuation') ??
        _findShelfNode(root, 'musicShelfContinuation');
    if (playlistCont != null) {
      return _extractTokenFromShelfContinuations(playlistCont);
    }

    // 2. Modern InnerTube continuation response: onResponseReceivedActions[].appendContinuationItemsAction.continuationItems[]
    final actions = root['onResponseReceivedActions'];
    if (actions is List) {
      for (final action in actions) {
        if (action is Map<String, dynamic>) {
          final append =
              action['appendContinuationItemsAction'] as Map<String, dynamic>?;
          final items = append?['continuationItems'];
          if (items is List) {
            final token = _extractTokenFromItems(items);
            if (token != null) return token;
          }
        }
      }
    }

    // 3. Initial browse response: musicPlaylistShelfRenderer or musicShelfRenderer
    final playlistShelf = _findShelfNode(root, 'musicPlaylistShelfRenderer') ??
        _findShelfNode(root, 'musicShelfRenderer');
    if (playlistShelf != null) {
      return _extractTokenFromShelfContinuations(playlistShelf);
    }

    return null;
  }

  String? _extractTokenFromItems(List<dynamic> items) {
    for (var i = items.length - 1; i >= 0; i--) {
      final item = items[i];
      if (item is! Map<String, dynamic>) continue;
      final contItem = item['continuationItemRenderer'];
      if (contItem is Map<String, dynamic>) {
        final contEndpoint = contItem['continuationEndpoint'];
        if (contEndpoint is Map<String, dynamic>) {
          final token =
              contEndpoint['continuationCommand']?['token'] as String?;
          if (token != null && token.isNotEmpty) return token;
        }
        final contCmd = contItem['continuationCommand'];
        if (contCmd is Map<String, dynamic>) {
          final token = contCmd['token'] as String?;
          if (token != null && token.isNotEmpty) return token;
        }
      }
    }
    return null;
  }

  String? _extractTokenFromShelfContinuations(Map<String, dynamic> shelf) {
    final continuations = shelf['continuations'];
    if (continuations is List && continuations.isNotEmpty) {
      for (final c in continuations) {
        if (c is Map<String, dynamic>) {
          final nextData = c['nextContinuationData'];
          if (nextData is Map<String, dynamic>) {
            final token = nextData['continuation'] as String?;
            if (token != null && token.isNotEmpty) return token;
          }
          final contEndpoint = c['continuationEndpoint'];
          if (contEndpoint is Map<String, dynamic>) {
            final token =
                contEndpoint['continuationCommand']?['token'] as String?;
            if (token != null && token.isNotEmpty) return token;
          }
          final contCmd = c['continuationCommand'];
          if (contCmd is Map<String, dynamic>) {
            final token = contCmd['token'] as String?;
            if (token != null && token.isNotEmpty) return token;
          }
        }
      }
    }
    // Modern InnerTube places continuationItemRenderer inside shelf['contents'].
    final contents = shelf['contents'];
    if (contents is List && contents.isNotEmpty) {
      return _extractTokenFromItems(contents);
    }
    return null;
  }

  /// Parses tracks strictly belonging to a playlist.
  /// Ignores "Suggestions", "Related", and carousels so playlists only contain
  /// their actual tracks.
  List<YtmTrack> _parsePlaylistTracks(Map<String, dynamic> root) {
    // 1. Check for continuation response: musicPlaylistShelfContinuation or musicShelfContinuation
    final contContents = root['continuationContents'] as Map<String, dynamic>?;
    final playlistCont = contContents?['musicPlaylistShelfContinuation']
            as Map<String, dynamic>? ??
        contContents?['musicShelfContinuation'] as Map<String, dynamic>? ??
        _findShelfNode(root, 'musicPlaylistShelfContinuation') ??
        _findShelfNode(root, 'musicShelfContinuation');
    if (playlistCont != null) {
      final contents = playlistCont['contents'];
      if (contents is List) {
        return _parseTrackItems(contents);
      }
    }

    // 2. Check for modern InnerTube continuation response: onResponseReceivedActions
    final actions = root['onResponseReceivedActions'];
    if (actions is List) {
      final tracks = <YtmTrack>[];
      for (final action in actions) {
        if (action is Map<String, dynamic>) {
          final append =
              action['appendContinuationItemsAction'] as Map<String, dynamic>?;
          final items = append?['continuationItems'];
          if (items is List) {
            tracks.addAll(_parseTrackItems(items));
          }
        }
      }
      if (tracks.isNotEmpty) return tracks;
    }

    // 3. Check for initial browse response: musicPlaylistShelfRenderer or musicShelfRenderer
    final playlistShelf = _findShelfNode(root, 'musicPlaylistShelfRenderer') ??
        _findShelfNode(root, 'musicShelfRenderer');
    if (playlistShelf != null) {
      final contents = playlistShelf['contents'];
      if (contents is List) {
        return _parseTrackItems(contents);
      }
    }

    // 4. Fallback: For Next endpoint (playlistPanelVideoRenderer) or generic browse,
    // parse while strictly ignoring Suggestions and card carousels.
    return _parseInnertubePlaylistTracks(root, ignoreSuggestions: true);
  }

  List<YtmTrack> _parseTrackItems(List<dynamic> items) {
    final tracks = <YtmTrack>[];
    for (final item in items) {
      if (item is Map<String, dynamic>) {
        final renderer =
            item['musicResponsiveListItemRenderer'] as Map<String, dynamic>?;
        if (renderer != null) {
          final track = _parseListItemRenderer(renderer);
          if (track != null) tracks.add(track);
        }
      }
    }
    return tracks;
  }

  /// Reads the account `datasyncId` from `responseContext.mainAppWebResponseContext.datasyncId`
  /// with fallbacks to `responseContext.datasyncId` or root `json['datasyncId']`.
  /// This is the raw content-binding for the account poToken (kept verbatim, incl. trailing `||`).
  String? _extractDataSyncId(Map<String, dynamic> json) {
    final rc = json['responseContext'];
    final mainApp =
        rc is Map<String, dynamic> ? rc['mainAppWebResponseContext'] : null;
    final id =
        (mainApp is Map<String, dynamic> ? mainApp['datasyncId'] : null) ??
            (rc is Map<String, dynamic> ? rc['datasyncId'] : null) ??
            json['datasyncId'];
    if (id is String && id.isNotEmpty) return id;
    return null;
  }

  /// Opportunistically harvests session state (datasyncId, visitorData) from an authenticated
  /// Innertube response. Persists a new datasyncId and seeds it into the native PoTokenManager so
  /// the account-bound token re-mints against the current account.
  void _harvestSessionState(Map<String, dynamic> json) {
    final dsid = _extractDataSyncId(json);
    if (dsid != null && dsid != _dataSyncId) {
      _dataSyncId = dsid;
      _sessionHarvestDebounce?.cancel();
      _sessionHarvestDebounce = null;
      // FIX-C03: unawaited SharedPreferences write with catchError to prevent unhandled async errors
      unawaited(SharedPreferences.getInstance().then((p) {
        p.setString(_dataSyncIdPrefKey, dsid);
      }).catchError((e) {
        debugPrint('[YTM_ACCOUNT] Failed to persist dataSyncId: $e');
      }));
      _ytmService?.setDataSyncId(dsid);
    }
    final rc = json['responseContext'];
    if (rc is Map<String, dynamic>) {
      final vd = rc['visitorData'];
      if (vd is String && vd.isNotEmpty) {
        _sessionVisitorData = vd;
      }
    }
    final accountHeader = _findShelfNode(json, 'activeAccountHeaderRenderer');
    if (accountHeader != null) {
      String? harvestedName;
      final nameNode = accountHeader['accountName'];
      if (nameNode is String && nameNode.trim().isNotEmpty) {
        harvestedName = nameNode.trim();
      } else if (nameNode is Map<String, dynamic>) {
        final runs = nameNode['runs'];
        if (runs is List && runs.isNotEmpty) {
          final joined =
              runs.map((r) => r['text']?.toString() ?? '').join().trim();
          if (joined.isNotEmpty) harvestedName = joined;
        } else if (nameNode['simpleText'] is String) {
          final text = (nameNode['simpleText'] as String).trim();
          if (text.isNotEmpty) harvestedName = text;
        }
      }
      if (harvestedName != null && harvestedName != _accountName) {
        _accountName = harvestedName;
        unawaited(SharedPreferences.getInstance().then((p) {
          p.setString(_accountNamePrefKey, harvestedName!);
        }).catchError((e) {
          debugPrint('[YTM_ACCOUNT] Failed to persist accountName: $e');
        }));
      }

      final thumbs = accountHeader['accountPhoto']?['thumbnails'];
      if (thumbs is List && thumbs.isNotEmpty) {
        final last = thumbs.last;
        final avatarUrl = last is Map ? last['url'] as String? : null;
        if (avatarUrl != null &&
            avatarUrl.isNotEmpty &&
            avatarUrl != _accountAvatar) {
          _accountAvatar = avatarUrl;
          unawaited(SharedPreferences.getInstance().then((p) {
            p.setString(_accountAvatarPrefKey, avatarUrl);
          }).catchError((e) {
            debugPrint('[YTM_ACCOUNT] Failed to persist accountAvatar: $e');
          }));
        }
      }
    }
  }

  /// Public, throttled trigger for [_bootstrapDataSyncId].
  Future<void> ensureDataSyncId() async {
    if (!isLoggedIn || isOAuthSession) return;
    final existing = _dataSyncId;
    if (existing != null && existing.isNotEmpty) return;
    if (_dataSyncBootstrapInFlight) return;
    final now = DateTime.now();
    final last = _lastDataSyncBootstrapAttempt;
    if (last != null && now.difference(last).inSeconds < 60) return;
    _lastDataSyncBootstrapAttempt = now;
    _dataSyncBootstrapInFlight = true;
    try {
      await _bootstrapDataSyncId();
    } finally {
      _dataSyncBootstrapInFlight = false;
    }
  }

  String _accountMenuDiagnostic = '';

  @disposeMethod
  void dispose() {
    _disposed = true;
    _sessionHarvestDebounce?.cancel();
    loginState.dispose();
    try {
      _innertubeClient?.close();
      _innertubeClient = null;
    } catch (e, st) {
      ErrorLogger.log('Failed closing innertube HTTP client',
          error: e, stackTrace: st, category: 'YTM_ACCOUNT');
    }
  }
}
