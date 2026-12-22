package com.pulsr.music

import android.content.Context
import android.content.pm.PackageManager
import android.media.audiofx.Visualizer
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import kotlin.math.hypot
import android.util.Log

class VisualizerPlugin : FlutterPlugin, MethodCallHandler, EventChannel.StreamHandler {
    private lateinit var methodChannel: MethodChannel
    private lateinit var eventChannel: EventChannel
    private var visualizer: Visualizer? = null
    @Volatile private var eventSink: EventChannel.EventSink? = null
    private var appContext: Context? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile
    private var fftExecutor: java.util.concurrent.ExecutorService = newExecutor()
    private val executorLock = Any()
    private val fftInFlight = java.util.concurrent.atomic.AtomicBoolean(false)

    companion object {
        const val METHOD_CHANNEL = "com.pulsr.music/visualizer"
        const val EVENT_CHANNEL = "com.pulsr.music/visualizer_stream"

        private fun newExecutor(): java.util.concurrent.ExecutorService =
            java.util.concurrent.Executors.newSingleThreadExecutor { r ->
                Thread(r, "PulsrVisualizerFFT").apply { isDaemon = true }
            }

        fun registerWith(flutterEngine: FlutterEngine, context: Context? = null): VisualizerPlugin {
            val plugin = VisualizerPlugin()
            plugin.appContext = context?.applicationContext
            plugin.ensureFftExecutor()
            plugin.methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            plugin.methodChannel.setMethodCallHandler(plugin)

            plugin.eventChannel = EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            plugin.eventChannel.setStreamHandler(plugin)
            return plugin
        }
    }

    private fun ensureFftExecutor(): java.util.concurrent.ExecutorService {
        val current = fftExecutor
        if (!current.isShutdown) return current
        synchronized(executorLock) {
            if (fftExecutor.isShutdown) {
                fftExecutor = newExecutor()
            }
            return fftExecutor
        }
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext
        ensureFftExecutor()
        methodChannel = MethodChannel(binding.binaryMessenger, METHOD_CHANNEL)
        methodChannel.setMethodCallHandler(this)

        eventChannel = EventChannel(binding.binaryMessenger, EVENT_CHANNEL)
        eventChannel.setStreamHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        cleanup()
    }

    fun cleanup() {
        stopVisualizer()
        eventSink = null
        appContext = null
        if (::methodChannel.isInitialized) {
            methodChannel.setMethodCallHandler(null)
        }
        if (::eventChannel.isInitialized) {
            eventChannel.setStreamHandler(null)
        }
        val currentExecutor = fftExecutor
        currentExecutor.shutdown()
        try {
            if (!currentExecutor.awaitTermination(500, java.util.concurrent.TimeUnit.MILLISECONDS)) {
                currentExecutor.shutdownNow()
            }
        } catch (_: InterruptedException) {
            currentExecutor.shutdownNow()
        }
        fftInFlight.set(false)
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "start", "setAudioSessionId" -> {
                val audioSessionId = call.argument<Int>("audioSessionId") ?: 0
                val success = startVisualizer(audioSessionId)
                result.success(success)
            }
            "stop", "releaseVisualizer" -> {
                stopVisualizer(clearSession = true)
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private var currentSessionId: Int = 0

    private fun startVisualizer(audioSessionId: Int): Boolean {
        // Session 0 is the global mixer pseudo-session: attaching a Visualizer
        // to it either throws or captures unrelated audio.
        if (audioSessionId <= 0) {
            stopVisualizer(clearSession = true)
            return false
        }
        val ctx = appContext
        if (ctx != null && ctx.checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        stopVisualizer()
        return try {
            val vis = Visualizer(audioSessionId)
            val captureSizeRange = Visualizer.getCaptureSizeRange()
            if (captureSizeRange != null && captureSizeRange.size >= 2) {
                try {
                    vis.captureSize = captureSizeRange[1] // Use max capture size
                } catch (_: Exception) {
                    try {
                        vis.captureSize = captureSizeRange[0]
                    } catch (e: Exception) {
                        Log.w("VisualizerPlugin", "failed to set minimum captureSize", e)
                    }
                }
            }
            vis.setDataCaptureListener(object : Visualizer.OnDataCaptureListener {
                override fun onWaveFormDataCapture(
                    visualizer: Visualizer?,
                    waveform: ByteArray?,
                    samplingRate: Int
                ) {}

                override fun onFftDataCapture(
                    visualizer: Visualizer?,
                    fft: ByteArray?,
                    samplingRate: Int
                ) {
                    if (fft == null || fft.size < 4 || eventSink == null) return
                    dispatchFftFrame(fft)
                }
            }, Visualizer.getMaxCaptureRate() / 2, false, true)

            vis.enabled = true
            visualizer = vis
            currentSessionId = audioSessionId
            true
        } catch (e: Throwable) {
            android.util.Log.w("VisualizerPlugin", "Hardware visualizer unavailable for session $audioSessionId: ${e.message}")
            false
        }
    }

    internal fun dispatchFftFrame(fft: ByteArray): Boolean {
        if (fft.size < 4 || eventSink == null) return false
        if (!fftInFlight.compareAndSet(false, true)) return false
        val fftCopy = fft.copyOf()
        try {
            ensureFftExecutor().execute {
                try {
                    val bandValues = processFftData(fftCopy)
                    val normalizedList = bandValues.toList()
                    mainHandler.post {
                        try {
                            eventSink?.success(normalizedList)
                        } catch (e: Throwable) {
                            Log.d("VisualizerPlugin", "eventSink.success failed", e)
                        }
                    }
                } catch (e: Exception) {
                    android.util.Log.w("VisualizerPlugin", "FFT processing failed: ${e.message}")
                } finally {
                    fftInFlight.set(false)
                }
            }
            return true
        } catch (_: java.util.concurrent.RejectedExecutionException) {
            // Plugin is shutting down; drop this frame and release the gate.
            fftInFlight.set(false)
            return false
        } catch (_: Throwable) {
            fftInFlight.set(false)
            return false
        }
    }

    private var cachedRawMagnitudes = DoubleArray(512)
    private val cachedBandValues = DoubleArray(32)

    private fun processFftData(fft: ByteArray): DoubleArray {
        val n = fft.size
        val rawBins = n / 2
        if (cachedRawMagnitudes.size < rawBins) {
            cachedRawMagnitudes = DoubleArray(rawBins)
        }
        val rawMagnitudes = cachedRawMagnitudes
        rawMagnitudes[0] = kotlin.math.abs(fft[0].toInt()).toDouble()

        for (i in 1 until rawBins) {
            val real = fft[2 * i].toDouble()
            val imag = fft[2 * i + 1].toDouble()
            rawMagnitudes[i] = hypot(real, imag)
        }

        // Map raw FFT bins to 32 logarithmic perceptual frequency bands
        val numBands = 32
        val bandValues = cachedBandValues
        for (b in 0 until numBands) {
            val bFraction = b.toDouble() / numBands
            val nextFraction = (b + 1).toDouble() / numBands
            val startFraction = bFraction * bFraction
            val endFraction = nextFraction * nextFraction
            val startBin = (startFraction * (rawBins - 1)).toInt().coerceIn(0, rawBins - 1)
            val endBin = (endFraction * rawBins).toInt().coerceIn(startBin + 1, rawBins)

            var sum = 0.0
            var count = 0
            for (bin in startBin until endBin) {
                sum += rawMagnitudes[bin]
                count++
            }
            val avg = if (count > 0) sum / count else 0.0

            // High-frequency pre-emphasis tilt (+dB slope for higher bands)
            val tiltMultiplier = 1.0 + (b.toDouble() / numBands) * 1.8
            val scaled = (avg * tiltMultiplier) / 72.0
            bandValues[b] = scaled.coerceIn(0.0, 1.0)
        }
        return bandValues
    }

    private fun stopVisualizer(clearSession: Boolean = false) {
        try {
            visualizer?.enabled = false
            visualizer?.release()
        } catch (e: Exception) {
            Log.d("VisualizerPlugin", "visualizer disable/release failed", e)
        } finally {
            visualizer = null
            if (clearSession) {
                currentSessionId = 0
            }
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        if (visualizer == null && currentSessionId > 0) {
            startVisualizer(currentSessionId)
        }
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
        stopVisualizer()
    }
}
