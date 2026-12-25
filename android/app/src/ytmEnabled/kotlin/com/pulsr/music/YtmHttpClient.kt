package com.pulsr.music

import android.util.Log
import okhttp3.ConnectionPool
import okhttp3.Dns
import okhttp3.HttpUrl.Companion.toHttpUrlOrNull
import okhttp3.OkHttpClient
import org.json.JSONObject
import java.io.IOException
import java.net.InetAddress
import java.net.Proxy
import java.net.ProxySelector
import java.net.SocketAddress
import java.net.URI
import java.net.UnknownHostException
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/**
 * Task 6 — Connection, DNS, and Proxy Hygiene Engine for YouTube Music.
 *
 * Features:
 * - Single shared OkHttpClient across resolution layer
 * - ConnectionPool: keep-alive 5 min, max 8 idle connections
 * - TtlDnsCache: 10 min in-memory DNS TTL cache with DoH fallback for YouTube & googlevideo domains
 * - TLS pre-connect: warms TCP + TLS sockets to googlevideo servers in background
 * - Proxy hygiene: 0 ms overhead when proxy disabled
 */
internal object YtmHttpClient {
    private const val TAG = "YtmHttpClient"

    /**
     * In-memory TTL DNS cache with DoH fallback.
     */
    class TtlDnsCache(
        private val ttlMs: Long = 10 * 60 * 1000L // 10 minutes
    ) : Dns {
        private val cache = ConcurrentHashMap<String, Pair<List<InetAddress>, Long>>()

    companion object {
        val instance = TtlDnsCache()
        private const val MAX_STALE_MS = 60 * 60 * 1000L // 1 hour max disaster recovery
        private val IPV4_REGEX =
            Regex("^((25[0-5]|2[0-4]\\d|1\\d\\d|[1-9]?\\d)\\.){3}(25[0-5]|2[0-4]\\d|1\\d\\d|[1-9]?\\d)$")
        private val IPV6_REGEX =
            Regex("^(([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}|([0-9a-fA-F]{1,4}:){1,7}:|:((:[0-9a-fA-F]{1,4}){1,7}|:)|([0-9a-fA-F]{1,4}:){1,6}:[0-9a-fA-F]{1,4}|([0-9a-fA-F]{1,4}:){1,5}(:[0-9a-fA-F]{1,4}){1,2}|([0-9a-fA-F]{1,4}:){1,4}(:[0-9a-fA-F]{1,4}){1,3}|([0-9a-fA-F]{1,4}:){1,3}(:[0-9a-fA-F]{1,4}){1,4}|([0-9a-fA-F]{1,4}:){1,2}(:[0-9a-fA-F]{1,4}){1,5}|[0-9a-fA-F]{1,4}:((:[0-9a-fA-F]{1,4}){1,6}))$")
        private val DOH_ENDPOINTS = listOf(
            "https://8.8.8.8/resolve",
            "https://1.1.1.1/dns-query"
        )
    }

        @Throws(UnknownHostException::class)
        override fun lookup(hostname: String): List<InetAddress> {
            val now = System.currentTimeMillis()
            val cached = cache[hostname]
            if (cached != null && (now - cached.second) < ttlMs && cached.first.isNotEmpty()) {
                return cached.first
            }

            return try {
                val addresses = Dns.SYSTEM.lookup(hostname)
                if (addresses.isNotEmpty()) {
                    cache[hostname] = addresses to now
                }
                addresses
            } catch (e: UnknownHostException) {
                // DoH fallback for YouTube & googlevideo domains
                val dohResult = resolveDoH(hostname)
                if (dohResult.isNotEmpty()) {
                    cache[hostname] = dohResult to now
                    dohResult
                } else {
                    // If cached entry exists even if stale, use it as disaster recovery (bounded to MAX_STALE_MS)
                    if (cached != null && cached.first.isNotEmpty() && (now - cached.second) < MAX_STALE_MS) {
                        Log.w(TAG, "System DNS failed for $hostname, using bounded stale cached IP")
                        cached.first
                    } else {
                        throw e
                    }
                }
            }
        }

        /**
         * Resolves hostname via public DNS over HTTPS.
         *
         * The endpoints are IP literals on purpose: `https://dns.google/...`
         * would itself need a system DNS lookup, which is the exact thing that
         * just failed. Both providers list their resolver IPs as SANs on the
         * serving certificate, so TLS verification still succeeds.
         */
        private fun resolveDoH(hostname: String): List<InetAddress> {
            for (endpoint in DOH_ENDPOINTS) {
                val result = queryDoH(endpoint, hostname)
                if (result.isNotEmpty()) return result
            }
            return emptyList()
        }

        private fun queryDoH(endpoint: String, hostname: String): List<InetAddress> {
            return try {
                if (ProxyManager.isBlocked()) return emptyList()
                val encodedHost = java.net.URLEncoder.encode(hostname, "UTF-8")
                val dohUrl = "$endpoint?name=$encodedHost&type=A"
                val proxy = ProxyManager.getProxy(dohUrl) ?: java.net.Proxy.NO_PROXY
                val conn = (java.net.URL(dohUrl).openConnection(proxy) as java.net.HttpURLConnection).apply {
                    connectTimeout = 3000
                    readTimeout = 3000
                    setRequestProperty("Accept", "application/dns-json")
                }
                val body = conn.inputStream.use { it.readBytes().toString(Charsets.UTF_8) }
                val json = JSONObject(body)
                val answers = json.optJSONArray("Answer") ?: return emptyList()
                val addresses = mutableListOf<InetAddress>()
                for (i in 0 until answers.length()) {
                    val answer = answers.getJSONObject(i)
                    val type = answer.optInt("type", -1)
                    val data = answer.optString("data")
                    if (type == 1 && data.isNotEmpty() && IPV4_REGEX.matches(data)) {
                        runCatching { addresses.add(InetAddress.getByName(data)) }
                    } else if (type == 28 && data.isNotEmpty() && IPV6_REGEX.matches(data)) {
                        runCatching { addresses.add(InetAddress.getByName(data)) }
                    }
                }
                addresses
            } catch (t: Throwable) {
                Log.w(TAG, "DoH lookup failed for $hostname via $endpoint: ${t.message}")
                emptyList()
            }
        }

        fun put(hostname: String, addresses: List<InetAddress>) {
            cache[hostname] = addresses to System.currentTimeMillis()
        }

        fun getCached(hostname: String): List<InetAddress>? {
            val now = System.currentTimeMillis()
            val entry = cache[hostname] ?: return null
            return if (now - entry.second < ttlMs) entry.first else null
        }

        fun clear() {
            cache.clear()
        }
    }

    private val connectionPool = ConnectionPool(16, 5, TimeUnit.MINUTES)
    private val preConnectExecutor = Executors.newFixedThreadPool(2) { r ->
        Thread(r).apply {
            isDaemon = true
            name = "YtmPreConnect"
        }
    }

    val okHttpClient: OkHttpClient by lazy {
        OkHttpClient.Builder()
            .connectionPool(connectionPool)
            .dns(TtlDnsCache.instance)
            .connectTimeout(12, TimeUnit.SECONDS)
            .readTimeout(15, TimeUnit.SECONDS)
            .writeTimeout(15, TimeUnit.SECONDS)
            .followRedirects(true)
            .followSslRedirects(true)
            .proxySelector(object : ProxySelector() {
                // Fallback to the system selector so a VPN that works as a
                // local HTTP/SOCKS proxy (127.0.0.1:port) is respected when the
                // user has not configured a custom proxy in Pulsr. Returning
                // NO_PROXY unconditionally bypassed the VPN and made YT Music
                // work in the official app but fail in Pulsr.
                private val systemSelector: ProxySelector? = ProxySelector.getDefault()

                override fun select(uri: URI?): List<Proxy> {
                    val urlStr = uri?.toString()
                    val customProxy = ProxyManager.getProxy(urlStr)
                    if (customProxy != null) return listOf(customProxy)
                    if (ProxyManager.isBlocked()) {
                        // failClosed: every configured path is dead. Throwing
                        // here makes OkHttp fail the route instead of silently
                        // going DIRECT past the circuit breaker.
                        throw IllegalArgumentException("Proxy paths are blocked")
                    }
                    // Delegate to system – covers VPN-as-proxy and enterprise PAC.
                    val systemProxies = runCatching { systemSelector?.select(uri) }.getOrNull()
                    if (systemProxies != null && systemProxies.isNotEmpty() && systemProxies.any { it != Proxy.NO_PROXY }) {
                        return systemProxies
                    }
                    return listOf(Proxy.NO_PROXY)
                }

                override fun connectFailed(uri: URI?, sa: SocketAddress?, ioe: IOException?) {
                    ProxyManager.onPathFailed(uri?.toString())
                    // Also notify system selector so it can rotate.
                    runCatching { systemSelector?.connectFailed(uri, sa, ioe) }
                }
            })
            .build()
    }

    /**
     * Client for `/player` resolution with a hard per-call ceiling.
     *
     * The shared client's 12s connect / 15s read budgets let a single
     * unresponsive YouTube edge hold a resolve for the whole Dart-side timeout
     * (15s), which is the dominant cause of an 8-15s tap-to-sound when the fast
     * hedged candidates miss. Resolution has a much tighter budget than
     * search/browse/download, so this clone caps the *entire* call (connect +
     * write + read) while still sharing the connection pool and dispatcher.
     * Well-behaved responses are unaffected; a dead route fails fast and the
     * chain falls through to the next candidate instead of stalling.
     */
    val resolveOkHttpClient: OkHttpClient by lazy {
        okHttpClient.newBuilder()
            .callTimeout(3000, TimeUnit.MILLISECONDS)
            .build()
    }

    /**
     * VPN-aware `/player` resolution client with a wider per-call ceiling.
     *
     * Over a VPN tunnel, DNS + TLS handshake + Innertube POST routinely exceed
     * 3s; using the 3s direct client aborts every candidate mid-flight.
     */
    val vpnResolveOkHttpClient: OkHttpClient by lazy {
        okHttpClient.newBuilder()
            .callTimeout(8000, TimeUnit.MILLISECONDS)
            .build()
    }

    /** Drops keep-alive sockets bound to the previous egress IP. */
    fun evictConnections() {
        runCatching { connectionPool.evictAll() }
    }

    /**
     * Asynchronously warms DNS for [url]'s host.
     *
     * This used to fire a real HEAD request to the googlevideo URL. That never
     * paid off: playback goes through ExoPlayer's own HTTP stack and connection
     * pool, so the warmed socket was never reused — it just spent an extra
     * request against YouTube (with a User-Agent that did not even match the
     * client the URL was minted for). Populating the resolver cache is the part
     * that actually carries over.
     */
    fun preConnect(url: String) {
        preConnectExecutor.execute {
            try {
                val httpUrl = url.toHttpUrlOrNull() ?: return@execute
                val host = httpUrl.host
                if (!host.contains("googlevideo.com") && !host.contains("youtube.com")) return@execute
                if (TtlDnsCache.instance.getCached(host) != null) return@execute

                TtlDnsCache.instance.lookup(host)
                Log.d(TAG, "Pre-resolved DNS for $host")
            } catch (t: Throwable) {
                Log.d(TAG, "DNS pre-warm failed non-fatally: ${t.message}")
            }
        }
    }
}
