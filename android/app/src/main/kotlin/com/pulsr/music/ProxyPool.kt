package com.pulsr.music

import android.net.Uri
import android.os.SystemClock
import android.util.Log
import java.net.Authenticator
import java.net.HttpURLConnection
import java.net.InetSocketAddress
import java.net.PasswordAuthentication
import java.net.Proxy
import java.net.URL
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.TimeUnit

/**
 * Layer 4: Generic Network Proxy Pool & Path Rotation Engine.
 *
 * Placed in src/main: contains NO domain-specific terms to ensure strict GPL/Play isolation.
 *
 * Features:
 * - Multi-proxy pool (HTTP / SOCKS5)
 * - Health checks & latency scoring against generic probe endpoints
 * - Circuit breaker: 3 consecutive failures mark dead for 15 minutes
 * - Auto-rotation on path failure
 * - Path stickiness tracking
 */
object ProxyPool {
    private const val TAG = "ProxyPool"

    /** 2026-09: YouTube pre-flags datacenter IPs before cookie checks. */
    enum class Quality { RESIDENTIAL, UNKNOWN, DATACENTER }
    enum class FailureType {
        NETWORK, // Temporary network issue - retry in 30s
        TIMEOUT, // Server timeout - retry in 60s
        AUTH,    // Authentication failed - retry in 15m
        UNKNOWN  // Unknown failure - retry in 15m
    }
    private const val DEAD_TIMEOUT_MS = 15 * 60 * 1000L // 15 minutes
    private const val MAX_CONSECUTIVE_FAILURES = 3

    private fun nowMs(): Long = try {
        SystemClock.elapsedRealtime()
    } catch (_: Throwable) {
        System.currentTimeMillis()
    }

    private fun logI(tag: String, msg: String) {
        try {
            Log.i(tag, msg)
        } catch (_: Throwable) {
            println("[$tag] $msg")
        }
    }

    private fun logW(tag: String, msg: String) {
        try {
            Log.w(tag, msg)
        } catch (_: Throwable) {
            System.err.println("[$tag] $msg")
        }
    }

    data class ProxyNode(
        val id: String,
        val type: Proxy.Type,
        val host: String,
        val port: Int,
        val username: String = "",
        val password: String = "",
        @Volatile var latencyMs: Long = -1L,
        @Volatile var consecutiveFailures: Int = 0,
        @Volatile var deadUntilTimestamp: Long = 0L,
        var isEnabled: Boolean = true,
        val quality: Quality = Quality.UNKNOWN,
        @Volatile var lastFailureType: FailureType = FailureType.UNKNOWN,
        @Volatile var ewmaSuccessRate: Double = 1.0
    ) {
        @Transient val nodeLock: Any = Any()

        val isAlive: Boolean
            get() {
                if (!isEnabled) return false
                val now = nowMs()
                return now >= deadUntilTimestamp
            }

        fun toJavaProxy(): Proxy {
            // createUnresolved: resolving here would run DNS under ProxyPool's
            // lock (and potentially on the main thread) for SOCKS/HTTP hosts.
            return Proxy(type, InetSocketAddress.createUnresolved(host, port))
        }
    }

    private val proxies = CopyOnWriteArrayList<ProxyNode>()
    private val failureCounts = ConcurrentHashMap<String, Int>()
    private val lock = Any()
    @Volatile
    private var activeProxyId: String? = null
    private var autoRotateEnabled = true
    private val executorLock = Any()
    private fun newFixedExecutor(): ExecutorService =
        Executors.newFixedThreadPool(8) { r ->
            Thread(r, "PulsrProxyPool").apply { isDaemon = true }
        }
    private fun newProbeExecutor(): ExecutorService =
        Executors.newCachedThreadPool { r ->
            Thread(r, "PulsrProxyProbe").apply { isDaemon = true }
        }
    @Volatile
    private var executor: ExecutorService = newFixedExecutor()
    @Volatile
    private var probeExecutor: ExecutorService = newProbeExecutor()

    private fun ensureExecutor(): ExecutorService {
        val current = executor
        if (!current.isShutdown) return current
        synchronized(executorLock) {
            if (executor.isShutdown) {
                executor = newFixedExecutor()
            }
            return executor
        }
    }

    private fun ensureProbeExecutor(): ExecutorService {
        val current = probeExecutor
        if (!current.isShutdown) return current
        synchronized(executorLock) {
            if (probeExecutor.isShutdown) {
                probeExecutor = newProbeExecutor()
            }
            return probeExecutor
        }
    }

    /** Idempotent teardown: clears listeners/failure counts and shuts down worker pools. */
    fun shutdown() {
        legacyPathListener = null
        pathListeners.clear()
        failureCounts.clear()
        val pools = synchronized(executorLock) { listOf(executor, probeExecutor) }
        for (pool in pools) {
            if (!pool.isShutdown) {
                try {
                    pool.shutdownNow()
                    pool.awaitTermination(100, TimeUnit.MILLISECONDS)
                } catch (_: InterruptedException) {
                    Thread.currentThread().interrupt()
                } catch (e: Exception) {
                    logW(TAG, "executor shutdown failed: ${e.message}")
                }
            }
        }
    }

    fun close() = shutdown()

    @Volatile
    var hasExplicitPool: Boolean = false
        private set

    @Volatile
    var currentPathLabel: String = "DIRECT"
        private set

    @Volatile
    private var legacyPathListener: ((String) -> Unit)? = null
    private val pathListeners = CopyOnWriteArrayList<(String) -> Unit>()

    /** Legacy single-slot setter; new code should use [addOnPathChangeListener]. */
    fun setOnPathChangeListener(listener: ((String) -> Unit)?) {
        legacyPathListener = listener
    }

    fun addOnPathChangeListener(listener: (String) -> Unit) {
        if (!pathListeners.contains(listener)) pathListeners.add(listener)
    }

    fun removeOnPathChangeListener(listener: (String) -> Unit) {
        pathListeners.remove(listener)
    }

    private fun notifyPathChanged(label: String) {
        try {
            legacyPathListener?.invoke(label)
        } catch (e: Throwable) {
            Log.d(TAG, "legacyPathListener threw", e)
        }
        for (listener in pathListeners) {
            try {
                listener(label)
            } catch (e: Throwable) {
                Log.d(TAG, "pathListener threw", e)
            }
        }
    }

    fun setAutoRotate(enabled: Boolean) {
        synchronized(lock) {
            autoRotateEnabled = enabled
        }
    }

    fun setProxies(list: List<ProxyNode>, isExplicit: Boolean = true) {
        var labelToNotify: String? = null
        synchronized(lock) {
            proxies.clear()
            proxies.addAll(list)
            hasExplicitPool = isExplicit
            val first = if (list.isEmpty()) null else stableOrderedAlive().firstOrNull()
            activeProxyId = first?.id
            val newLabel = first?.let { "${it.type.name}:${it.host}:${it.port}" } ?: "DIRECT"
            if (newLabel != currentPathLabel) {
                currentPathLabel = newLabel
                labelToNotify = newLabel
            }
        }
        labelToNotify?.let { notifyPathChanged(it) }
        logI(TAG, "Proxy pool updated with ${list.size} proxies (explicit=$isExplicit)")
    }

    fun clearPool() {
        var labelToNotify: String? = null
        synchronized(lock) {
            proxies.clear()
            activeProxyId = null
            hasExplicitPool = false
            if (currentPathLabel != "DIRECT") {
                currentPathLabel = "DIRECT"
                labelToNotify = "DIRECT"
            }
        }
        labelToNotify?.let { notifyPathChanged(it) }
    }

    fun clear() = clearPool()

    fun isPoolConfigured(): Boolean = proxies.isNotEmpty()

    fun hasAliveProxy(): Boolean = proxies.any { it.isAlive }

    /** Stable rotation order: quality, EWMA success desc, latency asc (-1 last), id. */
    internal fun stableOrderedAlive(): List<ProxyNode> =
        proxies.mapNotNull { node ->
            synchronized(node.nodeLock) {
                if (!node.isAlive) null
                else RankedNode(node, node.quality.ordinal, node.ewmaSuccessRate, node.latencyMs, node.id)
            }
        }
            .sortedWith(
                compareBy<RankedNode> { it.qualityOrdinal }
                    .thenByDescending { it.ewmaSuccessRate }
                    .thenBy { if (it.latencyMs < 0L) Long.MAX_VALUE else it.latencyMs }
                    .thenBy { it.id }
            )
            .map { it.node }

    private data class RankedNode(
        val node: ProxyNode,
        val qualityOrdinal: Int,
        val ewmaSuccessRate: Double,
        val latencyMs: Long,
        val id: String,
    )

    fun getActiveProxy(targetUrl: String? = null): Proxy? {
        var selected: ProxyNode? = null
        var labelToNotify: String? = null
        synchronized(lock) {
            val alive = stableOrderedAlive()
            if (alive.isEmpty()) {
                activeProxyId = null
                if (currentPathLabel != "DIRECT") {
                    currentPathLabel = "DIRECT"
                    labelToNotify = "DIRECT"
                }
            } else {
                // Stickiness: a node chosen by the Happy-Eyeballs race (or a
                // previous call) stays active for as long as it is alive.
                selected = alive.firstOrNull { it.id == activeProxyId } ?: alive.first()
                activeProxyId = selected.id
                val label = "${selected.type.name}:${selected.host}:${selected.port}"
                if (label != currentPathLabel) {
                    currentPathLabel = label
                    labelToNotify = label
                }
            }
        }
        labelToNotify?.let { label -> notifyPathChanged(label) }
        return selected?.toJavaProxy()
    }

    fun getActiveNode(): ProxyNode? {
        synchronized(lock) {
            val id = activeProxyId ?: return null
            return proxies.firstOrNull { it.id == id }
        }
    }

    /** Credentials for a proxy endpoint. Used by the JVM Authenticator. */
    fun credentialsFor(host: String, port: Int): Pair<String, String>? {
        synchronized(lock) {
            val node = proxies.firstOrNull {
                it.host.equals(host, ignoreCase = true) && it.port == port
            } ?: return null
            if (node.username.isEmpty()) return null
            return node.username to node.password
        }
    }

    /**
     * Adds a Proxy-Authorization header for a plain-HTTP request sent through
     * an HTTP proxy. HTTPS tunnels must authenticate via java.net.Authenticator
     * instead: the header is added to the CONNECT handshake by the proxy and,
     * with some handlers, forwarded to the origin server.
     */
    fun applyAuthHeader(conn: HttpURLConnection, node: ProxyNode? = null) {
        val targetNode = node ?: getActiveNode()
        if (targetNode == null || targetNode.username.isEmpty()) return
        if (targetNode.type != Proxy.Type.HTTP) return
        val isPlainHttp = runCatching { conn.url.protocol.equals("http", ignoreCase = true) }
            .getOrDefault(false)
        if (!isPlainHttp) return
        val userPass = "${targetNode.username}:${targetNode.password}"
        val basicAuth = "Basic " + android.util.Base64.encodeToString(userPass.toByteArray(), android.util.Base64.NO_WRAP)
        conn.setRequestProperty("Proxy-Authorization", basicAuth)
    }

    fun resetNetworkFailures() {
        synchronized(lock) {
            proxies.filter { it.lastFailureType == FailureType.NETWORK }.forEach { node ->
                node.consecutiveFailures = 0
                node.deadUntilTimestamp = 0L
            }
        }
    }

    /**
     * Triggered on IP block or connection failure: marks current node failing and rotates.
     */
    fun onPathFailed(
        targetUrl: String? = null,
        failedHostOrId: String? = null,
        failureType: FailureType = FailureType.UNKNOWN
    ) {
        var newLabelToNotify: String? = null
        synchronized(lock) {
            if (proxies.isEmpty()) return

            // Capture rotation order before penalizing `failing` so a node's
            // own EWMA drop never re-sorts it past untried peers and wraps
            // rotation backwards onto an already-failed head.
            val prePenaltyOrder = stableOrderedAlive()

            // Attribute failure directly to the failing node rather than arbitrary modulo
            val failing = if (failedHostOrId != null) {
                proxies.firstOrNull { it.id == failedHostOrId || "${it.host}:${it.port}" == failedHostOrId || it.host == failedHostOrId }
            } else {
                activeProxyId?.let { id -> proxies.firstOrNull { it.id == id } }
            }

            if (failing != null) {
                synchronized(failing.nodeLock) {
                    failing.lastFailureType = failureType
                    failing.consecutiveFailures++
                    failing.ewmaSuccessRate = 0.2 * 0.0 + 0.8 * failing.ewmaSuccessRate
                    val timeout = when (failureType) {
                        FailureType.NETWORK -> 30_000L
                        FailureType.TIMEOUT -> 60_000L
                        FailureType.AUTH, FailureType.UNKNOWN -> DEAD_TIMEOUT_MS
                    }
                    if (failing.consecutiveFailures >= MAX_CONSECUTIVE_FAILURES) {
                        failing.deadUntilTimestamp = nowMs() + timeout
                        logW(TAG, "Proxy ${failing.host}:${failing.port} tripped circuit breaker; disabled for ${timeout / 1000}s due to $failureType")
                    }
                }
            }

            val targetsActivePath =
                (failedHostOrId == null) || (activeProxyId != null && failing?.id == activeProxyId)

            if (autoRotateEnabled && targetsActivePath) {
                val remainingAlive = stableOrderedAlive()
                if (remainingAlive.isNotEmpty()) {
                    val aliveIds = remainingAlive.map { it.id }.toSet()
                    val currentPos = prePenaltyOrder.indexOfFirst { it.id == activeProxyId }
                    val newActive = if (currentPos >= 0) {
                        (1..prePenaltyOrder.size)
                            .asSequence()
                            .map { offset -> prePenaltyOrder[(currentPos + offset) % prePenaltyOrder.size] }
                            .firstOrNull { it.id in aliveIds }
                            ?: remainingAlive.first()
                    } else {
                        remainingAlive.first()
                    }
                    activeProxyId = newActive.id
                    val newLabel = "${newActive.type.name}:${newActive.host}:${newActive.port}"
                    if (newLabel != currentPathLabel) {
                        currentPathLabel = newLabel
                        newLabelToNotify = newLabel
                    }
                    logI(TAG, "Rotated proxy path to $newLabel")
                } else {
                    activeProxyId = null
                    if (currentPathLabel != "DIRECT") {
                        currentPathLabel = "DIRECT"
                        newLabelToNotify = "DIRECT"
                    }
                    logI(TAG, "All proxies dead, rotated path to DIRECT")
                }
            }
        }
        newLabelToNotify?.let { label ->
            notifyPathChanged(label)
        }
    }

    fun onPathSuccess(successHostOrId: String? = null) {
        synchronized(lock) {
            val target = if (successHostOrId != null) {
                proxies.firstOrNull { it.id == successHostOrId || "${it.host}:${it.port}" == successHostOrId || it.host == successHostOrId }
            } else {
                activeProxyId?.let { id -> proxies.firstOrNull { it.id == id } }
                    ?: stableOrderedAlive().firstOrNull()
            }
            target?.let {
                synchronized(it.nodeLock) {
                    it.consecutiveFailures = 0
                    it.ewmaSuccessRate = 0.2 * 1.0 + 0.8 * it.ewmaSuccessRate
                }
            }
        }
    }

    /**
     * Happy-Eyeballs RFC 8305 proxy racing against generic probe endpoint (e.g. generate_204).
     * Dispatches candidate 0 immediately; if it doesn't respond within [staggerMs],
     * fires candidate 1 concurrently. The first candidate to verify wins and is promoted.
     */
    fun raceCandidatesHappyEyeballs(
        candidates: List<ProxyNode>,
        probeUrl: String = "https://www.google.com/generate_204",
        staggerMs: Long = 200L,
        timeoutMs: Int = 4000,
        callback: (ProxyNode?) -> Unit
    ) {
        val safeTimeoutMs = timeoutMs.coerceIn(500, 60_000)
        if (candidates.isEmpty()) {
            callback(null)
            return
        }
        if (candidates.size == 1) {
            try {
                ensureProbeExecutor().execute {
                    val success = testSingleProxy(candidates[0], probeUrl, safeTimeoutMs)
                    callback(if (success) candidates[0] else null)
                }
            } catch (_: RejectedExecutionException) {
                callback(null)
            }
            return
        }

        try {
            ensureProbeExecutor().execute {
            val winnerRef = java.util.concurrent.atomic.AtomicReference<ProxyNode?>(null)
            val decided = java.util.concurrent.atomic.AtomicBoolean(false)
            val completedCount = java.util.concurrent.atomic.AtomicInteger(0)
            val total = candidates.size.coerceAtMost(3)
            val latch = java.util.concurrent.CountDownLatch(1)

            for (i in 0 until total) {
                if (decided.get() || winnerRef.get() != null) break
                val node = candidates[i]
                try {
                    ensureProbeExecutor().execute {
                        if (decided.get()) {
                            if (completedCount.incrementAndGet() >= total) {
                                latch.countDown()
                            }
                            return@execute
                        }
                        val success = testSingleProxy(node, probeUrl, safeTimeoutMs)
                        if (success && decided.compareAndSet(false, true)) {
                            winnerRef.compareAndSet(null, node)
                            latch.countDown()
                        }
                        if (completedCount.incrementAndGet() >= total) {
                            latch.countDown()
                        }
                    }
                } catch (_: RejectedExecutionException) {
                    if (completedCount.incrementAndGet() >= total) {
                        latch.countDown()
                    }
                }
                if (i < total - 1 && !decided.get() && winnerRef.get() == null) {
                    try {
                        Thread.sleep(staggerMs)
                    } catch (_: InterruptedException) {
                        Thread.currentThread().interrupt()
                    }
                }
            }

            try {
                latch.await(safeTimeoutMs.toLong() + 500L, java.util.concurrent.TimeUnit.MILLISECONDS)
            } catch (_: InterruptedException) {
                Thread.currentThread().interrupt()
            }
            decided.set(true)
            val winner = winnerRef.get()
            var winnerLabelToNotify: String? = null
            if (winner != null) {
                synchronized(lock) {
                    activeProxyId = winner.id
                    val newLabel = "${winner.type.name}:${winner.host}:${winner.port}"
                    if (newLabel != currentPathLabel) {
                        currentPathLabel = newLabel
                        winnerLabelToNotify = newLabel
                    }
                }
            }
            winnerLabelToNotify?.let { label ->
                notifyPathChanged(label)
            }
            callback(winner)
            }
        } catch (_: RejectedExecutionException) {
            callback(null)
        }
    }

    private fun testSingleProxy(node: ProxyNode, probeUrl: String, timeoutMs: Int): Boolean {
        val safeTimeoutMs = timeoutMs.coerceIn(500, 60_000)
        var conn: HttpURLConnection? = null
        val start = System.currentTimeMillis()
        return try {
            val url = URL(probeUrl)
            conn = url.openConnection(node.toJavaProxy()) as HttpURLConnection
            conn.connectTimeout = safeTimeoutMs
            conn.readTimeout = safeTimeoutMs
            conn.instanceFollowRedirects = true
            conn.requestMethod = "GET"
            applyAuthHeader(conn, node)
            val code = conn.responseCode
            val latency = System.currentTimeMillis() - start
            val success = code in 200..399
            synchronized(node.nodeLock) {
                node.latencyMs = if (success) latency else -1L
                if (success) {
                    node.consecutiveFailures = 0
                    node.deadUntilTimestamp = 0L
                    node.ewmaSuccessRate = 0.2 * 1.0 + 0.8 * node.ewmaSuccessRate
                } else {
                    node.ewmaSuccessRate = 0.2 * 0.0 + 0.8 * node.ewmaSuccessRate
                }
            }
            success
        } catch (_: Throwable) {
            synchronized(node.nodeLock) {
                node.ewmaSuccessRate = 0.2 * 0.0 + 0.8 * node.ewmaSuccessRate
            }
            false
        } finally {
            conn?.disconnect()
        }
    }

    /**
     * Probes all configured proxies against a generic probe endpoint.
     */
    fun testAllProxies(
        probeUrl: String = "https://www.google.com/generate_204",
        timeoutMs: Int = 8000,
        callback: (List<Map<String, Any?>>) -> Unit
    ) {
        val safeTimeoutMs = timeoutMs.coerceIn(500, 60_000)
        val snapshot = proxies.toList()
        if (snapshot.isEmpty()) {
            callback(emptyList())
            return
        }

        try {
            ensureExecutor().execute {
                val results = java.util.concurrent.ConcurrentHashMap<String, Map<String, Any?>>()
                val latch = java.util.concurrent.CountDownLatch(snapshot.size)

                for (node in snapshot) {
                    try {
                        ensureProbeExecutor().execute {
                            val start = System.currentTimeMillis()
                            var conn: HttpURLConnection? = null
                            try {
                                val url = URL(probeUrl)
                                conn = url.openConnection(node.toJavaProxy()) as HttpURLConnection
                                conn.connectTimeout = safeTimeoutMs
                                conn.readTimeout = safeTimeoutMs
                                conn.instanceFollowRedirects = true
                                conn.requestMethod = "GET"
                                applyAuthHeader(conn, node)

                                val code = conn.responseCode
                                val latency = System.currentTimeMillis() - start
                                val success = code in 200..399

                                synchronized(node.nodeLock) {
                                    node.latencyMs = if (success) latency else -1L
                                    if (success) {
                                        node.consecutiveFailures = 0
                                        node.deadUntilTimestamp = 0L
                                    } else {
                                        node.lastFailureType = if (code == 401 || code == 407) FailureType.AUTH else FailureType.NETWORK
                                        node.consecutiveFailures++
                                        val timeout = if (node.lastFailureType == FailureType.AUTH) DEAD_TIMEOUT_MS else 30_000L
                                        if (node.consecutiveFailures >= MAX_CONSECUTIVE_FAILURES) {
                                            node.deadUntilTimestamp = nowMs() + timeout
                                            logW(TAG, "Proxy ${node.host}:${node.port} tripped circuit breaker during health check (HTTP $code); disabled for ${timeout / 1000}s")
                                        }
                                    }
                                }

                                results[node.id] = mapOf(
                                    "id" to node.id,
                                    "host" to node.host,
                                    "port" to node.port,
                                    "success" to success,
                                    "latencyMs" to latency.toInt(),
                                    "error" to if (!success) "HTTP $code" else null
                                )
                            } catch (e: Throwable) {
                                val latency = System.currentTimeMillis() - start
                                val isTimeout = e is java.net.SocketTimeoutException
                                synchronized(node.nodeLock) {
                                    node.lastFailureType = if (isTimeout) FailureType.TIMEOUT else FailureType.NETWORK
                                    node.consecutiveFailures++
                                    val timeout = if (isTimeout) 60_000L else 30_000L
                                    if (node.consecutiveFailures >= MAX_CONSECUTIVE_FAILURES) {
                                        node.deadUntilTimestamp = nowMs() + timeout
                                        logW(TAG, "Proxy ${node.host}:${node.port} tripped circuit breaker during health check (${e.message}); disabled for ${timeout / 1000}s")
                                    }
                                }
                                results[node.id] = mapOf(
                                    "id" to node.id,
                                    "host" to node.host,
                                    "port" to node.port,
                                    "success" to false,
                                    "latencyMs" to latency.toInt(),
                                    "error" to (e.message ?: e.javaClass.simpleName)
                                )
                            } finally {
                                conn?.disconnect()
                                latch.countDown()
                            }
                        }
                    } catch (_: RejectedExecutionException) {
                        latch.countDown()
                    }
                }

                try {
                    latch.await(safeTimeoutMs * 2L, java.util.concurrent.TimeUnit.MILLISECONDS)
                } catch (_: InterruptedException) {
                    Thread.currentThread().interrupt()
                }

                val ordered = snapshot.mapNotNull { results[it.id] }
                callback(ordered)
            }
        } catch (_: RejectedExecutionException) {
            callback(emptyList())
        }
    }
}
