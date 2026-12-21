// lib/features/settings/cubit/settings_accessibility_ext.dart
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/prefs_keys.dart';
import '../../../core/performance/gpu_budget.dart';
import '../../../core/services/sound_feedback_service.dart';
import '../../../core/utils/error_logger.dart';
import '../../../core/utils/pulsr_haptics.dart';
import 'settings_cubit.dart';
import 'settings_state.dart';

/// Accessibility-related settings mutations, split out of `SettingsCubit` so
/// that file stays under the fat-file ratchet. Mirrors the existing
/// `safeEmit` + SharedPreferences persistence pattern used by the inline
/// setters.
extension SettingsAccessibilityX on SettingsCubit {
  static const String _keyReduceMotion = 'setting_reduce_motion';

  Future<void> setReduceMotion(bool value) async {
    // FIX-H07: Track dirty field during async load
    markDirty('reduceMotion');
    safeEmit(state.copyWith(reduceMotion: value));
    // Reduced motion also opts out of expensive blur/shader passes.
    GpuBudget.setEnabled(value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyReduceMotion, value);
  }

  /// Sets whether tactile haptic feedback is enabled app-wide.
  Future<void> setHapticsEnabled(bool value) async {
    markDirty('hapticsEnabled');
    safeEmit(state.copyWith(hapticsEnabled: value));
    PulsrHaptics.setEnabled(value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PrefsKeys.hapticsEnabled, value);
  }

  /// Rehydrates [GpuBudget] and [PulsrHaptics] at startup so settings respect
  /// the persisted toggle before first frame.
  static Future<void> restoreGpuBudget() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      GpuBudget.setEnabled(prefs.getBool(_keyReduceMotion) ?? false);
    } catch (e, st) {
      ErrorLogger.log('Failed to restore GPU budget preference',
          error: e, stackTrace: st, category: 'Settings');
    }
  }

  static Future<void> restoreHaptics() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      PulsrHaptics.setEnabled(prefs.getBool(PrefsKeys.hapticsEnabled) ?? true);
    } catch (e, st) {
      ErrorLogger.log('Failed to restore haptics preference',
          error: e, stackTrace: st, category: 'Settings');
    }
  }

  Future<void> setVisualDensityMode(VisualDensityMode mode) async {
    markDirty('visualDensityMode');
    safeEmit(state.copyWith(visualDensityMode: mode));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PrefsKeys.visualDensityMode, mode.name);
  }

  /// Sets whether UI sound feedback is enabled app-wide.
  Future<void> setSoundFeedbackEnabled(bool value) async {
    SoundFeedbackService.setEnabled(value);
  }

  /// Whether UI sound feedback is currently enabled.
  bool get isSoundFeedbackEnabled => SoundFeedbackService.enabled;
}
