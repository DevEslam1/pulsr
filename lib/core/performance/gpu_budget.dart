// lib/core/performance/gpu_budget.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../constants/channels.dart';

/// Hardware/runtime visual fidelity tier used to keep 60/120fps across both
/// budget devices and flagships without sacrificing visual polish.
enum PerformanceTier {
  /// Full visual fidelity: settled live backdrop blur, rich shadows, shaders.
  high,

  /// Mid-range / mild-jank tier: frosted gradient surfaces instead of live
  /// [BackdropFilter], lighter shadows, preserves all animations and layout.
  balanced,

  /// Low-RAM / budget GPU tier: solid/frosted surfaces, no heavy shadows or
  /// ambient shader passes, equivalent to GPU saver mode.
  low,
}

/// Global GPU-budget & auto-tiering controller.
///
/// Preserves full backward compatibility with [enabled] / [isEnabled] /
/// [isGpuSaverActive] / [setEnabled], while adding automatic hardware-tier
/// detection ([detectHardwareTier]) and a lightweight one-shot frame-timing
/// watchdog ([installAdaptiveJankMonitor]).
class GpuBudget {
  static const MethodChannel _channel =
      MethodChannel(PulsrChannels.devicePerformance);

  /// User or auto-low-tier GPU saver flag (persisted by SettingsCubit).
  static final ValueNotifier<bool> enabled = ValueNotifier<bool>(false);

  /// Active visual fidelity tier. Defaults to [PerformanceTier.high].
  static final ValueNotifier<PerformanceTier> tier =
      ValueNotifier<PerformanceTier>(PerformanceTier.high);

  static bool _jankMonitorInstalled = false;
  static int _sampledFrames = 0;
  static int _jankyRasterFrames = 0;
  static const int _sampleWindowFrames = 90;
  static const int _jankRasterThresholdMs = 18;
  static const double _jankRatioTrigger = 0.22;

  /// When true, power/GPU-saving budget mode is active: expensive blurs,
  /// shaders, and continuous re-renders fall back to solid/cheap surfaces.
  static bool get isEnabled =>
      enabled.value || tier.value == PerformanceTier.low;

  /// Semantic alias for [isEnabled].
  static bool get isGpuSaverActive => isEnabled;

  /// True only on [PerformanceTier.high] when GPU saver is off.
  /// Balanced/low devices automatically use frosted gradient surfaces instead
  /// of real-time [BackdropFilter] passes.
  static bool get shouldUseLiveBlur =>
      !enabled.value && tier.value == PerformanceTier.high;

  /// True when wide multi-layer [BoxShadow] passes are safe for frame budget.
  static bool get shouldUseHeavyShadows =>
      !enabled.value && tier.value != PerformanceTier.low;

  /// True when decorative ambient shaders/particles may run at full rate.
  static bool get shouldAnimateAmbientDecor =>
      !enabled.value && tier.value == PerformanceTier.high;

  static void setEnabled(bool v) {
    if (enabled.value != v) enabled.value = v;
  }

  static void setTier(PerformanceTier next) {
    if (tier.value != next) tier.value = next;
  }

  /// Queries native Android hardware metrics (isLowRamDevice, total RAM, cores)
  /// once at startup. Safe no-op on non-Android platforms and in unit tests.
  static Future<void> detectHardwareTier() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final raw = await _channel
          .invokeMethod<Map<Object?, Object?>>('getDeviceTier')
          .timeout(const Duration(milliseconds: 800));
      if (raw == null) return;
      final recommended = raw['recommendedTier'] as String?;
      switch (recommended) {
        case 'low':
          setTier(PerformanceTier.low);
          break;
        case 'balanced':
          setTier(PerformanceTier.balanced);
          break;
        case 'high':
          setTier(PerformanceTier.high);
          break;
      }
    } catch (_) {
      // MissingPluginException in tests or unsupported hosts: keep current tier.
    }
  }

  /// Observes the first [_sampleWindowFrames] rendered frames and automatically
  /// steps down one [PerformanceTier] if raster jank exceeds 22%, then detaches
  /// so there is zero ongoing overhead.
  static void installAdaptiveJankMonitor() {
    if (_jankMonitorInstalled || kIsWeb) return;
    _jankMonitorInstalled = true;
    _sampledFrames = 0;
    _jankyRasterFrames = 0;

    void onTimings(List<FrameTiming> timings) {
      if (tier.value == PerformanceTier.low || enabled.value) {
        SchedulerBinding.instance.removeTimingsCallback(onTimings);
        return;
      }
      for (final frame in timings) {
        _sampledFrames++;
        if (frame.rasterDuration.inMilliseconds > _jankRasterThresholdMs) {
          _jankyRasterFrames++;
        }
      }
      if (_sampledFrames >= _sampleWindowFrames) {
        final jankRatio = _jankyRasterFrames / _sampledFrames;
        if (jankRatio >= _jankRatioTrigger) {
          if (tier.value == PerformanceTier.high) {
            setTier(PerformanceTier.balanced);
          } else if (tier.value == PerformanceTier.balanced) {
            setTier(PerformanceTier.low);
          }
        }
        SchedulerBinding.instance.removeTimingsCallback(onTimings);
      }
    }

    try {
      SchedulerBinding.instance.addTimingsCallback(onTimings);
    } catch (_) {
      _jankMonitorInstalled = false;
    }
  }

  @visibleForTesting
  static void resetForTesting() {
    enabled.value = false;
    tier.value = PerformanceTier.high;
    _jankMonitorInstalled = false;
    _sampledFrames = 0;
    _jankyRasterFrames = 0;
  }
}
