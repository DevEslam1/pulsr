package com.pulsr.music

import android.content.Context
import android.net.Uri
import android.util.Log
import okhttp3.MediaType.Companion.toMediaTypeOrNull
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONException
import org.json.JSONObject
import java.io.IOException
import java.net.URLDecoder
import java.net.URLEncoder
import java.net.UnknownHostException
import java.nio.charset.StandardCharsets
import java.security.MessageDigest
import java.text.SimpleDateFormat
import java.time.Instant
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.UUID
import java.util.concurrent.Callable
import java.util.concurrent.CancellationException
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.ExecutionException
import java.util.concurrent.ExecutorCompletionService
import java.util.concurrent.Executors
import java.util.concurrent.Future
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.atomic.AtomicLong
import java.util.concurrent.atomic.AtomicReference

/**
 * Hardened Innertube API Client with Multi-Client Context Support and Strategy Engine.
 *
 * Implements 6-Layer Resilience:
 * - L1: Consistent Device Fingerprinting per ClientType
 * - L2: Precise YtmBlockSignal parser (8 response signals + a transport signal)
 * - L3: Dynamic ResolutionStrategy & Capability Matrix Fallback
 * - L4: ProxyPool, DoH, and Cellular Failover Integration
 * - L5: Adaptive Multi-Bucket Rate Limiter with Jitter and Persistence
 * - L6: Stream itag Fallback Ladder (251 -> 140 -> 139 -> 250 -> 249)
 */
internal class InnertubeClient(
    private val context: Context,
    private val cookieStore: YtmCookieStore = YtmCookieStore.getInstance(context),
    private val rateLimiter: RateLimiter = RateLimiter.shared,
    private val resolutionStrategy: ResolutionStrategy = ResolutionStrategy(context, cookieStore, PoTokenManager)
    ) {
    enum class ClientType(
        val clientName: String,
        val clientVersion: String,
        val clientNameId: String,
        val userAgent: String,
        val isWeb: Boolean,
        val endpointHost: String,
    ) {
        ANDROID_VR(
            "ANDROID_VR",
            "1.63.27",
            "28",
            "com.google.android.apps.youtube.vr.oculus/1.63.27 (Linux; U; Android 12; en_US; Quest 2) gzip",
            false,
            "https://www.youtube.com",
        ),
        ANDROID_CREATOR(
            "ANDROID_CREATOR",
            "24.45.100",
            "62",
            "com.google.android.apps.youtube.creator/24.45.100 (Linux; U; Android 13; en_US) gzip",
            false,
            "https://www.youtube.com",
        ),
        TVHTML5_SIMPLY_EMBEDDED_PLAYER(
            "TVHTML5_SIMPLY_EMBEDDED_PLAYER",
            "2.0",
            "85",
            "Mozilla/5.0 (SMART-TV; Linux; Tizen 6.0) AppleWebKit/537.36 (KHTML, like Gecko) SamsungBrowser/4.0 Chrome/76.0.3809.146 TV Safari/537.36",
            true,
            "https://www.youtube.com",
        ),
        ANDROID_MUSIC(
            "ANDROID_MUSIC",
            "8.32.50",
            "21",
            "com.google.android.apps.youtube.music/8.32.50 (Linux; U; Android 14; en_US) gzip",
            false,
            "https://music.youtube.com",
        ),
        IOS_MUSIC(
            "IOS_MUSIC",
            "8.32.1",
            "26",
            "com.google.ios.youtubemusic/8.32.1 (iPhone15,3; U; CPU iOS 18_0 like Mac OS X; en_US)",
            false,
            "https://music.youtube.com",
        ),
        WEB(
            "WEB",
            "1.20260825.01.00",
            "1",
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/138.0.0.0 Safari/537.36",
            true,
            "https://www.youtube.com",
        ),
        WEB_REMIX(
            "WEB_REMIX",
            "1.20260825.01.00",
            "67",
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/138.0.0.0 Safari/537.36",
            true,
            "https://music.youtube.com",
        ),
        WEB_EMBEDDED_PLAYER(
            "WEB_EMBEDDED_PLAYER",
            "1.20260825.01.00",
            "56",
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/138.0.0.0 Safari/537.36",
            true,
            "https://www.youtube.com",
        ),
        MWEB(
            "MWEB",
            "2.20260825.01.00",
            "65",
            "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/138.0.0.0 Mobile Safari/537.36",
            true,
            "https://m.youtube.com",
        ),
        ANDROID_TESTSUITE(
            "ANDROID_TESTSUITE",
            "1.9",
            "30",
            "com.google.android.youtube/1.9 (Linux; U; Android 9; gzip)",
            false,
            "https://www.youtube.com",
        ),
        VISIONOS(
            "VISIONOS",
            "1.02",
            "101",
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15",
            false,
            "https://www.youtube.com",
        );

        /**
         * Version actually put on the wire.
         *
         * WEB_REMIX prefers the version scraped from music.youtube.com by Dart:
         * a stale one makes YouTube answer every player request with UNPLAYABLE
         * "Video unavailable", which looks identical to a rejected poToken. Web
         * clients otherwise synthesise today's date (a pinned `1.<date>` ages
         * out), and every other client takes the [ClientCapabilityMatrix] value,
         * which is what makes `client_capabilities.json` able to bump a version
         * without a new build.
         */
        val effectiveClientVersion: String
            get() {
                if (this == WEB_REMIX) {
                    val scraped = ClientCapabilityMatrix.getWebMusicClientVersion()
                    if (scraped.isNotEmpty()) return scraped
                }
                return ClientCapabilityMatrix.getCapability(this)
                    .defaultClientVersion
                    .ifBlank {
                        when (this) {
                            WEB_REMIX, WEB_EMBEDDED_PLAYER -> {
                                val dateStr = SimpleDateFormat("yyyyMMdd", Locale.US).apply {
                                    timeZone = TimeZone.getTimeZone("UTC")
                                }.format(Date())
                                "1.$dateStr.01.00"
                            }
                            MWEB -> {
                                val dateStr = SimpleDateFormat("yyyyMMdd", Locale.US).apply {
                                    timeZone = TimeZone.getTimeZone("UTC")
                                }.format(Date())
                                "2.$dateStr.01.00"
                            }
                            else -> clientVersion
                        }
                    }
            }

        /** `x-youtube-client-name`, overridable through the capability matrix. */
        val effectiveClientNameId: String
            get() = ClientCapabilityMatrix.getCapability(this)
                .clientNameId
                .ifBlank { clientNameId }

        /**
         * Whether this client may carry the signed-in Google session: the cookie
         * jar, the SAPISIDHASH `Authorization`, the session `visitorData`, the
         * account-bound poToken and `user.lockedSafetyMode`.
         *
         * WEB and WEB_REMIX may. WEB is not in the default chain: it is
         * reached only through [resolveAgeGatedStream], because an age gate is
         * decided by the account and `www.youtube.com`/WEB is the client
         * YouTube runs its age-verification flow on.
         *
         * Every other client, including the other [isWeb] ones (embed / TV /
         * mobile-web), stays guest-only. They earn their place in the chain
         * precisely by resolving *logged out* on a flagged IP. An authenticated
         * embed request is an auth-context mismatch: YouTube answers
         * LOGIN_REQUIRED with "sign in to confirm you're not a bot", which
         * [YtmBlockSignal] reads as a BotChallenge — so it counts toward the
         * chain short-circuit and invalidates the poToken mid-sweep. Signing in
         * therefore disabled the exact fallbacks that work while signed out.
         * This is the same guest-only rule already applied to
         * ANDROID_MUSIC / IOS_MUSIC.
         */
        val acceptsSessionAuth: Boolean
            get() = this == WEB_REMIX || this == WEB
    }

    /**
     * Typed result of resolving a client attempt.
     *
     * Distinguishes successful payloads from real client-specific failures vs.
     * neutral skips (short-circuits, thread interruptions, network outages).
     * Prevents [ClientWinnerStore] pollution.
     */
    sealed class AttemptResult {
        data class Success(val payload: Map<String, Any?>) : AttemptResult()
        data class Failure(val signal: YtmBlockSignal?, val isClientSpecific: Boolean = true) : AttemptResult()
        object ShortCircuited : AttemptResult()
        object Interrupted : AttemptResult()
    }

    class InnertubeException(
        val signal: YtmBlockSignal,
        message: String,
        val traceId: String = UUID.randomUUID().toString(),
        cause: Throwable? = null,
    ) : Exception("[$traceId] [${signal.name}] $message", cause)

    /**
     * Resolves audio stream formats for [videoId] through dynamic fallback ladder:
     * 1. Consults ResolutionStrategy for eligible client chain
     * 2. Executes parallel race for high-priority tier
     * 3. Fallback sequential check for remaining clients
     * 4. Selects optimal itag via audio itag ladder (251 -> 140 -> 139 -> 250 -> 249)
     */
    /**
     * 2026-09 gap 4: GVS (googlevideo) gating is expanding per-client. For
     * clients whose capability marks them poToken-requiring, append the
     * streaming (gvs-context) poToken as 'pot='. Matrix-driven so capability
     * overrides update behavior without a release. Idempotent.
     */
    /**
     * Lightweight 2-byte Range GET probe against googlevideo.com to verify that
     * a freshly resolved stream URL is actually accepted by GVS on the active
     * egress (returns HTTP status code, or -1 on inconclusive/network error).
     */
    private fun probeStreamUrlPlayable(
        url: String,
        userAgent: String,
        isWebClient: Boolean,
        activeCalls: ConcurrentHashMap<ClientType, CopyOnWriteArrayList<okhttp3.Call>>,
        client: ClientType,
    ): Int {
        val host = runCatching { Uri.parse(url).host ?: "" }.getOrDefault("")
        if (!host.contains("googlevideo.com")) return -1
        return try {
            val reqBuilder = Request.Builder()
                .url(url)
                .get()
                .header("Range", "bytes=0-1")
                .header("User-Agent", userAgent)
            if (isWebClient) {
                reqBuilder
                    .header("Referer", "https://music.youtube.com/")
                    .header("Origin", "https://music.youtube.com")
            }
            val probeClient = YtmHttpClient.okHttpClient.newBuilder()
                .callTimeout(3500, TimeUnit.MILLISECONDS)
                .build()
            val call = probeClient.newCall(reqBuilder.build())
            activeCalls.computeIfAbsent(client) { CopyOnWriteArrayList() }.add(call)
            call.execute().use { resp -> resp.code }
        } catch (_: Throwable) {
            -1
        }
    }

    private fun maybeAppendStreamPot(url: String, client: ClientType, guestPass: Boolean = false): String? {
        val host = runCatching { Uri.parse(url).host ?: "" }.getOrDefault("")
        if (!host.contains("googlevideo.com")) return url
        if (!ClientCapabilityMatrix.getCapability(client).requiresPoToken) return url
        // A URL the player request itself already attested needs nothing from us.
        val existingPot = runCatching { Uri.parse(url).getQueryParameter("pot") }.getOrNull()
        if (!existingPot.isNullOrEmpty()) return url
        val dataSyncId = PoTokenManager.dataSyncId
        val isAuthed = !guestPass && client.acceptsSessionAuth && cookieStore.isSessionValid()
        val token = if (isAuthed) {
            // FIX #9: For authenticated session, only use account token if dataSyncId is present.
            // Do NOT fall back to guest streamingPoToken!
            if (dataSyncId.isNotEmpty()) {
                PoTokenManager.accountPoTokenForSync(dataSyncId)
            } else {
                ""
            }
        } else {
            PoTokenManager.streamingPoToken
        }
        if (token.isEmpty()) {
            // GVS answers every fetch of an unattested URL with 403, so
            // returning it as a "success" only moves the failure into the
            // player (where it used to arm a false bot cooldown). Fail the
            // client instead so the chain can try one that does not need a
            // token, or the poToken recovery path can re-mint and retry.
            Log.w(TAG, "No streaming poToken for ${client.name}; discarding unattested URL to avoid a guaranteed 403")
            return null
        }

        return runCatching {
            val uri = Uri.parse(url)
            // If pot parameter is present but empty (e.g. pot=, ?pot&, or ?pot#), replace it
            val emptyPotPattern = Regex("([?&])pot=?(?=&|#|$)")
            if (emptyPotPattern.containsMatchIn(url)) {
                val encodedToken = URLEncoder.encode(token, "UTF-8")
                val replacement = "$1pot=" + Regex.escapeReplacement(encodedToken)
                emptyPotPattern.replaceFirst(url, replacement)
            } else {
                uri.buildUpon().appendQueryParameter("pot", token).toString()
            }
        }.getOrNull()
    }

    fun resolvePlayerStream(
        videoId: String,
        quality: String = "high",
        preferM4a: Boolean = false,
        forceRefresh: Boolean = false,
    ): Map<String, Any?> {
        try {
            val result = resolvePlayerStreamInternal(videoId, quality, preferM4a, forceRefresh = forceRefresh)
            PoTokenManager.recordEgressSuccess()
            return result
        } catch (e: InnertubeException) {
            if (e.signal == YtmBlockSignal.IpBlocked ||
                e.signal == YtmBlockSignal.BotChallenge ||
                e.signal == YtmBlockSignal.PoTokenInvalid) {
                PoTokenManager.recordEgressRejection()
            }
            throw e
        }
    }

    /**
     * Resolves an age-gated (+18) track with the signed-in account.
     *
     * An age gate is an account-level verdict, not an egress or protocol one:
     * with no session attached, WEB, WEB_REMIX, MWEB, ANDROID, IOS, ANDROID_VR
     * and TVHTML5 all answer LOGIN_REQUIRED / "Sign in to confirm your age"
     * for the same video, so rotating clients can never pass it. The only
     * request that can is one made under the signed-in Google session on the
     * client YouTube honours age verification on (WEB, www.youtube.com).
     *
     * Deliberately a single client, not a chain: the caller has already walked
     * every other client, so its only job is to answer "does this account get
     * through the gate" without opening a second sweep. WEB rather than Dart
     * because the formats it returns carry an `n` throttling parameter that
     * needs the JS decipher this class already owns.
     *
     * @throws InnertubeException with [YtmBlockSignal.AgeRestricted] (or a
     *   transport signal) when the account itself is refused.
     */
    fun resolveAgeGatedStream(
        videoId: String,
        quality: String = "high",
        preferM4a: Boolean = false,
    ): Map<String, Any?> {
        if (!cookieStore.isSessionValid()) {
            throw InnertubeException(
                signal = YtmBlockSignal.AgeRestricted,
                message = "No signed-in session to pass the age gate for $videoId",
            )
        }
        val result = resolvePlayerStreamInternal(
            videoId, quality, preferM4a, forceClient = ClientType.WEB,
        )
        PoTokenManager.recordEgressSuccess()
        return result
    }

    private fun resolvePlayerStreamInternal(
        videoId: String,
        quality: String = "high",
        preferM4a: Boolean = false,
        forceClient: ClientType? = null,
        forceRefresh: Boolean = false,
    ): Map<String, Any?> {
        val traceId = UUID.randomUUID().toString()
        val isVpn = try { CellularFailoverHelper.isVpnActive(context) } catch (_: Throwable) { false }

        // Hard ceiling on the whole native chain. Direct paths keep the tight
        // 5s ceiling for snappy tap-to-sound; VPN tunnels get a 12s ceiling so
        // higher RTT + TLS handshakes do not abort every candidate mid-flight.
        val chainDeadlineBudgetMs = if (isVpn) VPN_RESOLVE_DEADLINE_MS else RESOLVE_DEADLINE_MS
        val hedgeRaceBudgetMs = if (isVpn) VPN_HEDGE_RACE_TIMEOUT_MS else HEDGE_RACE_TIMEOUT_MS
        val resolveDeadlineMs = android.os.SystemClock.elapsedRealtime() + chainDeadlineBudgetMs
        fun deadlineExceeded(): Boolean =
            android.os.SystemClock.elapsedRealtime() >= resolveDeadlineMs

        // Explicit user retry (e.g. after switching VPN country in-place on the
        // same tun0 interface) clears the stale egress breaker for one fresh probe.
        if (forceRefresh && egressBlockBreaker.isActive()) {
            Log.i(TAG, "[$traceId] forceRefresh requested: clearing egress block breaker for fresh probe")
            resetEgressBlockBreaker()
        }

        // FIX #13 & #16: Shared egress bot/block circuit breaker check
        if (egressBlockBreaker.isActive()) {
            val remainingSec = (egressBlockBreaker.remainingMs() / 1000L).coerceAtLeast(1)
            val signal = globalBlockSignal.get() ?: YtmBlockSignal.BotChallenge
            Log.w(TAG, "[$traceId] Fast-failing: egress bot/block breaker active ($signal) for another ${remainingSec}s")
            throw InnertubeException(
                signal = signal,
                message = "Egress is currently under $signal cooldown ($remainingSec s remaining)",
                traceId = traceId
            )
        }

        val clientChain = forceClient?.let { listOf(it) }
            ?: resolutionStrategy.buildChain(
                ResolutionStrategy.Operation.STREAM_RESOLVE,
                limitedMode = PoTokenManager.isLimitedMode,
                hasJsEngine = true
            )

        // FIX #1: Nullable AtomicReference with neutral default on throw
        val lastSignalRef = AtomicReference<YtmBlockSignal?>(null)
        val lastExceptionRef = AtomicReference<Throwable?>(null)

        fun updateBestSignal(newSignal: YtmBlockSignal?) {
            if (newSignal == null) return
            lastSignalRef.updateAndGet { current ->
                if (signalPriority(newSignal) > signalPriority(current)) newSignal else current
            }
        }

        // Track IP-level blocks AND bot challenges to short-circuit early.
        val blockSignalCount = AtomicInteger(0)
        val blockClients = CopyOnWriteArrayList<String>()
        val shortCircuit = AtomicReference<InnertubeException?>(null)

        // FIX #24: Dynamic short-circuit threshold relative to actual attempted cap
        val maxAttempts = minOf(clientChain.size, 2 + if (isVpn) 5 else 3)
        val shortCircuitThreshold = (maxAttempts * 0.65).toInt().coerceIn(2, (maxAttempts - 1).coerceAtLeast(2))

        // FIX #11 & #12: Track active okhttp3.Calls per client in thread-safe lists
        val activeCalls = ConcurrentHashMap<ClientType, CopyOnWriteArrayList<okhttp3.Call>>()
        val activeFutures = CopyOnWriteArrayList<Future<Pair<ClientType, AttemptResult>>>()

        fun cancelAll(exceptFuture: Future<*>? = null, exceptClient: ClientType? = null) {
            for (f in activeFutures) {
                if (f != exceptFuture) f.cancel(true)
            }
            for ((client, callList) in activeCalls) {
                if (client != exceptClient) {
                    for (call in callList) {
                        runCatching { call.cancel() }
                    }
                }
            }
            activeFutures.clear()
        }

        fun attemptClient(
            client: ClientType,
            ignoreShortCircuit: Boolean = false,
            // Session demotion splits the two ways a player request can run
            // signed in. True (stream resolution): a valid cookie jar without a
            // dataSyncId cannot mint an account-bound poToken, and YouTube gates
            // the media URL on attestation — the session-bearing request would
            // resolve formats whose URLs answer 403. Such a pass runs as a clean
            // guest (no cookies, guest visitorData, guest poToken) exactly like
            // the Dart Tier-1 does. False (datasync bootstrap, age-gate rescue):
            // those requests exist precisely to use the session.
            demoteSessionToGuest: Boolean = true,
        ): AttemptResult {
            if (Thread.currentThread().isInterrupted) return AttemptResult.Interrupted
            // FIX #2: Allow bypass during PoToken recovery
            if (!ignoreShortCircuit && (shortCircuit.get() != null || deadlineExceeded())) return AttemptResult.ShortCircuited

            // A VISIONOS request without an identity is answered with LOGIN_REQUIRED
            // ("Sign in to confirm you're not a bot") — verified against the live
            // API. During a re-mint window (login invalidation, bot recovery) the
            // attempt would burn its turn and latch a false BotChallenge onto the
            // chain, so treat "no visitorData yet" as unavailability and fall
            // through to the next client instead.
            if (client == ClientType.VISIONOS && PoTokenManager.visitorData.isEmpty()) {
                Log.d(TAG, "[$traceId] Skipping ${client.name} for $videoId: no visitorData identity available yet")
                return AttemptResult.ShortCircuited
            }

            // FIX #7: Keep default safe and wrap fingerprint store in try block
            var actualRequestUa = client.userAgent

            // A signed-in session with no dataSyncId cannot mint the
            // account-bound poToken the player request needs; riding the session
            // without it returns URLs that 403 on first fetch. Run that pass as
            // a guest instead (see the parameter comment).
            val guestPass = demoteSessionToGuest &&
                client.acceptsSessionAuth &&
                cookieStore.isSessionValid() &&
                PoTokenManager.dataSyncId.isEmpty()
            if (guestPass) {
                Log.i(TAG, "[$traceId] ${client.name} runs as a guest pass for $videoId: " +
                    "signed-in session has no dataSyncId for an account-bound poToken")
            }

            try {
                val fp = FingerprintStore.getFingerprint(context)
                actualRequestUa = fp.buildUserAgent(client)

                Log.d(TAG, "[$traceId] Attempting player resolution for $videoId using client: ${client.name}")
                val playerJson = requestPlayer(
                    videoId, client, activeCalls,
                    deadlineMs = resolveDeadlineMs,
                    guestPass = guestPass,
                )
                if (Thread.currentThread().isInterrupted) return AttemptResult.Interrupted

                val playability = playerJson.optJSONObject("playabilityStatus")
                val status = playability?.optString("status") ?: ""
                val reason = playability?.optString("reason") ?: ""
                val subreason = playability?.optJSONObject("errorScreen")
                    ?.optJSONObject("playerErrorMessageRenderer")
                    ?.optJSONObject("subreason")
                    ?.optString("simpleText") ?: ""

                // FIX #10 & #6: Explicitly include ERROR, CONTENT_CHECK_REQUIRED, and LIVE_STREAM in playability check
                if (status.equals("LOGIN_REQUIRED", ignoreCase = true) ||
                    status.equals("UNPLAYABLE", ignoreCase = true) ||
                    status.equals("ERROR", ignoreCase = true) ||
                    status.equals("CONTENT_CHECK_REQUIRED", ignoreCase = true) ||
                    status.startsWith("LIVE_STREAM", ignoreCase = true) ||
                    status.contains("BOT", ignoreCase = true)) {

                    val parsedSignal = YtmBlockSignal.parse(200, status, playability)
                    updateBestSignal(parsedSignal)
                    // FIX #18 & #19: Log reason and subreason with redaction/truncation
                    val logReason = if (subreason.isNotEmpty()) "$reason ($subreason)" else reason
                    Log.w(TAG, "[$traceId] Client ${client.name} returned status $status (reason='${logReason.take(100)}') -> $parsedSignal")

                    if ((parsedSignal == YtmBlockSignal.PoTokenInvalid ||
                            PoTokenManager.isExpired() ||
                            PoTokenManager.isLimitedMode) &&
                        (client == ClientType.ANDROID_MUSIC || client == ClientType.WEB_REMIX)) {
                        // FIX #21: AtomicLong check-and-set for thread-safe throttle
                        val now = android.os.SystemClock.elapsedRealtime()
                        val last = lastBotRefreshTriggerMs.get()
                        if (now - last > 30_000L && lastBotRefreshTriggerMs.compareAndSet(last, now)) {
                            PoTokenManager.invalidate()
                            PoTokenManager.triggerBackgroundRefresh()
                        }
                    }

                    val isEgressBlock = parsedSignal == YtmBlockSignal.IpBlocked ||
                        parsedSignal == YtmBlockSignal.BotChallenge ||
                        parsedSignal == YtmBlockSignal.PoTokenInvalid

                    // FIX #15: Applies to any client executing without session auth
                    val isGuestClient = guestPass || !client.acceptsSessionAuth || !cookieStore.isSessionValid()
                    val guestSignInAsBlock =
                        parsedSignal == YtmBlockSignal.SignInRequired &&
                            isGuestClient &&
                            blockSignalCount.get() > 0

                    if (isEgressBlock || guestSignInAsBlock) {
                        blockClients.add(client.name)
                        val count = blockSignalCount.incrementAndGet()
                        if (count >= shortCircuitThreshold) {
                            val winningSignal = lastSignalRef.get() ?: parsedSignal
                            Log.w(TAG, "[$traceId] Short-circuiting chain: $count block signals ($winningSignal) from (${blockClients.joinToString()}) for $videoId")
                            val exc = InnertubeException(
                                signal = winningSignal,
                                message = "Blocked by $count clients (${blockClients.joinToString()}) for video $videoId",
                                traceId = traceId
                            )
                            // FIX #2 & #11: Only increment global breaker if this thread actually sets the short circuit!
                            if (shortCircuit.compareAndSet(null, exc)) {
                                if (winningSignal == YtmBlockSignal.IpBlocked ||
                                    winningSignal == YtmBlockSignal.BotChallenge ||
                                    winningSignal == YtmBlockSignal.PoTokenInvalid) {
                                    globalBlockSignal.set(winningSignal)
                                    egressBlockBreaker.onBlock()
                                }
                            }
                        }
                    }

                    // FIX #1: Base client-specific failure only on true client signals, not raw UNPLAYABLE
                    val isClientSpecific = parsedSignal == YtmBlockSignal.ClientDeprecated ||
                        parsedSignal == YtmBlockSignal.SabrEnforced ||
                        parsedSignal == YtmBlockSignal.SignatureDecipherFailed
                    if (parsedSignal == YtmBlockSignal.SabrEnforced) {
                        SabrDemotionStore.markSabrEnforced(client)
                    }
                    return AttemptResult.Failure(parsedSignal, isClientSpecific = isClientSpecific)
                }

                val streamingData = playerJson.optJSONObject("streamingData")
                val assetsJs = playerJson.optJSONObject("assets")?.optString("js")
                if (!assetsJs.isNullOrBlank()) {
                    PlayerJavaScript.rememberPlayerUrlFromAssets(assetsJs)
                }
                val formatArrays = listOfNotNull(
                    streamingData?.optJSONArray("adaptiveFormats"),
                    streamingData?.optJSONArray("formats")
                )

                // FIX #9: Single pass counting formats, URLs, and ciphers without duplicate extraction
                var totalFormats = 0
                var totalUrls = 0
                var cipheredCount = 0
                var nDiscardedCount = 0
                val audioFormats = mutableListOf<Pair<JSONObject, String>>()

                for (array in formatArrays) {
                    for (i in 0 until array.length()) {
                        val format = array.optJSONObject(i) ?: continue
                        totalFormats++
                        val hasCipher = format.optString("signatureCipher").isNotEmpty() ||
                            format.optString("cipher").isNotEmpty()
                        if (hasCipher) {
                            cipheredCount++
                        }
                        val mime = format.optString("mimeType")
                        if (!mime.startsWith("audio/")) {
                            // Preserve direct-URL accounting for SABR vs VideoGone diagnostics without
                            // running cipher/n-transform work on video formats we always discard.
                            if (!hasCipher && format.optString("url").isNotEmpty()) {
                                totalUrls++
                            }
                            continue
                        }
                        val url = extractUrlFromFormat(format)
                        if (!url.isNullOrEmpty()) {
                            totalUrls++
                            audioFormats.add(format to url)
                        } else if (!hasCipher && N_QUERY_PARAM.containsMatchIn(format.optString("url"))) {
                            // Direct-URL format whose n could not be transformed;
                            // applyNTransformIfNeeded discarded the burned URL.
                            nDiscardedCount++
                        }
                    }
                }

                if (audioFormats.isEmpty()) {
                    val emptySignal = classifyEmptyFormatSignal(
                        hasStreamingData = streamingData != null,
                        totalFormats = totalFormats,
                        totalUrls = totalUrls,
                        cipheredCount = cipheredCount,
                        nDiscardedCount = nDiscardedCount,
                    )
                    if (emptySignal == YtmBlockSignal.SabrEnforced) {
                        SabrDemotionStore.markSabrEnforced(client)
                        Log.w(TAG, "[$traceId] ${client.name} SABR-enforced (formats=$totalFormats, urls=0) -> demoted")
                    }
                    updateBestSignal(emptySignal)
                    Log.w(TAG, "[$traceId] Client ${client.name} returned no usable audio formats (hadCiphered=${cipheredCount > 0}, nDiscarded=$nDiscardedCount) -> $emptySignal")
                    val isClientSpecific = emptySignal == YtmBlockSignal.SabrEnforced || emptySignal == YtmBlockSignal.SignatureDecipherFailed
                    return AttemptResult.Failure(emptySignal, isClientSpecific = isClientSpecific)
                }

                // Layer 6: Itag Ladder 2026 — Opus 251 (160kbps) or AAC 140 (when preferM4a is requested)
                val itagLadder = if (preferM4a) {
                    listOf(140, 251, 139, 250, 249)
                } else {
                    listOf(251, 140, 139, 250, 249)
                }
                val selectedPair = when (quality.lowercase()) {
                    "low" -> {
                        if (preferM4a) {
                            val m4aLow = audioFormats.filter { it.first.optInt("itag", 0) in listOf(140, 139) }
                            m4aLow.minByOrNull { safeBitrate(it.first) } ?: audioFormats.minByOrNull { safeBitrate(it.first) }
                        } else {
                            audioFormats.minByOrNull { safeBitrate(it.first) }
                        }
                    }
                    "medium" -> {
                        if (preferM4a) {
                            val m4aMed = audioFormats.filter { it.first.optInt("itag", 0) == 140 }
                            m4aMed.firstOrNull() ?: audioFormats.minByOrNull { kotlin.math.abs(safeBitrate(it.first) - 128000) }
                        } else {
                            audioFormats.minByOrNull { kotlin.math.abs(safeBitrate(it.first) - 128000) }
                        }
                    }
                    else -> {
                        audioFormats.sortedWith(
                            compareBy<Pair<JSONObject, String>> { pair ->
                                val itag = pair.first.optInt("itag", 0)
                                val idx = itagLadder.indexOf(itag)
                                if (idx >= 0) idx else 99
                            }.thenByDescending { safeBitrate(it.first) }
                        ).firstOrNull() ?: audioFormats.maxByOrNull { safeBitrate(it.first) }
                    }
                } ?: audioFormats.first()

                val selected = selectedPair.first
                val selectedUrl = selectedPair.second
                val selectedMime = selected.optString("mimeType", "audio/mp4")
                val selectedBitrate = safeBitrate(selected)
                val durationMs = selected.optLong("approxDurationMs", 0L)
                val videoDetails = playerJson.optJSONObject("videoDetails")

                val title = videoDetails?.optString("title") ?: ""
                val author = videoDetails?.optString("author") ?: ""

                // FIX #27: Extract highest resolution thumbnail if present
                val artworkUrl = extractBestArtworkUrl(videoDetails)

                // FIX #28: Robust container inference
                val container = when {
                    selectedMime.contains("mp4", ignoreCase = true) ||
                        selectedMime.contains("m4a", ignoreCase = true) ||
                        selectedMime.contains("aac", ignoreCase = true) -> "m4a"
                    selectedMime.contains("webm", ignoreCase = true) ||
                        selectedMime.contains("opus", ignoreCase = true) -> "webm"
                    selectedMime.contains("ogg", ignoreCase = true) -> "ogg"
                    else -> if (selected.optInt("itag", 0) in listOf(140, 139)) "m4a" else "webm"
                }

                Log.i(TAG, "[$traceId] Successfully resolved $videoId via ${client.name} (itag: ${selected.optInt("itag")}, bitrate: $selectedBitrate)")
                val finalUrl = maybeAppendStreamPot(selectedUrl, client, guestPass)
                    ?: run {
                        // Formats came back but the URL could not be attested;
                        // hand the chain a signal it can act on (poToken
                        // recovery) instead of a stream that 403s on fetch.
                        updateBestSignal(YtmBlockSignal.PoTokenInvalid)
                        return AttemptResult.Failure(
                            YtmBlockSignal.PoTokenInvalid,
                            isClientSpecific = false,
                        )
                    }

                // On VPN or explicit forceRefresh, verify that the googlevideo
                // edge actually serves bytes for this client's URL instead of
                // returning a guaranteed HTTP 403 ("Stream link expired") to
                // ExoPlayer. If GVS rejects this client's URL (403/404/410),
                // fail this candidate so the chain advances to the next client
                // or triggers PoToken recovery.
                if ((isVpn || forceRefresh) && !deadlineExceeded()) {
                    val probeCode = probeStreamUrlPlayable(
                        url = finalUrl,
                        userAgent = actualRequestUa,
                        isWebClient = client.isWeb,
                        activeCalls = activeCalls,
                        client = client,
                    )
                    if (probeCode == 403 || probeCode == 404 || probeCode == 410) {
                        Log.w(TAG, "[$traceId] GVS probe rejected ${client.name} URL with HTTP $probeCode for $videoId; trying next client")
                        val probeSig = if (probeCode == 403) YtmBlockSignal.PoTokenInvalid else YtmBlockSignal.VideoGone
                        updateBestSignal(probeSig)
                        return AttemptResult.Failure(probeSig, isClientSpecific = true)
                    }
                }

                // FIX #8 & #20: Pre-connect non-blocking, non-fatal, on dedicated executor with wrapped scheduling
                runCatching {
                    preConnectExecutor.execute {
                        runCatching {
                            YtmHttpClient.preConnect(finalUrl)
                        }.onFailure {
                            Log.w(TAG, "[$traceId] preConnect async failed for ${client.name}: ${it.message}")
                        }
                    }
                }.onFailure {
                    Log.w(TAG, "[$traceId] Could not schedule preConnect for ${client.name}: ${it.message}")
                }

                val payload = mapOf(
                    "videoId" to videoId,
                    "url" to finalUrl,
                    "mimeType" to selectedMime.split(";").first().trim(),
                    "container" to container,
                    "bitrateKbps" to (selectedBitrate / 1000),
                    "durationMs" to durationMs,
                    "title" to title,
                    "artist" to author,
                    "artworkUrl" to artworkUrl,
                    "userAgent" to actualRequestUa, // FIX #8: Matches actual request UA
                    // Only a stream resolved under the session may be fetched with
                    // the session (same rule as the Dart Tier-1). The media URL of
                    // an age-gated track is the one case where it matters: the
                    // googlevideo edge re-checks the identity that was granted it.
                    // A guest pass resolved without the session must also fetch
                    // without it.
                    "cookies" to if (client.acceptsSessionAuth && !guestPass) {
                        cookieStore.getMergedCookieHeader(client.endpointHost)
                    } else null,
                    "activeClient" to client.name,
                    "traceId" to traceId,
                    "expiresAt" to parseUrlExpiryEpochSeconds(finalUrl)
                )
                return AttemptResult.Success(payload)
            } catch (t: Throwable) {
                // FIX #13: Never mask fatal JVM errors
                if (t is VirtualMachineError) throw t
                if (t is ThreadDeath) throw t
                if (t is InterruptedException || Thread.currentThread().isInterrupted) {
                    return AttemptResult.Interrupted
                }
                Log.w(TAG, "[$traceId] Failed resolving with ${client.name}: ${t.message}")
                lastExceptionRef.set(t)
                val sig = if (t is InnertubeException) {
                    updateBestSignal(t.signal)
                    t.signal
                } else null

                // FIX #2: Count transport-level egress blocks toward short-circuit
                val isTransportEgressBlock =
                    sig == YtmBlockSignal.IpBlocked ||
                    sig == YtmBlockSignal.BotChallenge ||
                    sig == YtmBlockSignal.PoTokenInvalid

                val isGuestClient = guestPass || !client.acceptsSessionAuth || !cookieStore.isSessionValid()
                val transportGuestSignInAsBlock =
                    sig == YtmBlockSignal.SignInRequired &&
                    isGuestClient &&
                    blockSignalCount.get() > 0

                if (isTransportEgressBlock || transportGuestSignInAsBlock) {
                    blockClients.add(client.name)
                    val count = blockSignalCount.incrementAndGet()
                    if (count >= shortCircuitThreshold) {
                        val winningSignal = lastSignalRef.get() ?: YtmBlockSignal.BotChallenge
                        Log.w(TAG, "[$traceId] Short-circuiting chain on transport block: $count block signals ($winningSignal) from (${blockClients.joinToString()}) for $videoId")
                        val exc = InnertubeException(
                            signal = winningSignal,
                            message = "Blocked by $count clients (${blockClients.joinToString()}) for video $videoId",
                            traceId = traceId
                        )
                        if (shortCircuit.compareAndSet(null, exc)) {
                            globalBlockSignal.set(winningSignal)
                            if (winningSignal == YtmBlockSignal.IpBlocked ||
                                winningSignal == YtmBlockSignal.BotChallenge ||
                                winningSignal == YtmBlockSignal.PoTokenInvalid) {
                                egressBlockBreaker.onBlock()
                            }
                        }
                    }
                }

                val isClientSpecific = sig == YtmBlockSignal.ClientDeprecated ||
                    sig == YtmBlockSignal.SabrEnforced ||
                    sig == YtmBlockSignal.SignatureDecipherFailed
                if (sig == YtmBlockSignal.SabrEnforced) {
                    SabrDemotionStore.markSabrEnforced(client)
                }
                return AttemptResult.Failure(sig, isClientSpecific = isClientSpecific)
            }
        }

        val trackType = ClientWinnerStore.TRACK_TYPE_MUSIC
        val winnerStore = ClientWinnerStore.getInstance(context)

        // Authenticated cold-start datasyncId bootstrap
        if (cookieStore.isSessionValid() && PoTokenManager.dataSyncId.isEmpty()) {
            val now = android.os.SystemClock.elapsedRealtime()
            val last = lastDataSyncBootstrapMs.get()
            // FIX #21: Atomic check-and-set for datasync bootstrap
            if (now - last > DATASYNC_BOOTSTRAP_INTERVAL_MS && lastDataSyncBootstrapMs.compareAndSet(last, now)) {
                // The bootstrap exists to harvest the account's dataSyncId, so it
                // must carry the session even when no dataSyncId is known yet.
                val bootstrapped = attemptClient(
                    ClientType.WEB_REMIX,
                    ignoreShortCircuit = true,
                    demoteSessionToGuest = false,
                )
                // FIX #3 & #14: Comprehensive handling of AttemptResult in datasync bootstrap
                when (bootstrapped) {
                    is AttemptResult.Success -> {
                        winnerStore.recordWinningClient(trackType, ClientType.WEB_REMIX)
                        resetEgressBlockBreaker()
                        return bootstrapped.payload
                    }
                    is AttemptResult.Failure -> {
                        if (bootstrapped.isClientSpecific) {
                            winnerStore.recordFailure(trackType, ClientType.WEB_REMIX)
                        }
                        // FIX #11: Differentiate bootstrap retry cooldown by failure signal
                        val backoffMs = when (bootstrapped.signal) {
                            YtmBlockSignal.RateLimited -> 60_000L
                            YtmBlockSignal.NetworkUnavailable -> 10_000L
                            else -> 30_000L
                        }
                        lastDataSyncBootstrapMs.set(now - DATASYNC_BOOTSTRAP_INTERVAL_MS + backoffMs)
                    }
                    is AttemptResult.Interrupted -> {
                        Thread.currentThread().interrupt()
                        lastDataSyncBootstrapMs.set(now - DATASYNC_BOOTSTRAP_INTERVAL_MS + 5_000L)
                        throw InnertubeException(
                            signal = YtmBlockSignal.NetworkUnavailable,
                            message = "Stream resolution interrupted during datasync bootstrap for $videoId",
                            traceId = traceId
                        )
                    }
                    is AttemptResult.ShortCircuited -> {
                        shortCircuit.get()?.let { throw it }
                    }
                }
            }
        }

        // Single-client mode (age-gate rescue). No hedge, no fallback ladder:
        // the caller already walked every other client, and the hedge below
        // would drop a slow-but-correct WEB answer on its 3 s race window.
        // [attemptClient] still does the work that matters here — session
        // cookies + SAPISIDHASH + account poToken, then signature and `n`
        // deciphering — which is exactly what a WEB player response needs.
        if (forceClient != null) {
            // The age-gate rescue only works under the signed-in session, so it
            // must not be demoted to a guest pass even without a dataSyncId.
            val result = attemptClient(
                forceClient,
                ignoreShortCircuit = true,
                demoteSessionToGuest = false,
            )
            when (result) {
                is AttemptResult.Success -> return result.payload
                is AttemptResult.Interrupted -> {
                    Thread.currentThread().interrupt()
                    throw InnertubeException(
                        signal = YtmBlockSignal.Interrupted,
                        message = "Age-gate resolution interrupted for $videoId",
                        traceId = traceId
                    )
                }
                is AttemptResult.Failure -> throw InnertubeException(
                    signal = result.signal ?: YtmBlockSignal.AgeRestricted,
                    message = "Age-gate resolution failed on ${forceClient.name} for $videoId",
                    traceId = traceId
                )
                is AttemptResult.ShortCircuited -> throw InnertubeException(
                    signal = lastSignalRef.get() ?: YtmBlockSignal.AgeRestricted,
                    message = "Age-gate resolution short-circuited on ${forceClient.name} for $videoId",
                    traceId = traceId
                )
            }
        }

        fun tryPoTokenRecovery(): Map<String, Any?>? {
            // Recovery can block on BotGuard WebView token minting; never enter
            // it once the overall resolve budget is already spent.
            if (deadlineExceeded()) {
                Log.w(TAG, "[$traceId] Resolve deadline exceeded; skipping PoToken recovery for $videoId")
                return null
            }
            val sc = shortCircuit.get()
            val recoverySignal = sc?.signal ?: lastSignalRef.get()
            val tokenStale = PoTokenManager.isExpired() || PoTokenManager.isLimitedMode
            val vpnEgressBlock = isVpn &&
                (recoverySignal == YtmBlockSignal.BotChallenge ||
                 recoverySignal == YtmBlockSignal.IpBlocked)
            if (recoverySignal == YtmBlockSignal.PoTokenInvalid ||
                (recoverySignal == YtmBlockSignal.BotChallenge && (tokenStale || forceRefresh)) ||
                vpnEgressBlock) {
                // On a VPN exit (especially after an in-place country switch on
                // the same tun0 interface), a non-expired poToken minted on the
                // previous IP triggers BotChallenge or HTTP 403 IpBlocked.
                // Invalidate it (throttled to 30s) so ensureReadySync() mints a
                // fresh token bound to the current VPN exit IP.
                if (!tokenStale && (vpnEgressBlock || forceRefresh || recoverySignal == YtmBlockSignal.PoTokenInvalid)) {
                    val now = android.os.SystemClock.elapsedRealtime()
                    val last = lastBotRefreshTriggerMs.get()
                    if (now - last > 30_000L && lastBotRefreshTriggerMs.compareAndSet(last, now)) {
                        Log.i(TAG, "[$traceId] Invalidating stale-egress poToken before recovery ($recoverySignal, isVpn=$isVpn)")
                        PoTokenManager.invalidate()
                    } else {
                        Log.d(TAG, "[$traceId] Skipping PoToken recovery retry: invalidation throttled within 30s window")
                        return null
                    }
                }
                val refreshed = runCatching { PoTokenManager.ensureReadySync() }.getOrDefault(false)
                if (refreshed && !PoTokenManager.isLimitedMode) {
                    Log.i(TAG, "[$traceId] PoToken refreshed, retrying WEB_REMIX...")
                    val webRes = attemptClient(ClientType.WEB_REMIX, ignoreShortCircuit = true)
                    // FIX #4: Abort on Interrupted in recovery
                    if (webRes is AttemptResult.Interrupted) {
                        Thread.currentThread().interrupt()
                        throw InnertubeException(
                            signal = YtmBlockSignal.NetworkUnavailable,
                            message = "Stream resolution interrupted during PoToken recovery for $videoId",
                            traceId = traceId
                        )
                    }
                    if (webRes is AttemptResult.Success) {
                        shortCircuit.set(null) // clear short-circuit on recovery
                        winnerStore.recordWinningClient(trackType, ClientType.WEB_REMIX)
                        resetEgressBlockBreaker()
                        return webRes.payload
                    }
                    // FIX #10: Skip subsequent recovery attempt if failure is NetworkUnavailable or RateLimited
                    if (webRes is AttemptResult.Failure &&
                        (webRes.signal == YtmBlockSignal.NetworkUnavailable ||
                         webRes.signal == YtmBlockSignal.RateLimited)) {
                        Log.d(TAG, "[$traceId] WEB_REMIX recovery failed with ${webRes.signal}; skipping Android client retry")
                        return null
                    }

                    Log.i(TAG, "[$traceId] WEB_REMIX retry failed, retrying ANDROID_MUSIC with fresh poToken...")
                    val androidRes = attemptClient(ClientType.ANDROID_MUSIC, ignoreShortCircuit = true)
                    // FIX #4: Abort on Interrupted in recovery
                    if (androidRes is AttemptResult.Interrupted) {
                        Thread.currentThread().interrupt()
                        throw InnertubeException(
                            signal = YtmBlockSignal.NetworkUnavailable,
                            message = "Stream resolution interrupted during PoToken recovery for $videoId",
                            traceId = traceId
                        )
                    }
                    if (androidRes is AttemptResult.Success) {
                        shortCircuit.set(null) // clear short-circuit on recovery
                        winnerStore.recordWinningClient(trackType, ClientType.ANDROID_MUSIC)
                        resetEgressBlockBreaker()
                        return androidRes.payload
                    }
                }
            }
            return null
        }

        val candidate1 = clientChain.firstOrNull()
        val candidate2 = clientChain.getOrNull(1)

        val completionService = ExecutorCompletionService<Pair<ClientType, AttemptResult>>(streamResolverPool)

        fun submitCandidate(client: ClientType): Future<Pair<ClientType, AttemptResult>>? {
            return try {
                val future = completionService.submit(Callable {
                    val res = attemptClient(client)
                    client to res
                })
                activeFutures.add(future)
                future
            } catch (e: java.util.concurrent.RejectedExecutionException) {
                Log.w(TAG, "Stream resolver pool rejected candidate ${client.name}", e)
                null
            }
        }

        if (Thread.currentThread().isInterrupted) {
            throw InnertubeException(
                signal = YtmBlockSignal.Interrupted,
                message = "Stream resolution interrupted before start for $videoId",
                traceId = traceId
            )
        }

        var candidate1Submitted = false
        if (candidate1 != null) {
            candidate1Submitted = submitCandidate(candidate1) != null
        }

        // Wait up to HEDGE_DELAY_MS (350 ms) for candidate 1 via completionService.poll
        if (candidate1Submitted) {
            try {
                val completedFuture = completionService.poll(HEDGE_DELAY_MS, TimeUnit.MILLISECONDS)
                if (completedFuture != null) {
                    activeFutures.remove(completedFuture)
                    val (client, res) = completedFuture.get()
                    when (res) {
                        is AttemptResult.Success -> {
                            // FIX #5: Cleanly cancel all in-flight calls on success
                            cancelAll()
                            winnerStore.recordWinningClient(trackType, client)
                            resetEgressBlockBreaker()
                            return res.payload
                        }
                        is AttemptResult.Failure -> {
                            if (res.isClientSpecific) {
                                winnerStore.recordFailure(trackType, client)
                            }
                        }
                        is AttemptResult.Interrupted -> {
                            cancelAll()
                            throw InnertubeException(
                                signal = YtmBlockSignal.Interrupted,
                                message = "Stream resolution interrupted for video $videoId",
                                traceId = traceId
                            )
                        }
                        is AttemptResult.ShortCircuited -> {}
                    }
                }
            } catch (e: InterruptedException) {
                Thread.currentThread().interrupt()
                cancelAll()
                throw InnertubeException(
                    signal = YtmBlockSignal.Interrupted,
                    message = "Stream resolution interrupted during hedge delay for $videoId",
                    traceId = traceId
                )
            } catch (e: CancellationException) {
                // FIX #5: Catch CancellationException explicitly around Future.get()
                Log.d(TAG, "[$traceId] Candidate 1 was canceled: ${e.message}")
            } catch (e: ExecutionException) {
                val cause = e.cause
                if (cause is VirtualMachineError || cause is ThreadDeath) {
                    throw cause
                }
                Log.w(TAG, "Candidate 1 execution threw: ${cause?.message}")
            }
        }

        shortCircuit.get()?.let { cancelAll(); throw it }

        if (Thread.currentThread().isInterrupted) {
            cancelAll()
            throw InnertubeException(
                signal = YtmBlockSignal.Interrupted,
                message = "Stream resolution interrupted before launching candidate 2 for $videoId",
                traceId = traceId
            )
        }

        // Hedged race: launch candidate 2 if candidate 1 did not complete in hedge window
        if (candidate2 != null) {
            submitCandidate(candidate2)
        }

        // Race remaining active candidates using completionService.poll with remaining timeout
        val hedgeRaceDeadline = minOf(
            android.os.SystemClock.elapsedRealtime() + hedgeRaceBudgetMs,
            resolveDeadlineMs,
        )
        while (activeFutures.isNotEmpty()) {
            val remainingMs = hedgeRaceDeadline - android.os.SystemClock.elapsedRealtime()
            if (remainingMs <= 0) break

            try {
                val completed = completionService.poll(remainingMs, TimeUnit.MILLISECONDS) ?: break
                activeFutures.remove(completed)
                val (client, res) = completed.get()
                when (res) {
                    is AttemptResult.Success -> {
                        // FIX #5: Cleanly cancel all in-flight calls on success
                        cancelAll()
                        winnerStore.recordWinningClient(trackType, client)
                        resetEgressBlockBreaker()
                        return res.payload
                    }
                    is AttemptResult.Failure -> {
                        if (res.isClientSpecific) {
                            winnerStore.recordFailure(trackType, client)
                        }
                    }
                    is AttemptResult.Interrupted -> {
                        cancelAll()
                        throw InnertubeException(
                            signal = YtmBlockSignal.Interrupted,
                            message = "Stream resolution interrupted for video $videoId",
                            traceId = traceId
                        )
                    }
                    is AttemptResult.ShortCircuited -> {}
                }
            } catch (e: InterruptedException) {
                Thread.currentThread().interrupt()
                cancelAll()
                throw InnertubeException(
                    signal = YtmBlockSignal.Interrupted,
                    message = "Stream resolution interrupted during hedged race for $videoId",
                    traceId = traceId
                )
            } catch (e: CancellationException) {
                // FIX #5: Catch CancellationException explicitly around Future.get()
                Log.d(TAG, "[$traceId] Candidate future was canceled during race: ${e.message}")
            } catch (e: ExecutionException) {
                val cause = e.cause
                if (cause is VirtualMachineError || cause is ThreadDeath) {
                    throw cause
                }
                Log.w(TAG, "Candidate execution threw in race: ${cause?.message}")
            }

            shortCircuit.get()?.let { cancelAll(); throw it }
        }

        // Race timed out or candidates finished: cancel any remaining in-flight calls
        cancelAll()

        shortCircuit.get()?.let { sc ->
            if (sc.signal == YtmBlockSignal.BotChallenge ||
                sc.signal == YtmBlockSignal.PoTokenInvalid ||
                (isVpn && sc.signal == YtmBlockSignal.IpBlocked)) {
                tryPoTokenRecovery()?.let { return it }
            }
            throw sc
        }

        if (Thread.currentThread().isInterrupted) {
            throw InnertubeException(
                signal = YtmBlockSignal.Interrupted,
                message = "Stream resolution interrupted before sequential fallback for $videoId",
                traceId = traceId
            )
        }

        // Fallback: sequential check on remaining candidates in chain.
        // Direct paths cap at 3; VPN paths allow up to 5 (bounded by the 12s
        // deadline) so last-resort clients (ANDROID_TESTSUITE, WEB_EMBEDDED)
        // are not dropped before being tried.
        val remainingClients = clientChain.drop(2).take(if (isVpn) 5 else 3)
        for (client in remainingClients) {
            if (Thread.currentThread().isInterrupted) {
                throw InnertubeException(
                    signal = YtmBlockSignal.Interrupted,
                    message = "Stream resolution interrupted during sequential fallback for $videoId",
                    traceId = traceId
                )
            }
            // Stop walking the tail once the overall budget is spent rather
            // than serially paying another client's full timeout.
            if (deadlineExceeded()) {
                Log.w(TAG, "[$traceId] Resolve deadline exceeded; abandoning sequential fallback for $videoId")
                break
            }

            val res = attemptClient(client)
            when (res) {
                is AttemptResult.Success -> {
                    winnerStore.recordWinningClient(trackType, client)
                    resetEgressBlockBreaker()
                    return res.payload
                }
                is AttemptResult.Failure -> {
                    if (res.isClientSpecific) {
                        winnerStore.recordFailure(trackType, client)
                    }
                }
                is AttemptResult.Interrupted -> {
                    throw InnertubeException(
                        signal = YtmBlockSignal.Interrupted,
                        message = "Stream resolution interrupted during sequential fallback for $videoId",
                        traceId = traceId
                    )
                }
                is AttemptResult.ShortCircuited -> {}
            }

            shortCircuit.get()?.let { sc ->
                if (sc.signal == YtmBlockSignal.BotChallenge ||
                sc.signal == YtmBlockSignal.PoTokenInvalid ||
                (isVpn && sc.signal == YtmBlockSignal.IpBlocked)) {
                    tryPoTokenRecovery()?.let { return it }
                }
                throw sc
            }
        }

        tryPoTokenRecovery()?.let { return it }

        // FIX #3: Respect any short-circuit triggered by the final recovery attempt
        shortCircuit.get()?.let { throw it }

        // No client produced a verdict: this is local budget exhaustion, not a
        // transport verdict. Reporting NetworkUnavailable here made the NewPipe
        // fallback in YtmExtractorPlugin skip a track it could still resolve.
        val finalSignal = lastSignalRef.get() ?: YtmBlockSignal.DeadlineExceeded
        throw InnertubeException(
            signal = finalSignal,
            message = "All Innertube client fallback resolutions failed for video $videoId",
            traceId = traceId,
            cause = lastExceptionRef.get()
        )
    }

    private fun extractUrlFromFormat(format: JSONObject): String? {
        val directUrl = format.optString("url")
        if (directUrl.isNotEmpty()) {
            return applyNTransformIfNeeded(directUrl)
        }

        val cipher = format.optString("signatureCipher").ifEmpty { format.optString("cipher") }
        if (cipher.isNotEmpty()) {
            return runCatching {
                var rawUrl: String? = null
                var sig: String? = null
                var sigParam: String = "sig"

                val pairs = cipher.split("&")
                for (pair in pairs) {
                    val parts = pair.split("=", limit = 2)
                    if (parts.size == 2) {
                        when (parts[0]) {
                            "url" -> rawUrl = URLDecoder.decode(parts[1], "UTF-8")
                            "s" -> sig = URLDecoder.decode(parts[1], "UTF-8")
                            "sp" -> sigParam = URLDecoder.decode(parts[1], "UTF-8")
                        }
                    }
                }

                if (rawUrl != null) {
                    val resolved = if (sig != null) {
                        val decipherCache = JsDecipherCache.getInstance(context)
                        // Rules are keyed by player build: replaying rules from a
                        // previous build signs the URL with a stale transform and
                        // googlevideo rejects it with 403.
                        val rulesKey = PlayerJavaScript.currentPlayerHash() ?: "default"
                        val deciphered = try {
                            decipherCache.decipherSignature(sig, rulesKey)
                        } catch (_: Exception) {
                            PlayerJavaScript.init(context)
                            PlayerJavaScript.decipherSignature(sig)
                                ?: throw UndecipherableSignatureException("rhino_failed")
                        }
                        val separator = if (rawUrl.contains("?")) "&" else "?"
                        "$rawUrl$separator$sigParam=${URLEncoder.encode(deciphered, "UTF-8")}"
                    } else {
                        rawUrl
                    }
                    applyNTransformIfNeeded(resolved)
                } else {
                    null
                }
            }.getOrElse { t ->
                Log.w(TAG, "Discarding ciphered format (itag ${format.optInt("itag")}): ${t.message}")
                null
            }
        }
        return null
    }

    /**
     * FIX #9 / B-02: Surgically replaces only the 'n' parameter in the query string with boundary anchoring,
     * preserving parameter order, other parameters, and percent-encoding.
     * Routes through cached rules as fast path and PlayerJavaScript (Rhino engine) as primary resolver.
     *
     * Returns null when the URL carries an `n` parameter that could not be
     * transformed: googlevideo answers every fetch of an untransformed-`n` URL
     * with 403, so such a URL is unusable and must be discarded rather than
     * handed to the player as a guaranteed-burned URL.
     */
    private fun applyNTransformIfNeeded(url: String): String? {
        return try {
            val uri = Uri.parse(url)
            val n = uri.getQueryParameter("n") ?: return url
            if (n.isEmpty()) return url

            // Fast path: cached transform rules
            val cache = JsDecipherCache.getInstance(context)
            val cachedTransformed = runCatching { cache.decipherN(n) }.getOrNull()
            if (!cachedTransformed.isNullOrEmpty() && cachedTransformed != n) {
                val encodedOld = URLEncoder.encode(n, "UTF-8")
                val encodedNew = URLEncoder.encode(cachedTransformed, "UTF-8")

                val patternExact = Regex("([?&])n=${Regex.escape(n)}(?=&|$)")
                val patternEncoded = Regex("([?&])n=${Regex.escape(encodedOld)}(?=&|$)")

                return when {
                    patternExact.containsMatchIn(url) -> patternExact.replaceFirst(url, "$1n=" + Regex.escapeReplacement(encodedNew))
                    patternEncoded.containsMatchIn(url) -> patternEncoded.replaceFirst(url, "$1n=" + Regex.escapeReplacement(encodedNew))
                    else -> {
                        uri.buildUpon().clearQuery().apply {
                            for (name in uri.queryParameterNames) {
                                if (name == "n") appendQueryParameter("n", cachedTransformed)
                                else uri.getQueryParameters(name).forEach { appendQueryParameter(name, it) }
                            }
                        }.build().toString()
                    }
                }
            }

            // Primary engine: deobfuscate n via PlayerJavaScript (Rhino)
            val deobfuscated = PlayerJavaScript.deobfuscateN(url)
            if (!deobfuscated.isNullOrEmpty()) {
                return deobfuscated
            }
            Log.w(TAG, "n-parameter deobfuscation unavailable; discarding URL to avoid 403 burning")
            null
        } catch (t: Throwable) {
            Log.w(TAG, "n-transform failed: ${t.message}; discarding URL")
            null
        }
    }

    private fun safeBitrate(format: JSONObject): Int {
        val b = format.optInt("bitrate", 0)
        if (b > 0) return b
        val avgB = format.optInt("averageBitrate", 0)
        if (avgB > 0) return avgB
        return when (format.optInt("itag", 0)) {
            251 -> 160000
            140 -> 128000
            139, 250 -> 70000
            249 -> 50000
            else -> 128000
        }
    }

    private fun extractBestArtworkUrl(videoDetails: JSONObject?): String? {
        val thumbnails = videoDetails?.optJSONObject("thumbnail")?.optJSONArray("thumbnails") ?: return null
        if (thumbnails.length() == 0) return null
        var maxArea = 0L
        var bestUrl: String? = null
        for (i in 0 until thumbnails.length()) {
            val t = thumbnails.optJSONObject(i) ?: continue
            val w = t.optLong("width", 0L)
            val h = t.optLong("height", 0L)
            val area = if (w > 0 && h > 0) w * h else w
            val u = t.optString("url")
            if (area >= maxArea && u.isNotEmpty()) {
                maxArea = area
                bestUrl = u
            }
        }
        return bestUrl
    }

    private fun parseUrlExpiryEpochSeconds(url: String): Long? = runCatching {
        Uri.parse(url).getQueryParameter("expire")?.toLongOrNull()
    }.getOrNull()

    fun requestPlayer(
        videoId: String,
        clientType: ClientType,
        activeCalls: ConcurrentHashMap<ClientType, CopyOnWriteArrayList<okhttp3.Call>>? = null,
        deadlineMs: Long = Long.MAX_VALUE,
        guestPass: Boolean = false,
    ): JSONObject {
        val endpoint = "${clientType.endpointHost}/youtubei/v1/player?prettyPrint=false&key=$API_KEY"
        val payload = buildPlayerBody(videoId, clientType, guestPass)
        // Direct paths use the 3s resolve client; VPN paths use the 8s VPN
        // resolve client so tunnel RTT + TLS handshakes do not time out every call.
        val isVpn = try { CellularFailoverHelper.isVpnActive(context) } catch (_: Throwable) { false }
        val resolveClient = if (isVpn) {
            YtmHttpClient.vpnResolveOkHttpClient
        } else {
            YtmHttpClient.resolveOkHttpClient
        }
        return postWithRetry(
            endpoint, payload, clientType, RateLimiter.Bucket.PLAYER,
            maxAttempts = 2, activeCalls = activeCalls,
            client = resolveClient,
            deadlineMs = deadlineMs,
            guestPass = guestPass,
        )
    }

    fun requestBrowse(browseId: String, clientType: ClientType = ClientType.WEB_REMIX): JSONObject {
        val endpoint = "${clientType.endpointHost}/youtubei/v1/browse?prettyPrint=false&key=$API_KEY"
        val payload = JSONObject().apply {
            put("context", buildClientContext(clientType))
            put("browseId", browseId)
        }
        return postWithRetry(endpoint, payload, clientType, RateLimiter.Bucket.BROWSE)
    }

    fun requestContinuation(token: String, clientType: ClientType = ClientType.WEB_REMIX): JSONObject {
        val endpoint = "${clientType.endpointHost}/youtubei/v1/browse?prettyPrint=false&key=$API_KEY"
        val payload = JSONObject().apply {
            put("context", buildClientContext(clientType))
            put("continuation", token)
        }
        return postWithRetry(endpoint, payload, clientType, RateLimiter.Bucket.BROWSE)
    }

    fun requestSearch(query: String, params: String? = null, clientType: ClientType = ClientType.WEB_REMIX): JSONObject {
        val endpoint = "${clientType.endpointHost}/youtubei/v1/search?prettyPrint=false&key=$API_KEY"
        val payload = JSONObject().apply {
            put("context", buildClientContext(clientType))
            put("query", query)
            if (!params.isNullOrEmpty()) {
                put("params", params)
            }
            if (clientType.isWeb) {
                val poToken = if (clientType.acceptsSessionAuth && cookieStore.isSessionValid() && PoTokenManager.dataSyncId.isNotEmpty()) {
                    PoTokenManager.accountPoTokenForSync(PoTokenManager.dataSyncId)
                } else {
                    PoTokenManager.streamingPoToken
                }
                if (poToken.isNotEmpty()) {
                    put("serviceIntegrityDimensions", JSONObject().put("poToken", poToken))
                }
            }
        }
        return postWithRetry(endpoint, payload, clientType, RateLimiter.Bucket.SEARCH)
    }

    /**
     * Searches through the capability-ordered SEARCH chain instead of pinning
     * every request to WEB_REMIX.
     *
     * `DEFAULT_SEARCH_CHAIN` / `DEFAULT_BROWSE_CHAIN` and their VPN reorderings
     * were unreachable before this: [ResolutionStrategy.buildChain] had exactly one
     * caller, with [ResolutionStrategy.Operation.STREAM_RESOLVE]. A WEB_REMIX-side
     * block therefore took search and browsing down even though four other clients
     * were declared eligible for them.
     *
     * Terminal transport signals abort the walk; a per-client verdict moves on to
     * the next client, and two egress-wide verdicts are enough to stop.
     */
    fun requestSearchAuto(query: String, params: String? = null): JSONObject =
        requestThroughChain(
            ResolutionStrategy.Operation.SEARCH,
            describe = "search",
        ) { client ->
            requestSearch(query, params, client).also { lastSearchClient = client }
        }

    /** Browse equivalent of [requestSearchAuto]. */
    fun requestBrowseAuto(browseId: String): JSONObject =
        requestThroughChain(
            ResolutionStrategy.Operation.BROWSE,
            describe = "browse:$browseId",
        ) { client ->
            requestBrowse(browseId, client)
        }

    /**
     * Replays a search continuation against the client that produced it.
     *
     * Deliberately not chain-driven: a continuation token is issued by one client
     * and is not portable across clients, so re-walking the chain would hand a
     * WEB_REMIX token to ANDROID_VR and get an empty page back.
     */
    fun requestContinuationAuto(token: String): JSONObject =
        requestContinuation(token, lastSearchClient)

    /**
     * Shared client walk for the non-player operations.
     *
     * [attempt] performs one request against one client. The walk stops on a
     * terminal transport verdict, because nothing else will succeed on this egress,
     * and tolerates per-client verdicts up to [MAX_EGRESS_VERDICTS] so a blocked
     * egress cannot cost a full chain of timeouts.
     */
    private inline fun requestThroughChain(
        op: ResolutionStrategy.Operation,
        describe: String,
        attempt: (ClientType) -> JSONObject,
    ): JSONObject {
        val chain = resolutionStrategy.buildChain(
            op,
            limitedMode = PoTokenManager.isLimitedMode,
            hasJsEngine = true,
        ).take(MAX_CHAIN_ATTEMPTS)

        var lastError: Throwable? = null
        var egressVerdicts = 0
        for (client in chain) {
            try {
                return attempt(client)
            } catch (e: Throwable) {
                if (e is VirtualMachineError || e is ThreadDeath) throw e
                if (e is InterruptedException) {
                    Thread.currentThread().interrupt()
                    throw e
                }
                lastError = e
                val signal = (e as? InnertubeException)?.signal
                Log.w(TAG, "$describe: ${client.name} failed (${e.message}); walking the chain")
                if (signal == YtmBlockSignal.RateLimited ||
                    signal == YtmBlockSignal.NetworkUnavailable ||
                    signal == YtmBlockSignal.Interrupted
                ) {
                    throw e
                }
                if (signal == YtmBlockSignal.IpBlocked ||
                    signal == YtmBlockSignal.BotChallenge ||
                    signal == YtmBlockSignal.PoTokenInvalid
                ) {
                    egressVerdicts++
                    if (egressVerdicts >= MAX_EGRESS_VERDICTS) throw e
                }
            }
        }

        lastError?.let { throw it }
        throw InnertubeException(
            signal = YtmBlockSignal.ClientDeprecated,
            message = "No eligible client for $describe",
            traceId = UUID.randomUUID().toString(),
        )
    }

    private fun addActiveCall(
        activeCalls: ConcurrentHashMap<ClientType, CopyOnWriteArrayList<okhttp3.Call>>?,
        clientType: ClientType,
        call: okhttp3.Call
    ) {
        if (activeCalls == null) return
        synchronized(activeCalls) {
            val list = activeCalls[clientType]
                ?: CopyOnWriteArrayList<okhttp3.Call>().also {
                    activeCalls[clientType] = it
                }
            list.add(call)
        }
    }

    private fun removeActiveCall(
        activeCalls: ConcurrentHashMap<ClientType, CopyOnWriteArrayList<okhttp3.Call>>?,
        clientType: ClientType,
        call: okhttp3.Call
    ) {
        if (activeCalls == null) return
        synchronized(activeCalls) {
            activeCalls[clientType]?.let { list ->
                list.remove(call)
                if (list.isEmpty()) {
                    activeCalls.remove(clientType)
                }
            }
        }
    }

    private fun postWithRetry(
        urlStr: String,
        body: JSONObject,
        clientType: ClientType,
        bucket: RateLimiter.Bucket,
        maxAttempts: Int = 3,
        activeCalls: ConcurrentHashMap<ClientType, CopyOnWriteArrayList<okhttp3.Call>>? = null,
        client: okhttp3.OkHttpClient = YtmHttpClient.okHttpClient,
        deadlineMs: Long = Long.MAX_VALUE,
        guestPass: Boolean = false,
    ): JSONObject {
        var lastError: Exception? = null
        val traceId = UUID.randomUUID().toString()
        var sleepAfterAttemptMs = 0L

        for (attempt in 0 until maxAttempts) {
            if (deadlineMs != Long.MAX_VALUE && android.os.SystemClock.elapsedRealtime() >= deadlineMs) {
                lastError = java.util.concurrent.TimeoutException("Resolve deadline exceeded before attempt $attempt for ${clientType.name}")
                break
            }
            // FIX #6: Check interruption at the start of every attempt
            if (Thread.currentThread().isInterrupted) {
                lastError = IOException("Innertube request interrupted before attempt $attempt for ${clientType.name}")
                break
            }

            if (sleepAfterAttemptMs > 0) {
                val budget = if (deadlineMs != Long.MAX_VALUE) maxOf(0L, deadlineMs - android.os.SystemClock.elapsedRealtime()) else sleepAfterAttemptMs
                val actualSleep = minOf(sleepAfterAttemptMs, budget)
                if (actualSleep <= 0 && deadlineMs != Long.MAX_VALUE) {
                    lastError = java.util.concurrent.TimeoutException("Resolve deadline reached during retry backoff for ${clientType.name}")
                    break
                }
                try {
                    Thread.sleep(actualSleep)
                } catch (_: InterruptedException) {
                    Thread.currentThread().interrupt()
                    lastError = IOException("Sleep interrupted between attempts for ${clientType.name}")
                    break
                }
                sleepAfterAttemptMs = 0L
            }

            val permitMaxWait = if (deadlineMs != Long.MAX_VALUE) {
                minOf(10_000L, maxOf(0L, deadlineMs - android.os.SystemClock.elapsedRealtime()))
            } else {
                30_000L
            }
            when (rateLimiter.tryAcquirePermit(bucket, maxWaitMs = permitMaxWait)) {
                RateLimiter.PermitResult.GRANTED -> {}
                RateLimiter.PermitResult.INTERRUPTED -> {
                    lastError = IOException("Rate limiter wait interrupted for ${clientType.name}")
                    break
                }
                RateLimiter.PermitResult.TIMEOUT -> {
                    lastError = InnertubeException(
                        signal = YtmBlockSignal.RateLimited,
                        message = "Rate limiter permit acquisition timed out for ${clientType.name}",
                        traceId = traceId
                    )
                    break
                }
            }

            var call: okhttp3.Call? = null
            try {
                val fp = FingerprintStore.getFingerprint(context)
                val mediaType = "application/json; charset=UTF-8".toMediaTypeOrNull()
                val requestBody = body.toString().toRequestBody(mediaType)

                val reqBuilder = okhttp3.Request.Builder()
                    .url(urlStr)
                    .post(requestBody)
                    .header("Content-Type", "application/json; charset=UTF-8")
                    .header("User-Agent", fp.buildUserAgent(clientType))
                    .header("X-Goog-Api-Key", API_KEY)
                    .header("x-youtube-client-name", clientType.effectiveClientNameId)
                    .header("x-youtube-client-version", clientType.effectiveClientVersion)

                val rollout = PoTokenManager.rolloutToken
                if (clientType.isWeb && rollout.isNotEmpty()) {
                    reqBuilder.header("X-Goog-RolloutToken", rollout)
                }

                val authedWeb = !guestPass && clientType.acceptsSessionAuth && cookieStore.isSessionValid()
                val visitorData = if (authedWeb) {
                    PoTokenManager.sessionVisitorData
                } else {
                    PoTokenManager.visitorData
                }
                if (visitorData.isNotEmpty()) {
                    reqBuilder.header("X-Goog-Visitor-Id", visitorData)
                }

                if (clientType.isWeb) {
                    val origin = clientType.endpointHost
                    reqBuilder.header("Origin", origin)
                    reqBuilder.header("Referer", "$origin/")
                    reqBuilder.header("X-Origin", origin)
                } else {
                    reqBuilder.header("X-Origin", clientType.endpointHost)
                }

                if (authedWeb) {
                    val cookieHeader = cookieStore.getMergedCookieHeader(clientType.endpointHost)
                    if (!cookieHeader.isNullOrEmpty()) {
                        reqBuilder.header("Cookie", cookieHeader)
                        // FIX #1: Only send x-goog-authuser when auth cookies are actually present
                        reqBuilder.header("x-goog-authuser", "0")

                        val sapisid = cookieStore.getCookie("SAPISID")
                        val sapisid3p = cookieStore.getCookie("__Secure-3PAPISID")
                        val sapisid1p = cookieStore.getCookie("__Secure-1PAPISID")

                        val timestamp = Instant.now().epochSecond
                        val (authType, token) = when {
                            !sapisid.isNullOrEmpty() -> "SAPISIDHASH" to sapisid
                            !sapisid3p.isNullOrEmpty() -> "SAPISID3PHASH" to sapisid3p
                            !sapisid1p.isNullOrEmpty() -> "SAPISID1PHASH" to sapisid1p
                            else -> null to null
                        }

                        if (authType != null && token != null) {
                            val toHash = "$timestamp $token ${clientType.endpointHost}"
                            val hash = sha1Hex(toHash)
                            reqBuilder.header("Authorization", "$authType ${timestamp}_$hash")
                        }
                    }
                }

                // FIX #3 & #12: Thread-safe tracking in activeCalls list per ClientType
                val builtCall = client.newCall(reqBuilder.build())
                call = builtCall
                addActiveCall(activeCalls, clientType, builtCall)

                val response = builtCall.execute()
                val code = response.code

                if (authedWeb) {
                    val setCookies = response.headers("Set-Cookie")
                    if (setCookies.isNotEmpty()) {
                        cookieStore.ingestSetCookieHeaders(setCookies)
                    }
                }

                if (code == 429) {
                    val retryAfter = response.header("Retry-After")?.toLongOrNull()
                    val backoff = rateLimiter.onRateLimited(retryAfter)
                    ProxyManager.onPathFailed(urlStr, ProxyPool.FailureType.NETWORK)
                    Log.w(TAG, "[$traceId] Rate limited (429) on attempt $attempt. Backing off for ${backoff}ms")
                    lastError = InnertubeException(
                        signal = YtmBlockSignal.RateLimited,
                        message = "HTTP 429 Rate limited from ${clientType.name}",
                        traceId = traceId
                    )
                    response.close()
                    sleepAfterAttemptMs = backoff
                    if (deadlineMs != Long.MAX_VALUE && android.os.SystemClock.elapsedRealtime() + backoff > deadlineMs) {
                        Log.w(TAG, "[$traceId] 429 backoff ($backoff ms) exceeds deadline, aborting retry")
                        break
                    }
                    continue
                }

                if (code == 403) {
                    ProxyManager.onPathFailed(urlStr)
                }

                if (code in 500..599) {
                    Log.w(TAG, "[$traceId] Server error ($code) on attempt $attempt. Retrying...")
                    // FIX #15: Set server error message in lastError
                    lastError = IOException("HTTP $code server error from ${clientType.name}")
                    response.close()
                    val sleepMs = (1000L shl attempt) + (0..500).random()
                    sleepAfterAttemptMs = sleepMs
                    continue
                }

                val responseStr = response.body?.string() ?: ""

                if (code !in 200..299) {
                    val signal = YtmBlockSignal.parse(code, responseStr)
                    val truncated = responseStr.take(300)
                    Log.w(TAG, "[$traceId] Innertube (${clientType.name}) non-200 ($code) -> $signal: $truncated")
                    throw InnertubeException(signal, "HTTP error $code ($signal): $truncated", traceId)
                }

                // FIX #13 & #16: Parse JSON before reporting success; handle JSON parse errors explicitly
                val parsed = JSONObject(responseStr)
                rateLimiter.onSuccess()
                ProxyManager.onPathSuccess()
                harvestSessionState(parsed, clientType)
                return parsed
            } catch (e: InnertubeException) {
                // FIX #2: Fail fast on egress/terminal blocks so short-circuit trips immediately
                if (
                    e.signal == YtmBlockSignal.SignInRequired ||
                    e.signal == YtmBlockSignal.VideoGone ||
                    e.signal == YtmBlockSignal.BotChallenge ||
                    e.signal == YtmBlockSignal.IpBlocked ||
                    e.signal == YtmBlockSignal.PoTokenInvalid ||
                    e.signal == YtmBlockSignal.ClientDeprecated ||
                    e.signal == YtmBlockSignal.SabrEnforced ||
                    e.signal == YtmBlockSignal.SignatureDecipherFailed ||
                    e.signal == YtmBlockSignal.GeoBlocked ||
                    e.signal == YtmBlockSignal.AgeRestricted
                ) {
                    throw e
                }
                lastError = e
            } catch (e: UnknownHostException) {
                ProxyManager.onPathFailed(urlStr, ProxyPool.FailureType.NETWORK)
                val host = Uri.parse(urlStr).host
                if (host != null) {
                    val dohResolved = runCatching { DnsOverHttpsResolver.resolve(host) }
                        .onFailure { Log.w(TAG, "[$traceId] DoH resolution failed for $host: ${it.message}") }
                        .getOrNull()
                    if (dohResolved != null) {
                        Log.i(TAG, "[$traceId] Resolved host $host via DoH: ${dohResolved.hostAddress}")
                        runCatching {
                            YtmHttpClient.TtlDnsCache.instance.put(host, listOf(dohResolved))
                        }
                    }
                }
            } catch (e: IOException) {
                lastError = e
                val isInterrupted = Thread.currentThread().isInterrupted || call?.isCanceled() == true
                if (!isInterrupted) {
                    val failureType = when (e) {
                        is java.net.SocketTimeoutException,
                        is java.io.InterruptedIOException,
                        -> ProxyPool.FailureType.TIMEOUT
                        else -> ProxyPool.FailureType.NETWORK
                    }
                    ProxyManager.onPathFailed(urlStr, failureType)
                    Log.w(TAG, "[$traceId] Network error on attempt $attempt for ${clientType.name}: ${e.message}")
                } else {
                    break
                }
            } catch (e: InterruptedException) {
                Thread.currentThread().interrupt()
                lastError = e
                break
            } catch (e: JSONException) {
                // FIX #1: JSON parse errors indicate response malformation, not client deprecation
                lastError = e
                Log.e(TAG, "[$traceId] Malformed JSON in response from ${clientType.name}: ${e.message}")
                break
            } catch (e: Exception) {
                lastError = e
                Log.e(TAG, "[$traceId] Unexpected error in Innertube post: ${e.message}", e)
            } finally {
                // FIX #8 & #12: Safe cleanup in finally to prevent masking exceptions
                if (call != null) {
                    runCatching { removeActiveCall(activeCalls, clientType, call) }
                }
                runCatching { rateLimiter.releasePermit() }
            }
        }

        // FIX #1 & #7: Classify terminal signal accurately (JSONException -> NetworkUnavailable)
        val terminalSignal = if (Thread.currentThread().isInterrupted) {
            YtmBlockSignal.Interrupted
        } else when (val err = lastError) {
            is InnertubeException -> err.signal
            is InterruptedException -> YtmBlockSignal.Interrupted
            is JSONException -> YtmBlockSignal.NetworkUnavailable
            is UnknownHostException,
            is java.net.ConnectException,
            is java.net.NoRouteToHostException,
            is java.net.SocketTimeoutException,
            is javax.net.ssl.SSLException -> YtmBlockSignal.NetworkUnavailable
            is IOException -> YtmBlockSignal.NetworkUnavailable
            else -> YtmBlockSignal.NetworkUnavailable
        }

        throw InnertubeException(
            signal = terminalSignal,
            message = "Innertube request failed after $maxAttempts attempts for ${clientType.name}",
            traceId = traceId,
            cause = lastError
        )
    }

    private fun harvestSessionState(json: JSONObject, clientType: ClientType) {
        if (!clientType.acceptsSessionAuth || !cookieStore.isSessionValid()) return
        val responseContext = json.optJSONObject("responseContext") ?: return
        val mainApp = responseContext.optJSONObject("mainAppWebResponseContext")
        // Same lookup order as the Dart account service: the binding has moved
        // between responseContext levels before, and a miss here silently
        // downgrades every later playback to the guest pass.
        val dataSyncId = mainApp?.optString("datasyncId")?.takeIf { it.isNotBlank() }
            ?: responseContext.optString("datasyncId").takeIf { it.isNotBlank() }
            ?: json.optString("datasyncId").takeIf { it.isNotBlank() }
        if (!dataSyncId.isNullOrBlank()) {
            PoTokenManager.setDataSyncId(dataSyncId)
        } else if (PoTokenManager.dataSyncId.isEmpty() &&
            dataSyncHarvestDiagnosticLogged.compareAndSet(false, true)
        ) {
            // Key names only, never values: this response is authenticated.
            Log.w(TAG, "Authenticated ${clientType.name} response carried no datasyncId " +
                "(responseContext keys=${responseContext.keys().asSequence().toList()}, " +
                "mainAppWebResponseContext keys=${mainApp?.keys()?.asSequence()?.toList()})")
        }
        val visitorData = responseContext.optString("visitorData")
        if (visitorData.isNotBlank()) {
            PoTokenManager.setSessionVisitorData(visitorData)
        }
    }

    private val dataSyncHarvestDiagnosticLogged = java.util.concurrent.atomic.AtomicBoolean(false)

    private fun buildPlayerBody(videoId: String, clientType: ClientType, guestPass: Boolean = false): JSONObject {
        val root = JSONObject()
        root.put("context", buildClientContext(clientType, videoId, guestPass))
        root.put("videoId", videoId)
        root.put("racyCheckOk", true)
        root.put("contentCheckOk", true)

        if (clientType == ClientType.WEB_EMBEDDED_PLAYER || clientType == ClientType.TVHTML5_SIMPLY_EMBEDDED_PLAYER) {
            root.put("thirdParty", JSONObject().put("embedUrl", "https://www.youtube.com/watch?v=$videoId"))
        }

        val playbackContext = JSONObject()
        val stsKey = PlayerJavaScript.currentPlayerHash() ?: "default"
        val sts = runCatching { JsDecipherCache.getInstance(context).getSignatureTimestamp(stsKey) }.getOrNull()
            ?: runCatching { PlayerJavaScript.signatureTimestamp() }.getOrNull()
        val contentPlaybackContext = JSONObject().apply {
            put("html5Preference", "HTML5_PREF_WANTS")
            if (sts != null) put("signatureTimestamp", sts)
        }
        playbackContext.put("contentPlaybackContext", contentPlaybackContext)
        if (sts != null) {
            try {
                playbackContext.put("signatureTimestamp", sts)
            } catch (e: Throwable) {
                Log.d(TAG, "Failed to set signatureTimestamp on playbackContext: ${e.message}")
            }
        }
        root.put("playbackContext", playbackContext)

        val requiresPo = clientType.isWeb || ClientCapabilityMatrix.getCapability(clientType).requiresPoToken
        if (requiresPo) {
            val hasPo = PoTokenManager.isReady ||
                (!PoTokenManager.webViewBroken && !PoTokenManager.isLimitedMode && PoTokenManager.ensureReadySync())
            val dataSyncId = PoTokenManager.dataSyncId
            if (hasPo) {
                // A guest pass never carries the session, so it must never be
                // handed the session-bound token either: the pair would be
                // rejected as a mismatch.
                val isAuthed = !guestPass &&
                    clientType.acceptsSessionAuth &&
                    cookieStore.isSessionValid()
                val poToken = if (isAuthed) {
                    if (dataSyncId.isNotEmpty()) {
                        PoTokenManager.accountPoTokenForSync(dataSyncId)
                    } else {
                        ""
                    }
                } else {
                    PoTokenManager.poTokenForSync(videoId)
                }
                if (poToken.isNotEmpty()) {
                    if (clientType.isWeb) {
                        root.put(
                            "serviceIntegrityDimensions",
                            JSONObject().put("poToken", poToken),
                        )
                    }
                    contentPlaybackContext.put("poToken", poToken)
                    Log.d(TAG, "[$clientType] Attached player poToken (len=${poToken.length}, video=$videoId, isWeb=${clientType.isWeb})")
                } else {
                    Log.w(TAG, "[$clientType] Player poToken unavailable (video=$videoId, guestPass=$guestPass, " +
                        "dataSyncId=${dataSyncId.isNotEmpty()}); request goes out unattested")
                }
            } else {
                Log.w(TAG, "[$clientType] BotGuard not ready; player request goes out unattested (video=$videoId, guestPass=$guestPass)")
            }
        }

        return root
    }

    private fun buildClientContext(
        clientType: ClientType,
        videoId: String? = null,
        guestPass: Boolean = false,
    ): JSONObject {
        val fp = FingerprintStore.getFingerprint(context)
        val client = JSONObject().apply {
            put("clientName", clientType.clientName)
            put("clientVersion", clientType.effectiveClientVersion)
            put("hl", fp.hl)
            put("gl", fp.gl)
            val authedWeb = !guestPass && clientType.acceptsSessionAuth && cookieStore.isSessionValid()
            val visitorData = if (authedWeb) {
                PoTokenManager.sessionVisitorData
            } else {
                PoTokenManager.visitorData
            }
            if (visitorData.isNotEmpty()) {
                put("visitorData", visitorData)
            }

            when (clientType) {
                ClientType.ANDROID_VR -> {
                    put("androidSdkVersion", 32)
                    put("osName", "Android")
                    put("osVersion", "12")
                    put("platform", "MOBILE")
                    put("deviceMake", "Oculus")
                    put("deviceModel", "Quest 2")
                }
                ClientType.ANDROID_CREATOR -> {
                    put("androidSdkVersion", 33)
                    put("osName", "Android")
                    put("osVersion", "13")
                    put("platform", "MOBILE")
                }
                ClientType.TVHTML5_SIMPLY_EMBEDDED_PLAYER -> {
                    put("platform", "TV")
                }
                ClientType.ANDROID_MUSIC -> {
                    put("androidSdkVersion", fp.sdkInt)
                    put("osName", "Android")
                    put("osVersion", fp.osVersion)
                    put("platform", "MOBILE")
                    put("deviceMake", fp.deviceMake)
                    put("deviceModel", fp.deviceModel)
                }
                ClientType.IOS_MUSIC -> {
                    put("deviceMake", "Apple")
                    put("deviceModel", "iPhone15,3")
                    put("osName", "iOS")
                    put("osVersion", "18.0")
                    put("platform", "MOBILE")
                }
                ClientType.ANDROID_TESTSUITE -> {
                    put("androidSdkVersion", 28)
                    put("osName", "Android")
                    put("osVersion", "9")
                    put("platform", "MOBILE")
                }
                ClientType.MWEB -> {
                    put("platform", "MOBILE")
                    put("clientFormFactor", "SMALL_FORM_FACTOR")
                }
                ClientType.VISIONOS -> {
                    put("deviceMake", "Apple")
                    put("deviceModel", "RealityDevice17,1")
                    put("osName", "visionOS")
                    put("osVersion", "26.5.23O471")
                }
                ClientType.WEB_EMBEDDED_PLAYER -> {
                    put("platform", "DESKTOP")
                }
                ClientType.WEB_REMIX, ClientType.WEB -> {
                    put("platform", "DESKTOP")
                }
            }
        }

        val contextJson = JSONObject()
        contextJson.put("client", client)

        if (clientType == ClientType.WEB_EMBEDDED_PLAYER || clientType == ClientType.TVHTML5_SIMPLY_EMBEDDED_PLAYER) {
            val thirdParty = JSONObject()
            val embedVideoUrl = if (!videoId.isNullOrEmpty()) {
                "https://www.youtube.com/watch?v=$videoId"
            } else {
                "https://www.youtube.com"
            }
            thirdParty.put("embedUrl", embedVideoUrl)
            contextJson.put("thirdParty", thirdParty)
        }

        if (!guestPass && clientType.acceptsSessionAuth && cookieStore.isSessionValid()) {
            val user = JSONObject()
            user.put("lockedSafetyMode", false)
            contextJson.put("user", user)
        }

        return contextJson
    }

    private fun sha1Hex(input: String): String {
        val md = MessageDigest.getInstance("SHA-1")
        val bytes = md.digest(input.toByteArray(StandardCharsets.UTF_8))
        return bytes.joinToString("") { "%02x".format(it) }
    }

    companion object {
        private const val TAG = "InnertubeClient"
        const val HEDGE_DELAY_MS = 350L
        const val HEDGE_RACE_TIMEOUT_MS = 3000L
        const val VPN_HEDGE_RACE_TIMEOUT_MS = 6000L
        // Absolute ceiling for one native resolve chain (race + sequential
        // fallback + PoToken recovery). Direct paths stay at 5s; VPN tunnels get
        // 12s to accommodate higher RTT and TLS handshakes.
        const val RESOLVE_DEADLINE_MS = 5000L
        const val VPN_RESOLVE_DEADLINE_MS = 12000L
        private const val DATASYNC_BOOTSTRAP_INTERVAL_MS = 300_000L

        /**
         * Client that answered the most recent auto-chained search request.
         *
         * Process-wide, not per instance: every method-channel call constructs a
         * fresh [InnertubeClient], so an instance field would reset to WEB_REMIX
         * between the search and its continuation and then replay the token
         * against the wrong client. Continuation tokens are issued per client.
         */
        @Volatile
        private var lastSearchClient: ClientType = ClientType.WEB_REMIX

        // Non-player operations walk at most this many clients before giving up, and
        // stop early once this many egress-wide verdicts are seen.
        private const val MAX_CHAIN_ATTEMPTS = 4
        private const val MAX_EGRESS_VERDICTS = 2

        // Presence check for an `n` query parameter in a raw URL (used when Uri
        // parsing itself failed and the parameter set cannot be inspected).
        private val N_QUERY_PARAM = Regex("""[?&]n=""")

        /**
         * Classifies a client response whose formats yielded no usable URL.
         *
         * Ordering is load-bearing: URLs discarded for an untransformable `n`
         * ([nDiscardedCount]) are a client-specific JS transform failure and must
         * be classified before the structural SABR check — a discarded-n response
         * also presents as "formats > 0, urls = 0, ciphers = 0" and would
         * otherwise be misread as SABR-enforced and demoted.
         */
        internal fun classifyEmptyFormatSignal(
            hasStreamingData: Boolean,
            totalFormats: Int,
            totalUrls: Int,
            cipheredCount: Int,
            nDiscardedCount: Int,
        ): YtmBlockSignal = when {
            nDiscardedCount > 0 -> YtmBlockSignal.SignatureDecipherFailed
            YtmBlockSignal.detectSabrStructural(
                hasStreamingData = hasStreamingData,
                formatCount = totalFormats,
                urlCount = totalUrls,
                cipherCount = cipheredCount,
            ) -> YtmBlockSignal.SabrEnforced
            cipheredCount > 0 -> YtmBlockSignal.SignatureDecipherFailed
            totalFormats > 0 -> YtmBlockSignal.VideoGone
            else -> YtmBlockSignal.PoTokenInvalid
        }

        private val lastBotRefreshTriggerMs = AtomicLong(0L)
        private val lastDataSyncBootstrapMs = AtomicLong(0L)

        private val egressBlockBreaker = EgressBlockBreaker()
        // Only written where a block is actually recorded. The success paths used to
        // set this to BotChallenge, which let a concurrent fast-fail label an IP block
        // as a bot challenge.
        private val globalBlockSignal = AtomicReference<YtmBlockSignal?>(null)

        /**
         * Clears any active egress-level block cooldown (called on network/VPN
         * switches and explicit forceRefresh retries).
         */
        fun resetEgressBlockBreaker() {
            egressBlockBreaker.onSuccess()
            globalBlockSignal.set(null)
        }

        private val threadCounter = AtomicInteger(0)

        // FIX #6 & #20: Recreatable dedicated executor for non-blocking pre-connect
        @Volatile
        private var _preConnectExecutor: java.util.concurrent.ExecutorService? = null
        val preConnectExecutor: java.util.concurrent.ExecutorService
            get() {
                val existing = _preConnectExecutor
                if (existing != null && !existing.isShutdown && !existing.isTerminated) return existing
                synchronized(this) {
                    val existing2 = _preConnectExecutor
                    if (existing2 != null && !existing2.isShutdown && !existing2.isTerminated) return existing2
                    val newExecutor = Executors.newFixedThreadPool(2) { r ->
                        Thread(r).apply {
                            isDaemon = true
                            name = "InnertubePreConnect-${threadCounter.incrementAndGet()}"
                        }
                    }
                    _preConnectExecutor = newExecutor
                    return newExecutor
                }
            }

        val API_KEY: String = YtmConfig.getYtmApiKey()
        @Volatile
        private var _streamResolverPool: java.util.concurrent.ExecutorService? = null
        val streamResolverPool: java.util.concurrent.ExecutorService
            get() {
                val existing = _streamResolverPool
                if (existing != null && !existing.isShutdown && !existing.isTerminated) return existing
                synchronized(this) {
                    val existing2 = _streamResolverPool
                    if (existing2 != null && !existing2.isShutdown && !existing2.isTerminated) return existing2
                    val newPool = Executors.newFixedThreadPool(6) { r ->
                        Thread(r).apply {
                            isDaemon = true
                            name = "InnertubeStream-${threadCounter.incrementAndGet()}"
                        }
                    }
                    _streamResolverPool = newPool
                    return newPool
                }
            }

        fun shutdown() {
            try {
                _streamResolverPool?.shutdownNow()
            } catch (e: Exception) {
                Log.d(TAG, "Failed to shut down stream resolver pool: ${e.message}")
            }
            try {
                _preConnectExecutor?.shutdownNow()
            } catch (e: Exception) {
                Log.d(TAG, "Failed to shut down pre-connect executor: ${e.message}")
            }
            _streamResolverPool = null
            _preConnectExecutor = null
        }

        @JvmStatic
        fun signalPriority(s: YtmBlockSignal?): Int = when (s) {
            YtmBlockSignal.Interrupted             -> 9
            YtmBlockSignal.BotChallenge            -> 8
            YtmBlockSignal.PoTokenInvalid          -> 7
            YtmBlockSignal.RateLimited             -> 6
            YtmBlockSignal.IpBlocked               -> 5
            YtmBlockSignal.SignatureDecipherFailed -> 4
            YtmBlockSignal.SabrEnforced            -> 3
            YtmBlockSignal.SignInRequired          -> 2
            YtmBlockSignal.ClientDeprecated        -> 2
            YtmBlockSignal.GeoBlocked              -> 2
            YtmBlockSignal.AgeRestricted           -> 2
            YtmBlockSignal.VideoGone               -> 1
            YtmBlockSignal.NetworkUnavailable      -> 0
            YtmBlockSignal.DeadlineExceeded        -> 0
            null                                   -> -1
        }
    }
}
