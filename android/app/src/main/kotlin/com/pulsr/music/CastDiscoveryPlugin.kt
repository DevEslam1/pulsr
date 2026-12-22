package com.pulsr.music

import android.content.Context
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.ArrayDeque
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Google Cast device discovery via Android Network Service Discovery
 * (mDNS `_googlecast._tcp`).
 *
 * SCOPE (honest): this discovers Cast receivers on the LAN and reports their
 * friendly name / model / id. Starting a cast *session* requires the Google
 * Play Services Cast framework and a registered Cast receiver application id,
 * neither of which is available to this build, so [castTo] reports the
 * configuration error instead of pretending to connect.
 */
class CastDiscoveryPlugin(
    context: Context,
    private val messenger: io.flutter.plugin.common.BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        private const val TAG = "CastDiscoveryPlugin"
        const val METHOD_CHANNEL = "com.pulsr.music/cast"
        const val EVENT_CHANNEL = "com.pulsr.music/cast_events"
        private const val CAST_SERVICE_TYPE = "_googlecast._tcp."
        private val CAST_ATTR_KEYS = listOf("fn", "md", "id", "ve")
        private const val MAX_RESOLVE_QUEUE = 64
    }

    private val appContext = context.applicationContext
    private val nsdManager =
        appContext.getSystemService(Context.NSD_SERVICE) as? NsdManager
    private val mainHandler = Handler(Looper.getMainLooper())

    private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL)
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL)
    private var eventSink: EventChannel.EventSink? = null

    private val devices = ConcurrentHashMap<String, Map<String, Any?>>()
    @Volatile
    private var discoveryListener: NsdManager.DiscoveryListener? = null
    @Volatile
    private var discovering = false
    private var lastError: String? = null
    private val resolveQueue = ArrayDeque<NsdServiceInfo>()
    private var isResolving = false
    private val resolveLock = Any()
    private val disposed = AtomicBoolean(false)

    init {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
    }

    private fun isCastSdkAvailable(): Boolean {
        return try {
            Class.forName("com.google.android.gms.cast.framework.CastContext")
            true
        } catch (_: Throwable) {
            false
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "isSupported" -> result.success(nsdManager != null)
                "isCastSdkAvailable" -> result.success(isCastSdkAvailable())
                "startDiscovery" -> {
                    startDiscovery()
                    result.success(true)
                }
                "stopDiscovery" -> {
                    stopDiscovery()
                    result.success(true)
                }
                "getDevices" -> result.success(devices.values.toList())
                "castTo" -> {
                    val deviceId = call.argument<String>("deviceId")
                    val appId = call.argument<String>("appId")
                    val sdkAvailable = isCastSdkAvailable()
                    val message = when {
                        !sdkAvailable -> "Google Play Services Cast SDK is not bundled in this build."
                        appId.isNullOrBlank() -> "Google Cast playback requires a Cast receiver application id (--dart-define=CAST_RECEIVER_APP_ID)."
                        else -> "Cast receiver configured but connection is not implemented in this build."
                    }
                    result.success(
                        mapOf(
                            "success" to false,
                            "error" to if (!sdkAvailable) "cast_sdk_unavailable" else "cast_not_configured",
                            "message" to message,
                            "deviceId" to deviceId,
                            "appIdConfigured" to !appId.isNullOrBlank(),
                            "castSdkAvailable" to sdkAvailable,
                        )
                    )
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            Log.e(TAG, "MethodChannel error handling ${call.method}: ${e.message}", e)
            result.error("CAST_ERROR", e.message, null)
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        // Auto-start discovery when a listener attaches.
        startDiscovery()
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
        stopDiscovery()
    }

    fun dispose() {
        if (!disposed.compareAndSet(false, true)) return
        eventSink = null
        mainHandler.removeCallbacksAndMessages(null)
        stopDiscovery()
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
    }

    fun close() = dispose()

    private fun startDiscovery() {
        if (disposed.get()) return
        val nsd = nsdManager ?: run {
            emitError("nsd_unavailable")
            return
        }
        if (discovering || discoveryListener != null) return
        val listener = object : NsdManager.DiscoveryListener {
            override fun onDiscoveryStarted(serviceType: String?) {
                discovering = true
                lastError = null
            }

            override fun onServiceFound(serviceInfo: NsdServiceInfo?) {
                if (serviceInfo == null) return
                resolve(nsd, serviceInfo)
            }

            override fun onServiceLost(serviceInfo: NsdServiceInfo?) {
                val name = serviceInfo?.serviceName ?: return
                // The map is keyed by the receiver's `id` attribute when present,
                // so the mDNS service name must also be matched inside the value.
                devices.entries.removeAll { (key, value) ->
                    key == name || value["serviceName"] == name
                }
                emitDevices()
            }

            override fun onDiscoveryStopped(serviceType: String?) {
                discovering = false
                discoveryListener = null
            }

            override fun onStartDiscoveryFailed(serviceType: String?, errorCode: Int) {
                discovering = false
                discoveryListener = null
                val err = "start_failed_$errorCode"
                lastError = err
                emitError(err)
            }

            override fun onStopDiscoveryFailed(serviceType: String?, errorCode: Int) {
                discovering = false
                discoveryListener = null
            }
        }
        discoveryListener = listener
        // A new run may target a different Wi-Fi network; receivers resolved on
        // the previous one are unreachable and must not linger in the list.
        devices.clear()
        emitDevices()
        try {
            nsd.discoverServices(CAST_SERVICE_TYPE, NsdManager.PROTOCOL_DNS_SD, listener)
        } catch (e: Exception) {
            Log.w(TAG, "discoverServices failed: ${e.message}")
            discovering = false
            discoveryListener = null
            emitError("discovery_exception")
        }
    }

    @Suppress("DEPRECATION")
    private fun resolve(nsd: NsdManager, serviceInfo: NsdServiceInfo) {
        if (!discovering || discoveryListener == null) return
        val serviceName = serviceInfo.serviceName
        synchronized(resolveLock) {
            if (!discovering || discoveryListener == null) return
            if (!serviceName.isNullOrEmpty() && resolveQueue.any { it.serviceName == serviceName }) {
                return
            }
            if (resolveQueue.size >= MAX_RESOLVE_QUEUE) {
                return
            }
            resolveQueue.add(serviceInfo)
            if (!isResolving) {
                isResolving = true
                processNextResolve(nsd)
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun processNextResolve(nsd: NsdManager) {
        val nextService: NsdServiceInfo
        synchronized(resolveLock) {
            if (!discovering || discoveryListener == null || resolveQueue.isEmpty()) {
                isResolving = false
                return
            }
            nextService = resolveQueue.removeFirst()
        }

        val resolveListener = object : NsdManager.ResolveListener {
            override fun onResolveFailed(info: NsdServiceInfo?, errorCode: Int) {
                Log.w(TAG, "onResolveFailed for ${info?.serviceName}: $errorCode")
                processNextResolve(nsd)
            }

            override fun onServiceResolved(info: NsdServiceInfo?) {
                try {
                    if (info != null && discovering && discoveryListener != null) {
                        val attrs = mutableMapOf<String, String>()
                        try {
                            info.attributes?.forEach { (k, v) ->
                                if (CAST_ATTR_KEYS.contains(k)) {
                                    attrs[k] = String(v, Charsets.UTF_8)
                                }
                            }
                        } catch (e: Exception) {
                            Log.w(TAG, "TXT record attribute parse failed", e)
                        }
                        val id = attrs["id"] ?: info.serviceName
                        val host = info.host?.hostAddress ?: ""
                        devices[id] = mapOf(
                            "id" to id,
                            "name" to (attrs["fn"] ?: info.serviceName),
                            "serviceName" to info.serviceName,
                            "model" to (attrs["md"] ?: ""),
                            "host" to host,
                            "port" to info.port,
                        )
                        emitDevices()
                    }
                } finally {
                    processNextResolve(nsd)
                }
            }
        }
        try {
            nsd.resolveService(nextService, resolveListener)
        } catch (e: Exception) {
            Log.w(TAG, "resolveService failed: ${e.message}")
            processNextResolve(nsd)
        }
    }

    private fun stopDiscovery() {
        devices.clear()
        emitDevices()
        val listener = discoveryListener ?: return
        discovering = false
        synchronized(resolveLock) {
            resolveQueue.clear()
            isResolving = false
        }
        // Keep discoveryListener until onDiscoveryStopped / onStopDiscoveryFailed
        // so startDiscovery cannot double-register while teardown is in flight.
        val nsd = nsdManager
        if (nsd == null) {
            discoveryListener = null
            return
        }
        try {
            nsd.stopServiceDiscovery(listener)
        } catch (_: Exception) {
            discoveryListener = null
        }
    }

    private fun emitDevices() {
        if (disposed.get()) return
        val sink = eventSink ?: return
        val snapshot = devices.values.toList()
        mainHandler.post {
            if (disposed.get()) return@post
            try {
                sink.success(
                    mapOf(
                        "type" to "devices",
                        "devices" to snapshot,
                    )
                )
            } catch (e: Exception) {
                Log.d(TAG, "emitDevices eventSink failed", e)
            }
        }
    }

    private fun emitError(code: String) {
        if (disposed.get()) return
        val sink = eventSink ?: return
        mainHandler.post {
            if (disposed.get()) return@post
            try {
                sink.success(mapOf("type" to "error", "error" to code))
            } catch (e: Exception) {
                Log.d(TAG, "emitError eventSink failed", e)
            }
        }
    }
}
