// lib/features/settings/presentation/widgets/settings_picker_sheets.dart
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/utils/error_logger.dart';
import '../../../../core/utils/l10n_extensions.dart';
import '../../../../core/widgets/pulsr_toast.dart';
import '../../../../data/visualizer/milkdrop_preset_store.dart';
import '../../../../data/visualizer/visualizer_preset_store.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../player/cubit/player_cubit.dart';
import '../../../player/presentation/themes/player_theme.dart';
import '../../../player/presentation/themes/theme_registry.dart';
import '../../../player/presentation/widgets/audio_visualizer.dart';
import '../../cubit/settings_cubit.dart';
import '../../cubit/settings_state.dart';
import '../../../../core/widgets/pulsr_bottom_sheet.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_typography.dart';
import 'package:pulsr/core/motion/pulsr_motion.dart';

// ============================================================================
// Title formatters
// ============================================================================

String getThemeModeTitle(PlayerThemeMode mode, AppLocalizations l10n) {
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

String getVisualizerStyleTitle(VisualizerStyle style, AppLocalizations l10n) {
  switch (style) {
    case VisualizerStyle.off:
      return l10n.settingsVisualizerOff;
    case VisualizerStyle.bar:
      return l10n.settingsVisualizerBarClassic;
    case VisualizerStyle.wave:
      return l10n.settingsVisualizerWaveSmooth;
    case VisualizerStyle.circular:
      return l10n.settingsVisualizerCircular;
    case VisualizerStyle.particles:
      return l10n.settingsVisualizerParticles;
    case VisualizerStyle.terrain3D:
      return l10n.settingsVisualizerTerrain3d;
    case VisualizerStyle.albumArtReactive:
      return l10n.settingsVisualizerAlbumReactive;
    case VisualizerStyle.custom:
      return l10n.settingsVisualizerCustomJson;
    case VisualizerStyle.milkdrop:
      return l10n.settingsVisualizerMilkdrop;
  }
}

String getColorSourceTitle(ThemeColorSource source, AppLocalizations l10n) {
  switch (source) {
    case ThemeColorSource.system:
      return l10n.settingsColorSourceWallpaper;
    case ThemeColorSource.artwork:
      return l10n.settingsColorSourceArtwork;
    case ThemeColorSource.custom:
      return l10n.settingsColorSourceCustom;
  }
}

String getLanguageTitle(String code, AppLocalizations l10n) {
  switch (code) {
    case 'en':
      return 'English';
    case 'ar':
      return 'العربية (Arabic)';
    case 'es':
      return 'Español (Spanish)';
    default:
      return l10n.systemDefault;
  }
}

String getMiniPlayerSwipeTitle(
    MiniPlayerSwipeAction action, AppLocalizations l10n) {
  switch (action) {
    case MiniPlayerSwipeAction.next:
      return l10n.settingsSwipeNextTrack;
    case MiniPlayerSwipeAction.prev:
      return l10n.settingsSwipePreviousTrack;
    case MiniPlayerSwipeAction.volume:
      return l10n.settingsSwipeAdjustVolume;
    case MiniPlayerSwipeAction.none:
      return l10n.settingsSwipeDisabled;
  }
}

String getNowPlayingDoubleTapTitle(
    NowPlayingDoubleTapAction action, AppLocalizations l10n) {
  switch (action) {
    case NowPlayingDoubleTapAction.toggleFavorite:
      return l10n.settingsDoubleTapToggleFavorite;
    case NowPlayingDoubleTapAction.toggleLyrics:
      return l10n.settingsDoubleTapToggleLyrics;
    case NowPlayingDoubleTapAction.none:
      return l10n.settingsDoubleTapDisabled;
  }
}

String getNowPlayingArtworkSwipeTitle(
    NowPlayingArtworkSwipeAction action, AppLocalizations l10n) {
  switch (action) {
    case NowPlayingArtworkSwipeAction.nextPrev:
      return l10n.settingsArtworkSwipeNextPrev;
    case NowPlayingArtworkSwipeAction.none:
      return l10n.settingsArtworkSwipeDisabled;
  }
}

String getQualityTitle(YtmAudioQuality quality, AppLocalizations l10n) {
  switch (quality) {
    case YtmAudioQuality.high:
      return l10n.settingsQualityHigh;
    case YtmAudioQuality.medium:
      return l10n.settingsQualityMedium;
    case YtmAudioQuality.low:
      return l10n.settingsQualityLow;
  }
}

// ============================================================================
// Picker Modal Sheets
// ============================================================================

class _ThemePreviewThumbnail extends StatelessWidget {
  final PlayerThemeMode mode;
  final bool isSelected;
  final Color primaryColor;

  const _ThemePreviewThumbnail({
    required this.mode,
    required this.isSelected,
    required this.primaryColor,
  });

  @override
  Widget build(BuildContext context) {
    final tint = isSelected
        ? primaryColor
        : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7);
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: isSelected
            ? primaryColor.withValues(alpha: 0.15)
            : Theme.of(context)
                .colorScheme
                .surfaceContainerHighest
                .withValues(alpha: 0.5),
        borderRadius: AppRadii.r10All,
        border: Border.all(
          color: isSelected
              ? primaryColor.withValues(alpha: 0.4)
              : Colors.transparent,
          width: 1,
        ),
      ),
      child: Center(
        child: _buildPreviewIcon(tint),
      ),
    );
  }

  Widget _buildPreviewIcon(Color tint) {
    switch (mode) {
      case PlayerThemeMode.clean:
        return Icon(Icons.crop_portrait_rounded, size: 22, color: tint);
      case PlayerThemeMode.card:
        return Icon(Icons.layers_rounded, size: 22, color: tint);
      case PlayerThemeMode.vinyl:
        return Icon(Icons.radio_button_checked_rounded, size: 22, color: tint);
      case PlayerThemeMode.cd:
        return Icon(Icons.album_outlined, size: 22, color: tint);
      case PlayerThemeMode.cassette:
        return Icon(Icons.developer_board_rounded, size: 22, color: tint);
      case PlayerThemeMode.waveform:
        return Icon(Icons.waves_rounded, size: 22, color: tint);
      case PlayerThemeMode.lyricsFocus:
        return Icon(Icons.mic_external_on_rounded, size: 22, color: tint);
      case PlayerThemeMode.milkdrop:
        return Icon(Icons.blur_on_rounded, size: 22, color: tint);
    }
  }
}

void showThemePickerSheet(
  BuildContext context,
  SettingsCubit cubit,
  PlayerThemeMode currentMode,
) {
  final primaryColor = Theme.of(context).colorScheme.primary;
  final cardColor =
      Theme.of(context).cardTheme.color ?? context.palette.surfaceContainer;
  final outlineColor = Theme.of(context).colorScheme.outline;
  final textPrimary = Theme.of(context).textTheme.bodyLarge?.color ??
      context.palette.textPrimary;
  final textSecondary = Theme.of(context).textTheme.bodyMedium?.color ??
      context.palette.textSecondary;

  final themes = [
    (
      mode: PlayerThemeMode.clean,
      title: context.l10n.settingsThemeClean,
      subtitle: context.l10n.settingsThemeCleanDesc,
      icon: Icons.crop_portrait_rounded,
    ),
    (
      mode: PlayerThemeMode.card,
      title: context.l10n.settingsThemeCardGlass,
      subtitle: context.l10n.settingsThemeCardGlassDesc,
      icon: Icons.layers_rounded,
    ),
    (
      mode: PlayerThemeMode.vinyl,
      title: context.l10n.settingsThemeVinylTurntable,
      subtitle: context.l10n.settingsThemeVinylTurntableDesc,
      icon: Icons.album_rounded,
    ),
    (
      mode: PlayerThemeMode.cd,
      title: context.l10n.settingsThemeCdTurntable,
      subtitle: context.l10n.settingsThemeCdTurntableDesc,
      icon: Icons.album_outlined,
    ),
    (
      mode: PlayerThemeMode.cassette,
      title: context.l10n.settingsThemeRetroCassette,
      subtitle: context.l10n.settingsThemeRetroCassetteDesc,
      icon: Icons.radio_rounded,
    ),
    (
      mode: PlayerThemeMode.waveform,
      title: context.l10n.settingsThemeFullBleed,
      subtitle: context.l10n.settingsThemeFullBleedDesc,
      icon: Icons.waves_rounded,
    ),
    (
      mode: PlayerThemeMode.lyricsFocus,
      title: context.l10n.settingsThemeKaraoke,
      subtitle: context.l10n.settingsThemeKaraokeDesc,
      icon: Icons.mic_rounded,
    ),
    (
      mode: PlayerThemeMode.milkdrop,
      title: context.l10n.settingsThemeMilkdrop,
      subtitle: context.l10n.settingsThemeMilkdropDesc,
      icon: Icons.blur_on_rounded,
    ),
  ];

  PulsrSheetHelper.showPulsrSheet(
    context: context,
    builder: (ctx) => _ThemePickerSheetContent(
      themes: themes,
      currentMode: currentMode,
      cubit: cubit,
      primaryColor: primaryColor,
      cardColor: cardColor,
      outlineColor: outlineColor,
      textPrimary: textPrimary,
      textSecondary: textSecondary,
    ),
  );
}

class _ThemePickerSheetContent extends StatefulWidget {
  final List<
      ({
        PlayerThemeMode mode,
        String title,
        String subtitle,
        IconData icon
      })> themes;
  final PlayerThemeMode currentMode;
  final SettingsCubit cubit;
  final Color primaryColor;
  final Color cardColor;
  final Color outlineColor;
  final Color textPrimary;
  final Color textSecondary;

  const _ThemePickerSheetContent({
    required this.themes,
    required this.currentMode,
    required this.cubit,
    required this.primaryColor,
    required this.cardColor,
    required this.outlineColor,
    required this.textPrimary,
    required this.textSecondary,
  });

  @override
  State<_ThemePickerSheetContent> createState() =>
      _ThemePickerSheetContentState();
}

class _ThemePickerSheetContentState extends State<_ThemePickerSheetContent> {
  late PageController _pageController;
  late PlayerThemeMode _selectedMode;
  final Map<(PlayerThemeMode, Size), ({Object key, Widget? widget})>
      _previewCache = {};

  @override
  void initState() {
    super.initState();
    _selectedMode = widget.currentMode;
    final initialIndex =
        widget.themes.indexWhere((t) => t.mode == _selectedMode);
    _pageController = PageController(
      viewportFraction: 0.82,
      initialPage: initialIndex >= 0 ? initialIndex : 0,
    );
  }

  @override
  void dispose() {
    _previewCache.clear();
    _pageController.dispose();
    super.dispose();
  }

  /// Theme previews are laid out against a canvas that matches the real
  /// window (clamped so tiny or desktop-sized windows stay sensible), then
  /// fitted into [slot]. A short fixed canvas made the live player overflow
  /// internally — the yellow/black debug stripes seen inside picker previews.
  Widget? _buildLivePreview(
    BuildContext context,
    PlayerThemeMode mode,
    Size slot,
  ) {
    try {
      final playerCubit = context.read<PlayerCubit>();
      final p = context.palette;
      final window = MediaQuery.sizeOf(context);
      final cacheKey = (
        widget.primaryColor,
        p.bg,
        window,
        playerCubit.state,
      );
      final slotKey = (mode, slot);
      final cached = _previewCache[slotKey];
      if (cached != null && cached.key == cacheKey) {
        return cached.widget;
      }
      final props = PlayerThemeProps(
        state: playerCubit.state,
        cubit: playerCubit,
        activeColor: widget.primaryColor,
        bgColor: p.bg,
      );
      final canvas = Size(
        math.max(window.width, 360.0),
        window.height.clamp(760.0, 960.0),
      );
      final scale = math.min(
        slot.width / canvas.width,
        slot.height / canvas.height,
      );
      final preview = RepaintBoundary(
        child: ThemeRegistry.preview(
          mode,
          props,
          scale: scale,
          canvasSize: canvas,
          isPreview: true,
        ),
      );
      _previewCache[slotKey] = (key: cacheKey, widget: preview);
      return preview;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isHighContrast =
        p.isHighContrast || (MediaQuery.maybeHighContrastOf(context) ?? false);
    final primaryColor = p.accent;
    final cardColor = p.surfaceContainer;
    final outlineColor = isHighContrast ? p.borderStrong : p.hairline;
    final textPrimary = p.textPrimary;
    final textSecondary = p.textSecondary;
    final textScale =
        MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.45);
    final carouselHeight = (140.0 * textScale).roundToDouble();

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s20, vertical: AppSpacing.xxs),
              child: Text(
                context.l10n.selectPlayerTheme,
                style: TextStyle(
                  fontSize: AppFontSize.title,
                  fontWeight: FontWeight.w900,
                  color: textPrimary,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            // Live Preview Carousel
            SizedBox(
              height: carouselHeight,
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.themes.length,
                onPageChanged: (idx) {
                  final newMode = widget.themes[idx].mode;
                  setState(() => _selectedMode = newMode);
                  widget.cubit.setPlayerThemeMode(newMode);
                },
                itemBuilder: (context, index) {
                  final t = widget.themes[index];
                  final isSelected = t.mode == _selectedMode;
                  return AnimatedScale(
                    scale: isSelected ? 1.0 : 0.92,
                    duration: context.motion(PulsrMotion.state),
                    child: Semantics(
                      button: true,
                      selected: isSelected,
                      label: t.title,
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _selectedMode = t.mode);
                          widget.cubit.setPlayerThemeMode(t.mode);
                        },
                        child: Builder(
                          builder: (context) {
                            final live = _buildLivePreview(
                                context, t.mode, const Size(74, 112));
                            if (live == null) {
                              return _ThemeMockupCard(
                                mode: t.mode,
                                title: t.title,
                                isSelected: isSelected,
                                primaryColor: primaryColor,
                                cardColor: cardColor,
                                textPrimary: textPrimary,
                              );
                            }
                            return Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                              ),
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? primaryColor.withValues(alpha: 0.14)
                                    : cardColor,
                                borderRadius: AppRadii.r16All,
                                border: Border.all(
                                  color:
                                      isSelected ? primaryColor : outlineColor,
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: AppRadii.r10All,
                                    child: live,
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          t.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: AppFontSize.body,
                                            color: isSelected
                                                ? primaryColor
                                                : textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: AppSpacing.xxs),
                                        Text(
                                          t.subtitle,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: AppFontSize.label,
                                            color: textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            // Theme List
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                physics: const BouncingScrollPhysics(),
                addAutomaticKeepAlives: false,
                addRepaintBoundaries: true,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                itemCount: widget.themes.length,
                itemBuilder: (context, index) {
                  final t = widget.themes[index];
                  final isSelected = t.mode == _selectedMode;
                  return Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Material(
                      color: isSelected
                          ? primaryColor.withValues(alpha: 0.12)
                          : cardColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.r16All,
                        side: BorderSide(
                          color: isSelected ? primaryColor : outlineColor,
                          width: isSelected ? 1.5 : 1.0,
                        ),
                      ),
                      child: ListTile(
                        leading: Builder(
                          builder: (context) {
                            final live = _buildLivePreview(
                                context, t.mode, const Size(40, 52));
                            if (live == null) {
                              return _ThemePreviewThumbnail(
                                mode: t.mode,
                                isSelected: isSelected,
                                primaryColor: primaryColor,
                              );
                            }
                            return Container(
                              decoration: BoxDecoration(
                                borderRadius: AppRadii.r8All,
                                border: Border.all(
                                  color:
                                      isSelected ? primaryColor : outlineColor,
                                  width: isSelected ? 1.5 : 1.0,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: AppRadii.r6All,
                                child: live,
                              ),
                            );
                          },
                        ),
                        title: Text(
                          t.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: isSelected ? primaryColor : textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          t.subtitle,
                          style: TextStyle(
                              fontSize: AppFontSize.label,
                              color: textSecondary),
                        ),
                        trailing: isSelected
                            ? Icon(Icons.check_circle_rounded,
                                color: primaryColor)
                            : null,
                        onTap: () {
                          setState(() => _selectedMode = t.mode);
                          widget.cubit.setPlayerThemeMode(t.mode);
                          if (PulsrMotion.shouldAnimate(context)) {
                            _pageController.animateToPage(
                              index,
                              duration: context.motion(PulsrDurations.layout),
                              curve: Curves.easeOutCubic,
                            );
                          } else {
                            _pageController.jumpToPage(index);
                          }
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
  }
}

class _ThemeMockupCard extends StatelessWidget {
  final PlayerThemeMode mode;
  final String title;
  final bool isSelected;
  final Color primaryColor;
  final Color cardColor;
  final Color textPrimary;

  const _ThemeMockupCard({
    required this.mode,
    required this.title,
    required this.isSelected,
    required this.primaryColor,
    required this.cardColor,
    required this.textPrimary,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: AppRadii.r16All,
        border: Border.all(
          color: isSelected ? primaryColor : p.hairline,
          width: isSelected ? 2 : 1,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: primaryColor.withValues(alpha: 0.25),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: AppFontSize.caption,
                  fontWeight: FontWeight.w800,
                  color: isSelected ? primaryColor : textPrimary,
                ),
              ),
              if (isSelected)
                Icon(Icons.check_circle_rounded, size: 14, color: primaryColor),
            ],
          ),
          const Spacer(),
          Center(
            child: _buildMockupVisual(context),
          ),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _buildMockupVisual(BuildContext context) {
    final p = context.palette;
    switch (mode) {
      case PlayerThemeMode.vinyl:
        return Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.bg,
            border: Border.all(color: p.hairline, width: 2),
          ),
          child: Center(
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: primaryColor,
              ),
              child: Center(
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        );
      case PlayerThemeMode.cd:
        return SizedBox(
          width: 72,
          height: 64,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(
                    colors: [
                      p.surfaceContainerHigh,
                      primaryColor.withValues(alpha: 0.4),
                      Colors.cyanAccent.withValues(alpha: 0.35),
                      Colors.purpleAccent.withValues(alpha: 0.35),
                      p.surfaceContainerHigh,
                    ],
                  ),
                  border: Border.all(color: p.hairline, width: 1.5),
                ),
                child: Center(
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: primaryColor,
                      border: Border.all(color: p.hairline, width: 1),
                    ),
                    child: Center(
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: p.bg,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                end: 2,
                top: 4,
                child: Transform.rotate(
                  angle: 0.35,
                  child: Container(
                    width: 3.5,
                    height: 38,
                    decoration: BoxDecoration(
                      color: p.textPrimary,
                      borderRadius: AppRadii.circular(2),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      case PlayerThemeMode.cassette:
        return Container(
          width: 80,
          height: 50,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: p.surfaceContainerHigh,
            borderRadius: AppRadii.r6All,
            border: Border.all(color: primaryColor.withValues(alpha: 0.5)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Icon(Icons.trip_origin_rounded, size: 16, color: primaryColor),
              Container(width: 20, height: 10, color: p.hairline),
              Icon(Icons.trip_origin_rounded, size: 16, color: primaryColor),
            ],
          ),
        );
      case PlayerThemeMode.waveform:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(8, (i) {
            final h = [15.0, 32.0, 48.0, 24.0, 40.0, 56.0, 30.0, 18.0][i];
            return Container(
              width: 4,
              height: h,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: primaryColor,
                borderRadius: AppRadii.r2All,
              ),
            );
          }),
        );
      case PlayerThemeMode.lyricsFocus:
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 58,
              height: 4,
              decoration: BoxDecoration(
                color: p.hairline,
                borderRadius: AppRadii.r2All,
              ),
            ),
            const SizedBox(height: 5),
            Container(
              width: 88,
              height: 7,
              decoration: BoxDecoration(
                color: primaryColor,
                borderRadius: AppRadii.r4All,
                boxShadow: [
                  BoxShadow(
                    color: primaryColor.withValues(alpha: 0.4),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 5),
            Container(
              width: 72,
              height: 4,
              decoration: BoxDecoration(
                color: p.hairline,
                borderRadius: AppRadii.r2All,
              ),
            ),
          ],
        );
      case PlayerThemeMode.card:
        return SizedBox(
          width: 86,
          height: 56,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PositionedDirectional(
                start: 0,
                child: Container(
                  width: 34,
                  height: 44,
                  decoration: BoxDecoration(
                    color: p.surfaceContainerHigh.withValues(alpha: 0.7),
                    borderRadius: AppRadii.r8All,
                    border: Border.all(color: p.hairline),
                  ),
                ),
              ),
              PositionedDirectional(
                end: 0,
                child: Container(
                  width: 34,
                  height: 44,
                  decoration: BoxDecoration(
                    color: p.surfaceContainerHigh.withValues(alpha: 0.7),
                    borderRadius: AppRadii.r8All,
                    border: Border.all(color: p.hairline),
                  ),
                ),
              ),
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: primaryColor.withValues(alpha: 0.28),
                  borderRadius: AppRadii.r10All,
                  border: Border.all(
                    color: primaryColor.withValues(alpha: 0.65),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: primaryColor.withValues(alpha: 0.22),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Center(
                  child: Icon(
                    Icons.layers_rounded,
                    color: p.textPrimary,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
        );
      case PlayerThemeMode.clean:
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.18),
                borderRadius: AppRadii.r12All,
                border: Border.all(
                  color: primaryColor.withValues(alpha: 0.4),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: p.scrimLight,
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Center(
                child: Icon(Icons.music_note_rounded,
                    color: primaryColor, size: 26),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: 48,
              height: 4,
              decoration: BoxDecoration(
                color: primaryColor,
                borderRadius: AppRadii.r4All,
              ),
            ),
          ],
        );
      case PlayerThemeMode.milkdrop:
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    primaryColor.withValues(alpha: p.isDark ? 0.35 : 0.22),
                    primaryColor.withValues(alpha: 0.12),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: AppRadii.r8All,
                color: primaryColor,
                border: Border.all(
                  color: p.onAccent.withValues(alpha: 0.4),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: p.scrimLight,
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Center(
                child: Icon(
                  Icons.blur_on_rounded,
                  color: p.onAccent,
                  size: 20,
                ),
              ),
            ),
          ],
        );
    }
  }
}

void showLanguagePickerSheet(
  BuildContext context,
  SettingsCubit cubit,
  String currentCode,
) {
  final languages = [
    (
      code: 'system',
      name: context.l10n.systemDefault,
      nativeName: 'الافتراضي للنظام / Predeterminado',
      flag: Icons.settings_suggest_rounded
    ),
    (
      code: 'en',
      name: context.l10n.english,
      nativeName: context.l10n.settingsEnglishNative,
      flag: Icons.language_rounded
    ),
    (
      code: 'ar',
      name: context.l10n.arabic,
      nativeName: context.l10n.settingsArabicNative,
      flag: Icons.translate_rounded,
    ),
    (
      code: 'es',
      name: context.l10n.spanish,
      nativeName: context.l10n.settingsSpanishNative,
      flag: Icons.public_rounded,
    ),
  ];

  PulsrSheetHelper.showPulsrSheet(
    context: context,
    builder: (ctx) {
      final p = ctx.palette;
      final isHighContrast =
          p.isHighContrast || (MediaQuery.maybeHighContrastOf(ctx) ?? false);
      final outlineColor = isHighContrast ? p.borderStrong : p.hairline;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.s20, horizontal: AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                  child: Text(
                    context.l10n.appLanguage,
                    style: TextStyle(
                      fontSize: AppFontSize.title,
                      fontWeight: FontWeight.w900,
                      color: p.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                ...languages.map((lang) {
                  final isSelected = lang.code == currentCode;
                  return Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Material(
                      color: isSelected
                          ? p.accent.withValues(alpha: 0.12)
                          : p.surfaceContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.r16All,
                        side: BorderSide(
                          color: isSelected ? p.accent : outlineColor,
                          width: isSelected ? 1.5 : 1.0,
                        ),
                      ),
                      child: ListTile(
                        leading: Icon(
                          lang.flag,
                          color: isSelected ? p.accent : p.textSecondary,
                        ),
                        title: Text(
                          lang.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: isSelected ? p.accent : p.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          lang.nativeName,
                          style: TextStyle(
                              fontSize: AppFontSize.label,
                              color: p.textSecondary),
                        ),
                        trailing: isSelected
                            ? Icon(Icons.check_circle_rounded, color: p.accent)
                            : null,
                        onTap: () {
                          cubit.setLanguage(lang.code);
                          Navigator.pop(ctx);
                        },
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      );
    },
  );
}

void showColorSourcePickerSheet(
  BuildContext context,
  SettingsCubit cubit,
  ThemeColorSource currentSource,
) {
  final sources = [
    (
      source: ThemeColorSource.system,
      title: context.l10n.settingsColorSourceWallpaper,
      subtitle: context.l10n.settingsColorSourceSystemDesc,
      icon: Icons.wallpaper_rounded,
    ),
    (
      source: ThemeColorSource.artwork,
      title: context.l10n.settingsColorSourceArtwork,
      subtitle: context.l10n.settingsColorSourceArtworkDesc,
      icon: Icons.album_rounded,
    ),
    (
      source: ThemeColorSource.custom,
      title: context.l10n.settingsColorSourceCustom,
      subtitle: context.l10n.settingsColorSourceCustomDesc,
      icon: Icons.color_lens_rounded,
    ),
  ];

  PulsrSheetHelper.showPulsrSheet(
    context: context,
    builder: (ctx) {
      final p = ctx.palette;
      final isHighContrast =
          p.isHighContrast || (MediaQuery.maybeHighContrastOf(ctx) ?? false);
      final outlineColor = isHighContrast ? p.borderStrong : p.hairline;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.s20, horizontal: AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                  child: Text(
                    context.l10n.appColorSource,
                    style: TextStyle(
                      fontSize: AppFontSize.title,
                      fontWeight: FontWeight.w900,
                      color: p.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                ...sources.map((s) {
                  final isSelected = s.source == currentSource;
                  return Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Material(
                      color: isSelected
                          ? p.accent.withValues(alpha: 0.12)
                          : p.surfaceContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.r16All,
                        side: BorderSide(
                          color: isSelected ? p.accent : outlineColor,
                          width: isSelected ? 1.5 : 1.0,
                        ),
                      ),
                      child: ListTile(
                        leading: Icon(
                          s.icon,
                          color: isSelected ? p.accent : p.textSecondary,
                        ),
                        title: Text(
                          s.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: isSelected ? p.accent : p.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          s.subtitle,
                          style: TextStyle(
                              fontSize: AppFontSize.label,
                              color: p.textSecondary),
                        ),
                        trailing: isSelected
                            ? Icon(Icons.check_circle_rounded, color: p.accent)
                            : null,
                        onTap: () {
                          cubit.setThemeColorSource(s.source);
                          Navigator.pop(ctx);
                        },
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      );
    },
  );
}

void showVisualizerStylePickerSheet(
  BuildContext context,
  SettingsCubit cubit,
  VisualizerStyle currentStyle,
) {
  final styles = [
    (
      style: VisualizerStyle.bar,
      title: context.l10n.settingsVizLabelBar,
      subtitle: context.l10n.settingsVizBarDesc,
      icon: Icons.bar_chart_rounded,
    ),
    (
      style: VisualizerStyle.wave,
      title: context.l10n.settingsVizLabelWave,
      subtitle: context.l10n.settingsVizWaveDesc,
      icon: Icons.waves_rounded,
    ),
    (
      style: VisualizerStyle.circular,
      title: context.l10n.settingsVizLabelCircular,
      subtitle: context.l10n.settingsVizCircularDesc,
      icon: Icons.motion_photos_on_rounded,
    ),
    (
      style: VisualizerStyle.particles,
      title: context.l10n.settingsVizLabelParticles,
      subtitle: context.l10n.settingsVizParticlesDesc,
      icon: Icons.auto_awesome_rounded,
    ),
    (
      style: VisualizerStyle.terrain3D,
      title: context.l10n.settingsVizLabelTerrain,
      subtitle: context.l10n.settingsVizTerrainDesc,
      icon: Icons.landscape_rounded,
    ),
    (
      style: VisualizerStyle.albumArtReactive,
      title: context.l10n.settingsVizLabelAlbumReactive,
      subtitle: context.l10n.settingsVizAlbumReactiveDesc,
      icon: Icons.album_rounded,
    ),
    (
      style: VisualizerStyle.off,
      title: context.l10n.settingsVizLabelOff,
      subtitle: context.l10n.settingsVizOffDesc,
      icon: Icons.align_vertical_bottom_rounded,
    ),
    (
      style: VisualizerStyle.milkdrop,
      title: context.l10n.settingsVizLabelMilkdrop,
      subtitle: context.l10n.milkRendererDesc,
      icon: Icons.blur_on_rounded,
    ),
    (
      style: VisualizerStyle.custom,
      title: context.l10n.settingsVizLabelCustom,
      subtitle: context.l10n.settingsVizCustomDesc,
      icon: Icons.data_object_rounded,
    ),
  ];

  PulsrSheetHelper.showPulsrSheet(
    context: context,
    builder: (ctx) {
      final p = ctx.palette;
      final isHighContrast =
          p.isHighContrast || (MediaQuery.maybeHighContrastOf(ctx) ?? false);
      final outlineColor = isHighContrast ? p.borderStrong : p.hairline;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.s20, horizontal: AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                  child: Text(
                    context.l10n.visualizerStyleLabel,
                    style: TextStyle(
                      fontSize: AppFontSize.title,
                      fontWeight: FontWeight.w900,
                      color: p.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                ...styles.map((s) {
                  final isSelected = s.style == currentStyle;
                  return Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Material(
                      color: isSelected
                          ? p.accent.withValues(alpha: 0.12)
                          : p.surfaceContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.r16All,
                        side: BorderSide(
                          color: isSelected ? p.accent : outlineColor,
                          width: isSelected ? 1.5 : 1.0,
                        ),
                      ),
                      child: ListTile(
                        leading: Icon(
                          s.icon,
                          color: isSelected ? p.accent : p.textSecondary,
                        ),
                        title: Text(
                          s.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: isSelected ? p.accent : p.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          s.subtitle,
                          style: TextStyle(
                              fontSize: AppFontSize.label,
                              color: p.textSecondary),
                        ),
                        trailing: isSelected
                            ? Icon(Icons.check_circle_rounded, color: p.accent)
                            : null,
                        onTap: () {
                          cubit.setVisualizerStyle(s.style);
                          Navigator.pop(ctx);
                        },
                      ),
                    ),
                  );
                }),
                Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Material(
                    color: p.surfaceContainer,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.r16All,
                      side: BorderSide(color: outlineColor),
                    ),
                    child: ListTile(
                      leading:
                          Icon(Icons.file_open_rounded, color: p.textSecondary),
                      title: Text(
                        context.l10n.importMilk,
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: p.textPrimary),
                      ),
                      subtitle: Text(
                        context.l10n.loadMilkDesc,
                        style: TextStyle(
                            fontSize: AppFontSize.label,
                            color: p.textSecondary),
                      ),
                      onTap: () async {
                        try {
                          final preset =
                              await MilkdropPresetStore().importFromFile();
                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                          }
                          if (preset == null) return;
                          cubit.setVisualizerStyle(VisualizerStyle.milkdrop);
                          if (context.mounted) {
                            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                              SnackBar(
                                content: Text(context.l10n.importedPresetTpl(
                                    'Milkdrop', preset.name)),
                              ),
                            );
                          }
                        } catch (e, st) {
                          ErrorLogger.log('Failed to import Milkdrop preset',
                              error: e,
                              stackTrace: st,
                              category: 'SettingsThemePickers');
                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                          }
                          if (context.mounted) {
                            PulsrToast.show(
                              context,
                              message: e.toString(),
                              isError: true,
                            );
                          }
                        }
                      },
                    ),
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Material(
                    color: p.surfaceContainer,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.r16All,
                      side: BorderSide(color: outlineColor),
                    ),
                    child: ListTile(
                      leading: Icon(Icons.data_object_rounded,
                          color: p.textSecondary),
                      title: Text(
                        context.l10n.importJsonViz,
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: p.textPrimary),
                      ),
                      subtitle: Text(
                        context.l10n.loadJsonVizDesc,
                        style: TextStyle(
                            fontSize: AppFontSize.label,
                            color: p.textSecondary),
                      ),
                      onTap: () async {
                        try {
                          final preset =
                              await VisualizerPresetStore().importFromFile();
                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                          }
                          if (preset == null) return;
                          cubit.setVisualizerStyle(VisualizerStyle.custom);
                          if (context.mounted) {
                            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                              SnackBar(
                                content: Text(context.l10n
                                    .importedPresetTpl('JSON', preset.name)),
                              ),
                            );
                          }
                        } catch (e, st) {
                          ErrorLogger.log(
                              'Failed to import JSON visualizer preset',
                              error: e,
                              stackTrace: st,
                              category: 'SettingsThemePickers');
                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                          }
                          if (context.mounted) {
                            PulsrToast.show(
                              context,
                              message: e.toString(),
                              isError: true,
                            );
                          }
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

void showSliderStylePickerSheet(
  BuildContext context,
  SettingsCubit cubit,
  PlayerSliderStyle currentStyle,
) {
  final l10n = context.l10n;
  final styles = [
    (
      style: PlayerSliderStyle.capsule,
      title: l10n.sliderStyleCapsuleTitle,
      subtitle: l10n.sliderStyleCapsuleDesc,
      icon: Icons.horizontal_rule_rounded,
    ),
    (
      style: PlayerSliderStyle.normal,
      title: l10n.sliderStyleNormalTitle,
      subtitle: l10n.sliderStyleNormalDesc,
      icon: Icons.radio_button_checked_rounded,
    ),
    (
      style: PlayerSliderStyle.wavy,
      title: l10n.sliderStyleWavyTitle,
      subtitle: l10n.sliderStyleWavyDesc,
      icon: Icons.waves_rounded,
    ),
    (
      style: PlayerSliderStyle.minimal,
      title: l10n.sliderStyleMinimalTitle,
      subtitle: l10n.sliderStyleMinimalDesc,
      icon: Icons.remove_rounded,
    ),
  ];

  PulsrSheetHelper.showPulsrSheet(
    context: context,
    builder: (ctx) {
      final p = ctx.palette;
      final isHighContrast =
          p.isHighContrast || (MediaQuery.maybeHighContrastOf(ctx) ?? false);
      final outlineColor = isHighContrast ? p.borderStrong : p.hairline;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.s20, horizontal: AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                  child: Text(
                    ctx.l10n.seekBarSliderStyleTitle,
                    style: TextStyle(
                      fontSize: AppFontSize.title,
                      fontWeight: FontWeight.w900,
                      color: p.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                ...styles.map((s) {
                  final isSelected = s.style == currentStyle;
                  return Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Material(
                      color: isSelected
                          ? p.accent.withValues(alpha: 0.12)
                          : p.surfaceContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.r16All,
                        side: BorderSide(
                          color: isSelected ? p.accent : outlineColor,
                          width: isSelected ? 1.5 : 1.0,
                        ),
                      ),
                      child: ListTile(
                        leading: Icon(
                          s.icon,
                          color: isSelected ? p.accent : p.textSecondary,
                        ),
                        title: Text(
                          s.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: isSelected ? p.accent : p.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          s.subtitle,
                          style: TextStyle(
                              fontSize: AppFontSize.label,
                              color: p.textSecondary),
                        ),
                        trailing: isSelected
                            ? Icon(Icons.check_circle_rounded, color: p.accent)
                            : null,
                        onTap: () {
                          cubit.setPlayerSliderStyle(s.style);
                          Navigator.pop(ctx);
                        },
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      );
    },
  );
}

void showButtonStylePickerSheet(
  BuildContext context,
  SettingsCubit cubit,
  AppButtonStyle currentStyle,
) {
  final l10n = context.l10n;

  final styles = [
    (
      style: AppButtonStyle.rectangular,
      title: l10n.buttonStyleRectangular,
      subtitle: l10n.buttonStyleRectangularSubtitle,
      icon: Icons.crop_square_rounded,
    ),
    (
      style: AppButtonStyle.capsule,
      title: l10n.buttonStyleCapsule,
      subtitle: l10n.buttonStyleCapsuleSubtitle,
      icon: Icons.stadium_rounded,
    ),
    (
      style: AppButtonStyle.classic,
      title: l10n.buttonStyleClassic,
      subtitle: l10n.buttonStyleClassicSubtitle,
      icon: Icons.crop_16_9_rounded,
    ),
  ];

  PulsrSheetHelper.showPulsrSheet(
    context: context,
    builder: (ctx) {
      final p = ctx.palette;
      final isHighContrast =
          p.isHighContrast || (MediaQuery.maybeHighContrastOf(ctx) ?? false);
      final outlineColor = isHighContrast ? p.borderStrong : p.hairline;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.s20, horizontal: AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                  child: Text(
                    l10n.buttonStyleTitle,
                    style: TextStyle(
                      fontSize: AppFontSize.title,
                      fontWeight: FontWeight.w900,
                      color: p.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                ...styles.map((s) {
                  final isSelected = s.style == currentStyle;
                  return Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Material(
                      color: isSelected
                          ? p.accent.withValues(alpha: 0.12)
                          : p.surfaceContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.r16All,
                        side: BorderSide(
                          color: isSelected ? p.accent : outlineColor,
                          width: isSelected ? 1.5 : 1.0,
                        ),
                      ),
                      child: ListTile(
                        leading: Icon(
                          s.icon,
                          color: isSelected ? p.accent : p.textSecondary,
                        ),
                        title: Text(
                          s.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: isSelected ? p.accent : p.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          s.subtitle,
                          style: TextStyle(
                              fontSize: AppFontSize.label,
                              color: p.textSecondary),
                        ),
                        trailing: isSelected
                            ? Icon(Icons.check_circle_rounded, color: p.accent)
                            : null,
                        onTap: () {
                          cubit.setAppButtonStyle(s.style);
                          Navigator.pop(ctx);
                        },
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      );
    },
  );
}
