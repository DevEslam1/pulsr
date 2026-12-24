part of '../lyrics_player_theme.dart';

/// Clean scrollable unsynced plain-text lyrics stage with subtle refresh chip.
class _KaraokeUnsyncedList extends StatelessWidget {
  final List<LyricsLine> lines;
  final Color activeColor;
  final bool isCompact;
  final VoidCallback onRefresh;

  const _KaraokeUnsyncedList({
    required this.lines,
    required this.activeColor,
    required this.isCompact,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l10n = context.l10n;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.xxs,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s10,
                    vertical: AppSpacing.s4,
                  ),
                  decoration: BoxDecoration(
                    color: activeColor.withValues(alpha: 0.14),
                    borderRadius: AppRadii.full,
                    border: Border.all(
                      color: activeColor.withValues(alpha: 0.30),
                    ),
                  ),
                  child: Text(
                    l10n.dspEmbeddedUnsynced,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppFontSize.caption,
                      fontWeight: FontWeight.w700,
                      color: activeColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              PlayerIconActionButton(
                icon: Icons.refresh_rounded,
                tooltip: l10n.searchLyrics,
                iconColor: activeColor,
                iconSize: 18,
                onTap: onRefresh,
              ),
            ],
          ),
        ),
        Expanded(
          child: ShaderMask(
            shaderCallback: _KaraokeLyricsStage._stageFadeShader,
            blendMode: BlendMode.dstIn,
            child: ListView.builder(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: isCompact ? AppSpacing.md : AppSpacing.xl,
              ),
              itemCount: lines.length,
              itemBuilder: (context, index) {
                final text = lines[index].text.trim();
                if (text.isEmpty) {
                  return const SizedBox(height: AppSpacing.sm);
                }
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.s6),
                  child: Text(
                    text,
                    textAlign: TextAlign.start,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize:
                          isCompact ? AppFontSize.bodyLarge : AppFontSize.title,
                      fontWeight: FontWeight.w600,
                      height: 1.48,
                      color: p.textPrimary.withValues(alpha: 0.90),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Clean loading skeleton stage (no `CircularProgressIndicator` added).
class _KaraokeLoadingStage extends StatelessWidget {
  final Color activeColor;

  const _KaraokeLoadingStage({required this.activeColor});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _LyricSkeletonBar(
                widthFactor: 0.62, opacity: 0.22, color: p.textSecondary),
            const SizedBox(height: AppSpacing.md),
            _LyricSkeletonBar(
              widthFactor: 0.90,
              height: 22,
              opacity: 0.55,
              color: activeColor,
            ),
            const SizedBox(height: AppSpacing.md),
            _LyricSkeletonBar(
                widthFactor: 0.74, opacity: 0.24, color: p.textSecondary),
            const SizedBox(height: AppSpacing.sm),
            _LyricSkeletonBar(
                widthFactor: 0.48, opacity: 0.16, color: p.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _LyricSkeletonBar extends StatelessWidget {
  final double widthFactor;
  final double height;
  final double opacity;
  final Color color;

  const _LyricSkeletonBar({
    required this.widthFactor,
    this.height = 16,
    required this.opacity,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: color.withValues(alpha: opacity),
          borderRadius: AppRadii.full,
        ),
      ),
    );
  }
}

/// Clean empty / instrumental lyrics stage with Search Lyrics action.
class _KaraokeEmptyStage extends StatelessWidget {
  final Color activeColor;
  final bool isCompact;
  final VoidCallback onRefresh;

  const _KaraokeEmptyStage({
    required this.activeColor,
    required this.isCompact,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l10n = context.l10n;

    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: isCompact ? AppSpacing.xs : AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: isCompact ? 48 : 64,
              height: isCompact ? 48 : 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: activeColor.withValues(alpha: 0.16),
                border: Border.all(
                  color: activeColor.withValues(alpha: 0.36),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.22),
                    blurRadius: 24,
                  ),
                ],
              ),
              child: Icon(
                Icons.mic_none_rounded,
                size: isCompact ? 24 : 30,
                color: activeColor,
              ),
            ),
            SizedBox(height: isCompact ? AppSpacing.xs : AppSpacing.md),
            Text(
              l10n.noLyricsFound,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: isCompact ? AppFontSize.callout : AppFontSize.title,
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
              ),
            ),
            if (!isCompact) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.placeLrcHint,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppFontSize.bodySmall,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                  color: p.textSecondary,
                ),
              ),
            ],
            SizedBox(height: isCompact ? AppSpacing.sm : AppSpacing.md),
            Semantics(
              button: true,
              label: l10n.searchLyrics,
              excludeSemantics: true,
              child: Material(
                color: activeColor.withValues(alpha: 0.18),
                shape: StadiumBorder(
                  side: BorderSide(
                    color: activeColor.withValues(alpha: 0.46),
                    width: 1.0,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onRefresh,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.refresh_rounded,
                            size: 18,
                            color: activeColor,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Flexible(
                            child: Text(
                              l10n.searchLyrics,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppFontSize.bodySmall,
                                fontWeight: FontWeight.w800,
                                color: activeColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Stylized multi-line Karaoke Stage preview shown inside Theme Picker & Theme
/// Studio (`PlayerThemePreviewScope`), so the mini-preview is unmistakably a
/// Lyrics-First Stage with a magnified glowing active line and zero overflow.
class _KaraokePreviewStage extends StatelessWidget {
  final List<LyricsLine> lines;
  final String? songTitle;
  final Color activeColor;
  final bool customGlow;

  const _KaraokePreviewStage({
    required this.lines,
    required this.songTitle,
    required this.activeColor,
    required this.customGlow,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final sample = lines.isNotEmpty
        ? lines
            .take(5)
            .map((l) => l.text.trim())
            .where((t) => t.isNotEmpty)
            .toList()
        : <String>[
            'Echoes drift across the twilight air',
            'Every chord illuminating the dark',
            (songTitle != null && songTitle!.trim().isNotEmpty)
                ? songTitle!.trim()
                : 'Singing in the glow of every line',
            'Waves of rhythm carry us away',
            'Until the quiet fade of morning light',
          ];

    final int highlightIdx = sample.length >= 3 ? 2 : 0;

    return ShaderMask(
      shaderCallback: _KaraokeLyricsStage._stageFadeShader,
      blendMode: BlendMode.dstIn,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        child: ClipRect(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int i = 0; i < sample.length; i++)
                Flexible(
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: AppSpacing.s6),
                    child: Container(
                      padding: i == highlightIdx
                          ? const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.xs,
                            )
                          : const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                            ),
                      decoration: i == highlightIdx
                          ? BoxDecoration(
                              color: activeColor.withValues(
                                alpha: p.isDark ? 0.14 : 0.10,
                              ),
                              borderRadius: AppRadii.r14All,
                            )
                          : null,
                      child: Text(
                        sample[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: i == highlightIdx
                              ? AppFontSize.headline
                              : AppFontSize.bodyLarge,
                          fontWeight: i == highlightIdx
                              ? FontWeight.w900
                              : FontWeight.w700,
                          color: i == highlightIdx
                              ? (p.isDark
                                  ? Color.lerp(p.textPrimary, activeColor, 0.22)
                                  : activeColor)
                              : p.textSecondary.withValues(
                                  alpha: (i - highlightIdx).abs() == 1
                                      ? 0.58
                                      : 0.30,
                                ),
                          shadows: (i == highlightIdx && !p.isCalmDensity)
                              ? [
                                  Shadow(
                                    color: activeColor.withValues(
                                      alpha: customGlow ? 0.72 : 0.52,
                                    ),
                                    blurRadius: 18,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ultra-slim floating translucent pill housing interactive progress bar
/// (`BlocSelector` for position) and compact transport controls.
class _KaraokeFloatingPill extends StatelessWidget {
  final PlayerThemeProps props;
  final Color activeColor;
  final double pillRadius;
  final bool isCompact;
  final bool isPreview;
  final bool customGlow;
  final PulsrPalette palette;

  const _KaraokeFloatingPill({
    required this.props,
    required this.activeColor,
    required this.pillRadius,
    required this.isCompact,
    required this.isPreview,
    required this.customGlow,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final surface = context.playerSurfacePalette;
    final state = props.state;
    final cubit = props.cubit;
    final l10n = context.l10n;
    final allowBlur = !isPreview && AppBlur.canBlur(context);
    final sigma = AppBlur.clampSigma(AppBlur.standard);
    final clampedRadius = pillRadius.clamp(12.0, 36.0);
    final corners = AppRadii.circular(clampedRadius);

    final Color glassFill = p.isDark
        ? Color.alphaBlend(
            activeColor.withValues(alpha: allowBlur ? 0.10 : 0.14),
            p.surfaceContainer.withValues(
              alpha: allowBlur ? 0.72 : AppBlur.solidFallbackMinAlpha,
            ),
          )
        : Color.alphaBlend(
            activeColor.withValues(alpha: 0.06),
            p.surface.withValues(
              alpha: allowBlur ? 0.80 : AppBlur.solidFallbackMinAlpha,
            ),
          );

    final Color borderColor = p.hairline;

    final repeatLabel = state.repeatMode == PlayerRepeatMode.one
        ? l10n.repeatOne
        : state.repeatMode == PlayerRepeatMode.all
            ? l10n.repeatAll
            : l10n.repeatOff;
    final repeatIcon = state.repeatMode == PlayerRepeatMode.one
        ? Icons.repeat_one_rounded
        : Icons.repeat_rounded;
    final shuffleLabel =
        state.isShuffle ? l10n.disableShuffle : l10n.enableShuffle;

    Widget pillContent = Container(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpacing.sm,
        isCompact ? AppSpacing.xxs : AppSpacing.xs,
        AppSpacing.sm,
        isCompact ? AppSpacing.xxs : AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: glassFill,
        borderRadius: corners,
        border: Border.all(color: borderColor, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: surface.shadowAt(p.isDark ? 0.36 : 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
          if (customGlow)
            BoxShadow(
              color: activeColor.withValues(alpha: 0.26),
              blurRadius: 28,
              spreadRadius: -2,
            ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Slim interactive progress bar driven solely by position BlocSelector
          _KaraokeSlimProgressBar(
            duration: state.duration,
            activeColor: activeColor,
            isPlaying: state.isPlaying,
            isBuffering: state.isBuffering,
            isCompact: isCompact,
            onSeek: cubit.seek,
          ),
          // Compact transport row (all >= 48dp hit targets)
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                PlayerIconActionButton(
                  icon: Icons.shuffle_rounded,
                  tooltip: shuffleLabel,
                  isActive: state.isShuffle,
                  activeColor: activeColor,
                  iconColor: p.textSecondary,
                  iconSize: 19,
                  showActiveDot: true,
                  onTap: cubit.toggleShuffle,
                ),
                PlayerIconActionButton(
                  icon: Icons.skip_previous_rounded,
                  tooltip: l10n.previous,
                  iconColor: state.hasPreviousNeighbour
                      ? p.textPrimary
                      : p.textTertiary.withValues(alpha: 0.4),
                  iconSize: 26,
                  onTap: state.hasPreviousNeighbour ? cubit.previous : null,
                ),
                _KaraokePlayPauseButton(
                  isPlaying: state.isPlaying,
                  activeColor: activeColor,
                  isCompact: isCompact,
                  onTap: cubit.togglePlayPause,
                ),
                PlayerIconActionButton(
                  icon: Icons.skip_next_rounded,
                  tooltip: l10n.next,
                  iconColor: state.hasNextNeighbour
                      ? p.textPrimary
                      : p.textTertiary.withValues(alpha: 0.4),
                  iconSize: 26,
                  onTap: state.hasNextNeighbour ? cubit.next : null,
                ),
                PlayerIconActionButton(
                  icon: repeatIcon,
                  tooltip: repeatLabel,
                  isActive: state.repeatMode != PlayerRepeatMode.off,
                  activeColor: activeColor,
                  iconColor: p.textSecondary,
                  iconSize: 19,
                  showActiveDot: true,
                  onTap: cubit.toggleRepeat,
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (allowBlur) {
      pillContent = RepaintBoundary(
        child: ClipRRect(
          borderRadius: corners,
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            child: pillContent,
          ),
        ),
      );
    }

    return pillContent;
  }
}

class _KaraokePlayPauseButton extends StatelessWidget {
  final bool isPlaying;
  final Color activeColor;
  final bool isCompact;
  final VoidCallback onTap;

  const _KaraokePlayPauseButton({
    required this.isPlaying,
    required this.activeColor,
    required this.isCompact,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final double size = isCompact ? AppSpacing.minTouchTarget : 52.0;

    return Semantics(
      button: true,
      label: isPlaying ? l10n.pause : l10n.play,
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: activeColor,
          boxShadow: [
            BoxShadow(
              color: activeColor.withValues(alpha: 0.36),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: AppColors.fadeStopTransparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              PulsrHaptics.lightImpact();
              onTap();
            },
            child: Center(
              child: Icon(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 28,
                color: AppColors.textOnAccent(activeColor),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
