part of '../cassette_player_theme.dart';

/// Physical Walkman mechanical rectangular keybank: << | ▶ | ❚❚ | >>.
/// Completely replaces the generic circular play button.
class _CassetteMechanicalDeckKeys extends StatelessWidget {
  final PlayerThemeProps props;
  final _CassetteDeckPalette palette;
  final bool isCompact;
  final bool isTablet;
  final bool customGlow;

  const _CassetteMechanicalDeckKeys({
    required this.props,
    required this.palette,
    required this.isCompact,
    required this.isTablet,
    required this.customGlow,
  });

  @override
  Widget build(BuildContext context) {
    final state = props.state;
    final cubit = props.cubit;
    final isPlaying = state.isPlaying;
    final hasPrev = state.hasPreviousNeighbour;
    final hasNext = state.hasNextNeighbour;
    final keyHeight = isTablet ? 62.0 : (isCompact ? 50.0 : 56.0);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: palette.keyTray,
        borderRadius: AppRadii.r12All,
        border: Border.all(color: palette.bayBorder, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: AppColors.scrimAt(palette.isDark ? 0.65 : 0.20),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
          if (customGlow)
            BoxShadow(
              color: props.activeColor.withValues(alpha: 0.28),
              blurRadius: 20,
              spreadRadius: 1,
            ),
        ],
      ),
      child: Row(
        children: [
          // 1. REW / Previous Key (<<)
          Expanded(
            child: _MechanicalDeckKey(
              icon: Icons.fast_rewind_rounded,
              legend: 'REW',
              semanticLabel: context.l10n.previous,
              height: keyHeight,
              palette: palette,
              isDepressed: false,
              enabled: hasPrev,
              ledColor: palette.ledAmber,
              onTap: hasPrev
                  ? () {
                      PulsrHaptics.selection();
                      cubit.previous();
                    }
                  : null,
            ),
          ),
          const SizedBox(width: AppSpacing.s4),

          // 2. PLAY Key (▶) — latches down with glowing green LED strip when playing
          Expanded(
            flex: 2,
            child: _MechanicalDeckKey(
              icon: Icons.play_arrow_rounded,
              legend: 'PLAY',
              semanticLabel: context.l10n.play,
              height: keyHeight,
              palette: palette,
              isDepressed: isPlaying,
              enabled: true,
              ledColor: palette.ledGreen,
              isPrimaryKey: true,
              onTap: () {
                PulsrHaptics.light();
                if (!isPlaying) {
                  cubit.play();
                }
              },
            ),
          ),
          const SizedBox(width: AppSpacing.s4),

          // 3. PAUSE Key (❚❚) — latches down with glowing amber LED strip when paused
          Expanded(
            flex: 2,
            child: _MechanicalDeckKey(
              icon: Icons.pause_rounded,
              legend: 'PAUSE',
              semanticLabel: context.l10n.pause,
              height: keyHeight,
              palette: palette,
              isDepressed: !isPlaying,
              enabled: true,
              ledColor: palette.ledAmber,
              isPrimaryKey: true,
              onTap: () {
                PulsrHaptics.light();
                if (isPlaying) {
                  cubit.pause();
                }
              },
            ),
          ),
          const SizedBox(width: AppSpacing.s4),

          // 4. FF / Next Key (>>)
          Expanded(
            child: _MechanicalDeckKey(
              icon: Icons.fast_forward_rounded,
              legend: 'FF',
              semanticLabel: context.l10n.next,
              height: keyHeight,
              palette: palette,
              isDepressed: false,
              enabled: hasNext,
              ledColor: palette.ledAmber,
              onTap: hasNext
                  ? () {
                      PulsrHaptics.selection();
                      cubit.next();
                    }
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// Single physical beveled rectangular mechanical Walkman deck key (>= 48dp target).
class _MechanicalDeckKey extends StatelessWidget {
  final IconData icon;
  final String legend;
  final String semanticLabel;
  final double height;
  final _CassetteDeckPalette palette;
  final bool isDepressed;
  final bool enabled;
  final bool isPrimaryKey;
  final Color ledColor;
  final VoidCallback? onTap;

  const _MechanicalDeckKey({
    required this.icon,
    required this.legend,
    required this.semanticLabel,
    required this.height,
    required this.palette,
    required this.isDepressed,
    required this.enabled,
    required this.ledColor,
    required this.onTap,
    this.isPrimaryKey = false,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveHeight = math.max(height, AppSpacing.minTouchTarget);
    final iconColor = !enabled
        ? palette.secondaryInk.withValues(alpha: 0.35)
        : (isDepressed ? ledColor : palette.primaryInk);

    return Semantics(
      button: true,
      toggled: isDepressed,
      enabled: enabled,
      label: semanticLabel,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: context.motionMs(200),
        curve: context.motionCurve(PulsrMotion.enter),
        height: effectiveHeight,
        transform: Matrix4.translationValues(0, isDepressed ? 1.5 : 0.0, 0),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDepressed
                ? [palette.keyDepressedTop, palette.keyDepressedBottom]
                : [palette.keyFaceTop, palette.keyFaceBottom],
          ),
          borderRadius: AppRadii.r8All,
          border: Border.all(
            color: isDepressed
                ? ledColor.withValues(alpha: 0.65)
                : palette.keyBorder,
            width: isDepressed ? 1.3 : 1.0,
          ),
          boxShadow: isDepressed
              ? null
              : [
                  BoxShadow(
                    color: AppColors.scrimAt(palette.isDark ? 0.50 : 0.18),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: enabled ? onTap : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xxs,
                  vertical: AppSpacing.s4,
                ),
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.15,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Glowing active key LED strip along top edge
                      Container(
                        width: isPrimaryKey ? 26 : 16,
                        height: 3.0,
                        decoration: BoxDecoration(
                          borderRadius: AppRadii.full,
                          color: isDepressed
                              ? ledColor
                              : palette.secondaryInk.withValues(alpha: 0.18),
                          boxShadow: isDepressed
                              ? [
                                  BoxShadow(
                                    color: ledColor.withValues(alpha: 0.85),
                                    blurRadius: 6,
                                    spreadRadius: 0.5,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Icon(
                            icon,
                            size: isPrimaryKey ? 24 : 20,
                            color: iconColor,
                          ),
                        ),
                      ),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            legend,
                            maxLines: 1,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: AppFontSize.caption,
                              fontWeight: FontWeight.w800,
                              letterSpacing: AppTracking.overline,
                              color: isDepressed
                                  ? ledColor
                                  : palette.secondaryInk.withValues(
                                      alpha: enabled ? 0.82 : 0.35,
                                    ),
                            ),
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
      ),
    );
  }
}

/// Mechanical deck function switches row: Shuffle, Repeat, Lyrics, Queue, Tools.
class _CassetteFunctionSwitches extends StatelessWidget {
  final PlayerThemeProps props;
  final _CassetteDeckPalette palette;
  final bool isInSplitView;

  const _CassetteFunctionSwitches({
    required this.props,
    required this.palette,
    required this.isInSplitView,
  });

  @override
  Widget build(BuildContext context) {
    final state = props.state;
    final cubit = props.cubit;
    final isShuffle = state.isShuffle;
    final repeatMode = state.repeatMode;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s2,
      ),
      decoration: BoxDecoration(
        color: palette.panelSurface.withValues(alpha: 0.85),
        borderRadius: AppRadii.r12All,
        border: Border.all(color: palette.panelBorder, width: 1.0),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _CassetteMicroSwitch(
              icon: Icons.shuffle_rounded,
              tooltip: context.l10n.shuffle,
              isActive: isShuffle,
              palette: palette,
              onTap: () {
                PulsrHaptics.selection();
                cubit.toggleShuffle();
              },
            ),
            const SizedBox(width: AppSpacing.xxs),
            _CassetteMicroSwitch(
              icon: repeatMode == PlayerRepeatMode.one
                  ? Icons.repeat_one_rounded
                  : Icons.repeat_rounded,
              tooltip: context.l10n.repeat,
              isActive: repeatMode != PlayerRepeatMode.off,
              palette: palette,
              onTap: () {
                PulsrHaptics.selection();
                cubit.toggleRepeat();
                final nextMode = switch (repeatMode) {
                  PlayerRepeatMode.off => PlayerRepeatMode.all,
                  PlayerRepeatMode.all => PlayerRepeatMode.one,
                  PlayerRepeatMode.one => PlayerRepeatMode.off,
                };
                final nextLabel = switch (nextMode) {
                  PlayerRepeatMode.one => context.l10n.repeatOne,
                  PlayerRepeatMode.all => context.l10n.repeatAll,
                  PlayerRepeatMode.off => context.l10n.repeatOff,
                };
                PulsrToast.show(
                  context,
                  message: nextLabel,
                  icon: nextMode == PlayerRepeatMode.one
                      ? Icons.repeat_one_rounded
                      : Icons.repeat_rounded,
                  duration: const Duration(milliseconds: 1200),
                );
              },
            ),
            if (!isInSplitView) ...[
              const SizedBox(width: AppSpacing.xxs),
              _CassetteMicroSwitch(
                icon: Icons.lyrics_rounded,
                tooltip: context.l10n.lyrics,
                isActive: state.isLyricsVisible,
                palette: palette,
                onTap: () {
                  PulsrHaptics.selectionClick();
                  cubit.toggleLyricsVisibility();
                },
              ),
              const SizedBox(width: AppSpacing.xxs),
              _CassetteMicroSwitch(
                icon: Icons.queue_music_rounded,
                tooltip: context.l10n.queue,
                isActive: state.isQueueVisible,
                palette: palette,
                onTap: () {
                  PulsrHaptics.selectionClick();
                  cubit.toggleQueueVisibility();
                },
              ),
            ],
            const SizedBox(width: AppSpacing.xxs),
            PlayerToolsTriggerButton(
              props: props,
              iconColor: palette.secondaryInk,
              backgroundColor: palette.keyFaceBottom.withValues(alpha: 0.45),
              borderColor: palette.panelBorder,
            ),
          ],
        ),
      ),
    );
  }
}

/// Tactile rectangular mechanical toggle switch (>= 48dp hit target).
class _CassetteMicroSwitch extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool isActive;
  final _CassetteDeckPalette palette;
  final VoidCallback onTap;

  const _CassetteMicroSwitch({
    required this.icon,
    required this.tooltip,
    required this.isActive,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeLed = palette.ledGreen;
    return Semantics(
      button: true,
      toggled: isActive,
      label: tooltip,
      excludeSemantics: true,
      child: Material(
        color: isActive
            ? activeLed.withValues(alpha: 0.14)
            : palette.keyFaceBottom.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.r8All,
          side: BorderSide(
            color: isActive
                ? activeLed.withValues(alpha: 0.55)
                : palette.panelBorder,
            width: 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: AppSpacing.minTouchTarget,
            height: AppSpacing.minTouchTarget,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: isActive ? activeLed : palette.secondaryInk,
                ),
                if (isActive)
                  Positioned(
                    bottom: 6,
                    child: Container(
                      width: 10,
                      height: 2.5,
                      decoration: BoxDecoration(
                        borderRadius: AppRadii.full,
                        color: activeLed,
                        boxShadow: [
                          BoxShadow(
                            color: activeLed.withValues(alpha: 0.8),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
