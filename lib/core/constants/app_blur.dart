// lib/core/constants/app_blur.dart
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../performance/gpu_budget.dart';

/// {@category DesignSystem}
/// Canonical blur sigma tokens and GPU/accessibility gating for glass surfaces.
///
/// Every `BackdropFilter` or `ImageFilter.blur` in Pulsr must resolve its sigma
/// and eligibility through [AppBlur] so that:
/// 1. GPU Saver ([GpuBudget.isGpuSaverActive]) disables expensive blur passes.
/// 2. High Contrast — both the OS flag and Pulsr's own accessibility mode,
///    which `main.dart` mirrors into `MediaQuery.highContrast` — falls back to
///    solid, high-contrast surfaces for maximum legibility.
/// 3. Blur radius is strictly capped at [maxSigma] to bound per-frame raster cost.
abstract class AppBlur {
  AppBlur._();

  /// 0.0 — solid surface (no blur).
  static const double none = 0.0;

  /// 8.0 — subtle blur for compact floating chips and badges.
  static const double chip = 8.0;

  /// 12.0 — standard glass container blur.
  static const double standard = 12.0;

  /// 10.0 — floating bottom navigation pill blur.
  static const double nav = 10.0;

  /// 16.0 — modal dialog glass blur.
  static const double dialog = 16.0;

  /// 18.0 — hard ceiling on BackdropFilter sigma to prevent GPU frame spikes.
  static const double maxSigma = 18.0;

  /// 18.0 — bottom sheet preset. Declared at the ceiling (not above it) so the
  /// token a designer reads is the sigma the GPU actually rasterises.
  static const double sheet = maxSigma;

  /// 18.0 — floating dock preset, also at the ceiling for the same reason.
  static const double dock = maxSigma;

  /// Minimum surface alpha used when blur is disabled or High Contrast is active
  /// so text over arbitrary artwork maintains WCAG AA (>= 4.5:1) contrast.
  static const double solidFallbackMinAlpha = 0.94;

  /// Global user-preference override: when true, all [BackdropFilter] and
  /// [ImageFilter.blur] passes are disabled app-wide.
  static final ValueNotifier<bool> disabled = ValueNotifier<bool>(false);

  static bool get isBlurDisabled => disabled.value;

  static void setDisabled(bool value) {
    if (disabled.value != value) disabled.value = value;
  }

  /// Shared listenable for widgets that render live [BackdropFilter] or glass
  /// surfaces so they react immediately when GPU saver, blur preference, or
  /// hardware performance tier changes.
  static final Listenable blurListenable = Listenable.merge([
    disabled,
    GpuBudget.enabled,
    GpuBudget.tier,
  ]);

  /// Returns `true` when backdrop/image blur is allowed for the current frame.
  static bool canBlur(BuildContext context, {bool enableBlur = true}) {
    if (!enableBlur ||
        !GpuBudget.shouldUseLiveBlur ||
        isBlurDisabled) {
      return false;
    }
    // Suspend live BackdropFilter / ImageFilter.blur passes on routes covered
    // by a modal sheet or another full-screen route (TickerMode disabled),
    // preventing multi-layer blur recompositing behind heavy sheets like EQ.
    if (!TickerMode.valuesOf(context).enabled) return false;
    // Read only the high-contrast aspect so glass surfaces are not rebuilt by
    // unrelated MediaQuery changes (keyboard insets, padding, text scale...).
    if (MediaQuery.maybeHighContrastOf(context) ?? false) return false;
    return true;
  }

  /// Clamps a desired [sigma] to `[0.0, maxSigma]`.
  static double clampSigma(double sigma) {
    if (sigma <= 0.0) return 0.0;
    return math.min(sigma, maxSigma);
  }
}
