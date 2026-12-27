part of 'ytm_account_service.dart';

extension _YtmAccountPlayer on YtmAccountService {
  Future<YtmStream?> _resolvePlayerStreamInternal(String videoId,
      {String quality = 'high', bool guestClientsEnabled = true}) async {
    // BotGuard requires a poToken on WEB_REMIX player requests regardless of login.
    // Authenticated → the token must be content-bound to the account's datasyncId, sent WITH
    // the session cookies + SAPISIDHASH. Unauthenticated → a guest token bound to guest visitorData.
    final isAuthenticated =
        isLoggedIn && _cookies != null && _cookies!.isNotEmpty;

    // Without a session and without the guest clients there is no request this
    // chain can make that the native extractor is not already making better (it
    // can decipher). Bail before the warm-ups rather than spend them on a dead
    // chain — this is the guest pass's whole point.
    final boundDsid = _dataSyncId;
    if (!guestClientsEnabled &&
        (!isAuthenticated || boundDsid == null || boundDsid.isEmpty)) {
      debugPrint('[YTM_ACCOUNT] Guest clients disabled and no account-bound '
          'session for $videoId — handing off to the native tier.');
      return null;
    }

    // The session warm-up (a browse round-trip) and the BotGuard warm-up (a
    // local generator spin-up) touch different subsystems, so they are started
    // together and only awaited afterwards: queued back-to-back they put up to
    // 5 s of pure waiting in front of the first /player request on a cold
    // start, which is exactly the budget the cold bucket does not have.
    final sessionWarm = (_dataSyncId == null && isAuthenticated)
        ? _warmSession().timeout(const Duration(seconds: 3), onTimeout: () {})
        : Future<void>.value();
    // Warm the native BotGuard attestation once so both the account-bound and
    // guest minting below have a live generator instead of a cold WebView.
    final tokenReady = () async {
      final ytm = _ytmService;
      if (ytm == null) return;
      try {
        await ytm.ensurePoTokenReady().timeout(const Duration(seconds: 2));
      } catch (e, st) {
        ErrorLogger.log('Failed waiting for poToken readiness',
            error: e, stackTrace: st, category: 'YTM_ACCOUNT');
      }
    }();
    await sessionWarm;
    await tokenReady;

    // Two attestation pairs, kept strictly apart. A poToken is only valid for
    // the identity it was minted against, and the session cookies are only
    // valid alongside the account-bound one — so the authenticated WEB_REMIX
    // request uses (account token, session visitorData, cookies) while every
    // guest client in the chain uses (guest token, guest visitorData, no
    // cookies). Crossing them is what YouTube answers with LOGIN_REQUIRED /
    // "confirm you're not a bot".
    String? accountPoToken;
    String? accountVisitorData;
    bool hadAccountPoToken =
        false; // true only when account-bound token minted successfully
    // Whether this pass may carry the session (cookies + SAPISIDHASH). Only an
    // account-bound poToken earns that; otherwise the pass runs as a clean guest.
    var useSessionAuth = isAuthenticated;

    // Guest pair, needed by every non-WEB_REMIX client in the chain even when
    // signed in — those clients are only reachable as guests. Started right
    // after the generator is ready: it only *reads* PoTokenManager, so it runs
    // alongside the account-bound / content-bound mints instead of queueing
    // behind them.
    String? guestPoToken;
    String? guestVisitorData;
    // Only the guest clients read this pair; with them disabled the whole read
    // (a 2 s-bounded platform round-trip) is dead weight in front of a request
    // that will not be made.
    final guestState = !guestClientsEnabled
        ? Future<void>.value()
        : () async {
            final ytm = _ytmService;
            if (ytm == null) return;
            try {
              final poState = await ytm
                  .getPoTokenState()
                  .timeout(const Duration(seconds: 2));
              guestPoToken = poState?['streamingPoToken'] as String?;
              guestVisitorData = poState?['visitorData'] as String?;
            } catch (e, st) {
              ErrorLogger.log('Failed reading guest poToken state',
                  error: e, stackTrace: st, category: 'YTM_ACCOUNT');
            }
          }();

    Future<Map<String, dynamic>?>? accountMint;
    // Web-shaped clients send the token as `serviceIntegrityDimensions`, which
    // must be bound to the *video*; the visitor-bound streaming token makes
    // YouTube answer UNPLAYABLE "Video unavailable" even though a token is
    // attached. Mint the content-bound one up front (null when unavailable, in
    // which case the request goes out without a token rather than the wrong one).
    Future<String?>? playerMint;

    if (isAuthenticated) {
      // dataSyncId guard: if we still don't have a dataSyncId (e.g. first play
      // immediately after login before _warmSession completed) we cannot mint an
      // account-bound token. A guest poToken paired with session cookies is a
      // poisoned combination that YouTube rejects for every client, causing the
      // full LOGIN_REQUIRED cascade — but the remedy is to drop the *cookies*,
      // not to drop Tier-1. Returning null here handed every signed-in
      // resolution to Tier-2, so Tier-1 was effectively off while logged in.
      final dsid = _dataSyncId;
      if (dsid == null || dsid.isEmpty) {
        debugPrint('[YTM_ACCOUNT] dataSyncId not yet available for $videoId — '
            'running Tier-1 as a guest pass (no session cookies).');
        useSessionAuth = false;
      } else {
        final ytm = _ytmService;
        if (ytm != null) {
          accountMint = () async {
            final account = await ytm
                .getAccountPoToken(dsid)
                .timeout(const Duration(seconds: 2));
            return account;
          }();
        }
      }
    }
    if (guestClientsEnabled) {
      playerMint = _mintPlayerPoToken(videoId);
    }

    if (accountMint != null) {
      try {
        final account = await accountMint;
        accountPoToken = account?['poToken'] as String?;
        final vd = account?['visitorData'] as String?;
        accountVisitorData =
            _sessionVisitorData ?? (vd != null && vd.isNotEmpty ? vd : null);
        if (accountPoToken != null && accountPoToken.isNotEmpty) {
          hadAccountPoToken = true;
        }
      } catch (e) {
        debugPrint('[YTM_ACCOUNT] Account poToken minting failed: $e');
      }
      // Account-bound minting failed (e.g. BotGuard not ready yet): fall back
      // to a guest pass rather than sending a guest token with session
      // cookies. Both the token and the visitorData must be the guest ones,
      // so drop what the account attempt left behind.
      if (!hadAccountPoToken) {
        // With the guest clients disabled there is nothing to demote *to*: the
        // session-bearing client needs the token that just failed to mint.
        if (!guestClientsEnabled) {
          debugPrint(
              '[YTM_ACCOUNT] Account-bound poToken unavailable for $videoId and '
              'guest clients are disabled — handing off to the native tier.');
          return null;
        }
        debugPrint(
            '[YTM_ACCOUNT] Account-bound poToken unavailable for $videoId — '
            'running Tier-1 as a guest pass (no session cookies).');
        useSessionAuth = false;
        accountPoToken = null;
        accountVisitorData = null;
      }
    }

    String? playerPoToken;
    if (guestClientsEnabled) {
      // Always mint the content-bound guest token when guest fallback clients
      // are enabled so TVHTML5/WEB_EMBEDDED/MWEB stay attested even when
      // WEB_REMIX ran signed-in first and returned ciphered formats.
      playerMint ??= _mintPlayerPoToken(videoId);
      playerPoToken = await playerMint;
    }
    await guestState;

    final rawChain = useSessionAuth
        ? [
            'WEB_REMIX', // the only client that carries the session
            'ANDROID_VR', // guest fallbacks from here down
            'ANDROID_MUSIC',
            'IOS_MUSIC',
            'TVHTML5_SIMPLY_EMBEDDED_PLAYER',
            'WEB_EMBEDDED_PLAYER',
            'MWEB',
            'ANDROID_CREATOR',
            'ANDROID_TESTSUITE',
          ]
        : [
            'ANDROID_VR',
            'TVHTML5_SIMPLY_EMBEDDED_PLAYER',
            'WEB_REMIX',
            'WEB_EMBEDDED_PLAYER',
            'MWEB',
            'ANDROID_MUSIC',
            'IOS_MUSIC',
            'ANDROID_CREATOR',
            'ANDROID_TESTSUITE',
          ];

    // A guest-restricted pass keeps only the session-bearing client: every
    // other entry is a request the native extractor is already making, and a
    // ciphered answer from them cannot be used here anyway.
    final allowedChain = guestClientsEnabled
        ? rawChain
        : rawChain.where((c) => c == 'WEB_REMIX').toList();

    final clientChain = [
      ...allowedChain.where((c) => !_isSabrDemoted(c)),
      ...allowedChain.where(_isSabrDemoted),
    ];

    // Track consecutive IP-level blocks to short-circuit early (like the
    // native InnertubeClient chain). When 2+ clients return LOGIN_REQUIRED or
    // UNPLAYABLE the IP is flagged — every remaining client will too.
    var consecutiveBlockSignals = 0;

    for (final client in clientChain) {
      try {
        final isWeb = client == 'WEB_REMIX' ||
            client == 'WEB_EMBEDDED_PLAYER' ||
            client == 'MWEB' ||
            client == 'TVHTML5_SIMPLY_EMBEDDED_PLAYER';
        // Only WEB_REMIX may carry the signed-in session. The other web-shaped
        // clients earn their place in this chain precisely by resolving *logged
        // out* on a flagged IP; authenticating them is an auth-context mismatch
        // that YouTube answers with LOGIN_REQUIRED / "confirm you're not a
        // bot". That is what disabled the working fallbacks the moment the user
        // signed in, and it fed the bot-block short-circuit below.
        final acceptsSessionAuth = useSessionAuth && client == 'WEB_REMIX';
        // The token must be bound to the identity the request is made under:
        // datasyncId for the authenticated pass, the videoId for a guest web
        // pass (serviceIntegrityDimensions), visitorData for a guest media URL.
        final poToken = acceptsSessionAuth
            ? accountPoToken
            : (isWeb ? playerPoToken : guestPoToken);
        final visitorData =
            acceptsSessionAuth ? accountVisitorData : guestVisitorData;
        // Diagnostics: the bot-gate log below reports whether a token was
        // actually attached, so "WEB_REMIX bot challenge" is immediately
        // attributable to missing attestation vs rejected attestation.
        final hadPoToken = poToken != null && poToken.isNotEmpty;
        final endpointHost = (client == 'ANDROID_MUSIC' ||
                client == 'IOS_MUSIC' ||
                client == 'WEB_REMIX')
            ? 'https://music.youtube.com'
            : (client == 'MWEB'
                ? 'https://m.youtube.com'
                : 'https://www.youtube.com');

        final headers = <String, String>{
          'Content-Type': 'application/json',
          'X-Goog-Api-Key': _apiKey,
          'x-youtube-client-name':
              YtmAccountService._clientNameIds[client] ?? '67',
          'x-youtube-client-version': _versionResolver.clientVersionFor(client),
          'User-Agent': client == 'ANDROID_MUSIC'
              ? 'com.google.android.apps.youtube.music/${_versionResolver.androidMusicVersion} (Linux; U; Android 14; en_US) gzip'
              : (client == 'IOS_MUSIC'
                  ? 'com.google.ios.youtubemusic/${_versionResolver.iosMusicVersion} (iPhone15,3; U; CPU iOS 18_0 like Mac OS X; en_US)'
                  : (client == 'ANDROID_VR'
                      ? 'com.google.android.apps.youtube.vr.oculus/${_versionResolver.androidVrVersion} (Linux; U; Android 12; en_US; Quest 2) gzip'
                      : (client == 'ANDROID_CREATOR'
                          ? 'com.google.android.apps.youtube.creator/${_versionResolver.androidCreatorVersion} (Linux; U; Android 13; en_US) gzip'
                          : (client == 'TVHTML5_SIMPLY_EMBEDDED_PLAYER'
                              ? 'Mozilla/5.0 (SMART-TV; Linux; Tizen 6.0) AppleWebKit/537.36 (KHTML, like Gecko) SamsungBrowser/4.0 Chrome/76.0.3809.146 TV Safari/537.36'
                              : (client == 'ANDROID_TESTSUITE'
                                  ? 'com.google.android.youtube/1.9 (Linux; U; Android 9; gzip)'
                                  : (client == 'MWEB'
                                      ? 'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36'
                                      : 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36')))))),
        };

        if (visitorData != null && visitorData.isNotEmpty) {
          headers['X-Goog-Visitor-Id'] = visitorData;
        }

        if (isWeb) {
          final origin = endpointHost;
          headers['Origin'] = origin;
          headers['Referer'] = '$origin/';
          headers['X-Origin'] = origin;
          headers['x-origin'] = origin;
          if (acceptsSessionAuth && _cookies != null && _cookies!.isNotEmpty) {
            headers['x-goog-authuser'] = '0';
            headers['Cookie'] = _cookies!;
            final authHeader = YtmAccountService.buildAuthorizationHeader(
                _cookies!,
                origin: origin);
            if (authHeader != null) {
              headers['Authorization'] = authHeader;
            }
          }
        } else {
          headers['X-Origin'] = endpointHost;
          // Keep mobile clients guest-only: attaching WEB session cookies to
          // ANDROID_MUSIC/IOS_MUSIC poisons the fallback that works logged-out
          // (YouTube returns LOGIN_REQUIRED for mismatched auth on these
          // endpoints). Authenticated playback is covered by WEB_REMIX above;
          // mobile clients stay as the guest fallback when login breaks it.
        }

        final clientContext = _buildClientContext(client, videoId);
        if (visitorData != null &&
            visitorData.isNotEmpty &&
            clientContext.containsKey('client') &&
            clientContext['client'] is Map) {
          (clientContext['client'] as Map)['visitorData'] = visitorData;
        }

        final isEmbedClient = client == 'TVHTML5_SIMPLY_EMBEDDED_PLAYER' ||
            client == 'WEB_EMBEDDED_PLAYER';
        final body = jsonEncode({
          'context': clientContext,
          'videoId': videoId,
          'racyCheckOk': true,
          'contentCheckOk': true,
          // TVHTML5 and WEB_EMBEDDED require thirdParty at the root body level
          // (in addition to context.thirdParty set by _buildClientContext).
          // Without this root-level field the server returns ERROR with no streamingData.
          if (isEmbedClient)
            'thirdParty': {
              'embedUrl': 'https://www.youtube.com/watch?v=$videoId'
            },
          // Web clients attest via root-level serviceIntegrityDimensions;
          // mobile clients read playbackContext.contentPlaybackContext.poToken.
          // Sending both keeps every client in the chain covered.
          if (isWeb && poToken != null && poToken.isNotEmpty)
            'serviceIntegrityDimensions': {'poToken': poToken},
          'playbackContext': {
            'contentPlaybackContext': {
              'html5Preference': 'HTML5_PREF_WANTS',
              if (_versionResolver.sts > 0)
                'signatureTimestamp': _versionResolver.sts,
              if (poToken != null && poToken.isNotEmpty) 'poToken': poToken,
            },
          },
        });

        final response = await _postWithRetry(
          Uri.parse(
              '$endpointHost/youtubei/v1/player?prettyPrint=false&key=$_apiKey'),
          headers: headers,
          body: body,
          baseTimeoutSeconds: 5,
          maxAttempts: 1,
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final playability =
              data['playabilityStatus'] as Map<String, dynamic>?;
          final status = playability?['status'] as String? ?? '';

          if (status == 'LOGIN_REQUIRED' ||
              status == 'UNPLAYABLE' ||
              status.contains('BOT')) {
            final statusReason =
                playability?['reason'] as String? ?? 'no reason';
            debugPrint(
                '[YTM_ACCOUNT] Client $client returned playability $status ($statusReason, poTokenAttached: $hadPoToken), falling back to next');

            // WEB_REMIX LOGIN_REQUIRED must never logout/throw mid-chain:
            // a single client can report LOGIN_REQUIRED for a bot challenge,
            // a guest-poToken/auth-cookie mismatch, or age-gating while the
            // session itself is still valid. Fall through to the remaining
            // (guest mobile/embed) clients; session expiry is decided by
            // validateSessionDetailed(), not by one player response.
            if (client == 'WEB_REMIX' &&
                status == 'LOGIN_REQUIRED' &&
                _cookies != null &&
                _cookies!.isNotEmpty) {
              debugPrint(
                  '[YTM_ACCOUNT] WEB_REMIX returned LOGIN_REQUIRED, trying next client without logout');
            }
            // IP-block / bot-challenge short-circuit: if two consecutive
            // clients both return genuine bot challenges, every
            // remaining client will too — skip the rest of the chain.
            // Note: UNPLAYABLE indicates per-client catalog restriction, NOT a bot block.
            // An age gate is a property of the track, not of the egress: a
            // guest client's LOGIN_REQUIRED / "Sign in to confirm your age" is
            // the expected answer for +18 content and says nothing about the
            // IP or the session. Counting it as a block short-circuited the
            // chain after two guests — before the authenticated WEB_REMIX
            // (third in the guest order) could ever be tried.
            final isAgeGate = status == 'LOGIN_REQUIRED' &&
                YtmAccountService._ageGateSubstrings
                    .any((sub) => statusReason.toLowerCase().contains(sub));
            final isBotBlock = !isAgeGate &&
                (status.contains('BOT') ||
                    YtmAccountService._botSubstrings.any((sub) => statusReason
                        .toLowerCase()
                        .contains(sub.toLowerCase())));
            final isBlockSignal = isBotBlock ||
                (!acceptsSessionAuth &&
                    status == 'LOGIN_REQUIRED' &&
                    !isAgeGate);
            if (isBlockSignal) {
              consecutiveBlockSignals++;
              if (consecutiveBlockSignals >= 2) {
                debugPrint(
                    '[YTM_ACCOUNT] Short-circuiting Dart chain: $consecutiveBlockSignals consecutive bot blocks for $videoId');
                throw YtmException(
                  'BOT_CHALLENGE',
                  'Short-circuited Dart chain after $consecutiveBlockSignals consecutive bot blocks for $videoId',
                );
              }
            }
            continue;
          }

          final streamingData = data['streamingData'] as Map<String, dynamic>?;
          final adaptive =
              (streamingData?['adaptiveFormats'] as List<dynamic>? ?? [])
                  .whereType<Map<String, dynamic>>()
                  .toList();

          final audioFormats = <({Map<String, dynamic> format, String url})>[];
          var hasCipheredAudio = false;
          for (final f in adaptive) {
            final mime = f['mimeType'] as String? ?? '';
            final streamUrl = _extractUrlFromFormat(f);
            final isCipher =
                f.containsKey('signatureCipher') || f.containsKey('cipher');
            if (mime.startsWith('audio/')) {
              if (isCipher) hasCipheredAudio = true;
              if (streamUrl != null && streamUrl.isNotEmpty) {
                audioFormats.add((format: f, url: streamUrl));
              }
            }
          }

          if (audioFormats.isNotEmpty) {
            final m4a = audioFormats
                .where((f) =>
                    ((f.format['mimeType'] as String?) ?? '').contains('mp4'))
                .toList();
            final pool = m4a.isNotEmpty ? m4a : audioFormats;

            final selected = switch (quality.toLowerCase()) {
              'low' => pool.reduce((a, b) =>
                  ((a.format['bitrate'] as num?) ?? 0) <
                          ((b.format['bitrate'] as num?) ?? 0)
                      ? a
                      : b),
              'medium' => pool.reduce((a, b) =>
                  (((a.format['bitrate'] as num?) ?? 128000) - 128000).abs() <
                          (((b.format['bitrate'] as num?) ?? 128000) - 128000)
                              .abs()
                      ? a
                      : b),
              _ => pool.reduce((a, b) => ((a.format['bitrate'] as num?) ?? 0) >
                      ((b.format['bitrate'] as num?) ?? 0)
                  ? a
                  : b),
            };

            final mime = selected.format['mimeType'] as String? ?? 'audio/mp4';
            final bitrate =
                (selected.format['bitrate'] as num?)?.toInt() ?? 128000;
            final durationMs = int.tryParse(
                    selected.format['approxDurationMs']?.toString() ?? '0') ??
                0;
            final details = data['videoDetails'] as Map<String, dynamic>?;
            final audioConfig =
                data['playerConfig']?['audioConfig'] as Map<String, dynamic>?;
            final loudnessDb =
                (audioConfig?['loudnessDb'] as num?)?.toDouble() ??
                    (audioConfig?['perVideoLoudnessDb'] as num?)?.toDouble();

            return YtmStream(
              videoId: videoId,
              url: selected.url,
              mimeType: mime.split(';').first.trim(),
              container: mime.contains('mp4') ? 'm4a' : 'webm',
              bitrateKbps: (bitrate / 1000).round(),
              duration: Duration(milliseconds: durationMs),
              title: details?['title'] as String? ?? '',
              artist: details?['author'] as String? ?? '',
              artworkUrl: null,
              userAgent: headers['User-Agent'],
              // Only a stream resolved under the session may be fetched with
              // the session. A guest client's URL must be played back as a
              // guest, or playback re-creates the very auth mismatch the chain
              // just worked around.
              cookies: acceptsSessionAuth ? _cookies : null,
              loudnessDb: loudnessDb,
              // The player response never states an expiry of its own, but the
              // URL it hands back always carries one. Left null, `isExpired` and
              // `isExpiringSoon` answer false for the whole ~6-hour life of the
              // URL and then keep answering false after it dies, so nothing
              // re-resolves and the URL cache stores it with the wrong lifetime.
            ).withResolvedExpiry();
          } else {
            debugPrint(
                '[YTM_ACCOUNT] Client $client returned status $status but no direct audio formats (adaptiveFormats: ${adaptive.length} total, ciphered: $hasCipheredAudio)');
            if (hasCipheredAudio) {
              if (acceptsSessionAuth && !guestClientsEnabled) {
                debugPrint(
                    '[YTM_ACCOUNT] WEB_REMIX formats require native decipher; handing off to native tier');
                return null;
              }
            } else if (adaptive.isNotEmpty) {
              _markSabrDemoted(client);
            }
          }
        } else if (response.statusCode == 429 || response.statusCode == 403) {
          debugPrint(
              '[YTM_ACCOUNT] Client $client returned HTTP ${response.statusCode}');
          consecutiveBlockSignals++;
          if (consecutiveBlockSignals >= 2) {
            debugPrint(
                '[YTM_ACCOUNT] Short-circuiting Dart chain: $consecutiveBlockSignals consecutive block/rate-limit signals for $videoId');
            throw YtmException(
              'BOT_CHALLENGE',
              'Short-circuited Dart chain after $consecutiveBlockSignals consecutive block/rate-limit signals for $videoId',
            );
          }
        }
      } catch (e) {
        // Session-expiry and short-circuit bot challenges must surface to callers,
        // not be swallowed as a per-client resolution failure.
        if (e is YtmException &&
            (e.isAuth || e.isBotBlocked || e.isIpBlocked || e.isThrottled)) {
          rethrow;
        }
        debugPrint(
            '[YTM_ACCOUNT] Client $client resolution error for $videoId: $e');
      }
    }
    return null;
  }
}
