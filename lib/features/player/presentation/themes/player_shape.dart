// lib/features/player/presentation/themes/player_shape.dart
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/theme_personality.dart';
import '../../../settings/cubit/settings_cubit.dart';

/// Optional live-preview override used by [CustomThemeBuilderScreen] so
/// dragging the corner radius slider or toggling ambient glow updates the
/// embedded player theme preview immediately without persisting on every frame.
class PlayerShapePreviewOverride extends InheritedWidget {
  final double? cornerRadius;
  final bool? ambientGlow;

  const PlayerShapePreviewOverride({
    super.key,
    this.cornerRadius,
    this.ambientGlow,
    required super.child,
  });

  static PlayerShapePreviewOverride? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PlayerShapePreviewOverride>();

  @override
  bool updateShouldNotify(PlayerShapePreviewOverride oldWidget) =>
      cornerRadius != oldWidget.cornerRadius ||
      ambientGlow != oldWidget.ambientGlow;
}

/// Resolves the effective player corner radius by composing the active
/// Theme Personality's [PulsrThemePersonality.radiusScale] with the user's
/// corner-radius slider across all color sources (Artwork, System, Custom).
double resolveCustomRadius(BuildContext context, double fallback) {
  final previewOverride =
      PlayerShapePreviewOverride.maybeOf(context)?.cornerRadius;
  if (previewOverride != null) return previewOverride;
  final customRadius =
      context.select<SettingsCubit, double>((c) => c.state.customThemeRadius);
  final personality = context.personality;
  final userScale = (customRadius / 24.0).clamp(0.35, 1.5);
  return (fallback * personality.radiusScale * userScale).clamp(2.0, 36.0);
}

/// Whether ambient glow should be applied across all color sources, gated by
/// both the user's glow toggle and the active personality's glow multiplier.
bool resolveCustomGlow(BuildContext context) {
  final previewOverride =
      PlayerShapePreviewOverride.maybeOf(context)?.ambientGlow;
  if (previewOverride != null) return previewOverride;
  final customGlow =
      context.select<SettingsCubit, bool>((c) => c.state.customThemeGlow);
  final personality = context.personality;
  return customGlow && personality.glowMultiplier > 0.0;
}
