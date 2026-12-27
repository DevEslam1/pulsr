import 'package:pulsr/core/responsive/pulsr_layout_metrics.dart';
// lib/features/player/presentation/themes/custom_theme_builder_screen.dart
import 'dart:convert';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/constants/app_radii.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/utils/l10n_extensions.dart';
import '../../../../core/widgets/pulsr_back_button.dart';
import '../../../../core/widgets/pulsr_dialog.dart';
import '../../../../core/widgets/pulsr_page_pop_scope.dart';
import '../../../../core/widgets/pulsr_toast.dart';
import '../../../settings/cubit/settings_cubit.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';
import '../../../../core/constants/app_colors.dart';
import '../../cubit/player_cubit.dart';
import '../../../settings/cubit/settings_state.dart';
import 'player_shape.dart';
import 'player_theme.dart';
import 'theme_registry.dart';
import '../../../../core/utils/error_logger.dart';

class CustomThemeBuilderScreen extends StatefulWidget {
  const CustomThemeBuilderScreen({super.key});

  @override
  State<CustomThemeBuilderScreen> createState() =>
      _CustomThemeBuilderScreenState();
}

class _CustomThemeBuilderScreenState extends State<CustomThemeBuilderScreen> {
  int _accentColor = 0xFF9B9EF5;
  double _cornerRadius = 24.0;
  bool _glowEnabled = true;
  bool _initializedFromSettings = false;
  bool _showPlayerPreview = false;
  PlayerThemeMode _selectedPreviewTheme = PlayerThemeMode.clean;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initializedFromSettings) return;
    _initializedFromSettings = true;
    try {
      final s = context.read<SettingsCubit>().state;
      _accentColor = s.customAccentColorValue;
      _cornerRadius = s.customThemeRadius;
      _glowEnabled = s.customThemeGlow;
      _selectedPreviewTheme = s.playerThemeMode;
    } catch (e, st) {
      ErrorLogger.logSwallowed(
          '_CustomThemeBuilderScreenState.didChangeDependencies', e, st);
    }
  }

  static const List<int> _paletteOptions = [
    0xFF9B9EF5, // Lavender
    0xFF00E5FF, // Cyan
    0xFFFF2A6D, // Neon Pink
    0xFF05FFA1, // Neon Green
    0xFFFFD700, // Gold
    0xFFFF6B4A, // Coral Sunset
    0xFFB388FF, // Deep Violet
  ];

  Future<void> _exportTheme() async {
    final l10n = context.l10n;
    final themeData = {
      'pulsr_theme_version': 1,
      'name': 'Custom Pulsr Theme',
      'accentColor': _accentColor,
      'cornerRadius': _cornerRadius,
      'glowEnabled': _glowEnabled,
    };
    final jsonStr = const JsonEncoder.withIndent('  ').convert(themeData);
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          text: jsonStr,
          subject: 'Pulsr Custom Theme',
        ),
      );
      if (!mounted) return;
      if (result.status == ShareResultStatus.dismissed) return;
      PulsrToast.show(context,
          message: l10n.themeExported, icon: Icons.check_circle_rounded);
    } catch (_) {
      // Report the failure honestly instead of claiming a successful export.
      if (!mounted) return;
      PulsrToast.show(context, message: l10n.themeExportFailed, isError: true);
    }
  }

  Future<void> _showImportDialog() async {
    final p = context.palette;
    final l10n = context.l10n;
    final controller = TextEditingController();

    final result = await PulsrDialogHelper.showCustomDialog<String>(
      context,
      builder: (ctx) => PulsrDialog(
        title: context.l10n.importThemeJson,
        icon: Icons.palette_rounded,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.pasteThemeJson,
              style: TextStyle(
                  color: p.textSecondary, fontSize: AppFontSize.bodySmall),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: controller,
              maxLines: 6,
              style: TextStyle(
                color: p.textPrimary,
                fontFamily: 'monospace',
                fontSize: AppFontSize.label,
              ),
              decoration: InputDecoration(
                hintText:
                    '{\n  "accentColor": 4288388853,\n  "cornerRadius": 24.0,\n  ...\n}',
                hintStyle: TextStyle(color: p.textTertiary),
                filled: true,
                fillColor: p.surfaceCard,
                border: OutlineInputBorder(
                  borderRadius: AppRadii.r12All,
                  borderSide: BorderSide(color: p.hairline),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.l10n.cancel,
                style: TextStyle(color: p.textSecondary)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: p.accent,
              foregroundColor: p.onAccent,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadii.buttonRadius,
              ),
            ),
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: Text(context.l10n.applyTheme),
          ),
        ],
      ),
    );

    // The dialog's controller is local to this call and must not leak; dispose post-frame to ensure modal exit animation finishes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        controller.dispose();
      } catch (e, st) {
        ErrorLogger.logSwallowed(
            '_CustomThemeBuilderScreenState.disposeDialogController', e, st);
      }
    });

    if (!mounted) return;

    if (result != null && result.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(result.trim()) as Map<String, dynamic>;
        final rawColor = decoded['accentColor'] as int?;
        final colorVal =
            rawColor != null && rawColor >= 0 && rawColor <= 0xFFFFFFFF
                ? (0xFF000000 | rawColor)
                : null;
        final radiusVal = (decoded['cornerRadius'] as num?)?.toDouble();
        final glowVal = decoded['glowEnabled'] as bool?;

        if (colorVal != null) {
          setState(() {
            _accentColor = colorVal;
            if (radiusVal != null && radiusVal.isFinite) {
              _cornerRadius = radiusVal.clamp(0.0, 48.0);
            }
            if (glowVal != null) _glowEnabled = glowVal;
          });
          final cubit = context.read<SettingsCubit>();
          await cubit.setCustomAccentColor(Color(colorVal));
          if (!mounted) return;
          if (radiusVal != null && radiusVal.isFinite) {
            await cubit.setCustomThemeRadius(_cornerRadius);
            if (!mounted) return;
          }
          if (glowVal != null) {
            await cubit.setCustomThemeGlow(glowVal);
            if (!mounted) return;
          }
          PulsrToast.show(context,
              message: l10n.themeApplied, icon: Icons.palette_rounded);
        } else {
          if (!mounted) return;
          PulsrToast.show(context,
              message: l10n.invalidThemeJson, isError: true);
        }
      } catch (_) {
        if (!mounted) return;
        PulsrToast.show(context,
            message: l10n.themeImportFailed, isError: true);
      }
    }
  }

  Color _readableAccent(PulsrPalette p) {
    final raw = Color(_accentColor);
    double contrast(Color fg, Color bg) {
      final l1 = fg.computeLuminance();
      final l2 = bg.computeLuminance();
      return l1 > l2 ? (l1 + 0.05) / (l2 + 0.05) : (l2 + 0.05) / (l1 + 0.05);
    }

    if (contrast(raw, p.surface) >= 4.5) return raw;
    final target = p.isDark ? Colors.white : Colors.black;
    for (var step = 0.1; step <= 0.88; step += 0.06) {
      final c = Color.lerp(raw, target, step) ?? raw;
      if (contrast(c, p.surface) >= 4.5) return c;
    }
    return p.accent;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final readableAccent = _readableAccent(p);

    return PulsrPagePopScope(
      child: Scaffold(
        backgroundColor: p.surface,
        appBar: AppBar(
          backgroundColor: p.surface,
          elevation: 0,
          leading: const PulsrBackButton(),
          title: Text(
            context.l10n.themeStudio,
            style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w700),
          ),
          actions: [
            IconButton(
              constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget),
              icon: Icon(Icons.file_upload_outlined, color: p.textSecondary),
              tooltip: context.l10n.importThemeJson,
              onPressed: _showImportDialog,
            ),
            IconButton(
              constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget),
              icon: Icon(Icons.share_rounded, color: p.textSecondary),
              tooltip: context.l10n.dspExportThemeJson,
              onPressed: _exportTheme,
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
                maxWidth: PulsrLayoutMetrics.detailDialogMaxWidth),
            child: ListView(
              padding: EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.s20,
                  AppSpacing.sm,
                  AppSpacing.s20,
                  PulsrLayoutMetrics.scrollBottom(context)),
              children: [
                // Live Theme Preview Controls & Card
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  children: [
                    Text(
                      context.l10n.livePreview,
                      style: TextStyle(
                        fontSize: AppFontSize.callout,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => setState(
                          () => _showPlayerPreview = !_showPlayerPreview),
                      icon: Icon(
                        _showPlayerPreview
                            ? Icons.view_compact_rounded
                            : Icons.play_circle_outline_rounded,
                        size: 18,
                        color: readableAccent,
                      ),
                      label: Text(
                        _showPlayerPreview
                            ? context.l10n.compactView
                            : context.l10n.nowPlaying,
                        style: TextStyle(
                          color: readableAccent,
                          fontWeight: FontWeight.w700,
                          fontSize: AppFontSize.bodySmall,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                if (_showPlayerPreview) ...[
                  SizedBox(
                    height: math.max(
                      AppSpacing.minTouchTarget,
                      MediaQuery.textScalerOf(context).scale(38.0),
                    ),
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: PlayerThemeMode.values.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(width: AppSpacing.s8),
                      itemBuilder: (context, index) {
                        final mode = PlayerThemeMode.values[index];
                        final isSelected = mode == _selectedPreviewTheme;
                        return ChoiceChip(
                          showCheckmark: false,
                          avatar: Icon(
                            _getThemeIcon(mode),
                            size: 16,
                            color:
                                isSelected ? readableAccent : p.textSecondary,
                          ),
                          label: Text(
                            _getThemeTitle(mode, context),
                            style: TextStyle(
                              fontSize: AppFontSize.caption,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color:
                                  isSelected ? readableAccent : p.textSecondary,
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: readableAccent.withValues(alpha: 0.16),
                          backgroundColor: p.surfaceCard,
                          side: BorderSide(
                            color: isSelected ? readableAccent : p.hairline,
                            width: isSelected ? 1.5 : 1.0,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.r16All,
                          ),
                          onSelected: (_) {
                            setState(() {
                              _selectedPreviewTheme = mode;
                            });
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    height: 348,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: p.bg,
                      borderRadius: AppRadii.circular(_cornerRadius),
                      border: Border.all(
                        color: Color(_accentColor).withValues(alpha: 0.4),
                        width: 1.5,
                      ),
                      boxShadow: [
                        if (_glowEnabled && !p.isCalmDensity)
                          BoxShadow(
                            color: Color(_accentColor).withValues(alpha: 0.25),
                            blurRadius: 30,
                            spreadRadius: 2,
                          ),
                      ],
                    ),
                    child: Builder(
                      builder: (ctx) {
                        try {
                          final playerCubit = ctx.read<PlayerCubit>();
                          ctx.select<PlayerCubit, int?>(
                              (c) => c.state.currentSong?.id);
                          ctx.select<PlayerCubit, bool>(
                              (c) => c.state.isPlaying);
                          final props = PlayerThemeProps(
                            state: playerCubit.state,
                            cubit: playerCubit,
                            activeColor: Color(_accentColor),
                            bgColor: p.bg,
                          );
                          return PlayerShapePreviewOverride(
                            cornerRadius: _cornerRadius,
                            ambientGlow: _glowEnabled,
                            child: ThemeRegistry.preview(
                              _selectedPreviewTheme,
                              props,
                              scale: 0.52,
                            ),
                          );
                        } catch (_) {
                          return Center(
                            child: Text(
                              context.l10n.livePreview,
                              style: TextStyle(color: p.textSecondary),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ] else
                  Container(
                    constraints: const BoxConstraints(minHeight: 220),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: p.surfaceCard,
                      borderRadius: AppRadii.circular(_cornerRadius),
                      border: Border.all(
                          color: Color(_accentColor).withValues(alpha: 0.4),
                          width: 1.5),
                      boxShadow: [
                        if (_glowEnabled && !p.isCalmDensity)
                          BoxShadow(
                            color: Color(_accentColor).withValues(alpha: 0.25),
                            blurRadius: 30,
                            spreadRadius: 2,
                          ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color:
                                    Color(_accentColor).withValues(alpha: 0.2),
                                borderRadius:
                                    AppRadii.circular(_cornerRadius / 2),
                              ),
                              child: Icon(Icons.music_note_rounded,
                                  color: Color(_accentColor), size: 32),
                            ),
                            const SizedBox(width: AppSpacing.s14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.l10n.livePreview,
                                    style: TextStyle(
                                        color: p.textPrimary,
                                        fontSize: AppFontSize.bodyLarge,
                                        fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: AppSpacing.s2),
                                  Text(
                                    context.l10n.dspPulsrAudiophileEdition,
                                    style: TextStyle(
                                        color: p.textSecondary,
                                        fontSize: AppFontSize.label),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        LinearProgressIndicator(
                          value: 0.65,
                          backgroundColor: p.hairline,
                          valueColor: AlwaysStoppedAnimation<Color>(
                              Color(_accentColor)),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.skip_previous_rounded,
                                color: p.textPrimary, size: 28),
                            const SizedBox(width: AppSpacing.lg),
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.s10),
                              decoration: BoxDecoration(
                                color: Color(_accentColor),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.play_arrow_rounded,
                                color:
                                    AppColors.textOnAccent(Color(_accentColor)),
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.lg),
                            Icon(Icons.skip_next_rounded,
                                color: p.textPrimary, size: 28),
                          ],
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.lg),

                Text(
                  context.l10n.accentPalette,
                  style: TextStyle(
                      fontSize: AppFontSize.callout,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: _paletteOptions.map((colorVal) {
                    final isSelected = _accentColor == colorVal;
                    return Semantics(
                      button: true,
                      selected: isSelected,
                      label:
                          '#${colorVal.toRadixString(16).substring(2).toUpperCase()}',
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _accentColor = colorVal);
                          context
                              .read<SettingsCubit>()
                              .setCustomAccentColor(Color(colorVal));
                        },
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Color(colorVal),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.textOnAccent(Color(colorVal))
                                  : p.hairline,
                              width: isSelected ? 3 : 1.2,
                            ),
                          ),
                          child: isSelected
                              ? Icon(
                                  Icons.check_rounded,
                                  color:
                                      AppColors.textOnAccent(Color(colorVal)),
                                  size: 22,
                                )
                              : null,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.lg),

                Text(
                  context.l10n.cornerRadiusLabel(_cornerRadius.round()),
                  style: TextStyle(
                      fontSize: AppFontSize.callout,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary),
                ),
                Slider(
                  value: _cornerRadius,
                  min: 0.0,
                  max: 48.0,
                  activeColor: Color(_accentColor),
                  onChanged: (val) => setState(() => _cornerRadius = val),
                  onChangeEnd: (val) =>
                      context.read<SettingsCubit>().setCustomThemeRadius(val),
                ),
                const SizedBox(height: AppSpacing.md),

                SwitchListTile(
                  title: Text(context.l10n.ambientGlow,
                      style: TextStyle(
                          color: p.textPrimary, fontWeight: FontWeight.w600)),
                  subtitle: Text(context.l10n.glowDesc,
                      style: TextStyle(
                          color: p.textSecondary, fontSize: AppFontSize.label)),
                  value: _glowEnabled,
                  activeThumbColor: Color(_accentColor),
                  onChanged: (val) {
                    setState(() => _glowEnabled = val);
                    context.read<SettingsCubit>().setCustomThemeGlow(val);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _getThemeTitle(PlayerThemeMode mode, BuildContext context) {
    final l10n = context.l10n;
    switch (mode) {
      case PlayerThemeMode.clean:
        return l10n.settingsThemeClean;
      case PlayerThemeMode.card:
        return l10n.settingsThemeCardGlass;
      case PlayerThemeMode.vinyl:
        return l10n.settingsThemeVinylTurntable;
      case PlayerThemeMode.cd:
        return l10n.settingsThemeCdTurntable;
      case PlayerThemeMode.cassette:
        return l10n.settingsThemeRetroCassette;
      case PlayerThemeMode.waveform:
        return l10n.settingsThemeFullBleed;
      case PlayerThemeMode.lyricsFocus:
        return l10n.settingsThemeKaraoke;
      case PlayerThemeMode.milkdrop:
        return l10n.settingsThemeMilkdrop;
    }
  }

  IconData _getThemeIcon(PlayerThemeMode mode) {
    switch (mode) {
      case PlayerThemeMode.clean:
        return Icons.crop_portrait_rounded;
      case PlayerThemeMode.card:
        return Icons.layers_rounded;
      case PlayerThemeMode.vinyl:
        return Icons.album_rounded;
      case PlayerThemeMode.cd:
        return Icons.disc_full_rounded;
      case PlayerThemeMode.cassette:
        return Icons.graphic_eq_rounded;
      case PlayerThemeMode.waveform:
        return Icons.waves_rounded;
      case PlayerThemeMode.lyricsFocus:
        return Icons.lyrics_rounded;
      case PlayerThemeMode.milkdrop:
        return Icons.blur_on_rounded;
    }
  }
}
