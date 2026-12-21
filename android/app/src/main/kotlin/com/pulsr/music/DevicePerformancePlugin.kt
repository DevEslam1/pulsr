package com.pulsr.music

import android.app.ActivityManager
import android.content.Context
import android.os.Build
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Reports lightweight hardware memory/CPU signals so Flutter's [GpuBudget]
 * can auto-select a smooth rendering tier (high / balanced / low) on cold start
 * without forcing users on budget devices to hunt for Reduce Motion manually.
 */
class DevicePerformancePlugin private constructor(
    private val appContext: Context,
    private val channel: MethodChannel,
) : MethodChannel.MethodCallHandler {

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getDeviceTier" -> {
                try {
                    val am = appContext.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
                    val memInfo = ActivityManager.MemoryInfo()
                    am?.getMemoryInfo(memInfo)
                    val totalRamMb = if (memInfo.totalMem > 0L) memInfo.totalMem / (1024L * 1024L) else 0L
                    val isLowRam = am?.isLowRamDevice ?: false
                    val cpuCores = Runtime.getRuntime().availableProcessors()
                    val sdkInt = Build.VERSION.SDK_INT

                    val recommendedTier = when {
                        isLowRam || (totalRamMb in 1..3584) || cpuCores <= 4 -> "low"
                        (totalRamMb in 3585..6144) || sdkInt < Build.VERSION_CODES.R -> "balanced"
                        else -> "high"
                    }

                    result.success(
                        mapOf(
                            "isLowRam" to isLowRam,
                            "totalRamMb" to totalRamMb,
                            "cpuCores" to cpuCores,
                            "sdkInt" to sdkInt,
                            "recommendedTier" to recommendedTier,
                        )
                    )
                } catch (e: Exception) {
                    result.error("PERF_PROBE_FAILED", e.message, null)
                }
            }
            else -> result.notImplemented()
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
    }

    companion object {
        private const val CHANNEL_NAME = "com.pulsr.music/device_performance"

        fun register(engine: FlutterEngine, context: Context): DevicePerformancePlugin {
            val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL_NAME)
            return DevicePerformancePlugin(context.applicationContext, channel)
        }
    }
}
