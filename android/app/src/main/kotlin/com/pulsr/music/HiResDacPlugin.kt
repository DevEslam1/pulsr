package com.pulsr.music

import android.bluetooth.BluetoothA2dp
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothCodecConfig
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothProfile
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbManager
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioAttributes
import android.media.AudioTrack
import android.os.Build
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class HiResDacPlugin(private val context: Context, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        private const val TAG = "HiResDacPlugin"
        private const val METHOD_CHANNEL = "com.pulsr.music/hires_dac"
        private const val EVENT_CHANNEL = "com.pulsr.music/hires_dac_events"
        private const val REQUEST_CODE_BT_CONNECT = 9876
        private val VALID_TARGET_SAMPLE_RATES = setOf(
            0, 8000, 11025, 12000, 16000, 22050, 24000, 32000,
            44100, 48000, 88200, 96000, 176400, 192000,
            352800, 384000, 705600, 768000,
        )
        private val VALID_TARGET_BIT_DEPTHS = setOf(0, 16, 24, 32)

        internal fun clearMixerOwnership(clear: () -> Any?, release: () -> Unit): Boolean {
            val confirmed = try { clear() == true } catch (_: Throwable) { false }
            if (!confirmed) return false
            release()
            return true
        }

        /** Settings.Panel.ACTION_MEDIA_OUTPUT — the system media output switcher. */
        private const val ACTION_MEDIA_OUTPUT = "android.settings.panel.action.MEDIA_OUTPUT"

        /** LE Audio sinks. TYPE_BLE_HEADSET/SPEAKER are API 31, TYPE_BLE_BROADCAST is API 33. */
        fun isBleOutputType(type: Int): Boolean = when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                type == AudioDeviceInfo.TYPE_BLE_BROADCAST -> true
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && (
                type == AudioDeviceInfo.TYPE_BLE_HEADSET ||
                type == AudioDeviceInfo.TYPE_BLE_SPEAKER) -> true
            else -> false
        }

        /** Any Bluetooth sink, classic or LE. SCO is included: it is still a BT route. */
        fun isBluetoothOutputType(type: Int): Boolean =
            type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
            type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO ||
            isBleOutputType(type)

        fun isUsbOutputType(type: Int): Boolean =
            type == AudioDeviceInfo.TYPE_USB_DEVICE || type == AudioDeviceInfo.TYPE_USB_HEADSET

        fun isWiredOutputType(type: Int): Boolean =
            type == AudioDeviceInfo.TYPE_WIRED_HEADSET || type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES

        /**
         * Media-route preference order, highest first. Mirrors how the platform
         * picks a sink for USAGE_MEDIA. SCO is deliberately absent — it carries
         * call audio, never the music stream, so a connected headset's SCO entry
         * must not be mistaken for the active output.
         */
        private val ROUTE_PRIORITY: List<(Int) -> Boolean> = listOf(
            { t: Int -> isUsbOutputType(t) },
            { t: Int -> isWiredOutputType(t) },
            { t: Int -> isBleOutputType(t) },
            { t: Int -> t == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP },
            { t: Int -> t == AudioDeviceInfo.TYPE_HEARING_AID },
            { t: Int ->
                t == AudioDeviceInfo.TYPE_HDMI || t == AudioDeviceInfo.TYPE_HDMI_ARC ||
                t == AudioDeviceInfo.TYPE_HDMI_EARC || t == AudioDeviceInfo.TYPE_DOCK ||
                t == AudioDeviceInfo.TYPE_LINE_ANALOG || t == AudioDeviceInfo.TYPE_LINE_DIGITAL ||
                t == AudioDeviceInfo.TYPE_AUX_LINE
            },
            { t: Int -> t == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER },
        )
    }

    private val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
    private val usbManager = context.getSystemService(Context.USB_SERVICE) as? UsbManager
    private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL)
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL)
    @Volatile private var eventSink: EventChannel.EventSink? = null
    private val mainHandler = android.os.Handler(android.os.Looper.getMainLooper())
    private val routeHandler = android.os.Handler(android.os.Looper.getMainLooper())
    private val probeThread = android.os.HandlerThread("PulsrAudioProbe").apply { start() }
    private val probeHandler = android.os.Handler(probeThread.looper)
    @Volatile private var disposed = false
    private var lastRouteSignature: String? = null
    private val directFormatsCacheLock = Any()
    @Volatile private var cachedDirectFormatsDeviceId: Int? = null
    @Volatile private var cachedDirectFormats: List<Map<String, Any?>>? = null

    /**
     * One descriptor probe result, cached per (deviceId, descriptor hash) and
     * dropped on USB attach/detach. `nativeDsd` is only true when the native
     * parser proved at least one DSD_U32 alternate setting.
     */
    private data class DsdProbeResult(
        val nativeDsd: Boolean,
        val rates: List<Int>,
        val firstAltSetting: List<Int>?,
        val altSettings: List<List<Int>> = emptyList(),
    )

    private val dsdProbeLock = Any()
    private var dsdProbeDeviceId: Int = -1
    private var dsdProbeDescriptorHash: Int = 0
    private var dsdProbeResult: DsdProbeResult? = null
    private val emptyDsdProbe = DsdProbeResult(false, emptyList(), null)

    private fun invalidateDsdProbeCache() {
        synchronized(dsdProbeLock) {
            dsdProbeDeviceId = -1
            dsdProbeDescriptorHash = 0
            dsdProbeResult = null
        }
    }

    private fun invalidateDirectFormatsCache() {
        synchronized(directFormatsCacheLock) {
            cachedDirectFormatsDeviceId = null
            cachedDirectFormats = null
        }
    }

    private fun resolveRouteDeviceId(): Int {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || audioManager == null) return -1
        return try {
            resolveCurrentRouteDevice(audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS))?.id ?: -1
        } catch (_: Throwable) {
            -1
        }
    }

    private fun getCachedDirectFormats(routeDeviceId: Int? = null): List<Map<String, Any?>> {
        val key = routeDeviceId ?: resolveRouteDeviceId()
        synchronized(directFormatsCacheLock) {
            if (cachedDirectFormatsDeviceId == key) {
                cachedDirectFormats?.let { return it }
            }
        }
        val probed = probeDirectFormats()
        synchronized(directFormatsCacheLock) {
            cachedDirectFormatsDeviceId = key
            cachedDirectFormats = probed
        }
        return probed
    }

    private val ROUTE_POLL_MIN_MS = 2000L
    private val ROUTE_POLL_MAX_MS = 10_000L
    @Volatile private var routePollDelayMs: Long = ROUTE_POLL_MIN_MS

    private val routePoll = object : Runnable {
        override fun run() {
            if (disposed) return
            if (eventSink == null) return
            val current = com.ryanheise.just_audio.PulsrOutputRouting.snapshot()
            val devices = try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    audioManager?.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
                } else {
                    null
                }
            } catch (_: Throwable) { null }
            val hasA2dp = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                devices?.any { it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP } == true
            } else {
                false
            }
            // Codec renegotiation (LDAC<->SBC, rate/depth change) does not alter
            // the device list, so fold it into the signature when an A2DP device exists.
            val codecSig = if (hasA2dp) {
                try { bluetoothCodecSignature(hasA2dpKnown = true) } catch (_: Throwable) { "" }
            } else {
                ""
            }
            val deviceSignature = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                devices
                    ?.map { "${it.id}:${it.type}" }
                    ?.sorted()
                    ?.joinToString(",")
            } else {
                null
            } ?: ""
            val direct = if (UsbExclusivePlugin.directStreamingActive) 1 else 0
            val signature = "${current[0]}:${current[1]}:${current[2]}|$direct|$deviceSignature|$codecSig"
            if (signature != lastRouteSignature) {
                lastRouteSignature = signature
                routePollDelayMs = ROUTE_POLL_MIN_MS
                notifyDeviceChange()
            } else {
                routePollDelayMs = (routePollDelayMs * 2L).coerceAtMost(ROUTE_POLL_MAX_MS)
            }
            if (!disposed) {
                probeHandler.postDelayed(this, routePollDelayMs)
            }
        }
    }
    private val notifyRunnable = object : Runnable {
        override fun run() {
            if (disposed) return
            val sink = eventSink ?: return
            val info = try { getAudioOutputDetails(forceRefresh = true) } catch (_: Throwable) {
                return
            }
            if (disposed) return
            mainHandler.post {
                if (disposed) return@post
                try {
                    sink.success(info)
                } catch (e: Throwable) {
                    Log.w(TAG, "Failed to resolve HiRes DAC capabilities", e)
                }
            }
        }
    }

    /**
     * Route callbacks arrive in bursts (USB attach + A2DP connect + mixer
     * reconfiguration). Emitting every intermediate topology made the UI flap
     * between "speaker" and "DAC" and could briefly arm Bit-Perfect on the
     * wrong sink. Coalesce them so only the settled route is published.
     */
    private val deviceChangeDebounce = Runnable { notifyDeviceChange() }
    private val deviceChangeSettleFollowUp = Runnable { notifyDeviceChange() }
    private fun scheduleDeviceChange(withSettleFollowUp: Boolean = false) {
        routePollDelayMs = ROUTE_POLL_MIN_MS
        probeHandler.removeCallbacks(deviceChangeDebounce)
        probeHandler.postDelayed(deviceChangeDebounce, 200L)
        if (withSettleFollowUp) {
            // Bluetooth A2DP profile connection and codec negotiation frequently
            // finish 400-1000ms after AudioDeviceCallback fires; emit a settled
            // follow-up so AudioQualitySheet updates automatically without
            // waiting for the next route poll.
            probeHandler.removeCallbacks(deviceChangeSettleFollowUp)
            probeHandler.postDelayed(deviceChangeSettleFollowUp, 1100L)
        }
    }

    private val bitPerfectLock = Any()
    @Volatile private var bitPerfectRequested: Boolean = false
    @Volatile private var directRouteFallbackActive: Boolean = false
    @Volatile private var mixerAttributesApplied: Boolean = false
    @Volatile private var bitPerfectUsbDeviceId: Int? = null
    private val mediaAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
        .build()
    @Volatile private var lastBitPerfectReason: String? = null
    @Volatile private var selectedDeviceId: Int? = null
    private var routeRequestGeneration = 0
    /// True only when the platform actually accepted the preferred-device request.
    /// Without it the UI would highlight a device the audio never moved to.
    @Volatile private var preferredRouteApplied: Boolean = false
    private var cachedMediaStrategy: Any? = null
    @Volatile private var targetSampleRate: Int = 0
    @Volatile private var targetBitDepth: Int = 0
    private var audioDeviceCallback: AudioDeviceCallback? = null
    private var usbReceiver: BroadcastReceiver? = null
    // Cached reflection methods to avoid thrashing on every getAudioOutputDetails()
    @Volatile private var cachedMixerBehaviorMethod: java.lang.reflect.Method? = null
    @Volatile private var cachedGetSupportedMixerMethod: java.lang.reflect.Method? = null
    @Volatile private var cachedSetMixerMethod: java.lang.reflect.Method? = null
    @Volatile private var cachedClearMixerMethod: java.lang.reflect.Method? = null
    @Volatile private var cachedGetMixerMethod: java.lang.reflect.Method? = null
    @Volatile private var cachedGetCodecStatusMethod: java.lang.reflect.Method? = null
    @Volatile private var cachedGetCodecConfigMethod: java.lang.reflect.Method? = null
    @Volatile private var cachedGetCodecsLocalCapabilitiesMethod: java.lang.reflect.Method? = null
    @Volatile private var cachedGetCodecsSelectableCapabilitiesMethod: java.lang.reflect.Method? = null
    @Volatile private var cachedSetCodecPrefMethod: java.lang.reflect.Method? = null

    @Volatile private var cachedOutputDetails: Map<String, Any?>? = null
    @Volatile private var outputDetailsCacheTimestamp: Long = 0L
    private val OUTPUT_DETAILS_CACHE_TTL_MS = 1000L

    private fun invalidateOutputDetailsCache() {
        cachedOutputDetails = null
        outputDetailsCacheTimestamp = 0L
    }

    // Bluetooth A2DP codec control
    @Volatile private var bluetoothA2dp: BluetoothA2dp? = null
    private val codecControlAvailable: Boolean by lazy {
        try {
            BluetoothA2dp::class.java.getDeclaredMethod(
                "getCodecStatus", BluetoothDevice::class.java
            )
            true
        } catch (e: NoSuchMethodException) {
            Log.w(TAG, "Bluetooth codec control not available on this device")
            false
        } catch (e: SecurityException) {
            Log.w(TAG, "SecurityException checking Bluetooth codec control")
            false
        } catch (t: Throwable) {
            Log.w(TAG, "Bluetooth codec control unavailable: ${t.message}")
            false
        }
    }
    private val bluetoothAdapter: BluetoothAdapter? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            (context.getSystemService(Context.BLUETOOTH_SERVICE) as? android.bluetooth.BluetoothManager)?.adapter
        } else {
            @Suppress("DEPRECATION")
            BluetoothAdapter.getDefaultAdapter()
        }
    private var a2dpServiceListener: BluetoothProfile.ServiceListener? = null

    init {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
        registerAudioDeviceCallbacks()
        connectBluetoothA2dpProxy()
    }

    private fun registerAudioDeviceCallbacks() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && audioManager != null) {
            audioDeviceCallback = object : AudioDeviceCallback() {
                override fun onAudioDevicesAdded(addedDevices: Array<out AudioDeviceInfo>?) {
                    // A failure reason belongs to the topology it was produced
                    // on. Without this, a rejection on the speaker would keep
                    // the Bit-Perfect switch disabled after a capable USB DAC
                    // was plugged in.
                    lastBitPerfectReason = null
                    invalidateDirectFormatsCache()
                    val hasBt = addedDevices?.any { isBluetoothOutputType(it.type) } == true
                    scheduleDeviceChange(withSettleFollowUp = hasBt)
                }

                override fun onAudioDevicesRemoved(removedDevices: Array<out AudioDeviceInfo>?) {
                    lastBitPerfectReason = null
                    invalidateDirectFormatsCache()
                    val hasBt = removedDevices?.any { isBluetoothOutputType(it.type) } == true
                    scheduleDeviceChange(withSettleFollowUp = hasBt)
                }
            }
            audioManager.registerAudioDeviceCallback(audioDeviceCallback, null)
        }

        usbReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                when (intent?.action) {
                    UsbManager.ACTION_USB_DEVICE_DETACHED -> {
                        probeHandler.post {
                            synchronized(bitPerfectLock) {
                                if (bitPerfectRequested || directRouteFallbackActive) {
                                    bitPerfectRequested = false
                                    directRouteFallbackActive = false
                                    try { applyBitPerfectMode(false) } catch (e: Exception) { Log.w(TAG, "Failed to disable bit-perfect mode", e) }
                                }
                                lastBitPerfectReason = null
                            }
                        }
                        invalidateDirectFormatsCache()
                        invalidateDsdProbeCache()
                        scheduleDeviceChange()
                    }
                    UsbManager.ACTION_USB_DEVICE_ATTACHED -> {
                        lastBitPerfectReason = null
                        invalidateDirectFormatsCache()
                        invalidateDsdProbeCache()
                        scheduleDeviceChange()
                    }
                    BluetoothA2dp.ACTION_CONNECTION_STATE_CHANGED,
                    BluetoothA2dp.ACTION_PLAYING_STATE_CHANGED,
                    "android.bluetooth.a2dp.profile.action.ACTIVE_DEVICE_CHANGED",
                    "android.bluetooth.a2dp.profile.action.CODEC_CONFIG_CHANGED",
                    BluetoothAdapter.ACTION_STATE_CHANGED,
                    AudioManager.ACTION_AUDIO_BECOMING_NOISY -> {
                        lastBitPerfectReason = null
                        invalidateDirectFormatsCache()
                        scheduleDeviceChange(withSettleFollowUp = true)
                    }
                }
            }
        }
        val filter = IntentFilter().apply {
            addAction(UsbManager.ACTION_USB_DEVICE_ATTACHED)
            addAction(UsbManager.ACTION_USB_DEVICE_DETACHED)
            addAction(BluetoothA2dp.ACTION_CONNECTION_STATE_CHANGED)
            addAction(BluetoothA2dp.ACTION_PLAYING_STATE_CHANGED)
            addAction("android.bluetooth.a2dp.profile.action.ACTIVE_DEVICE_CHANGED")
            addAction("android.bluetooth.a2dp.profile.action.CODEC_CONFIG_CHANGED")
            addAction(BluetoothAdapter.ACTION_STATE_CHANGED)
            addAction(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                context.registerReceiver(usbReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                context.registerReceiver(usbReceiver, filter)
            }
        } catch (_: Exception) {
            try {
                context.registerReceiver(usbReceiver, filter)
            } catch (e: Exception) {
                Log.w(TAG, "Failed to apply output device routing", e)
            }
        }
    }

    private fun notifyDeviceChange() {
        invalidateOutputDetailsCache()
        // Build/probe off the main thread and coalesce bursts. The sink check
        // stays inside the runnable so a late onListen still gets the latest.
        probeHandler.removeCallbacks(notifyRunnable)
        probeHandler.post(notifyRunnable)
    }

    private fun runOnProbeThread(
        result: MethodChannel.Result,
        errorCode: String,
        errorMessage: String,
        work: () -> Any?,
    ) {
        if (disposed) {
            result.error(errorCode, "Audio probe thread is unavailable", null)
            return
        }
        val posted = probeHandler.post {
            if (disposed) {
                mainHandler.post {
                    try {
                        result.error(errorCode, "Audio probe thread is unavailable", null)
                    } catch (e: Throwable) {
                        Log.w(TAG, "Failed to query audio device attributes", e)
                    }
                }
                return@post
            }
            var failed: Throwable? = null
            val payload = try {
                work()
            } catch (t: Throwable) {
                failed = t
                Log.w(TAG, "$errorCode failed: ${t.message}")
                null
            }
            mainHandler.post {
                try {
                    if (failed == null) {
                        result.success(payload)
                    } else {
                        result.error(errorCode, errorMessage, null)
                    }
                } catch (e: Throwable) {
                    Log.w(TAG, "Failed to prepare preferred output device", e)
                }
            }
        }
        if (!posted) {
            result.error(errorCode, "Audio probe thread is unavailable", null)
        }
    }

    private fun selectPreferredOutputRouteOnMain(device: AudioDeviceInfo?) {
        if (android.os.Looper.myLooper() == android.os.Looper.getMainLooper()) {
            try { com.ryanheise.just_audio.PulsrOutputRouting.select(device) } catch (e: Throwable) { Log.w(TAG, "Failed to select preferred output device on just_audio", e) }
        } else {
            mainHandler.post {
                if (disposed) return@post
                try { com.ryanheise.just_audio.PulsrOutputRouting.select(device) } catch (e: Throwable) { Log.w(TAG, "Failed to select fallback output device on just_audio", e) }
            }
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getAudioOutputInfo" -> {
                // Probing AudioTrack/Bluetooth Binder state can stall while
                // the audio/BT stack restarts. Run it on the existing probe
                // thread so the platform main thread (and every other
                // MethodChannel call) never blocks on it.
                val posted = probeHandler.post {
                    val details = try {
                        getAudioOutputDetails()
                    } catch (t: Throwable) {
                        Log.w(TAG, "getAudioOutputInfo probe failed: ${t.message}")
                        null
                    }
                    mainHandler.post {
                        if (details != null) {
                            result.success(details)
                        } else {
                            result.error(
                                "AUDIO_OUTPUT_PROBE_FAILED",
                                "Failed to read audio output details",
                                null,
                            )
                        }
                    }
                }
                if (!posted) {
                    result.error(
                        "AUDIO_OUTPUT_PROBE_FAILED",
                        "Audio probe thread is unavailable",
                        null,
                    )
                }
            }
            "isBitPerfectSupported" -> {
                result.success(isBitPerfectSupportedOnPlatform())
            }
            "setBitPerfectMode" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                runOnProbeThread(result, "BIT_PERFECT_MODE_FAILED", "Failed to apply bit-perfect mode") {
                    val success = synchronized(bitPerfectLock) {
                        val applied = applyBitPerfectMode(enabled)
                        if (applied) bitPerfectRequested = enabled && !directRouteFallbackActive
                        applied
                    }
                    notifyDeviceChange()
                    success
                }
            }
            "setBitPerfectModeDetailed" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                runOnProbeThread(result, "BIT_PERFECT_MODE_FAILED", "Failed to apply bit-perfect mode") {
                    val (success, reason) = synchronized(bitPerfectLock) {
                        val applied = applyBitPerfectMode(enabled)
                        if (applied) bitPerfectRequested = enabled && !directRouteFallbackActive
                        applied to lastBitPerfectReason
                    }
                    notifyDeviceChange()
                    // Rebuild instead of reading the cached map: the route and sink
                    // state just changed, so a cached copy would describe the mode
                    // the app was in before this call.
                    val details = getAudioOutputDetails(forceRefresh = true)
                    mapOf(
                        "success" to success,
                        "reason" to reason,
                        "sinkBitDepth" to details["sinkBitDepth"],
                        "sinkSampleRate" to details["sinkSampleRate"],
                    )
                }
            }
            // ── Bluetooth codec control ──────────────────────────────────────
            "getBluetoothCodecInfo" -> {
                runOnProbeThread(result, "BLUETOOTH_CODEC_PROBE_FAILED", "Failed to read Bluetooth codec info") {
                    getBluetoothCodecInfo()
                }
            }
            "setBluetoothCodec" -> {
                val codec = call.argument<String>("codec") ?: "SBC"
                setBluetoothCodecPreference(codec = codec, result = result)
            }
            "setBluetoothSampleRate" -> {
                val hz = call.argument<Int>("sampleRate") ?: 0
                setBluetoothCodecPreference(sampleRateHz = hz, result = result)
            }
            "setBluetoothBitDepth" -> {
                val bits = call.argument<Int>("bitDepth") ?: 0
                setBluetoothCodecPreference(bitDepth = bits, result = result)
            }
            "setBluetoothLdacQuality" -> {
                val mode = call.argument<Int>("mode") ?: 0
                setBluetoothCodecPreference(ldacQualityMode = mode, result = result)
            }
            "requestBluetoothPermission" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val perm = android.Manifest.permission.BLUETOOTH_CONNECT
                    val granted = context.checkSelfPermission(perm) ==
                        android.content.pm.PackageManager.PERMISSION_GRANTED
                    if (!granted) {
                        // Open system App Settings so the user can grant BLUETOOTH_CONNECT.
                        // FLAG_ACTIVITY_NEW_TASK is required when starting from a non-Activity context.
                        try {
                            val intent = android.content.Intent(
                                android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                android.net.Uri.fromParts("package", context.packageName, null)
                            )
                            intent.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
                            context.startActivity(intent)
                        } catch (_: Exception) {
                            Log.w(TAG, "Could not open app settings for BT permission")
                        }
                    }
                }
                result.success(null)
            }
            "openBluetoothDevOptions" -> {
                try {
                    val intent = android.content.Intent(android.provider.Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS)
                    intent.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
                    context.startActivity(intent)
                    result.success(true)
                } catch (_: Exception) {
                    try {
                        val intent = android.content.Intent(android.provider.Settings.ACTION_SETTINGS)
                        intent.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
                        context.startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        Log.w(TAG, "Could not open developer options: ${e.message}")
                        result.success(false)
                    }
                }
            }
            // Opens the screen where the user can change the Bluetooth audio
            // codec. Retail builds cannot write codec preferences (SystemApi),
            // so this is the sanctioned deep-link: Bluetooth settings first
            // (where "HD audio"/codec is exposed on most ROMs), then Developer
            // Options (the Bluetooth Audio Codec page), then general settings.
            "openBluetoothCodecSettings" -> {
                val candidates = listOf(
                    android.provider.Settings.ACTION_BLUETOOTH_SETTINGS,
                    android.provider.Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS,
                    android.provider.Settings.ACTION_SETTINGS,
                )
                var opened = false
                for (action in candidates) {
                    try {
                        val intent = android.content.Intent(action)
                        intent.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
                        context.startActivity(intent)
                        opened = true
                        break
                    } catch (e: Exception) {
                        Log.w(TAG, "Could not open $action: ${e.message}")
                    }
                }
                result.success(opened)
            }
            // ────────────────────────────────────────────────────────────────
            "setOutputDevice" -> {
                val deviceId = call.argument<Int>("deviceId")
                val previousId = selectedDeviceId
                val routeGeneration = ++routeRequestGeneration
                val target = deviceId?.let { id ->
                    audioManager?.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
                        ?.firstOrNull { it.id == id }
                }
                if (target != null && !isUsbOutputType(target.type)) {
                    val cleared = synchronized(bitPerfectLock) {
                        if (bitPerfectRequested || directRouteFallbackActive || mixerAttributesApplied) {
                            applyBitPerfectMode(false)
                            true
                        } else {
                            false
                        }
                    }
                    if (cleared) notifyDeviceChange()
                }
                val response = applyPreferredOutputDevice(deviceId)
                if (response["success"] != true || deviceId == null ||
                    !com.ryanheise.just_audio.PulsrOutputRouting.isPlaying()) {
                    result.success(response)
                } else {
                    verifyRequestedRoute(deviceId, previousId, response, result, 0, routeGeneration)
                }
            }
            "clearOutputDevice" -> {
                ++routeRequestGeneration
                synchronized(bitPerfectLock) {
                    if (bitPerfectRequested || directRouteFallbackActive || mixerAttributesApplied) {
                        applyBitPerfectMode(false)
                    }
                }
                val cleared = com.ryanheise.just_audio.PulsrOutputRouting.select(null)
                if (cleared) {
                    selectedDeviceId = null
                    preferredRouteApplied = false
                }
                notifyDeviceChange()
                result.success(cleared)
            }
            "openOutputSwitcher" -> {
                result.success(openSystemOutputSwitcher())
            }
            "getUsbDacCapabilities" -> {
                runOnProbeThread(result, "USB_DAC_PROBE_FAILED", "Failed to probe USB DAC capabilities") {
                    val (uac, label) = probeUsbDac()
                    mapOf("usbAudioClass" to uac, "usbDacLabel" to label)
                }
            }
            "getDirectCapabilities" -> {
                runOnProbeThread(result, "DIRECT_CAPABILITIES_PROBE_FAILED", "Failed to probe direct capabilities") {
                    mapOf("directFormats" to getCachedDirectFormats())
                }
            }
        "getDopCapabilities" -> {
            // Reading the DAC's raw descriptors is a USB operation with a
            // permission check and must not run on the main thread.
            probeHandler.post {
                val capabilities = try { getDopCapabilities() } catch (_: Throwable) {
                    dopCapabilitiesUnavailable()
                }
                mainHandler.post {
                    try { result.success(capabilities) } catch (e: Throwable) { Log.d(TAG, "Failed to send capabilities result.success", e) }
                }
            }
        }
        // UAC2 hardware volume (Contract E keeps these on the DAC channel). The
        // implementation lives in UsbExclusivePlugin, which owns the connection
        // and the interface claims the class-specific transfers need.
        "getUac2VolumeRange" -> UsbExclusivePlugin.uac2VolumeRange { value ->
            mainHandler.post { try { result.success(value) } catch (e: Throwable) { Log.d(TAG, "Failed to post result.success on main handler", e) } }
        }
        "getUac2HardwareVolume" -> UsbExclusivePlugin.uac2HardwareVolume { value ->
            mainHandler.post { try { result.success(value) } catch (e: Throwable) { Log.d(TAG, "Failed to post result.success on main handler", e) } }
        }
        "setUac2HardwareVolume" -> {
            val position = call.argument<Double>("position") ?: 0.0
            UsbExclusivePlugin.setUac2HardwareVolume(position) { value ->
                mainHandler.post { try { result.success(value) } catch (e: Throwable) { Log.d(TAG, "Failed to post result.success on main handler", e) } }
            }
        }
        "getUac2HardwareMute" -> UsbExclusivePlugin.uac2HardwareMute { value ->
            mainHandler.post { try { result.success(value) } catch (e: Throwable) { Log.d(TAG, "Failed to post result.success on main handler", e) } }
        }
        "setUac2HardwareMute" -> {
            val muted = call.argument<Boolean>("muted") ?: false
            UsbExclusivePlugin.setUac2HardwareMute(muted) { value ->
                mainHandler.post { try { result.success(value) } catch (e: Throwable) { Log.d(TAG, "Failed to post result.success on main handler", e) } }
            }
        }
        "verifyDopLock" -> {
            result.success(verifyDopLockInternal())
        }
        "setTargetOutputFormat", "configureTargetAudio" -> {
                val sampleRate = call.argument<Int>("sampleRate") ?: 0
                val bitDepth = call.argument<Int>("bitDepth") ?: 0
                if (sampleRate !in VALID_TARGET_SAMPLE_RATES ||
                    bitDepth !in VALID_TARGET_BIT_DEPTHS) {
                    result.error("INVALID_FORMAT", "Unsupported target sample rate or bit depth", null)
                    return
                }
                synchronized(bitPerfectLock) {
                    if (!bitPerfectRequested && (sampleRate != 0 || bitDepth != 0)) {
                        result.success(false)
                        return
                    }
                    if (targetSampleRate == sampleRate &&
                        targetBitDepth == bitDepth &&
                        mixerAttributesApplied) {
                        result.success(true)
                        return
                    }
                }
                runOnProbeThread(result, "TARGET_FORMAT_FAILED", "Failed to apply target output format") {
                    var shouldNotify = false
                    val outcome = synchronized(bitPerfectLock) {
                        if (!bitPerfectRequested && (sampleRate != 0 || bitDepth != 0)) {
                            return@synchronized false
                        }
                        val previousRate = targetSampleRate
                        val previousDepth = targetBitDepth
                        if (previousRate == sampleRate && previousDepth == bitDepth && mixerAttributesApplied) {
                            return@synchronized true
                        }
                        targetSampleRate = sampleRate
                        targetBitDepth = bitDepth
                        if (!bitPerfectRequested) {
                            shouldNotify = true
                            return@synchronized true
                        }
                        val applied = applyBitPerfectMode(true)
                        if (!applied) {
                            targetSampleRate = previousRate
                            targetBitDepth = previousDepth
                            applyBitPerfectMode(true)
                        }
                        shouldNotify = true
                        applied
                    }
                    if (shouldNotify) {
                        notifyDeviceChange()
                    }
                    outcome
                }
            }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        routePollDelayMs = ROUTE_POLL_MIN_MS
        probeHandler.removeCallbacks(routePoll)
        probeHandler.post(routePoll)
        notifyDeviceChange()
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
        probeHandler.removeCallbacks(routePoll)
    }

     fun dispose() {
        disposed = true
        try { methodChannel.setMethodCallHandler(null) } catch (e: Exception) { Log.d(TAG, "Failed to clear method channel handler on detach", e) }
        try { eventChannel.setStreamHandler(null) } catch (e: Exception) { Log.d(TAG, "Failed to clear event channel stream handler on detach", e) }
        eventSink = null
        invalidateDsdProbeCache()
        probeHandler.removeCallbacksAndMessages(null)
        routeHandler.removeCallbacksAndMessages(null)
        probeThread.quitSafely()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && audioManager != null && audioDeviceCallback != null) {
            try { audioManager.unregisterAudioDeviceCallback(audioDeviceCallback) } catch (e: Exception) { Log.d(TAG, "Failed to unregister audio device callback", e) }
            audioDeviceCallback = null
        }
        if (usbReceiver != null) {
            try {
                context.unregisterReceiver(usbReceiver)
            } catch (_: Exception) {
                try { context.unregisterReceiver(usbReceiver) } catch (e: Exception) { Log.d(TAG, "Failed to unregister USB receiver", e) }
            }
            usbReceiver = null
        }
        // Close Bluetooth A2DP proxy
        try {
            bluetoothAdapter?.closeProfileProxy(BluetoothProfile.A2DP, bluetoothA2dp)
        } catch (e: Exception) {
            Log.d(TAG, "Failed during HiResDacPlugin teardown", e)
        }
        bluetoothA2dp = null
    }

    // ── Bluetooth A2DP codec helpers ─────────────────────────────────────────

    private fun connectBluetoothA2dpProxy() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        try {
            val listener = object : BluetoothProfile.ServiceListener {
                override fun onServiceConnected(profile: Int, proxy: BluetoothProfile?) {
                    bluetoothA2dp = proxy as? BluetoothA2dp
                    Log.d(TAG, "BluetoothA2dp proxy connected")
                    scheduleDeviceChange()
                }
                override fun onServiceDisconnected(profile: Int) {
                    bluetoothA2dp = null
                    Log.d(TAG, "BluetoothA2dp proxy disconnected")
                    scheduleDeviceChange()
                }
            }
            a2dpServiceListener = listener
            bluetoothAdapter?.getProfileProxy(context, listener, BluetoothProfile.A2DP)
        } catch (e: Exception) {
            Log.w(TAG, "Failed to connect BluetoothA2dp proxy: ${e.message}")
        }
    }

    private fun lookupOptionalCodecField(fieldName: String): Int {
        return try {
            BluetoothCodecConfig::class.java.getField(fieldName).getInt(null)
        } catch (_: Throwable) {
            -1
        }
    }

    private val lc3CodecType: Int by lazy {
        if (Build.VERSION.SDK_INT >= 33) {
            lookupOptionalCodecField("SOURCE_CODEC_TYPE_LC3").let { if (it != -1) it else 5 }
        } else {
            -1
        }
    }

    private val opusCodecType: Int by lazy {
        if (Build.VERSION.SDK_INT >= 33) {
            lookupOptionalCodecField("SOURCE_CODEC_TYPE_OPUS").let { if (it != -1) it else 6 }
        } else {
            -1
        }
    }

    private var cachedGetCodecNameMethod: java.lang.reflect.Method? = null

    private fun normalizeVendorCodecName(raw: String): String {
        val u = raw.trim().uppercase().replace('-', ' ').replace('_', ' ')
        return when {
            u.contains("APTX LOSSLESS") -> "aptX Lossless"
            u.contains("APTX ADAPTIVE") -> "aptX Adaptive"
            u.contains("APTX HD") -> "aptX HD"
            u == "APTX" || u.contains("APTX CLASSIC") -> "aptX"
            u.contains("LHDC V5") || u.contains("LHDCV5") -> "LHDC V5"
            u.contains("LHDC V3") || u.contains("LHDCV3") -> "LHDC V3"
            u.contains("LHDC") -> "LHDC"
            u.contains("LLAC") -> "LLAC"
            u.contains("LC3PLUS") -> "LC3plus"
            u == "LC3" -> "LC3"
            u == "LDAC" -> "LDAC"
            u == "OPUS" -> "Opus"
            u == "AAC" -> "AAC"
            u == "SBC" -> "SBC"
            else -> raw.trim()
        }
    }

    /** Maps codec config to a human-readable name, using API 33+ getCodecName when available. */
    private fun codecConfigName(config: BluetoothCodecConfig): String {
        val standard = codecTypeNameOrNull(config.codecType)
        if (standard != null) return standard
        if (Build.VERSION.SDK_INT >= 29) {
            try {
                val m = cachedGetCodecNameMethod ?: BluetoothCodecConfig::class.java
                    .getMethod("getCodecName")
                    .also { cachedGetCodecNameMethod = it }
                val raw = m.invoke(config) as? String
                if (!raw.isNullOrBlank() &&
                    !raw.equals("UNKNOWN", ignoreCase = true) &&
                    !raw.equals("INVALID", ignoreCase = true)
                ) {
                    return normalizeVendorCodecName(raw)
                }
            } catch (e: Throwable) {
                Log.w(TAG, "Failed to inspect USB DAC descriptors", e)
            }
        }
        return "Vendor codec (${config.codecType})"
    }

    private fun codecTypeNameOrNull(codecType: Int): String? = when {
        codecType == BluetoothCodecConfig.SOURCE_CODEC_TYPE_SBC -> "SBC"
        codecType == BluetoothCodecConfig.SOURCE_CODEC_TYPE_AAC -> "AAC"
        codecType == BluetoothCodecConfig.SOURCE_CODEC_TYPE_APTX -> "aptX"
        codecType == BluetoothCodecConfig.SOURCE_CODEC_TYPE_APTX_HD -> "aptX HD"
        codecType == BluetoothCodecConfig.SOURCE_CODEC_TYPE_LDAC -> "LDAC"
        lc3CodecType != -1 && codecType == lc3CodecType -> "LC3"
        opusCodecType != -1 && codecType == opusCodecType -> "Opus"
        else -> null
    }

    /** Maps codec type int to a human-readable name. */
    private fun codecTypeName(codecType: Int): String =
        codecTypeNameOrNull(codecType) ?: "Vendor codec ($codecType)"

    /**
     * Typical negotiated bitrate (kbps) for a codec, or null when it cannot be
     * derived honestly (variable/vendor). Values are nominal, not measured.
     */
    private fun estimatedBitrateKbps(
        codecType: Int,
        ldacMode: Int?,
        codecName: String? = null
    ): Int? {
        val norm = codecName?.uppercase()?.replace('-', ' ') ?: ""
        return when {
            codecType == BluetoothCodecConfig.SOURCE_CODEC_TYPE_LDAC -> when (ldacMode) {
                3 -> 990
                2 -> 660
                1 -> 330
                else -> null
            }
            codecType == BluetoothCodecConfig.SOURCE_CODEC_TYPE_APTX_HD -> 576
            codecType == BluetoothCodecConfig.SOURCE_CODEC_TYPE_APTX -> 352
            codecType == BluetoothCodecConfig.SOURCE_CODEC_TYPE_AAC -> 256
            codecType == BluetoothCodecConfig.SOURCE_CODEC_TYPE_SBC -> 328
            norm.contains("APTX LOSSLESS") -> 1100
            norm.contains("APTX ADAPTIVE") -> 420
            norm.contains("LHDC") -> 900
            norm.contains("OPUS") -> 510
            else -> null
        }
    }

    /** Cheap change-detection key for the active codec (empty when no A2DP). */
    private fun bluetoothCodecSignature(hasA2dpKnown: Boolean = false): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || !codecControlAvailable) return ""
        val hasA2dp = if (hasA2dpKnown) {
            true
        } else {
            audioManager?.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
                ?.any { it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP } == true
        }
        if (!hasA2dp) return ""
        val info = getBluetoothCodecInfo()
        return "${info["codecName"]}/${info["sampleRateHz"]}/${info["bitDepth"]}/${info["ldacQualityMode"]}"
    }

    /** Maps codec name string to BluetoothCodecConfig codec type int, or -1 when unknown. */
    private fun codecNameToType(
        name: String,
        capabilities: List<BluetoothCodecConfig> = emptyList()
    ): Int {
        val norm = normalizeVendorCodecName(name).uppercase()
        val direct = when (norm) {
            "SBC" -> BluetoothCodecConfig.SOURCE_CODEC_TYPE_SBC
            "AAC" -> BluetoothCodecConfig.SOURCE_CODEC_TYPE_AAC
            "APTX" -> BluetoothCodecConfig.SOURCE_CODEC_TYPE_APTX
            "APTX HD" -> BluetoothCodecConfig.SOURCE_CODEC_TYPE_APTX_HD
            "LDAC" -> BluetoothCodecConfig.SOURCE_CODEC_TYPE_LDAC
            "LC3" -> if (lc3CodecType != -1) lc3CodecType else -1
            "OPUS" -> if (opusCodecType != -1) opusCodecType else -1
            else -> -1
        }
        if (direct != -1) return direct
        // Resolve vendor codecs (aptX Adaptive, aptX Lossless, LHDC, etc.) from
        // the sink's reported selectable/local capabilities rather than guessing.
        return capabilities.firstOrNull { cfg ->
            normalizeVendorCodecName(codecConfigName(cfg)).uppercase() == norm
        }?.codecType ?: -1
    }

    /** Maps BluetoothCodecConfig sample rate flag to Hz, or 0 when unknown. */
    private fun codecSampleRateToHz(flag: Int): Int? = when (flag) {
        BluetoothCodecConfig.SAMPLE_RATE_44100 -> 44100
        BluetoothCodecConfig.SAMPLE_RATE_48000 -> 48000
        BluetoothCodecConfig.SAMPLE_RATE_88200 -> 88200
        BluetoothCodecConfig.SAMPLE_RATE_96000 -> 96000
        BluetoothCodecConfig.SAMPLE_RATE_176400 -> 176400
        BluetoothCodecConfig.SAMPLE_RATE_192000 -> 192000
        else -> null
    }

    /** Maps Hz to BluetoothCodecConfig sample rate flag. */
    private fun hzToCodecSampleRate(hz: Int): Int = when (hz) {
        44100  -> BluetoothCodecConfig.SAMPLE_RATE_44100
        48000  -> BluetoothCodecConfig.SAMPLE_RATE_48000
        88200  -> BluetoothCodecConfig.SAMPLE_RATE_88200
        96000  -> BluetoothCodecConfig.SAMPLE_RATE_96000
        176400 -> BluetoothCodecConfig.SAMPLE_RATE_176400
        192000 -> BluetoothCodecConfig.SAMPLE_RATE_192000
        else   -> BluetoothCodecConfig.SAMPLE_RATE_NONE
    }

    /** Maps BluetoothCodecConfig bits-per-sample flag to int bit depth. */
    private fun codecBitsToDepth(bits: Int): Int? = when (bits) {
        BluetoothCodecConfig.BITS_PER_SAMPLE_16 -> 16
        BluetoothCodecConfig.BITS_PER_SAMPLE_24 -> 24
        BluetoothCodecConfig.BITS_PER_SAMPLE_32 -> 32
        // Unknown must stay unknown: defaulting to 16 misreports Hi-Res links.
        else -> null
    }

    /** Maps bit depth to BluetoothCodecConfig bits-per-sample flag. */
    private fun depthToCodecBits(depth: Int): Int = when (depth) {
        16 -> BluetoothCodecConfig.BITS_PER_SAMPLE_16
        24 -> BluetoothCodecConfig.BITS_PER_SAMPLE_24
        32 -> BluetoothCodecConfig.BITS_PER_SAMPLE_32
        else -> BluetoothCodecConfig.BITS_PER_SAMPLE_NONE
    }

    /** Returns the active connected A2DP device, or null if none.
     *  On API 31+ BLUETOOTH_CONNECT is a dangerous runtime permission.
     *  When the A2DP proxy returns empty/throws due to that, we fall back
     *  to matching the audio routing device against bondedDevices by address.
     */
    @Suppress("MissingPermission")
    private fun getConnectedA2dpDevice(): BluetoothDevice? {
        // 1. Try the fast path via A2DP profile proxy
        try {
            val outputs = audioManager?.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
                ?: return null
            val routed = resolveCurrentRouteDevice(outputs)
                ?.takeIf { it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP }
                ?: return null
            val address = if (Build.VERSION.SDK_INT >= 28) routed.address else null
            if (address.isNullOrBlank()) return null
            val fromProxy = bluetoothA2dp?.connectedDevices
                ?.firstOrNull { it.address == address }
            if (fromProxy != null) return fromProxy
        } catch (e: SecurityException) {
            Log.w(TAG, "BLUETOOTH_CONNECT permission missing — falling back to AudioManager: ${e.message}")
        } catch (e: Exception) {
            Log.w(TAG, "Failed to read audio output metadata", e)
        }

        // 2. Fallback: AudioManager knows which A2DP device is routed; match it in
        //    bondedDevices (no BLUETOOTH_CONNECT needed to read bonded list on API < 31).
        return try {
            val outputs = audioManager?.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
                ?: return null
            val a2dpAudioDev = resolveCurrentRouteDevice(outputs)
                ?.takeIf { it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP }
                ?: return null
            // AudioDeviceInfo.address is API 28+
            val devAddress: String? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                a2dpAudioDev.address
            } else null
            if (devAddress != null) {
                val adapter = bluetoothAdapter
                adapter?.bondedDevices?.firstOrNull { it.address == devAddress }
            } else null
        } catch (_: Exception) { null }
    }

    /** True when we have confirmed proof of an A2DP device (proxy or audio routing). */
    private fun hasConnectedA2dpDevice(): Boolean {
        if (getConnectedA2dpDevice() != null) return true
        // Even without permission we can see the A2DP audio routing entry
        return audioManager
            ?.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
            ?.any { it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP } == true
    }

    /**
     * Reads the current Bluetooth codec status for the connected A2DP device.
     * Returns a map with codec name, sample rate, bit depth, LDAC quality mode,
     * supported codecs, and selectable codecs — exactly what Developer Options shows.
     */
    @Suppress("MissingPermission")
    private fun getBluetoothCodecInfo(): Map<String, Any?> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return mapOf("supported" to false, "reason" to "requires_android_8")
        }
        val a2dp = bluetoothA2dp
        val device = getConnectedA2dpDevice()

        // Detect whether any A2DP device is present at all (even without permission)
        val a2dpPresent = hasConnectedA2dpDevice()

        if (device == null) {
            // Check if it's a permission problem or truly no device.
            // SCO (voice-call) routes are BT but expose no A2DP codec at all —
            // report that explicitly instead of a misleading no_device_connected.
            val scoRouted = try {
                val routedId = com.ryanheise.just_audio.PulsrOutputRouting.snapshot()[0]
                audioManager
                    ?.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
                    ?.any { it.id == routedId && it.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO } == true
            } catch (_: Exception) { false }
            val hasBtPermission = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                context.checkSelfPermission(android.Manifest.permission.BLUETOOTH_CONNECT) ==
                    android.content.pm.PackageManager.PERMISSION_GRANTED
            } else true
            return mapOf(
                "supported" to true,
                "connected" to false,
                "a2dpPresent" to a2dpPresent,
                "reason" to when {
                    scoRouted -> "sco_voice_no_codec"
                    !hasBtPermission -> "permission_required"
                    a2dp == null -> "proxy_initializing"
                    else -> "no_device_connected"
                }
            )
        }
        if (!codecControlAvailable) {
            return mapOf(
                "supported" to false,
                "connected" to true,
                "a2dpPresent" to a2dpPresent,
                "reason" to "api_not_available",
                "codecName" to null,
                "sampleRateHz" to null,
                "bitDepth" to null
            )
        }
        return try {
            // getCodecStatus is @SystemApi — use reflection
            val getCodecStatusMethod = cachedGetCodecStatusMethod ?: run {
                BluetoothA2dp::class.java
                    .getDeclaredMethod("getCodecStatus", BluetoothDevice::class.java).apply {
                        isAccessible = true
                        cachedGetCodecStatusMethod = this
                    }
            }
            val status = getCodecStatusMethod.invoke(a2dp, device)
                ?: return mapOf("supported" to true, "connected" to true,
                    "reason" to "codec_status_null")

            val statusClass = status.javaClass
            // BluetoothCodecStatus.getCodecConfig() → BluetoothCodecConfig
            val getCodecConfigMethod = cachedGetCodecConfigMethod ?: run {
                statusClass.getMethod("getCodecConfig").apply {
                    cachedGetCodecConfigMethod = this
                }
            }
            val current = getCodecConfigMethod.invoke(status) as? BluetoothCodecConfig
                ?: return mapOf("supported" to true, "connected" to true,
                    "reason" to "no_codec_config")

            val getLocalCapsMethod = cachedGetCodecsLocalCapabilitiesMethod ?: run {
                statusClass.getMethod("getCodecsLocalCapabilities").apply {
                    cachedGetCodecsLocalCapabilitiesMethod = this
                }
            }
            @Suppress("UNCHECKED_CAST")
            val localCaps: List<BluetoothCodecConfig> =
                (getLocalCapsMethod.invoke(status) as? List<*>)
                    ?.filterIsInstance<BluetoothCodecConfig>() ?: emptyList()

            val getSelectableCapsMethod = cachedGetCodecsSelectableCapabilitiesMethod ?: run {
                statusClass.getMethod("getCodecsSelectableCapabilities").apply {
                    cachedGetCodecsSelectableCapabilitiesMethod = this
                }
            }
            @Suppress("UNCHECKED_CAST")
            val selectableCaps: List<BluetoothCodecConfig> =
                (getSelectableCapsMethod.invoke(status) as? List<*>)
                    ?.filterIsInstance<BluetoothCodecConfig>() ?: emptyList()

            // LDAC quality mode from codecSpecific1 (Long)
            val ldacMode: Int? = if (current.codecType == BluetoothCodecConfig.SOURCE_CODEC_TYPE_LDAC) {
                when (current.codecSpecific1.toLong().toInt() and 0xFF) {
                    0x00 -> 0  // Best Effort
                    0x01 -> 3  // 990 kbps
                    0x02 -> 2  // 660 kbps
                    0x04 -> 1  // 330 kbps (Mobile)
                    else -> null
                }
            } else null
            val ldacRaw: Int? = if (current.codecType == BluetoothCodecConfig.SOURCE_CODEC_TYPE_LDAC) {
                current.codecSpecific1.toLong().toInt() and 0xFF
            } else null

            val sampleRateFlags = listOf(
                BluetoothCodecConfig.SAMPLE_RATE_44100,
                BluetoothCodecConfig.SAMPLE_RATE_48000,
                BluetoothCodecConfig.SAMPLE_RATE_88200,
                BluetoothCodecConfig.SAMPLE_RATE_96000,
                BluetoothCodecConfig.SAMPLE_RATE_176400,
                BluetoothCodecConfig.SAMPLE_RATE_192000
            )
            val bitDepthFlags = listOf(
                BluetoothCodecConfig.BITS_PER_SAMPLE_16,
                BluetoothCodecConfig.BITS_PER_SAMPLE_24,
                BluetoothCodecConfig.BITS_PER_SAMPLE_32
            )

            val resolvedCodecName = codecConfigName(current)
            mapOf(
                "supported" to true,
                "connected" to true,
                "codecName" to resolvedCodecName,
                "codecType" to current.codecType,
                "sampleRateHz" to codecSampleRateToHz(current.sampleRate),
                "bitDepth" to codecBitsToDepth(current.bitsPerSample),
                "ldacQualityMode" to ldacMode,
                // Raw mode byte so the UI can explain values we can't map.
                "ldacQualityRaw" to ldacRaw,
                "estimatedBitrateKbps" to estimatedBitrateKbps(current.codecType, ldacMode, resolvedCodecName),
                "supportedCodecs" to localCaps.map { cap -> codecConfigName(cap) }.distinct(),
                "selectableCodecs" to selectableCaps.map { cap -> codecConfigName(cap) }.distinct(),
                "selectableSampleRates" to selectableCaps
                    .filter { cap -> cap.codecType == current.codecType }
                    .flatMap { cfg ->
                        sampleRateFlags.filter { flag -> (cfg.sampleRate and flag) != 0 }
                            .mapNotNull { flag -> codecSampleRateToHz(flag) }
                    }.distinct(),
                "selectableBitDepths" to selectableCaps
                    .filter { cap -> cap.codecType == current.codecType }
                    .flatMap { cfg ->
                        bitDepthFlags.filter { flag -> (cfg.bitsPerSample and flag) != 0 }
                            .mapNotNull { flag -> codecBitsToDepth(flag) }
                    }.distinct()
            )
        } catch (e: Throwable) {
            Log.w(TAG, "getBluetoothCodecInfo failed: ${e.message}")
            mapOf("supported" to true, "connected" to true,
                "reason" to "error_${e.message}")
        }
    }

    /**
     * Sets the Bluetooth A2DP codec preference via reflection (setCodecConfigPreference
     * is @SystemApi). Mirrors exactly what Developer Options codec dialog does.
     */
    @Suppress("MissingPermission")
    private fun setBluetoothCodecPreference(
        codec: String? = null,
        sampleRateHz: Int? = null,
        bitDepth: Int? = null,
        ldacQualityMode: Int? = null,
        result: MethodChannel.Result,
    ) {
        val replied = java.util.concurrent.atomic.AtomicBoolean(false)
        fun finish(verified: Boolean) {
            if (replied.compareAndSet(false, true)) {
                mainHandler.post {
                    try { result.success(verified) } catch (e: Exception) { Log.d(TAG, "Failed to send verified result.success", e) }
                }
            }
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || disposed) {
            finish(false)
            return
        }
        val posted = probeHandler.post {
            try {
                if (disposed || !codecControlAvailable) {
                    if (!codecControlAvailable) {
                        Log.w(TAG, "setBluetoothCodecPreference called but codec control is not available")
                    }
                    finish(false)
                    return@post
                }
                val a2dp = bluetoothA2dp ?: run { finish(false); return@post }
                val device = getConnectedA2dpDevice() ?: run { finish(false); return@post }

                // Read current codec via reflection, reusing the cached Methods so a
                // slider drag does not re-run class/method lookup per tick.
                val getCodecStatusMethod = cachedGetCodecStatusMethod ?: run {
                    BluetoothA2dp::class.java
                        .getDeclaredMethod("getCodecStatus", BluetoothDevice::class.java).apply {
                            isAccessible = true
                            cachedGetCodecStatusMethod = this
                        }
                }
                val status = getCodecStatusMethod.invoke(a2dp, device) ?: run { finish(false); return@post }

                val getCodecConfigMethod = cachedGetCodecConfigMethod ?: run {
                    status.javaClass.getMethod("getCodecConfig").apply {
                        cachedGetCodecConfigMethod = this
                    }
                }
                val current = getCodecConfigMethod.invoke(status)
                    as? BluetoothCodecConfig ?: run { finish(false); return@post }

                @Suppress("UNCHECKED_CAST")
                val selectableCaps: List<BluetoothCodecConfig> =
                    ((cachedGetCodecsSelectableCapabilitiesMethod ?: run {
                        status.javaClass.getMethod("getCodecsSelectableCapabilities").apply {
                            cachedGetCodecsSelectableCapabilitiesMethod = this
                        }
                    }).invoke(status) as? List<*>)
                        ?.filterIsInstance<BluetoothCodecConfig>() ?: emptyList()

                @Suppress("UNCHECKED_CAST")
                val localCapsForMatch: List<BluetoothCodecConfig> =
                    ((cachedGetCodecsLocalCapabilitiesMethod ?: run {
                        status.javaClass.getMethod("getCodecsLocalCapabilities").apply {
                            cachedGetCodecsLocalCapabilitiesMethod = this
                        }
                    }).invoke(status) as? List<*>)
                        ?.filterIsInstance<BluetoothCodecConfig>() ?: emptyList()

                val targetCodecType = if (codec != null) {
                    val mapped = codecNameToType(codec, selectableCaps + localCapsForMatch)
                    if (mapped == -1) {
                        Log.w(TAG, "Unknown codec name '$codec' — refusing to change codec (no silent SBC fallback)")
                        finish(false)
                        return@post
                    }
                    mapped
                } else current.codecType
                val targetSampleRate = if (sampleRateHz != null && sampleRateHz > 0)
                    hzToCodecSampleRate(sampleRateHz)
                    else current.sampleRate
                val targetBits = if (bitDepth != null && bitDepth > 0)
                    depthToCodecBits(bitDepth)
                    else current.bitsPerSample

                // Validate against device selectable capabilities
                if (selectableCaps.isNotEmpty()) {
                    val matchingCodecCaps = selectableCaps.filter { it.codecType == targetCodecType }
                    if (matchingCodecCaps.isEmpty()) {
                        Log.w(TAG, "Target codec ${codecTypeName(targetCodecType)} not supported by connected device")
                        finish(false)
                        return@post
                    }
                    if (targetSampleRate != BluetoothCodecConfig.SAMPLE_RATE_NONE && targetSampleRate != current.sampleRate) {
                        val rateSupported = matchingCodecCaps.any { (it.sampleRate and targetSampleRate) != 0 }
                        if (!rateSupported) {
                            Log.w(TAG, "Sample rate $sampleRateHz not supported for codec ${codecTypeName(targetCodecType)}")
                            finish(false)
                            return@post
                        }
                    }
                    if (targetBits != BluetoothCodecConfig.BITS_PER_SAMPLE_NONE && targetBits != current.bitsPerSample) {
                        val bitsSupported = matchingCodecCaps.any { (it.bitsPerSample and targetBits) != 0 }
                        if (!bitsSupported) {
                            Log.w(TAG, "Bit depth $bitDepth not supported for codec ${codecTypeName(targetCodecType)}")
                            finish(false)
                            return@post
                        }
                    }
                }

                // LDAC quality encodes in codecSpecific1 (Long)
                val ldacSpecific1: Long = if (targetCodecType == BluetoothCodecConfig.SOURCE_CODEC_TYPE_LDAC
                    && ldacQualityMode != null) {
                    when (ldacQualityMode) {
                        0 -> 0x00L  // Best Effort
                        1 -> 0x04L  // 330 kbps (Mobile)
                        2 -> 0x02L  // 660 kbps (Standard)
                        3 -> 0x01L  // 990 kbps (Maximum)
                        else -> current.codecSpecific1.toLong()
                    }
                } else if (targetCodecType == BluetoothCodecConfig.SOURCE_CODEC_TYPE_LDAC) {
                    current.codecSpecific1.toLong()
                } else {
                    0L
                }

                val newConfig = BluetoothCodecConfig.Builder()
                    .setCodecType(targetCodecType)
                    .setCodecPriority(BluetoothCodecConfig.CODEC_PRIORITY_HIGHEST)
                    .setSampleRate(targetSampleRate)
                    .setBitsPerSample(targetBits)
                    // Preserve the sink's channel mode (mono headsets, joint-stereo
                    // buds); forcing STEREO broke mono accessibility routing.
                    .setChannelMode(current.channelMode)
                    .setCodecSpecific1(ldacSpecific1)
                    .setCodecSpecific2(0)
                    .setCodecSpecific3(0)
                    .setCodecSpecific4(0)
                    .build()

                // setCodecConfigPreference is also @SystemApi — use reflection
                val setCodecPrefMethod = cachedSetCodecPrefMethod ?: run {
                    BluetoothA2dp::class.java.getDeclaredMethod(
                        "setCodecConfigPreference",
                        BluetoothDevice::class.java,
                        BluetoothCodecConfig::class.java
                    ).apply {
                        isAccessible = true
                        cachedSetCodecPrefMethod = this
                    }
                }
                setCodecPrefMethod.invoke(a2dp, device, newConfig)

                android.util.Log.d(TAG, "BT codec set: type=${codecTypeName(targetCodecType)} rate=${sampleRateHz}Hz bits=${bitDepth}")

                fun isConfigMatched(): Boolean {
                    val actualStatus = getCodecStatusMethod.invoke(a2dp, device) ?: return false
                    val actual = getCodecConfigMethod.invoke(actualStatus)
                        as? BluetoothCodecConfig ?: return false
                    if (getConnectedA2dpDevice()?.address != device.address) return false
                    if (actual.codecType != targetCodecType ||
                        actual.sampleRate != targetSampleRate ||
                        actual.bitsPerSample != targetBits ||
                        codecBitsToDepth(actual.bitsPerSample) == null
                    ) {
                        return false
                    }
                    if (targetCodecType == BluetoothCodecConfig.SOURCE_CODEC_TYPE_LDAC &&
                        ldacQualityMode != null &&
                        (actual.codecSpecific1 and 0xFFL) != (ldacSpecific1 and 0xFFL)
                    ) {
                        return false
                    }
                    return true
                }

                val deadlineMs = android.os.SystemClock.elapsedRealtime() + 3000L
                val pollRunnable = object : Runnable {
                    override fun run() {
                        if (disposed || replied.get()) return
                        val matched = try { isConfigMatched() } catch (_: Throwable) { false }
                        if (matched) {
                            try { notifyDeviceChange() } catch (e: Exception) { Log.w(TAG, "Failed to notify DAC device change", e) }
                            finish(true)
                            return
                        }
                        if (android.os.SystemClock.elapsedRealtime() >= deadlineMs) {
                            try { notifyDeviceChange() } catch (e: Exception) { Log.w(TAG, "Failed to notify DAC device change", e) }
                            finish(false)
                            return
                        }
                        if (!probeHandler.postDelayed(this, 300L)) {
                            finish(false)
                        }
                    }
                }
                if (!probeHandler.postDelayed(pollRunnable, 300L)) {
                    finish(false)
                }
            } catch (e: Throwable) {
                Log.w(TAG, "setBluetoothCodecPreference failed: ${e.message}")
                finish(false)
            }
        }
        if (!posted) finish(false)
    }


    // ── Output routing ───────────────────────────────────────────────────────

    /**
     * The AudioProductStrategy carrying USAGE_MEDIA. setPreferredDeviceForStrategy
     * takes a strategy object; the int overload this plugin used to reflect on
     * does not exist, so the call could never resolve.
     */
    private fun mediaProductStrategy(): Any? {
        cachedMediaStrategy?.let { return it }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return null
        return try {
            val cls = Class.forName("android.media.audiopolicy.AudioProductStrategy")
            val strategies = cls.getMethod("getAudioProductStrategies").invoke(null) as? List<*>
                ?: return null
            val attrs = android.media.AudioAttributes.Builder()
                .setUsage(android.media.AudioAttributes.USAGE_MEDIA)
                .setContentType(android.media.AudioAttributes.CONTENT_TYPE_MUSIC)
                .build()
            val supports = cls.getMethod(
                "supportsAudioAttributes", android.media.AudioAttributes::class.java)
            val match = strategies.firstOrNull { s ->
                s != null && (supports.invoke(s, attrs) as? Boolean) == true
            }
            cachedMediaStrategy = match
            match
        } catch (e: Throwable) {
            Log.d(TAG, "AudioProductStrategy unavailable: ${e.message}")
            null
        }
    }

    private fun findAudioManagerMethod(vararg names: String, arity: Int): java.lang.reflect.Method? =
        try {
            AudioManager::class.java.methods.firstOrNull {
                it.name in names && it.parameterTypes.size == arity
            }
        } catch (_: Throwable) { null }

    /** App-owned routing; accepted preferences and measured routes are separate. */
    private fun applyPreferredOutputDevice(deviceId: Int?): Map<String, Any?> {
        fun fail(error: String, picker: Boolean) =
            mapOf<String, Any?>("success" to false, "error" to error, "requiresSystemPicker" to picker)

        if (deviceId == null) return fail("missing_device_id", false)
        val am = audioManager ?: return fail("audio_manager_unavailable", false)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return fail("requires_android_6", false)

        val device = am.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
            .firstOrNull { it.id == deviceId } ?: return fail("device_not_found", false)

        val previous = selectedDeviceId?.let { id ->
            am.getDevices(AudioManager.GET_DEVICES_OUTPUTS).firstOrNull { it.id == id }
        }
        val applied = com.ryanheise.just_audio.PulsrOutputRouting.select(device)

        if (!applied) {
            val restored = com.ryanheise.just_audio.PulsrOutputRouting.select(previous)
            selectedDeviceId = if (restored) previous?.id else null
            preferredRouteApplied = restored && previous != null
            notifyDeviceChange()
            return fail("route_unavailable_for_current_engine", true)
        }

        selectedDeviceId = deviceId
        preferredRouteApplied = true
        notifyDeviceChange()
        return mapOf(
            "success" to true,
            "error" to null,
            "requiresSystemPicker" to false,
            "deviceId" to deviceId,
        )
    }

    private fun verifyRequestedRoute(deviceId: Int, previousId: Int?, response: Map<String, Any?>,
                                     result: MethodChannel.Result, attempt: Int, generation: Int) {
        routeHandler.postDelayed({
            if (generation != routeRequestGeneration) {
                result.success(mapOf("success" to false, "error" to "route_request_superseded",
                    "requiresSystemPicker" to false))
                return@postDelayed
            }
            val measured = com.ryanheise.just_audio.PulsrOutputRouting.snapshot()
            val isBt = audioManager?.getDevices(AudioManager.GET_DEVICES_OUTPUTS)?.any { it.id == deviceId && isBluetoothOutputType(it.type) } == true
            val maxAttempts = if (isBt) 29 else 19
            if (measured[0] == deviceId || !com.ryanheise.just_audio.PulsrOutputRouting.isPlaying()) {
                notifyDeviceChange()
                result.success(response)
            } else if (attempt < maxAttempts) {
                verifyRequestedRoute(deviceId, previousId, response, result, attempt + 1, generation)
            } else {
                val outputs = audioManager?.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
                val previous = outputs?.firstOrNull { it.id == previousId }
                val restored = com.ryanheise.just_audio.PulsrOutputRouting.select(previous)
                selectedDeviceId = if (restored) previous?.id else null
                preferredRouteApplied = restored && previous != null
                notifyDeviceChange()
                val targetStillAvailable = outputs?.any { it.id == deviceId } == true
                result.success(mapOf("success" to false, "error" to "route_not_applied",
                    "requiresSystemPicker" to targetStillAvailable))
            }
        }, 200)
    }

    private fun clearPreferredMediaDevice() {
        com.ryanheise.just_audio.PulsrOutputRouting.select(null)
        selectedDeviceId = null
        preferredRouteApplied = false
    }

    /**
     * Hand the user the system output panel — the sanctioned way for an
     * unprivileged app to move the media route. resolveActivity is unreliable
     * from API 30 on (package visibility filtering), so candidates are simply
     * attempted in order.
     */
    private fun openSystemOutputSwitcher(): Boolean {
        val candidates = buildList {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) add(ACTION_MEDIA_OUTPUT)
            add(android.provider.Settings.ACTION_SOUND_SETTINGS)
        }
        for (action in candidates) {
            try {
                context.startActivity(Intent(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                return true
            } catch (e: Exception) {
                // ActivityNotFoundException / SecurityException — try the next one
                Log.d(TAG, "Failed to launch candidate settings intent", e)
            }
        }
        Log.w(TAG, "No system output switcher available")
        return false
    }

    /** Measured app-stream device. Connection and preference are not route confirmation.
     *  When playback is paused/stopped, the last AudioTrack's routedId may still point
     *  at the built-in speaker after a Bluetooth headset connects, so fall back to the
     *  platform route hint instead of reporting the stale paused route.
     */
    private fun pickActiveOutputDevice(devices: Array<AudioDeviceInfo>): AudioDeviceInfo? {
        if (!com.ryanheise.just_audio.PulsrOutputRouting.isPlaying()) return null
        val routedId = com.ryanheise.just_audio.PulsrOutputRouting.snapshot()[0]
        return devices.firstOrNull { it.id == routedId }
    }

    /**
     * Ask the platform which device it would use for media before an AudioTrack
     * exists. This is a route prediction, not a measured stream, so callers must
     * not treat it as proof that audio is flowing.
     */
    @Suppress("DEPRECATION")
    private fun pickPlatformRouteHint(devices: Array<AudioDeviceInfo>): AudioDeviceInfo? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            try {
                val routed = audioManager?.getAudioDevicesForAttributes(mediaAttributes)
                routed?.firstOrNull()?.let { hint ->
                    devices.firstOrNull {
                        it.type == hint.type && (hint.address.isNullOrEmpty() || it.address == hint.address)
                    } ?: devices.firstOrNull { it.type == hint.type }
                }?.let { return it }
            } catch (e: Throwable) {
                Log.w(TAG, "Failed to resolve fallback DAC routing", e)
            }
        }
        try {
            if (audioManager?.isBluetoothA2dpOn == true) {
                devices.firstOrNull { it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP }
                    ?.let { return it }
            }
            if (audioManager?.isWiredHeadsetOn == true) {
                devices.firstOrNull { isWiredOutputType(it.type) }?.let { return it }
            }
        } catch (e: Throwable) {
            Log.w(TAG, "Failed to query preferred mixer attributes", e)
        }
        for (predicate in ROUTE_PRIORITY) {
            devices.firstOrNull { predicate(it.type) }?.let { return it }
        }
        return devices.firstOrNull()
    }

    /**
     * Current route for display and control decisions. Measured wins; an
     * accepted app request comes next; then the platform's pre-playback hint.
     * Anything still unknown stays unknown instead of becoming "USB because a
     * DAC is plugged in".
     */
    private fun resolveCurrentRouteDevice(devices: Array<AudioDeviceInfo>): AudioDeviceInfo? {
        pickActiveOutputDevice(devices)?.let { return it }
        if (preferredRouteApplied) {
            selectedDeviceId?.let { id ->
                devices.firstOrNull { it.id == id }?.let { return it }
            }
        }
        return pickPlatformRouteHint(devices)
    }

    /**
     * Pick the USB sink exclusive mode should target. The active route wins,
     * then the app-selected device, then the first USB output as a capability
     * target only — never as a claim about the current route.
     */
    private fun pickUsbOutputDevice(devices: Array<AudioDeviceInfo>): AudioDeviceInfo? {
        val active = pickActiveOutputDevice(devices)
        if (active != null && isUsbOutputType(active.type)) return active
        selectedDeviceId?.let { id ->
            devices.firstOrNull { it.id == id && isUsbOutputType(it.type) }
                ?.let { return it }
        }
        return devices.firstOrNull { isUsbOutputType(it.type) }
    }

    /**
     * Exclusive (bit-perfect) output exists only through AudioMixerAttributes,
     * added in API 34 and exposed for USB sinks only. There is no wired
     * equivalent, so nothing else can honestly claim support.
     */
    private fun isBitPerfectSupportedOnPlatform(): Boolean {
        if (audioManager == null) return false
        val usb = pickUsbOutputDevice(audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS))
            ?: return false
        if (Build.VERSION.SDK_INT < 34) {
            return UsbExclusivePlugin.directStreamingSupported || UsbExclusivePlugin.directStreamingActive
        }
        return try {
            val attrs = audioManager.getSupportedMixerAttributes(usb)
            if (attrs.isEmpty()) {
                UsbExclusivePlugin.directStreamingSupported || UsbExclusivePlugin.directStreamingActive
            } else {
                attrs.any { it.mixerBehavior == 1 }
            }
        } catch (_: Throwable) {
            UsbExclusivePlugin.directStreamingSupported || UsbExclusivePlugin.directStreamingActive
        }
    }

    private fun encodingTag(encoding: Int): String? = when (encoding) {
        AudioFormat.ENCODING_PCM_16BIT -> "16"
        AudioFormat.ENCODING_PCM_24BIT_PACKED -> "24"
        AudioFormat.ENCODING_PCM_32BIT -> "32"
        AudioFormat.ENCODING_PCM_FLOAT -> "float"
        else -> null
    }

    private fun isDirectSupportedForDevice(device: AudioDeviceInfo?): Boolean {
        if (device == null) return false
        // Bluetooth is never bit-perfect (transcoded), LE Audio included
        if (isBluetoothOutputType(device.type)) return false
        // Check encodings for direct-capable formats
        val hasDirectEncoding = device.encodings.contains(AudioFormat.ENCODING_PCM_FLOAT) ||
            device.encodings.contains(AudioFormat.ENCODING_PCM_24BIT_PACKED) ||
            device.encodings.contains(AudioFormat.ENCODING_PCM_32BIT)
        val hasHiResRate = device.sampleRates.any { it >= 88200 }
        // API 33+ exposes per-attribute direct AudioProfile list from AudioPolicy.
        if (Build.VERSION.SDK_INT >= 33 && audioManager != null) {
            try {
                val profiles = audioManager.getDirectProfilesForAttributes(mediaAttributes)
                if (profiles.any { p ->
                        p.format == AudioFormat.ENCODING_PCM_FLOAT ||
                            p.format == AudioFormat.ENCODING_PCM_24BIT_PACKED ||
                            p.format == AudioFormat.ENCODING_PCM_32BIT ||
                            p.sampleRates.any { it >= 88200 }
                    }
                ) {
                    return true
                }
            } catch (e: Throwable) {
                Log.w(TAG, "Failed to read device sample rates", e)
            }
        }
        // API 29+ can query direct playback across the device's advertised encodings, rates, and channel masks.
        if (Build.VERSION.SDK_INT >= 29) {
            try {
                val attr = android.media.AudioAttributes.Builder()
                    .setUsage(android.media.AudioAttributes.USAGE_MEDIA)
                    .setContentType(android.media.AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
                val directEncodings = listOf(
                    AudioFormat.ENCODING_PCM_FLOAT,
                    AudioFormat.ENCODING_PCM_32BIT,
                    AudioFormat.ENCODING_PCM_24BIT_PACKED,
                )
                val deviceEncs = device.encodings.filter { it in directEncodings }
                val encodingsToProbe = if (deviceEncs.isNotEmpty()) deviceEncs else directEncodings
                val deviceRates = device.sampleRates.filter { it >= 44100 }.sortedDescending().take(6)
                val ratesToProbe = if (deviceRates.isNotEmpty()) deviceRates else listOf(192000, 96000, 48000)
                val channelMask = device.channelMasks.firstOrNull { it != 0 } ?: AudioFormat.CHANNEL_OUT_STEREO
                for (enc in encodingsToProbe) {
                    for (rate in ratesToProbe) {
                        val fmt = AudioFormat.Builder()
                            .setEncoding(enc)
                            .setSampleRate(rate)
                            .setChannelMask(channelMask)
                            .build()
                        if (AudioTrack.isDirectPlaybackSupported(fmt, attr)) return true
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "Failed to inspect connected USB audio device", e)
            }
        }
        return hasDirectEncoding || hasHiResRate
    }

    private fun getMixerBehaviorCached(attr: Any): Int? {
        return try {
            var m = cachedMixerBehaviorMethod
            if (m == null || m.declaringClass != attr.javaClass) {
                m = attr.javaClass.getMethod("getMixerBehavior")
                cachedMixerBehaviorMethod = m
            }
            m.invoke(attr) as? Int
        } catch (_: Throwable) { null }
    }

    private fun mixerAttrFormat(attr: Any): AudioFormat? = try {
        attr.javaClass.getMethod("getFormat").invoke(attr) as? AudioFormat
    } catch (_: Throwable) { null }

    private fun encodingBitDepth(encoding: Int): Int = when (encoding) {
        AudioFormat.ENCODING_PCM_FLOAT, AudioFormat.ENCODING_PCM_32BIT -> 32
        AudioFormat.ENCODING_PCM_24BIT_PACKED -> 24
        AudioFormat.ENCODING_PCM_16BIT -> 16
        else -> 0
    }

    /**
     * Pick the exclusive mixer configuration to hand the platform. Honours the
     * rate/depth the user asked for when the DAC offers it, so the sample-rate
     * picker is not decoration on the one path where it can be obeyed. Callers
     * may pass `targetRate`/`targetDepth` to negotiate against a format other
     * than the persisted user target (the live decoder format, for example).
     */
    private fun selectMixerAttributes(
        supported: List<*>,
        strictTargetFormat: Boolean = false,
        targetRate: Int = targetSampleRate,
        targetDepth: Int = targetBitDepth,
    ): Any? {
        val exclusive = supported.filterNotNull().filter { getMixerBehaviorCached(it) == 1 }
        val pool = exclusive
        if (pool.isEmpty()) return null
        if (targetRate > 0 || targetDepth > 0) {
            val match = pool.firstOrNull { attr ->
                val fmt = mixerAttrFormat(attr) ?: return@firstOrNull false
                (targetRate <= 0 || fmt.sampleRate == targetRate) &&
                    (targetDepth <= 0 ||
                        (encodingBitDepth(fmt.encoding) >= targetDepth &&
                            (fmt.encoding != AudioFormat.ENCODING_PCM_FLOAT || targetDepth <= 24)))
            }
            if (match != null) {
                lastBitPerfectReason = null
                return match
            }
            lastBitPerfectReason = "target_format_unavailable"
            if (strictTargetFormat) return null
        }
        return pool.maxByOrNull { attr ->
            val fmt = mixerAttrFormat(attr)
            if (fmt == null) 0L else fmt.sampleRate.toLong() * 100 + encodingBitDepth(fmt.encoding)
        }
    }

    private fun applyBitPerfectMode(enabled: Boolean): Boolean {
        lastBitPerfectReason = null
        if (audioManager == null) {
            lastBitPerfectReason = "audio_manager_unavailable"
            return false
        }
        val devices = audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        val route = resolveCurrentRouteDevice(devices)
        val usbDevice = route?.takeIf { isUsbOutputType(it.type) }
        val trackedUsb = bitPerfectUsbDeviceId?.let { id ->
            devices.firstOrNull { it.id == id }
        }

        if (!enabled) {
            val clearTarget = trackedUsb ?: usbDevice
            val wasFallbackRoute = directRouteFallbackActive
            val confirmed = clearMixerOwnership(clear = {
                if (!mixerAttributesApplied) true
                else if (clearTarget == null || Build.VERSION.SDK_INT < 34) false
                else {
                    val clearM = cachedClearMixerMethod ?: AudioManager::class.java.getMethod(
                        "clearPreferredMixerAttributes", AudioAttributes::class.java,
                        AudioDeviceInfo::class.java).also { cachedClearMixerMethod = it }
                    clearM.invoke(audioManager, mediaAttributes, clearTarget)
                }
            }, release = {
                mixerAttributesApplied = false
                bitPerfectRequested = false
                directRouteFallbackActive = false
                bitPerfectUsbDeviceId = null
                targetSampleRate = 0
                targetBitDepth = 0
            })
            if (confirmed && wasFallbackRoute && selectedDeviceId == null) {
                selectPreferredOutputRouteOnMain(null)
            }
            if (!confirmed) lastBitPerfectReason = "clear_mixer_attributes_failed"
            return confirmed
        }

        // Only the active route may be made exclusive. A DAC that is merely
        // attached must not steal the route from Bluetooth or the speaker.
        if (usbDevice == null) {
            directRouteFallbackActive = false
            lastBitPerfectReason =
                if (isBluetoothActive(devices)) "bluetooth_transcoded" else "exclusive_requires_usb_dac"
            return false
        }

        // With no explicit user target, aim the mixer at the format the decoder
        // is actually producing instead of whichever rate the DAC advertises as
        // its highest. Include configured-but-paused streams because
        // applyBitPerfectPolicyMuted pauses playback before calling here.
        val effectiveTargetRate: Int
        val effectiveTargetDepth: Int
        if (targetSampleRate == 0 && targetBitDepth == 0) {
            val liveFormat = com.ryanheise.just_audio.PulsrOutputRouting.decodedPcmSnapshotIncludingPaused()
            effectiveTargetRate = liveFormat[1].coerceAtLeast(0)
            effectiveTargetDepth = encodingBitDepth(liveFormat[0])
        } else {
            effectiveTargetRate = targetSampleRate
            effectiveTargetDepth = targetBitDepth
        }

        if (Build.VERSION.SDK_INT >= 34) {
            try {
                var getSupported = cachedGetSupportedMixerMethod
                if (getSupported == null) {
                    getSupported = AudioManager::class.java.getMethod("getSupportedMixerAttributes", AudioDeviceInfo::class.java)
                    cachedGetSupportedMixerMethod = getSupported
                }
                val supportedAttributes = getSupported.invoke(audioManager, usbDevice) as? List<*> ?: emptyList<Any>()
                if (supportedAttributes.isNotEmpty()) {
                    val selectedAttr = selectMixerAttributes(
                        supportedAttributes,
                        strictTargetFormat = (targetSampleRate > 0 || targetBitDepth > 0),
                        targetRate = effectiveTargetRate,
                        targetDepth = effectiveTargetDepth,
                    )
                    if (selectedAttr != null) {
                        if (mixerAttributesApplied && bitPerfectUsbDeviceId == usbDevice.id) {
                            val currentAttr = try {
                                var getM = cachedGetMixerMethod
                                if (getM == null) {
                                    getM = AudioManager::class.java.getMethod(
                                        "getPreferredMixerAttributes",
                                        AudioAttributes::class.java,
                                        AudioDeviceInfo::class.java,
                                    )
                                    cachedGetMixerMethod = getM
                                }
                                getM.invoke(audioManager, mediaAttributes, usbDevice)
                            } catch (_: Throwable) {
                                null
                            }
                            if (currentAttr != null && getMixerBehaviorCached(currentAttr) == 1) {
                                val curFmt = mixerAttrFormat(currentAttr)
                                val selFmt = mixerAttrFormat(selectedAttr)
                                if (curFmt != null && selFmt != null &&
                                    curFmt.sampleRate == selFmt.sampleRate &&
                                    curFmt.encoding == selFmt.encoding &&
                                    curFmt.channelMask == selFmt.channelMask
                                ) {
                                    bitPerfectRequested = true
                                    directRouteFallbackActive = false
                                    resyncSystemMusicVolumeToHal()
                                    return true
                                }
                            }
                        }
                        val mixerAttrClass = Class.forName("android.media.AudioMixerAttributes")
                        var setM = cachedSetMixerMethod
                        if (setM == null) {
                            setM = AudioManager::class.java.getMethod(
                                "setPreferredMixerAttributes",
                                AudioAttributes::class.java,
                                AudioDeviceInfo::class.java,
                                mixerAttrClass
                            )
                            cachedSetMixerMethod = setM
                        }
                        val ok = (setM.invoke(audioManager, mediaAttributes, usbDevice, selectedAttr) as? Boolean) ?: false
                        if (ok) {
                            mixerAttributesApplied = true
                            bitPerfectRequested = true
                            directRouteFallbackActive = false
                            bitPerfectUsbDeviceId = usbDevice.id
                            resyncSystemMusicVolumeToHal()
                            return true
                        }
                    }
                }
            } catch (e: Throwable) {
                Log.w(TAG, "AudioMixerAttributes negotiation fallback: ${e.message}")
            }
        }

        // Direct route fallback for USB DAC when AudioMixerAttributes negotiation is unavailable:
        // Route to USB device via PulsrOutputRouting, but DO NOT claim bitPerfectRequested.
        selectPreferredOutputRouteOnMain(usbDevice)
        mixerAttributesApplied = false
        bitPerfectRequested = false
        directRouteFallbackActive = true
        bitPerfectUsbDeviceId = usbDevice.id
        lastBitPerfectReason = "mixer_attributes_unavailable_fallback_route_only"
        // Reporting success here was the bug: callers read `true` as "the DAC is
        // now exclusive" and never fell through to Pulsr's own UAC2 sink, which
        // is the only path that actually delivers bit-perfect when the platform
        // withholds exclusive mixer attributes. The result was a session that
        // bypassed the DSP for a bit-perfect claim that was never real. The pin
        // above is still worth keeping, so it stays — but the answer is no.
        return false
    }

    /**
     * The attached USB device the current route names, as a [UsbDevice]. Mirrors
     * the selection [probeUsbDac] performs (route-aware, never "first audio
     * device") but returns the device itself so the DSD probe can read its raw
     * configuration descriptor. Null when nothing is attached or selectable.
     */
    private fun resyncSystemMusicVolumeToHal() {
        val am = audioManager ?: return
        try {
            val cur = am.getStreamVolume(AudioManager.STREAM_MUSIC)
            val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
            if (cur in 0..max && max > 0) {
                am.setStreamVolume(AudioManager.STREAM_MUSIC, cur, 0)
            }
        } catch (e: Throwable) {
            Log.w(TAG, "Failed to parse USB descriptor field", e)
        }
    }

    private fun selectUsbDacDevice(): UsbDevice? {
        return try {
            val attached = usbManager?.deviceList?.values?.toList().orEmpty()
            if (attached.isEmpty()) return null
            val summaries = attached.map { device ->
                val ifaces = (0 until device.interfaceCount).map { index ->
                    val iface = device.getInterface(index)
                    UsbAudioControlParser.InterfaceSignature(
                        iface.interfaceClass,
                        iface.interfaceSubclass,
                        iface.interfaceProtocol,
                    )
                }
                UsbAudioControlParser.UsbDeviceSummary(
                    id = device.deviceId,
                    vendorId = device.vendorId,
                    productId = device.productId,
                    manufacturerName = device.manufacturerName,
                    productName = device.productName,
                    interfaces = ifaces,
                )
            }
            val routeUsb = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                try {
                    audioManager?.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
                        ?.let { pickUsbOutputDevice(it) }
                } catch (_: Throwable) {
                    null
                }
            } else {
                null
            }
            val routeAddress = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                routeUsb?.address
            } else {
                null
            }
            val preferred = UsbAudioControlParser.selectPreferredAudioDevice(
                devices = summaries,
                routeProductName = routeUsb?.productName?.toString(),
                routeAddress = routeAddress,
            ) ?: return null
            attached.firstOrNull { it.deviceId == preferred.id }
        } catch (_: Throwable) {
            null
        }
    }

    /**
     * Reads the connected DAC's raw configuration descriptor and asks the native
     * parser for provable DSD_U32 alternate settings. Never throws: no device, no
     * permission, an unreadable or empty descriptor blob, a missing plugin or a
     * JNI failure all answer [emptyDsdProbe], so DoP stays the answer.
     *
     * Cached per (deviceId, descriptor hash); attach/detach drops it. A negative
     * observed while the exclusive sink owns the device is not cached: opening a
     * second usbfs handle can fail for that reason alone.
     */
    private fun probeNativeDsd(): DsdProbeResult {
        val device = selectUsbDacDevice() ?: return emptyDsdProbe
        if (usbManager?.hasPermission(device) != true) return emptyDsdProbe
        synchronized(dsdProbeLock) {
            if (dsdProbeDeviceId == device.deviceId) {
                dsdProbeResult?.let { return it }
            }
        }
        val conn = try { usbManager?.openDevice(device) } catch (_: Throwable) { null }
            ?: return emptyDsdProbe
        try {
            val blob = try { conn.rawDescriptors } catch (_: Throwable) { null }
            if (blob == null || blob.isEmpty()) return emptyDsdProbe
            val hash = blob.contentHashCode()
            synchronized(dsdProbeLock) {
                if (dsdProbeDeviceId == device.deviceId && dsdProbeDescriptorHash == hash) {
                    dsdProbeResult?.let { return it }
                }
            }
            val tuples = try {
                UsbExclusivePlugin.probeDsdAltSettings(blob)
            } catch (_: Throwable) {
                null
            }
            val result = if (tuples.isNullOrEmpty()) {
                emptyDsdProbe
            } else {
                DsdProbeResult(
                    nativeDsd = true,
                    rates = tuples.map { it.dsdRate }.distinct().sorted(),
                    firstAltSetting = tuples.first().flattened,
                    altSettings = tuples.map { it.flattened },
                )
            }
            if (result.nativeDsd || !UsbExclusivePlugin.directStreamingActive) {
                synchronized(dsdProbeLock) {
                    dsdProbeDeviceId = device.deviceId
                    dsdProbeDescriptorHash = hash
                    dsdProbeResult = result
                }
            }
            return result
        } finally {
            try { conn.close() } catch (e: Throwable) { Log.d(TAG, "Failed to close USB device connection", e) }
        }
    }

    /** Phase 4: enumerate USB audio devices and report the advertised UAC
     * version + label (diagnostics only - never claims native-DSD support). */
    private fun probeUsbDac(): Pair<Int, String?> {
        return try {
            val attached = usbManager?.deviceList?.values?.toList().orEmpty()
            if (attached.isEmpty()) return Pair(UsbDacDiagnostics.UAC_NONE, null)

            val summaries = attached.map { device ->
                val ifaces = (0 until device.interfaceCount).map { idx ->
                    val iface = device.getInterface(idx)
                    UsbAudioControlParser.InterfaceSignature(
                        iface.interfaceClass,
                        iface.interfaceSubclass,
                        iface.interfaceProtocol,
                    )
                }
                UsbAudioControlParser.UsbDeviceSummary(
                    id = device.deviceId,
                    vendorId = device.vendorId,
                    productId = device.productId,
                    manufacturerName = device.manufacturerName,
                    productName = device.productName,
                    interfaces = ifaces,
                )
            }
            val routeUsb = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                try {
                    audioManager?.getDevices(AudioManager.GET_DEVICES_OUTPUTS)?.let { pickUsbOutputDevice(it) }
                } catch (_: Throwable) {
                    null
                }
            } else {
                null
            }
            val routeAddress = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                routeUsb?.address
            } else {
                null
            }
            val preferredSummary = UsbAudioControlParser.selectPreferredAudioDevice(
                devices = summaries,
                routeProductName = routeUsb?.productName?.toString(),
                routeAddress = routeAddress,
            ) ?: return Pair(UsbDacDiagnostics.UAC_NONE, null)

            val usbAudioDevice = attached.firstOrNull { it.deviceId == preferredSummary.id }
                ?: return Pair(UsbDacDiagnostics.UAC_NONE, null)
            val label = listOfNotNull(usbAudioDevice.manufacturerName, usbAudioDevice.productName)
                .joinToString(" ").trim().ifEmpty { null }
            val interfacePairs = preferredSummary.interfaces
                .filter {
                    UsbAudioControlParser.isAudioControlInterface(
                        it.interfaceClass,
                        it.interfaceSubclass,
                        it.interfaceProtocol,
                    )
                }
                .map { Pair(it.interfaceSubclass, it.interfaceProtocol) }
            val uac = try {
                UsbDacDiagnostics.uacVersionFromUsbInterfaces(interfacePairs)
            } catch (_: Throwable) {
                UsbDacDiagnostics.UAC_NONE
            }
            Pair(uac, label)
        } catch (_: Throwable) {
            Pair(UsbDacDiagnostics.UAC_NONE, null)
        }
    }

    /** Phase 4: per-format direct-playback capability probe (API 29+). */
    private fun probeDirectFormats(): List<Map<String, Any?>> {
        return UsbDacDiagnostics.directFormatsFor { tag, rate ->
            if (Build.VERSION.SDK_INT < 29) {
                null
            } else {
                try {
                    val encoding = when (tag) {
                        "float" -> AudioFormat.ENCODING_PCM_FLOAT
                        "24" -> AudioFormat.ENCODING_PCM_24BIT_PACKED
                        "32" -> AudioFormat.ENCODING_PCM_32BIT
                        else -> return@directFormatsFor null
                    }
                    val fmt = AudioFormat.Builder().setEncoding(encoding)
                        .setSampleRate(rate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO).build()
                    val attr = android.media.AudioAttributes.Builder()
                        .setUsage(android.media.AudioAttributes.USAGE_MEDIA)
                        .setContentType(android.media.AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                    AudioTrack.isDirectPlaybackSupported(fmt, attr)
                } catch (_: Throwable) {
                    null
                }
            }
        }
    }

    /** Every capability false: no DAC, no permission, or an unusable probe. */
    private fun dopCapabilitiesUnavailable(): Map<String, Any?> = mapOf(
        "dsd64" to false,
        "dsd128" to false,
        "dsd256" to false,
        "dsd512" to false,
        "dop" to false,
        "nativeDac" to false,
        "nativeDsd" to false,
        "nativeDsdRates" to emptyList<Int>(),
        "nativeDsdAltSetting" to null,
        "isUac2" to false,
        "dopVerified" to false,
    )

    /**
     * T4: DoP (DSD over PCM) capability probe.
     *
     * Android exposes no "native DSD" flag, so this is deliberately
     * conservative: with no connected USB DAC (TYPE_USB_DEVICE / TYPE_USB_HEADSET)
     * every flag is false and playback stays on the PCM path. With a USB DAC
     * present, DoP is reported possible (UAC2 devices commonly accept it) and
     * the per-rate flags additionally require the DAC to advertise the carrier
     * PCM rate DoP needs — DSD64 → 176.4 kHz, DSD128 → 352.8 kHz, DSD256 →
     * 705.6 kHz. Carrier rates are never fabricated.
     */
    private fun getDopCapabilities(): Map<String, Any?> {
        val usbDac = try {
            audioManager
                ?.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
                ?.let { pickUsbOutputDevice(it) }
        } catch (_: Exception) {
            null
        }
        if (usbDac == null) {
            invalidateDsdProbeCache()
            return dopCapabilitiesUnavailable()
        }

        val (uac, _) = probeUsbDac()
        val isUac2 = (uac == UsbDacDiagnostics.UAC2 || uac == UsbDacDiagnostics.UAC3)
        val rates = usbDac.sampleRates.toSet()
        val hasDsd64Carrier = rates.contains(176400)
        val hasDsd128Carrier = rates.contains(352800)
        val hasDsd256Carrier = rates.contains(705600)
        // DSD512 is decoded to 768 kHz PCM natively; there is no standard
        // 1411.2 kHz DoP carrier, so this flag describes the PCM output path.
        val hasDsd512Pcm = rates.contains(768000)
        val hasAnyDopCarrier = hasDsd64Carrier || hasDsd128Carrier || hasDsd256Carrier
        // Advertised carriers and UAC version are heuristics, not a measured
        // DAC DoP lock. Ignore legacy persisted heuristic 'verified' flags.
        val dopVerified = false
        // Native DSD is a descriptor fact, not a heuristic: the probe answers
        // false when the DAC, the permission, the descriptors or the native
        // library are missing, and DoP stays exactly as it is above.
        val native = try { probeNativeDsd() } catch (_: Throwable) { emptyDsdProbe }

        return mapOf(
            "dsd64" to hasDsd64Carrier,
            "dsd128" to hasDsd128Carrier,
            "dsd256" to hasDsd256Carrier,
            "dsd512" to hasDsd512Pcm,
            // DoP requires a UAC2+ DAC or an explicit 176.4/352.8/705.6 kHz carrier rate.
            "dop" to (isUac2 || hasAnyDopCarrier),
            "nativeDac" to true,
            // Proved by the native descriptor parser (probeNativeDsd), never by
            // an Android flag: there is no standard raw-DSD flag on USB audio.
            "nativeDsd" to native.nativeDsd,
            "nativeDsdRates" to native.rates,
            "nativeDsdAltSetting" to native.firstAltSetting,
            "nativeDsdAltSettings" to native.altSettings,
            "isUac2" to isUac2,
            "dopVerified" to dopVerified,
        )
    }

    // ── Tap SRC quality (Contract E) ────────────────────────────────────────
    //
    // The tap-SRC quality knob lives on the audio_effects channel next to the
    // engine it configures (AudioEffectsPlugin). It was never a DAC capability,
    // and answering it here produced a second, always-false answer.

    private fun verifyDopLockInternal(): Map<String, Any?> {
        val usbDac = try {
            audioManager?.getDevices(AudioManager.GET_DEVICES_OUTPUTS)?.let {
                pickUsbOutputDevice(it)
            }
        } catch (_: Exception) { null }
        if (usbDac == null) {
            return mapOf("success" to false, "reason" to "no_usb_dac", "dopVerified" to false)
        }
        val (uac, _) = probeUsbDac()
        val isUac2 = (uac == UsbDacDiagnostics.UAC2 || uac == UsbDacDiagnostics.UAC3)
        val rates = usbDac.sampleRates.toSet()
        val hasCarrier = rates.contains(176400) || rates.contains(352800) || rates.contains(705600)
        return mapOf(
            "success" to false,
            "dopVerified" to false,
            "carrierAdvertised" to (isUac2 && hasCarrier),
            "reason" to "dop_lock_not_measured",
            "isUac2" to isUac2,
            "hasCarrier" to hasCarrier,
            "deviceName" to (usbDac.productName ?: "USB DAC"),
        )
    }

    private fun getAudioOutputDetails(forceRefresh: Boolean = false): Map<String, Any?> {
        val now = System.currentTimeMillis()
        val cached = cachedOutputDetails
        if (!forceRefresh && cached != null && (now - outputDetailsCacheTimestamp < OUTPUT_DETAILS_CACHE_TTL_MS)) {
            return cached
        }
        val details = buildAudioOutputDetails()
        cachedOutputDetails = details
        outputDetailsCacheTimestamp = now
        return details
    }

    private fun buildAudioOutputDetails(): Map<String, Any?> {
        val result = mutableMapOf<String, Any?>()
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || audioManager == null) {
            result["deviceName"] = "Output route unverified"
            result["isUsbDac"] = false
            result["sampleRate"] = 0
            result["bitDepth"] = 0
            result["sinkSampleRate"] = 0
            result["sinkPcmEncoding"] = 0
            result["sinkBitDepth"] = 0
            result["decodedPcmEncoding"] = 0
            result["integerBypassActive"] = false
            result["halStagesActive"] = 0
            // No route probe ran, so no vendor/OEM chain was observed.
            result["systemEffectsCompromised"] = false
            result["floatCarrierDecodesSource"] = false
            result["bitPerfectRequested"] =
                bitPerfectRequested || UsbExclusivePlugin.directStreamingActive
            result["isBitPerfectActive"] = false
            result["isBitPerfectSupported"] = false
            result["supportedSampleRates"] = emptyList<Int>()
            result["usbAudioClass"] = UsbDacDiagnostics.UAC_NONE
            result["usbDacLabel"] = null
            result["directFormats"] = emptyList<Map<String, Any?>>()
            return result
        }

        val devices = audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        val usbDevice = pickUsbOutputDevice(devices)
        val activeDevice = pickActiveOutputDevice(devices)
        val routeDevice = resolveCurrentRouteDevice(devices)
        val routeUsbDevice = routeDevice?.takeIf { isUsbOutputType(it.type) }
        val mixerTarget = routeUsbDevice ?: usbDevice
        // Check Direct USB ownership BEFORE resolving isUsb/activeType: while
        // UsbExclusivePlugin owns the isochronous interface, snd-usb-audio is
        // intentionally detached so AudioManager.GET_DEVICES_OUTPUTS temporarily
        // drops TYPE_USB_DEVICE. Reporting "Phone Speaker" there made
        // SettingsCubit think the DAC was unplugged and tear down Bit-Perfect
        // 200 ms after startup! Only an active Bluetooth route overrides it.
        val directStream = UsbExclusivePlugin.confirmedDirectStream()
        val routeIsBluetooth = routeDevice != null && isBluetoothOutputType(routeDevice.type)
        val activeDirectStream = if (!routeIsBluetooth) directStream else null
        val directOwnsUsb = activeDirectStream != null

        val isUsb = routeUsbDevice != null || directOwnsUsb
        val deviceName = when {
            routeUsbDevice != null -> getCleanDeviceName(routeUsbDevice)
            activeDirectStream != null -> {
                val n = activeDirectStream.deviceName.trim()
                when {
                    n.isEmpty() -> "USB Audio DAC"
                    n.contains("(USB DAC)", ignoreCase = true) -> n
                    else -> "$n (USB DAC)"
                }
            }
            routeDevice != null -> getCleanDeviceName(routeDevice)
            else -> "Output route unverified"
        }

        val sampleRates = routeDevice?.sampleRates?.toList()?.filter { it > 0 } ?: emptyList()

        var isDirectSupported = false
        var isOffloadSupported = false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && routeDevice != null) {
            for (encoding in routeDevice.encodings) {
                when (encoding) {
                    AudioFormat.ENCODING_PCM_FLOAT -> isDirectSupported = true
                    AudioFormat.ENCODING_PCM_24BIT_PACKED -> isDirectSupported = true
                    AudioFormat.ENCODING_PCM_32BIT -> isDirectSupported = true
                }
            }
            // Offload supported on Q+ if not Bluetooth (classic or LE)
            isOffloadSupported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                !isBluetoothOutputType(routeDevice.type)
            // More precise direct check
            isDirectSupported = isDirectSupportedForDevice(routeDevice) || isDirectSupported
        }

        var isBitPerfectActive = false
        // The one format we can actually read back: the mixer attributes the
        // platform accepted for an exclusive USB stream.
        var activeMixerRate = 0
        var activeMixerEncoding = 0
        if (Build.VERSION.SDK_INT >= 34 && isUsb && mixerTarget != null) {
            try {
                var getM = cachedGetMixerMethod
                if (getM == null) {
                    getM = AudioManager::class.java.getMethod("getPreferredMixerAttributes", AudioAttributes::class.java, AudioDeviceInfo::class.java)
                    cachedGetMixerMethod = getM
                }
                val currentAttr = getM.invoke(audioManager, mediaAttributes, mixerTarget)
                if (currentAttr != null) {
                    val behavior = getMixerBehaviorCached(currentAttr)
                    if (behavior == 1) {
                        isBitPerfectActive = true
                        val fmt = mixerAttrFormat(currentAttr)
                        if (fmt != null) {
                            activeMixerRate = fmt.sampleRate
                            activeMixerEncoding = fmt.encoding
                        }
                    }
                }
            } catch (e: Throwable) {
                Log.w(TAG, "Failed to update HiRes DAC stream state", e)
            }
        }

        val nativeSampleRate = getNativeSampleRate()
        val nativeFrames = getNativeFramesPerBuffer()

        val currentDevice = activeDevice ?: routeDevice
        val availableList = mutableListOf<Map<String, Any?>>()
        for (device in devices) {
            val dRates = device.sampleRates.toList().filter { it > 0 }
            var dBitDepth = 0
            val dEncodings = mutableListOf<String>()
            for (encoding in device.encodings) {
                encodingTag(encoding)?.let { tag ->
                    if (!dEncodings.contains(tag)) dEncodings.add(tag)
                }
                when (encoding) {
                    AudioFormat.ENCODING_PCM_16BIT -> dBitDepth = maxOf(dBitDepth, 16)
                    AudioFormat.ENCODING_PCM_FLOAT -> dBitDepth = maxOf(dBitDepth, 32)
                    AudioFormat.ENCODING_PCM_24BIT_PACKED -> dBitDepth = maxOf(dBitDepth, 24)
                    AudioFormat.ENCODING_PCM_32BIT -> dBitDepth = maxOf(dBitDepth, 32)
                }
            }
            val dChannelCounts = device.channelCounts.toList().filter { it > 0 }
            val dChannelMasks = device.channelMasks.toList().filter { it != 0 }
            availableList.add(mapOf(
                "id" to device.id,
                "name" to getCleanDeviceName(device),
                "type" to device.type,
                "typeName" to getDeviceTypeName(device.type),
                "isCurrent" to (currentDevice != null && device.id == currentDevice.id),
                "isPreferred" to (preferredRouteApplied && device.id == selectedDeviceId),
                "sampleRates" to dRates,
                "maxBitDepth" to dBitDepth,
                "supportedEncodings" to dEncodings,
                "channelCounts" to dChannelCounts,
                "channelMasks" to dChannelMasks,
            ))
        }

        val isBluetooth = routeIsBluetooth
        val activeType = when {
            directOwnsUsb -> "usb"
            routeDevice == null -> "unknown"
            isUsbOutputType(routeDevice.type) -> "usb"
            isWiredOutputType(routeDevice.type) -> "wired"
            isBleOutputType(routeDevice.type) -> "ble"
            isBluetoothOutputType(routeDevice.type) -> "bluetooth"
            routeDevice.type == AudioDeviceInfo.TYPE_HEARING_AID -> "hearing_aid"
            routeDevice.type == AudioDeviceInfo.TYPE_HDMI ||
                routeDevice.type == AudioDeviceInfo.TYPE_HDMI_ARC ||
                routeDevice.type == AudioDeviceInfo.TYPE_HDMI_EARC -> "hdmi"
            else -> "builtin"
        }
        // Exclusive output only exists through AudioMixerAttributes (API 34), and
        // the platform only exposes it for USB. Wired hi-res capability is
        // reported separately as isDirectSupported rather than dressed up as
        // bit-perfect, which nothing on the wired path actually configures.
        //
        // Second honest path: Pulsr's own UAC2 isochronous sink (UsbExclusivePlugin)
        // writes the PCM directly to the DAC while muting the HAL. It is the only
        // bit-perfect route on DACs/OS builds that do not advertise
        // MIXER_BEHAVIOR_BIT_PERFECT, so it counts as supported/active too.
        val finalIsBitPerfectSupported = isUsb && !isBluetooth &&
            (Build.VERSION.SDK_INT >= 34 || UsbExclusivePlugin.directStreamingSupported || UsbExclusivePlugin.directStreamingActive)
        val stream = com.ryanheise.just_audio.PulsrOutputRouting.snapshot()
        val decoded = com.ryanheise.just_audio.PulsrOutputRouting.decodedPcmSnapshot()
        val decodedDepth = encodingBitDepth(decoded[0])
        val sinkDepth = encodingBitDepth(stream[2])
        // A float32 sink carries a 16/24-bit decoder grid exactly, so the
        // mixer comparison must use the decoded depth rather than the
        // 32-bit float container. AAudio reports its own measured format;
        // the Media3 probe is stale there and must not be substituted.
        val floatCarriesDecoded = !com.ryanheise.just_audio.PulsrOutputRouting.hasAaudioSink() &&
            stream[2] == AudioFormat.ENCODING_PCM_FLOAT &&
            decodedDepth in 16..24
        val reportedDepth = if (floatCarriesDecoded) decodedDepth else sinkDepth
        // A sink narrower than the decoder grid means the platform is truncating
        // samples, so the mixer cannot be bit-perfect no matter what the accepted
        // attributes claim. decodedDepth is 0 when no decoder format is known,
        // which leaves this comparison inert.
        val mixerActive = isUsb && !isBluetooth && isBitPerfectActive &&
            stream[1] > 0 && sinkDepth > 0 && sinkDepth >= decodedDepth &&
            (activeMixerRate == 0 || stream[1] == activeMixerRate) &&
            (activeMixerEncoding == 0 ||
                (stream[2] == activeMixerEncoding && sinkDepth >= reportedDepth) ||
                // A float sink still carries the decoded 16/24-bit grid exactly
                // (floatCarriesDecoded), and a deeper integer mixer attribute
                // carries it exactly too. Comparing the mixer depth against the
                // reported source depth is what the platform fact means here;
                // requiring the sink encoding to equal the mixer encoding made a
                // mid-track float carrier read as mixer-inactive and left the
                // chip at ARMING instead of its true unverified state.
                (activeMixerEncoding != AudioFormat.ENCODING_PCM_FLOAT &&
                    encodingBitDepth(activeMixerEncoding) >= reportedDepth))
        // Confirmed only when the sink itself is alive AND still owns the
        // endpoint it opened: a boolean alone could outlive a device unplug.
        val directActive = isUsb && !isBluetooth && directStream != null
        val finalIsBitPerfectActive = isUsb && !isBluetooth && (mixerActive || directActive)
        val failureReason = when {
            finalIsBitPerfectActive -> null
            isBluetooth -> "bluetooth_transcoded"
            directRouteFallbackActive -> "mixer_attributes_unavailable_fallback_route_only"
            lastBitPerfectReason != null -> lastBitPerfectReason
            !isUsb -> "exclusive_requires_usb_dac"
            usbDevice == null -> "exclusive_requires_usb_dac"
            Build.VERSION.SDK_INT < 34 -> "requires_android_14_for_usb"
            !finalIsBitPerfectSupported -> "no_supported_mixer_attributes"
            else -> null
        }

        result["deviceName"] = deviceName
        result["isUsbDac"] = isUsb
        result["isDirectRouteFallback"] = directRouteFallbackActive
        // Actual output format. When Pulsr owns the isochronous endpoint the
        // DAC truly receives the confirmed stream format; otherwise the only
        // readable truth is the mixer attributes/AHAL rate the platform opened.
        result["sampleRate"] = directStream?.sampleRate ?: stream[1]
        // Compatibility property: Android's primary-output hint, never a
        // route-specific measurement. Consumers must use live sampleRate.
        result["nativeSampleRate"] = nativeSampleRate
        result["nativeSampleRateMeasured"] = false
        result["nativeFramesPerBuffer"] = nativeFrames
        result["bitDepth"] = directStream?.bitDepth ?: reportedDepth
        // Truth fields. "bitDepth" above stays the display value (a float sink
        // carrying a 16/24-bit decoder grid is collapsed to the source depth), so
        // consumers that verify the chain use these instead. sinkBitDepth is the
        // container depth the sink really opened, never collapsed, 0 if unknown.
        result["sinkSampleRate"] = stream[1]
        result["sinkPcmEncoding"] = stream[2]
        result["sinkBitDepth"] = sinkDepth
        // Decoded-input and bypass truth, attributed by the routing snapshot to
        // the same sink as elements 0..2 above: [3] is the decoded PCM encoding,
        // [4] the integer bit-perfect bypass that stream actually took. 0/false
        // here means unverified, not bit-perfect.
        result["decodedPcmEncoding"] = stream[3]
        result["integerBypassActive"] = stream[4] != 0
        // Published by AudioEffectsPlugin from the live effect objects; this is
        // the only channel AudioOutputInfo reads, so it must be here.
        result["halStagesActive"] = AudioEffectsPlugin.liveHalStagesActive
        // Same channel for the vendor/OEM chain: true means a bypass was
        // requested and the system could not prove it bypassed.
        result["systemEffectsCompromised"] =
            AudioEffectsPlugin.liveSystemEffectsCompromised
        result["floatCarrierDecodesSource"] = floatCarriesDecoded
        result["bitPerfectRequested"] =
            bitPerfectRequested || UsbExclusivePlugin.directStreamingActive
        result["outputChannels"] = directStream?.channels ?: 0
        result["pcmEncoding"] = stream[2]
        result["decodedBitDepth"] = decodedDepth
        result["decodedSampleRate"] = decoded[1]
        result["decodedChannelCount"] = decoded[2]
        // decodedPcmEncoding is published with the sink truth fields above, read
        // from the same routing snapshot that attributes it to this stream.
        result["isBitPerfectActive"] = finalIsBitPerfectActive
        result["isBitPerfectSupported"] = finalIsBitPerfectSupported
        result["isDirectSupported"] = isDirectSupported
        result["isOffloadSupported"] = isOffloadSupported
        val hasBluetoothConnect = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            context.checkSelfPermission(android.Manifest.permission.BLUETOOTH_CONNECT) ==
                android.content.pm.PackageManager.PERMISSION_GRANTED
        result["canConfigureBluetooth"] = codecControlAvailable && isBluetooth && hasBluetoothConnect
        result["isBluetooth"] = isBluetooth
        result["activeDeviceType"] = activeType
        // Phase 4: USB Audio Class + direct-format diagnostics
        val (usbAudioClass, usbDacLabel) = probeUsbDac()
        result["usbAudioClass"] = usbAudioClass
        result["usbDacLabel"] = usbDacLabel
        result["directFormats"] = getCachedDirectFormats(routeDevice?.id ?: -1)
        result["supportedSampleRates"] = sampleRates
        result["supportedEncodings"] = routeDevice?.encodings
            ?.toList()
            ?.mapNotNull { encodingTag(it) }
            ?.distinct()
            ?: emptyList<String>()
        result["supportedChannelCounts"] = routeDevice?.channelCounts
            ?.toList()?.filter { it > 0 } ?: emptyList<Int>()
        result["supportedChannelMasks"] = routeDevice?.channelMasks
            ?.toList()?.filter { it != 0 } ?: emptyList<Int>()
        result["availableDevices"] = availableList
        result["targetSampleRate"] = targetSampleRate
        result["targetBitDepth"] = targetBitDepth
        result["bitPerfectFailureReason"] = failureReason

        // Bluetooth codec info — included whenever any A2DP device is detected
        // (not just when BT is the active output path, so the section shows even
        //  while audio routes via phone speaker with earbuds paired/connected).
        // LE Audio uses system-managed LC3, so A2DP setter controls do not apply,
        // though we still report active LE sample rate/bit depth when routed.
        val a2dpAnyPresent = devices.any { it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP }
        val bleAnyPresent = devices.any { isBleOutputType(it.type) }
        val routeIsLeAudio = routeDevice != null && isBleOutputType(routeDevice.type)
        result["isLeAudio"] = routeIsLeAudio
        result["bleAudioPresent"] = bleAnyPresent
        if (a2dpAnyPresent && isBluetooth) {
            val btCodec = try { getBluetoothCodecInfo() } catch (_: Exception) { emptyMap<String, Any?>() }
            result["btCodecName"] = btCodec["codecName"]
            result["btSampleRateHz"] = btCodec["sampleRateHz"]
            result["btBitDepth"] = btCodec["bitDepth"]
            result["btLdacQualityMode"] = btCodec["ldacQualityMode"]
            result["btEstimatedBitrateKbps"] = btCodec["estimatedBitrateKbps"]
            result["btCodecConnected"] = btCodec["connected"] as? Boolean ?: false
            result["btA2dpPresent"] = btCodec["a2dpPresent"] as? Boolean ?: true
            result["btReason"] = btCodec["reason"] as? String
            result["btSelectableCodecs"] = btCodec["selectableCodecs"] ?: emptyList<String>()
            result["btSupportedCodecs"] = btCodec["supportedCodecs"] ?: emptyList<String>()
            result["btSelectableSampleRates"] = btCodec["selectableSampleRates"] ?: emptyList<Int>()
            result["btSelectableBitDepths"] = btCodec["selectableBitDepths"] ?: emptyList<Int>()
        } else {
            val leSampleRate = if (routeIsLeAudio) {
                stream[1].takeIf { it > 0 } ?: routeDevice?.sampleRates?.firstOrNull { it > 0 }
            } else null
            val leBitDepth = if (routeIsLeAudio) {
                reportedDepth.takeIf { it > 0 }
            } else null
            result["btCodecName"] = if (bleAnyPresent) "LC3" else null
            result["btSampleRateHz"] = leSampleRate
            result["btBitDepth"] = leBitDepth
            result["btLdacQualityMode"] = null
            result["btEstimatedBitrateKbps"] = null
            result["btCodecConnected"] = routeIsLeAudio
            result["btA2dpPresent"] = false
            result["btReason"] = if (bleAnyPresent) "le_audio_not_configurable" else "no_device_connected"
            result["btSelectableCodecs"] = emptyList<String>()
            result["btSupportedCodecs"] = emptyList<String>()
            result["btSelectableSampleRates"] = emptyList<Int>()
            result["btSelectableBitDepths"] = emptyList<Int>()
        }

        return result
    }

    /** True when the media route lands on a Bluetooth sink — classic or LE. */
    private fun isBluetoothActive(devices: Array<AudioDeviceInfo>): Boolean {
        val route = resolveCurrentRouteDevice(devices) ?: return false
        return isBluetoothOutputType(route.type)
    }

    private fun getCleanDeviceName(device: AudioDeviceInfo): String {
        var prodName = device.productName.toString().trim()
        val isGenericModel = prodName.isBlank() ||
            prodName.startsWith("sdk_") ||
            prodName.contains("emulator", ignoreCase = true) ||
            prodName.equals("generic", ignoreCase = true) ||
            prodName.equals(Build.PRODUCT, ignoreCase = true) ||
            prodName.equals(Build.MODEL, ignoreCase = true) ||
            prodName.equals(Build.DEVICE, ignoreCase = true)

        if (isGenericModel) {
            val fallback = when {
                !Build.MODEL.isNullOrBlank() && !Build.MODEL.contains("generic", ignoreCase = true) && !Build.MODEL.startsWith("sdk_") -> Build.MODEL
                !Build.PRODUCT.isNullOrBlank() && !Build.PRODUCT.contains("generic", ignoreCase = true) && !Build.PRODUCT.startsWith("sdk_") -> Build.PRODUCT
                !Build.HARDWARE.isNullOrBlank() && !Build.HARDWARE.contains("generic", ignoreCase = true) -> Build.HARDWARE
                else -> null
            }
            if (fallback != null) {
                prodName = fallback
            }
        }

        val effectiveGeneric = prodName.isBlank() ||
            prodName.startsWith("sdk_") ||
            prodName.contains("emulator", ignoreCase = true) ||
            prodName.equals("generic", ignoreCase = true)

        return when {
            device.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "Phone Speaker"
            device.type == AudioDeviceInfo.TYPE_BUILTIN_EARPIECE -> "Phone Earpiece"
            device.type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> "Wired Headphones"
            device.type == AudioDeviceInfo.TYPE_WIRED_HEADSET -> "Wired Headset"
            isBleOutputType(device.type) ->
                if (!effectiveGeneric) prodName else "LE Audio Device"
            device.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                device.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO ->
                if (!effectiveGeneric) prodName else "Bluetooth Audio"
            device.type == AudioDeviceInfo.TYPE_HEARING_AID ->
                if (!effectiveGeneric) prodName else "Hearing Aid"
            isUsbOutputType(device.type) ->
                if (!effectiveGeneric) "$prodName (USB DAC)" else "USB Audio DAC"
            device.type == AudioDeviceInfo.TYPE_LINE_ANALOG ||
                device.type == AudioDeviceInfo.TYPE_AUX_LINE -> "Line Output (Aux)"
            device.type == AudioDeviceInfo.TYPE_LINE_DIGITAL -> "Digital Line Out"
            device.type == AudioDeviceInfo.TYPE_HDMI ||
                device.type == AudioDeviceInfo.TYPE_HDMI_ARC ||
                device.type == AudioDeviceInfo.TYPE_HDMI_EARC -> "HDMI Output"
            else -> if (!effectiveGeneric) prodName else getDeviceTypeName(device.type)
        }
    }

    private fun getNativeSampleRate(): Int {
        if (audioManager == null) return 48000
        val nativeRate = audioManager.getProperty(AudioManager.PROPERTY_OUTPUT_SAMPLE_RATE)
        return nativeRate?.toIntOrNull() ?: 48000
    }

    private fun getNativeFramesPerBuffer(): Int {
        if (audioManager == null) return 192
        val frames = audioManager.getProperty(AudioManager.PROPERTY_OUTPUT_FRAMES_PER_BUFFER)
        return frames?.toIntOrNull() ?: 192
    }

    private fun getDeviceTypeName(type: Int): String {
        if (isBleOutputType(type)) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                type == AudioDeviceInfo.TYPE_BLE_BROADCAST) return "LE Audio Broadcast"
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                type == AudioDeviceInfo.TYPE_BLE_SPEAKER) return "LE Audio Speaker"
            return "LE Audio Headset"
        }
        return when (type) {
            AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "Built-in Speaker"
            AudioDeviceInfo.TYPE_BUILTIN_EARPIECE -> "Phone Earpiece"
            AudioDeviceInfo.TYPE_WIRED_HEADSET -> "Wired Headset"
            AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> "Wired Headphones"
            AudioDeviceInfo.TYPE_BLUETOOTH_A2DP -> "Bluetooth (A2DP)"
            AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> "Bluetooth (SCO)"
            AudioDeviceInfo.TYPE_HEARING_AID -> "Hearing Aid"
            AudioDeviceInfo.TYPE_USB_DEVICE -> "USB Audio Device"
            AudioDeviceInfo.TYPE_USB_HEADSET -> "USB Headset"
            AudioDeviceInfo.TYPE_USB_ACCESSORY -> "USB Accessory"
            AudioDeviceInfo.TYPE_DOCK -> "Audio Dock"
            AudioDeviceInfo.TYPE_HDMI -> "HDMI Output"
            AudioDeviceInfo.TYPE_HDMI_ARC -> "HDMI (ARC)"
            AudioDeviceInfo.TYPE_HDMI_EARC -> "HDMI (eARC)"
            AudioDeviceInfo.TYPE_LINE_ANALOG -> "Line Out"
            AudioDeviceInfo.TYPE_LINE_DIGITAL -> "Digital Line Out"
            AudioDeviceInfo.TYPE_AUX_LINE -> "AUX Line"
            else -> "Audio Output"
        }
    }
}
