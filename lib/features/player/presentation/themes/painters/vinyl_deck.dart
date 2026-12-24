part of '../vinyl_player_theme.dart';

/// Turntable hero stage: platter, spinning record, tonearm and hardware RPM LED badge.
class _VinylTurntableDeck extends StatefulWidget {
  final PlayerThemeProps props;
  final bool isTablet;
  final bool isLandscape;
  final AnimationController rotationController;
  final Animation<double> tonearmAnimation;
  final double plinthRadius;
  final bool ambientGlow;

  const _VinylTurntableDeck({
    required this.props,
    required this.isTablet,
    required this.isLandscape,
    required this.rotationController,
    required this.tonearmAnimation,
    required this.plinthRadius,
    required this.ambientGlow,
  });

  @override
  State<_VinylTurntableDeck> createState() => _VinylTurntableDeckState();
}

class _VinylTurntableDeckState extends State<_VinylTurntableDeck> {
  // One revolution of the record carries 1.8 s at 33 1/3 RPM, so the platter is
  // dragged at the speed the disc actually spins.
  final PlatterScrubController _scrub = PlatterScrubController(
    secondsPerTurn: PlatterScrubController.vinylSecondsPerTurn,
  );

  @override
  void didUpdateWidget(covariant _VinylTurntableDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.props.state.currentSong?.id !=
        widget.props.state.currentSong?.id) {
      _scrub.cancel();
    }
  }

  @override
  void dispose() {
    _scrub.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surface = context.playerSurfacePalette;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final props = widget.props;
    final state = props.state;
    final cubit = props.cubit;
    final activeColor = props.activeColor;
    final warmAmber = Color.lerp(AppColors.amberDeep, activeColor, 0.32)!;
    final brassBorder = Color.lerp(
      PlayerMaterialColors.cassetteShellBorder,
      AppColors.giltGold,
      0.24,
    )!;
    final plinthStart = Color.lerp(
      PlayerMaterialColors.deckGradStart,
      AppColors.onGiltDark,
      0.34,
    )!;
    final plinthMid = Color.lerp(
      PlayerMaterialColors.deckGradMid,
      AppColors.onGiltDark,
      0.28,
    )!;
    final plinthEnd = Color.lerp(
      PlayerMaterialColors.deckGradEnd,
      AppColors.onGiltDark,
      0.22,
    )!;
    final song = state.currentSong;
    // The record label and the ring framing it must share one radius, or a
    // Theme Studio radius would round the clip but leave the frame circular.
    final artRadius = resolveCustomRadius(context, 999);
    final effectivePlinthRadius = widget.plinthRadius.clamp(8.0, 36.0);

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: context.isLandscape ? 300 : (context.isTablet ? 460 : 370),
          maxWidth: context.isLandscape ? 320 : (context.isTablet ? 480 : 390),
        ),
        child: AspectRatio(
          aspectRatio: 1.04,
          child: LayoutBuilder(
            builder: (context, deckConstraints) {
              final w = deckConstraints.maxWidth;
              final h = deckConstraints.maxHeight;

              // Vinyl record geometry
              final vinylSize = w * 0.70;
              final vinylLeft = w * 0.05;
              final vinylTop = (h - vinylSize) / 2;

              // Tonearm geometry
              final pivotOffset = Offset(w * 0.81, h * 0.19);
              final armLength = w * 0.46;

              // The disc content never changes while spinning, so build it once
              // and let the compositor rotate a cached layer instead of
              // repainting grooves and artwork on every animation tick.
              final vinylDisc = RepaintBoundary(
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: surface.vinylGroove,
                    boxShadow: [
                      BoxShadow(
                        color: surface.shadowAt(0.54),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: CustomPaint(
                    painter: _VinylGroovesPainter(
                      activeColor: warmAmber,
                      surface: surface,
                    ),
                    child: Center(
                      // Center Album Artwork
                      child: Container(
                        width: vinylSize * 0.44,
                        height: vinylSize * 0.44,
                        decoration: BoxDecoration(
                          borderRadius: AppRadii.circular(artRadius),
                          border: Border.all(
                            color: AppColors.giltGold.withValues(alpha: 0.42),
                            width: 1.5,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (song != null)
                              CachedArtwork(
                                id: song.id,
                                albumId: song.albumId,
                                remoteUrl:
                                    song.remoteArtworkUrl ?? song.artworkUri,
                                type: ArtworkType.AUDIO,
                                size: vinylSize * 0.44,
                                borderRadius: artRadius,
                                highQuality: true,
                                fallbackIcon: Icons.music_note_rounded,
                              ),
                            // Center Brass-Trimmed Spindle Hole
                            Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    AppColors.onGiltLight,
                                    surface.platterMetal,
                                    surface.vinylGroove,
                                  ],
                                  stops: const [0.0, 0.58, 1.0],
                                ),
                                border: Border.all(
                                  color: AppColors.giltGold
                                      .withValues(alpha: 0.45),
                                  width: 1,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );

              // A tap on the deck toggles lyrics like every other theme — the
              // transport owns play/pause — so the stage describes itself as an
              // image instead of posing as a button. The platter below is the
              // deck's single control: an analog scrub published as a slider.
              return Semantics(
                container: true,
                image: true,
                label: playerArtworkSemanticLabel(context, song),
                hint: '${context.l10n.gestureArtworkDoubleTapTitle} — '
                    '${context.l10n.lyrics}',
                child: PlayerGestureScope(
                  behavior: HitTestBehavior.deferToChild,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          plinthStart,
                          plinthMid,
                          plinthEnd,
                        ],
                      ),
                      borderRadius: AppRadii.circular(effectivePlinthRadius),
                      border: Border.all(
                        color: brassBorder,
                        width: 1.6,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.scrim,
                          blurRadius: 28,
                          spreadRadius: 2,
                          offset: const Offset(0, 12),
                        ),
                        BoxShadow(
                          color: (widget.ambientGlow ? activeColor : warmAmber)
                              .withValues(
                            alpha: widget.ambientGlow ? 0.24 : 0.10,
                          ),
                          blurRadius: widget.ambientGlow ? 38 : 30,
                          spreadRadius: widget.ambientGlow ? 1 : -4,
                        ),
                      ],
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // 0. Subtle brushed metal sheen across plinth face
                        Positioned.fill(
                          child: IgnorePointer(
                            child: ClipRRect(
                              borderRadius:
                                  AppRadii.circular(effectivePlinthRadius),
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: _PlinthBrushedOverlayPainter(
                                    highlight: AppColors.onGiltLight
                                        .withValues(alpha: 0.045),
                                    brassCorner: AppColors.giltGold
                                        .withValues(alpha: 0.36),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        // 1. Plinth Studio Branding & Active Power LED
                        PositionedDirectional(
                          top: 13,
                          start: 16,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: state.isPlaying
                                      ? AppColors.amberDeep
                                      : surface.specularAt(0.24),
                                  boxShadow: state.isPlaying
                                      ? [
                                          BoxShadow(
                                            color: AppColors.amberDeep
                                                .withValues(alpha: 0.85),
                                            blurRadius: 7,
                                            spreadRadius: 1.5,
                                          ),
                                        ]
                                      : null,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.s6),
                              ExcludeSemantics(
                                child: Text(
                                  context.l10n.vinylDirectDrive,
                                  style: TextStyle(
                                    fontSize: AppFontSize.micro,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: AppTracking.wide,
                                    color: surface.mutedInk,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // 2. Platter Strobe Rim
                        PositionedDirectional(
                          start: vinylLeft - 4,
                          top: vinylTop - 4,
                          width: vinylSize + 8,
                          height: vinylSize + 8,
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _PlatterStrobePainter(
                                activeColor: warmAmber,
                                isPlaying: state.isPlaying,
                                surface: surface,
                              ),
                            ),
                          ),
                        ),

                        // 3. Spinning Vinyl Record & Platter Scrubbing
                        PositionedDirectional(
                          start: vinylLeft,
                          top: vinylTop,
                          width: vinylSize,
                          height: vinylSize,
                          child: PlatterScrubSemantics(
                            cubit: cubit,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onPanStart: (d) =>
                                  _scrub.start(d.localPosition, vinylSize),
                              onPanUpdate: (d) =>
                                  _scrub.update(d.localPosition, vinylSize),
                              onPanEnd: (_) {
                                final current = widget.props.cubit.state;
                                _scrub.end(
                                  position: current.position,
                                  duration: current.duration,
                                  onSeek: widget.props.cubit.seek,
                                );
                              },
                              onPanCancel: _scrub.cancel,
                              child: RepaintBoundary(
                                child: AnimatedBuilder(
                                  // The drag phase and the spin phase are one
                                  // transform, so both are merged listenables.
                                  animation: Listenable.merge(
                                    [widget.rotationController, _scrub],
                                  ),
                                  child: vinylDisc,
                                  builder: (context, child) {
                                    final totalPhase =
                                        (widget.rotationController.value +
                                                _scrub.turnOffset) %
                                            1.0;
                                    return Transform.rotate(
                                      angle: totalPhase * 2 * math.pi,
                                      child: child,
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                        ),

                        // 3b. Anchored specular sheen (does not spin with the
                        // record; painted once instead of every frame).
                        PositionedDirectional(
                          start: vinylLeft,
                          top: vinylTop,
                          width: vinylSize,
                          height: vinylSize,
                          child: IgnorePointer(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _VinylSheenPainter(
                                  labelRatio: 0.44,
                                ),
                              ),
                            ),
                          ),
                        ),

                        // 3c. Real-time analog scrub delta pill indicator
                        PositionedDirectional(
                          start: vinylLeft,
                          top: vinylTop,
                          width: vinylSize,
                          height: vinylSize,
                          child: IgnorePointer(
                            child: Center(
                              child: PlatterScrubPill(
                                controller: _scrub,
                                activeColor: warmAmber,
                              ),
                            ),
                          ),
                        ),

                        // 4. Animated Tonearm Assembly Layer
                        Positioned.fill(
                          child: IgnorePointer(
                            child: RepaintBoundary(
                              child:
                                  BlocSelector<PlayerCubit, PlayerState, int>(
                                selector: (s) => s.duration.inMilliseconds > 0
                                    ? ((s.position.inMilliseconds /
                                                s.duration.inMilliseconds) *
                                            120)
                                        .round()
                                    : 0,
                                builder: (context, step) {
                                  final progress =
                                      (step / 120.0).clamp(0.0, 1.0);
                                  final playAngle = 0.35 + (progress * 0.14);
                                  return AnimatedBuilder(
                                    animation: Listenable.merge(
                                      [widget.tonearmAnimation, _scrub],
                                    ),
                                    builder: (context, child) {
                                      final currentAngle = -0.06 +
                                          ((playAngle - (-0.06)) *
                                              widget.tonearmAnimation.value) +
                                          _scrub.tonearmSway;

                                      return CustomPaint(
                                        painter: _TonearmPainter(
                                          pivot: pivotOffset,
                                          angle: currentAngle,
                                          activeColor: warmAmber,
                                          armLength: armLength,
                                          liftProgress:
                                              widget.tonearmAnimation.value,
                                          surface: surface,
                                          isRtl: isRtl,
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                            ),
                          ),
                        ),

                        // 5. Crisp Hardware 33⅓ RPM / STANDBY LED Indicator
                        PositionedDirectional(
                          bottom: 12,
                          start: 14,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.s8,
                              vertical: AppSpacing.xxs,
                            ),
                            decoration: BoxDecoration(
                              color: state.isPlaying
                                  ? AppColors.amberDeep.withValues(alpha: 0.16)
                                  : surface.tapeWindow,
                              borderRadius: AppRadii.r6All,
                              border: Border.all(
                                color: state.isPlaying
                                    ? AppColors.amberDeep
                                        .withValues(alpha: 0.65)
                                    : PlayerMaterialColors.recordRim,
                                width: 1,
                              ),
                              boxShadow: state.isPlaying
                                  ? [
                                      BoxShadow(
                                        color: AppColors.amberDeep
                                            .withValues(alpha: 0.28),
                                        blurRadius: 10,
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: state.isPlaying
                                        ? AppColors.amberDeep
                                        : surface.mutedInk
                                            .withValues(alpha: 0.38),
                                    boxShadow: state.isPlaying
                                        ? [
                                            BoxShadow(
                                              color: AppColors.amberDeep
                                                  .withValues(alpha: 0.90),
                                              blurRadius: 6,
                                              spreadRadius: 1,
                                            ),
                                          ]
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.s6),
                                Icon(
                                  state.isPlaying
                                      ? Icons.speed_rounded
                                      : Icons.pause_circle_outline_rounded,
                                  size: 11,
                                  color: state.isPlaying
                                      ? AppColors.amberDeep
                                      : surface.mutedInk,
                                ),
                                const SizedBox(width: AppSpacing.xxs),
                                ExcludeSemantics(
                                  child: Text(
                                    state.isPlaying
                                        ? context.l10n.vinylSpeedRpm
                                        : context.l10n.dspStandby,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: AppFontSize.caption,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: AppTracking.overline,
                                      color: state.isPlaying
                                          ? AppColors.onGiltLight
                                          : surface.mutedInk,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
