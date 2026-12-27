part of 'ytm_account_service.dart';

extension _YtmAccountRequest on YtmAccountService {
  Map<String, String> _buildHeaders(
      {String userAgent = '',
      String origin = 'https://music.youtube.com',
      String? fieldMask}) {
    final defaultUa = EmbeddedBrowserUa.desktop;

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'User-Agent': userAgent.isNotEmpty ? userAgent : defaultUa,
      'Origin': origin,
      'Referer': '$origin/',
      'x-origin': origin,
      'x-youtube-client-name': '67',
      'x-youtube-client-version': _clientVersion,
      'X-Goog-Api-Key': _apiKey,
    };

    if (_cookies != null && _cookies!.isNotEmpty) {
      headers['x-goog-authuser'] = '0';
      headers['Cookie'] = _cookies!;
      final authHeader =
          YtmAccountService.buildAuthorizationHeader(_cookies!, origin: origin);
      if (authHeader != null) {
        headers['Authorization'] = authHeader;
      }
    } else if (_oauthAccessToken != null && _oauthAccessToken!.isNotEmpty) {
      // Google TV OAuth session: InnerTube accepts an OAuth bearer on the
      // WEB_REMIX client (same as `ytmusicapi`), and no cookie jar is involved.
      headers['Authorization'] = 'Bearer $_oauthAccessToken';
    }

    // Innertube hands back a `visitorData` on the first response and expects it
    // echoed on the rest of the session. Without it every call looks like a
    // brand-new visitor, which is one of the cheapest bot signals to trip — and
    // it is the same id the poToken is minted against, so omitting it here can
    // leave the token bound to a visitor the request never claims to be.
    final visitorId = _sessionVisitorData;
    if (visitorId != null && visitorId.isNotEmpty) {
      headers['X-Goog-Visitor-Id'] = visitorId;
    }
    if (fieldMask != null && fieldMask.isNotEmpty) {
      headers['X-Goog-FieldMask'] = fieldMask;
    }

    return headers;
  }

  /// Re-derives the credential-bearing headers from the live cookie jar just
  Map<String, String>? _resignHeaders(Map<String, String>? headers) {
    if (headers == null) return null;
    if (!isLoggedIn) {
      if (!headers.containsKey('Cookie') &&
          !headers.containsKey('Authorization') &&
          !headers.containsKey('x-goog-authuser')) {
        return headers;
      }
      return Map<String, String>.from(headers)
        ..remove('Cookie')
        ..remove('Authorization')
        ..remove('x-goog-authuser');
    }
    // OAuth sessions re-read the (possibly just refreshed) bearer so a retry
    // after a 401 never replays the stale token.
    if (isOAuthSession) {
      final token = YtmOAuthService.shared.accessToken;
      if (token != null && token.isNotEmpty) {
        return {...headers, 'Authorization': 'Bearer $token'};
      }
      return headers;
    }
    // Only requests we signed in the first place: an anonymous call must stay
    // anonymous no matter what happens to be in the jar.
    if (!headers.containsKey('Authorization')) return headers;
    final jar = _cookies;
    if (jar == null || jar.isEmpty) return headers;
    final origin =
        headers['x-origin'] ?? headers['Origin'] ?? 'https://music.youtube.com';
    final fresh =
        YtmAccountService.buildAuthorizationHeader(jar, origin: origin);
    if (fresh == null) return headers;
    final visitorId = _sessionVisitorData;
    return {
      ...headers,
      'Cookie': jar,
      'Authorization': fresh,
      if (visitorId != null && visitorId.isNotEmpty)
        'X-Goog-Visitor-Id': visitorId,
    };
  }

  Map<String, dynamic> _buildClientContext(String clientType,
      [String? videoId]) {
    final clientMap = <String, dynamic>{
      'clientName': clientType,
      'clientVersion': _versionResolver.clientVersionFor(clientType),
      'hl': YtmLocale.hl(),
      'gl': YtmLocale.gl(),
    };

    if (clientType == 'ANDROID_MUSIC') {
      clientMap['clientVersion'] = _versionResolver.androidMusicVersion;
      clientMap['androidSdkVersion'] = 34;
      clientMap['osName'] = 'Android';
      clientMap['osVersion'] = '14';
      clientMap['platform'] = 'MOBILE';
    } else if (clientType == 'IOS_MUSIC') {
      clientMap['clientVersion'] = _versionResolver.iosMusicVersion;
      clientMap['deviceMake'] = 'Apple';
      clientMap['deviceModel'] = 'iPhone15,3';
      clientMap['osName'] = 'iOS';
      clientMap['osVersion'] = '18.0';
      clientMap['platform'] = 'MOBILE';
    } else if (clientType == 'ANDROID_VR') {
      clientMap['clientVersion'] = _versionResolver.androidVrVersion;
      clientMap['androidSdkVersion'] = 32;
      clientMap['deviceMake'] = 'Oculus';
      clientMap['deviceModel'] = 'Quest 2';
      clientMap['osName'] = 'Android';
      clientMap['osVersion'] = '12';
      clientMap['platform'] = 'MOBILE';
    } else if (clientType == 'ANDROID_CREATOR') {
      clientMap['clientVersion'] = _versionResolver.androidCreatorVersion;
      clientMap['androidSdkVersion'] = 33;
      clientMap['osName'] = 'Android';
      clientMap['osVersion'] = '13';
      clientMap['platform'] = 'MOBILE';
    } else if (clientType == 'ANDROID_TESTSUITE') {
      clientMap['clientVersion'] = '1.9';
      clientMap['androidSdkVersion'] = 28;
    } else if (clientType == 'MWEB') {
      clientMap['clientVersion'] = _clientVersion;
      clientMap['platform'] = 'MOBILE';
    } else if (clientType == 'WEB_EMBEDDED_PLAYER') {
      clientMap['clientVersion'] = _clientVersion;
      clientMap['platform'] = 'DESKTOP';
    } else if (clientType == 'ANDROID') {
      clientMap['androidSdkVersion'] = 33;
      clientMap['osName'] = 'Android';
      clientMap['osVersion'] = '13';
      clientMap['platform'] = 'MOBILE';
    } else if (clientType == 'IOS') {
      clientMap['clientVersion'] = '19.29.1';
      clientMap['deviceMake'] = 'Apple';
      clientMap['deviceModel'] = 'iPhone14,3';
      clientMap['osName'] = 'iOS';
      clientMap['osVersion'] = '17.5.1';
      clientMap['platform'] = 'MOBILE';
    } else if (clientType == 'TVHTML5_SIMPLY_EMBEDDED_PLAYER') {
      clientMap['clientVersion'] = '2.0';
      clientMap['platform'] = 'TV';
    } else {
      clientMap['platform'] = 'DESKTOP';
    }

    final contextJson = <String, dynamic>{
      'client': clientMap,
      'user': {'lockedSafetyMode': false},
    };

    if (clientType == 'WEB_EMBEDDED_PLAYER' ||
        clientType == 'TVHTML5_SIMPLY_EMBEDDED_PLAYER') {
      contextJson['thirdParty'] = {
        'embedUrl': (videoId != null && videoId.isNotEmpty)
            ? 'https://www.youtube.com/watch?v=$videoId'
            : 'https://www.youtube.com',
      };
    }

    return contextJson;
  }

  Future<http.Response> _postWithRetry(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
    int maxAttempts = 3,
    int baseTimeoutSeconds = 15,
  }) async {
    if (_innertubeClient == null &&
        await YtmService.isNetworkAccessBlocked(category: 'YTM_ACCOUNT')) {
      throw const YtmException('YTM_OFFLINE', 'Offline mode active');
    }
    final breaker =
        getIt.isRegistered<YtmService>() ? getIt<YtmService>().breaker : null;
    if (breaker != null) {
      if (!breaker.shouldAllow(YtmBlockSignal.rateLimited)) {
        throw const YtmException(
            'RATE_LIMITED', 'Rate limiter circuit breaker open');
      }
      if (!breaker.shouldAllow(YtmBlockSignal.botChallenge)) {
        throw const YtmException(
            'BOT_CHALLENGE', 'Bot challenge circuit breaker open');
      }
      if (!breaker.shouldAllow(YtmBlockSignal.ipBlocked)) {
        throw const YtmException('IP_BLOCKED', 'IP block circuit breaker open');
      }
    }

    // Keep the OAuth bearer fresh before the first request of a paging walk.
    if (isOAuthSession) {
      try {
        if (await YtmOAuthService.shared.ensureFresh()) {
          _oauthAccessToken = YtmOAuthService.shared.accessToken;
        } else if (_oauthAccessToken != null && _oauthAccessToken!.isNotEmpty) {
          if (YtmOAuthService.shared.lastRefreshFailedTerminally) {
            // Expired AND the server rejected the refresh grant: the session
            // is dead. Tear it down so the UI stops claiming it is connected.
            await logout();
            throw const YtmException('YTM_AUTH', 'Session expired');
          }
          // Network/timeout: keep the session; fail this request only.
          throw const YtmException(
              'YTM_OFFLINE', 'Could not refresh the session while offline');
        }
      } on YtmException {
        rethrow;
      } catch (e, st) {
        ErrorLogger.log('Non-YtmException error in account request',
            error: e, stackTrace: st, category: 'YTM_ACCOUNT');
      }
    }
    var oauthRetriedAfter401 = false;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        await YtmRateLimiter.shared
            .acquirePermit(maxWait: const Duration(seconds: 10));
        final timeout = Duration(seconds: baseTimeoutSeconds + attempt * 5);
        final res = await _http
            .post(uri, headers: _resignHeaders(headers), body: body)
            .timeout(timeout);
        // A 401 on an OAuth session is an expired bearer: refresh and retry
        // once even when maxAttempts == 1 (e.g. validation calls).
        if (res.statusCode == 401 && isOAuthSession && !oauthRetriedAfter401) {
          oauthRetriedAfter401 = true;
          final refreshed = await YtmOAuthService.shared.refresh();
          if (refreshed) {
            _oauthAccessToken = YtmOAuthService.shared.accessToken;
            attempt--;
            continue;
          }
          if (YtmOAuthService.shared.lastRefreshFailedTerminally) {
            // Refresh rejected by the server: the bearer is dead. Invalidate
            // the session so the UI stops claiming it is connected.
            await logout();
            throw const YtmException('YTM_AUTH', 'Session expired');
          }
          // Transient refresh failure (offline/timeout): keep the session and
          // report a retryable offline error instead of signing the user out.
          throw const YtmException(
              'YTM_OFFLINE', 'Could not refresh the session while offline');
        }

        // A 403 on a cookie session: attempt a single retry with re-signed headers
        if (res.statusCode == 403 &&
            !isOAuthSession &&
            attempt == 0 &&
            maxAttempts > 1) {
          debugPrint(
              '[YTM_ACCOUNT] HTTP 403 on cookie session, retrying once before failure');
          await Future.delayed(const Duration(milliseconds: 500));
          continue;
        }

        if (res.statusCode == 429 ||
            res.statusCode >= 500 ||
            res.statusCode == 403) {
          if (res.statusCode == 429) {
            final retryAfter = int.tryParse(res.headers['retry-after'] ?? '');
            YtmRateLimiter.shared.onRateLimited(retryAfter);
            breaker?.recordFailure(YtmBlockSignal.rateLimited);
          } else if (res.statusCode == 403) {
            // A single 403 is often a private/members-only/geo refusal, not an
            // IP ban. Opening the global 10-minute IP breaker on it took
            // library/browse/search down entirely. Only arm the breaker when
            // the body carries a real bot/interstitial verdict.
            final verdict =
                YtmErrorClassifier.classifyCode('response', res.body);
            if (verdict.signal == YtmBlockSignal.botChallenge) {
              breaker?.recordFailure(YtmBlockSignal.botChallenge);
            }
          }
          final backoffSec = (1 << attempt) + Random().nextInt(2);
          debugPrint(
              '[YTM_ACCOUNT] HTTP ${res.statusCode} encountered. Backing off for ${backoffSec}s (attempt ${attempt + 1}/$maxAttempts)');
          if (attempt < maxAttempts - 1) {
            await Future.delayed(Duration(seconds: backoffSec));
            continue;
          }
        }

        // Only 2xx clears/updates limiter state: a 403/401 must never reset
        // an active cooling window back to "all clear".
        if (res.statusCode >= 200 && res.statusCode < 300) {
          YtmRateLimiter.shared.onSuccess();
          breaker?.recordSuccess();
          // Google rotates the session cookies (notably the `__Secure-*PSID*`
          // family and `SIDCC`) on ordinary authenticated traffic, and drops the
          // old values when the rotation is never acknowledged. Ingesting only
          // inside _warmSession() meant every rotation on a library fetch, a
          // continuation page or a playlist edit was thrown away, so a jar that
          // was valid at login quietly aged out. Gated on `isLoggedIn` so a
          // response to an anonymous call cannot conjure a session out of
          // whatever cookies the edge server happened to set.
          if (isLoggedIn && _cookies != null && _cookies!.isNotEmpty) {
            final setCookie = res.headers['set-cookie'];
            if (setCookie != null && setCookie.isNotEmpty) {
              try {
                _ingestSetCookies(setCookie);
              } catch (e, st) {
                ErrorLogger.log('Failed to ingest Set-Cookie header',
                    error: e, stackTrace: st, category: 'YTM_ACCOUNT');
              }
            }
          }
        }
        return res;
      } on YtmException {
        rethrow;
      } on TimeoutException {
        if (attempt == maxAttempts - 1) {
          throw const YtmException('YTM_TIMEOUT', 'Request timed out');
        }
        await Future.delayed(Duration(milliseconds: 800 * (1 << attempt)));
      } catch (e) {
        if (attempt == maxAttempts - 1) rethrow;
        await Future.delayed(Duration(milliseconds: 500 * (1 << attempt)));
      }
    }
    throw const YtmException('YTM_TIMEOUT', 'Exceeded maximum retry attempts');
  }
}
