part of 'quran_radio_hero_carousel.dart';

/// The individual mihrab hero card for a single Quran station.
class _QuranHeroCard extends StatelessWidget {
  final QuranHeroItem item;
  final PageController pageController;
  final int pageIndex;
  final bool isPinned;
  final VoidCallback onTap;
  final void Function(bool isCurrent) onPlayPressed;
  final VoidCallback onLongPress;

  const _QuranHeroCard({
    required this.item,
    required this.pageController,
    required this.pageIndex,
    required this.isPinned,
    required this.onTap,
    required this.onPlayPressed,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final gilt = _giltOf(context);
    final onGilt = _onGilt(gilt);
    final isCapsule = context.isCapsuleButtons;

    return BlocBuilder<PlayerCubit, PlayerState>(
      buildWhen: (prev, curr) {
        final wasCurrent = prev.currentSong?.path == item.station.url;
        final isCurrent = curr.currentSong?.path == item.station.url;
        return wasCurrent != isCurrent ||
            (isCurrent &&
                (prev.isPlaying != curr.isPlaying ||
                    prev.isBuffering != curr.isBuffering ||
                    prev.currentSong?.album != curr.currentSong?.album));
      },
      builder: (context, playerState) {
        final isArabic = Localizations.localeOf(context).languageCode == 'ar';
        final isCurrent = playerState.currentSong?.path == item.station.url;
        final isPlaying = isCurrent && playerState.isPlaying;
        final isBuffering = isCurrent && playerState.isBuffering;
        final rawIcyTitle =
            isCurrent ? (playerState.currentSong?.album.trim() ?? '') : '';
        final defaultSubtitle = item.getSubtitle(isArabic);
        final displaySubtitle =
            rawIcyTitle.isNotEmpty ? rawIcyTitle : defaultSubtitle;
        final reciterTitle = item.getReciterTitle(isArabic);
        final badgeText = item.getBadgeText(isArabic);
        final defaultBadge = context.l10n.holyQuranRadio;

        // Cool accent wash on the editorial side, warm gilt wash toward the niche.
        final surfaceStart = Color.alphaBlend(
          p.accent.withValues(alpha: p.isDark ? 0.085 : 0.055),
          p.surfaceContainerHigh,
        );
        final surfaceEnd = Color.alphaBlend(
          gilt.withValues(alpha: p.isDark ? 0.08 : 0.05),
          p.surfaceContainer,
        );
        final isHomeCard = item.artworkAsset.contains('home card') ||
            item.artworkAsset.contains('home_card');
        final isNetwork = item.artworkAsset.startsWith('http://') ||
            item.artworkAsset.startsWith('https://');
        final ctaRadius = isCapsule
            ? context.buttonRadius(rectRadius: 12.0)
            : AppRadii.circular(999);

        return Semantics(
          button: true,
          label: '$reciterTitle, $displaySubtitle. '
              '${isPlaying ? context.l10n.radioNowPlayingSemantics : context.l10n.radioTapToPlaySemantics}',
          child: Material(
            color: AppColors.fadeStopTransparent,
            borderRadius: AppRadii.r24All,
            child: InkWell(
              borderRadius: AppRadii.r24All,
              onTap: onTap,
              onLongPress: onLongPress,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: [surfaceStart, surfaceEnd],
                  ),
                  borderRadius: AppRadii.r24All,
                  boxShadow: p.isCalmDensity
                      ? null
                      : (isPlaying
                          ? [
                              BoxShadow(
                                color: p.accent.withValues(alpha: 0.24),
                                blurRadius: 22,
                                spreadRadius: -2,
                                offset: const Offset(0, 6),
                              ),
                              ...PulsrElevation.level2(context),
                            ]
                          : PulsrElevation.level2(context)),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 500;
                    final isCompact = constraints.maxWidth < 310;
                    final archFraction =
                        isWide ? 0.33 : (isCompact ? 0.34 : 0.35);
                    final archWidth = (constraints.maxWidth * archFraction)
                        .clamp(104.0, 168.0)
                        .toDouble();
                    const archEndInset = 8.0;
                    const textArchGap = 14.0;
                    final trailingReserved =
                        archWidth + archEndInset + textArchGap;
                    final leadingPadding = isCompact ? 14.0 : 16.0;
                    final textDir = Directionality.of(context);

                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        // Etched khatam lattice — static, repaint-bounded.
                        Positioned.fill(
                          child: IgnorePointer(
                            child: ExcludeSemantics(
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: _KhatamLatticePainter(
                                    color: gilt.withValues(
                                      alpha: p.isDark ? 0.05 : 0.045,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Warm ambient aura behind the niche.
                        if (!p.isCalmDensity)
                          PositionedDirectional(
                            end: -16,
                            top: -16,
                            bottom: -16,
                            width: archWidth + 36,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: RadialGradient(
                                    colors: [
                                      gilt.withValues(
                                        alpha: isPlaying ? 0.24 : 0.13,
                                      ),
                                      AppColors.fadeStopTransparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        // ── Mihrab niche: arch-clipped artwork + gilt rim ────
                        PositionedDirectional(
                          end: archEndInset,
                          top: 8,
                          bottom: 8,
                          width: archWidth,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipPath(
                                clipper: _MihrabClipper(),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (isNetwork)
                                      CachedArtwork(
                                        id: 0,
                                        remoteUrl: item.artworkAsset,
                                        size: archWidth,
                                        fallbackIcon: Icons.radio_rounded,
                                      )
                                    else
                                      // Parallax framing: the panoramic scene
                                      // drifts gently against the swipe.
                                      AnimatedBuilder(
                                        animation: pageController,
                                        builder: (context, _) {
                                          double v = 0.0;
                                          if (PulsrMotion.shouldAnimate(
                                                  context) &&
                                              pageController.hasClients &&
                                              pageController
                                                  .position.haveDimensions) {
                                            v = ((pageController.page ??
                                                        pageController
                                                            .initialPage
                                                            .toDouble()) -
                                                    pageIndex)
                                                .clamp(-1.0, 1.0)
                                                .toDouble();
                                          }
                                          final ax = isHomeCard
                                              ? (1.0 - v * 0.30)
                                                  .clamp(-1.0, 1.0)
                                                  .toDouble()
                                              : (v * -0.25)
                                                  .clamp(-1.0, 1.0)
                                                  .toDouble();
                                          return Image.asset(
                                            item.artworkAsset,
                                            fit: BoxFit.cover,
                                            alignment: Alignment(
                                              ax,
                                              isHomeCard ? 0.0 : -0.15,
                                            ),
                                            errorBuilder: (_, __, ___) =>
                                                Container(
                                              color: p.accentContainer
                                                  .withValues(alpha: 0.2),
                                              child: Icon(
                                                Icons.radio_rounded,
                                                size: 44,
                                                color: p.accent
                                                    .withValues(alpha: 0.3),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    // Directional leading-edge fade blends the
                                    // arched artwork organically into the canvas
                                    // (mirrors automatically in RTL).
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin:
                                              AlignmentDirectional.centerStart,
                                          end: AlignmentDirectional.centerEnd,
                                          colors: [
                                            surfaceEnd.withValues(
                                              alpha: p.isDark ? 0.60 : 0.38,
                                            ),
                                            surfaceEnd.withValues(
                                              alpha: p.isDark ? 0.20 : 0.10,
                                            ),
                                            AppColors.fadeStopTransparent,
                                          ],
                                          stops: const [0.0, 0.24, 0.56],
                                        ),
                                      ),
                                    ),
                                    // Depth scrim toward the niche floor.
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            AppColors.fadeStopTransparent,
                                            surfaceEnd.withValues(
                                              alpha: p.isDark ? 0.40 : 0.18,
                                            ),
                                          ],
                                          stops: const [0.56, 1.0],
                                        ),
                                      ),
                                    ),
                                    if (isPlaying)
                                      DecoratedBox(
                                        decoration: BoxDecoration(
                                          color:
                                              p.accent.withValues(alpha: 0.05),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              // Animated directional gilt rim + broadcast glow.
                              IgnorePointer(
                                child: TweenAnimationBuilder<double>(
                                  tween:
                                      Tween<double>(end: isPlaying ? 1.0 : 0.0),
                                  duration: context.motion(PulsrMotion.layout),
                                  builder: (context, glow, _) {
                                    return CustomPaint(
                                      painter: _MihrabRimPainter(
                                        color: gilt,
                                        glow: p.isCalmDensity ? 0.0 : glow,
                                        textDirection: textDir,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Top specular hairline with a gilt heart.
                        PositionedDirectional(
                          top: 0,
                          start: 18,
                          end: 18,
                          child: IgnorePointer(
                            child: Container(
                              height: 1.0,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    AppColors.fadeStopTransparent,
                                    p.isDark
                                        ? AppColors.specularAt(0.11)
                                        : AppColors.scrimAt(0.04),
                                    gilt.withValues(
                                        alpha: isPlaying ? 0.58 : 0.34),
                                    p.isDark
                                        ? AppColors.specularAt(0.11)
                                        : AppColors.scrimAt(0.04),
                                    AppColors.fadeStopTransparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Large star seal watermark on the leading floor.
                        PositionedDirectional(
                          start: -16,
                          bottom: -20,
                          child: ExcludeSemantics(
                            child: _StarGlyph(
                              size: 96,
                              color: p.accent
                                  .withValues(alpha: isPlaying ? 0.07 : 0.04),
                            ),
                          ),
                        ),
                        // ── Editorial column ─────────────────────────────────
                        ClipRect(
                          child: Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                              leadingPadding,
                              12,
                              trailingReserved,
                              12,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Overline: live badge / category seal + pin.
                                Row(
                                  children: [
                                    Flexible(
                                      child: AnimatedSwitcher(
                                        duration:
                                            context.motion(PulsrMotion.layout),
                                        child: Container(
                                          key: ValueKey<bool>(isPlaying),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isPlaying
                                                ? p.accent
                                                    .withValues(alpha: 0.18)
                                                : p.accent
                                                    .withValues(alpha: 0.10),
                                            borderRadius:
                                                AppRadii.circular(999),
                                            border: Border.all(
                                              color: p.accent.withValues(
                                                alpha: isPlaying ? 0.42 : 0.22,
                                              ),
                                              width: 0.8,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (isPlaying) ...[
                                                const _PulsingLiveDot(),
                                                const SizedBox(width: 5),
                                                Flexible(
                                                  child: Text(
                                                    context.l10n
                                                        .radioLiveOnAirBadge,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: p.accent,
                                                      fontSize:
                                                          AppFontSize.caption,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      letterSpacing: 0.45,
                                                    ),
                                                  ),
                                                ),
                                              ] else ...[
                                                _StarGlyph(
                                                  size: 10,
                                                  color: p.accent,
                                                ),
                                                const SizedBox(width: 4.5),
                                                Flexible(
                                                  child: Text(
                                                    badgeText ?? defaultBadge,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: p.accent,
                                                      fontSize:
                                                          AppFontSize.caption,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      letterSpacing: 0.3,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (isPinned) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: gilt.withValues(alpha: 0.14),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: gilt.withValues(alpha: 0.35),
                                            width: 0.7,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.push_pin_rounded,
                                          size: 10,
                                          color: gilt,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 6),
                                // Station / reciter editorial 2-line title.
                                Text(
                                  reciterTitle,
                                  key:
                                      ValueKey('hero_title_${item.station.id}'),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.start,
                                  textDirection: isArabic
                                      ? TextDirection.rtl
                                      : TextDirection.ltr,
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: AppFontSize.bodyLarge,
                                    fontWeight: FontWeight.w800,
                                    height: 1.18,
                                    letterSpacing: AppTracking.title,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                // Subtitle / live ICY surah readout.
                                Row(
                                  children: [
                                    if (isPlaying)
                                      Padding(
                                        padding:
                                            const EdgeInsetsDirectional.only(
                                                end: 4.5),
                                        child: Icon(
                                          Icons.graphic_eq_rounded,
                                          size: 13,
                                          color: p.accent,
                                        ),
                                      ),
                                    Expanded(
                                      child: Text(
                                        displaySubtitle,
                                        key: ValueKey(
                                            'hero_sub_${item.station.id}'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.start,
                                        textDirection: isArabic
                                            ? TextDirection.rtl
                                            : TextDirection.ltr,
                                        style: TextStyle(
                                          color: isPlaying
                                              ? p.accent
                                              : p.textSecondary,
                                          fontSize: AppFontSize.label,
                                          fontWeight: isPlaying
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          height: 1.25,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                // ── Gilt transport row ─────────────────────────
                                Row(
                                  children: [
                                    Flexible(
                                      child: ExcludeSemantics(
                                        child: Material(
                                          color: AppColors.fadeStopTransparent,
                                          child: InkWell(
                                            borderRadius: ctaRadius,
                                            onTap: () =>
                                                onPlayPressed(isCurrent),
                                            child: Container(
                                              constraints: const BoxConstraints(
                                                minHeight: 35,
                                              ),
                                              padding: EdgeInsetsDirectional
                                                  .fromSTEB(
                                                isPlaying ? 11 : 10,
                                                5,
                                                isPlaying ? 11 : 14,
                                                5,
                                              ),
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  begin: AlignmentDirectional
                                                      .topStart,
                                                  end: AlignmentDirectional
                                                      .bottomEnd,
                                                  colors: [
                                                    Color.alphaBlend(
                                                      AppColors.specularAt(
                                                          0.14),
                                                      gilt,
                                                    ),
                                                    gilt,
                                                    Color.alphaBlend(
                                                      AppColors.scrimAt(0.10),
                                                      gilt,
                                                    ),
                                                  ],
                                                  stops: const [0.0, 0.48, 1.0],
                                                ),
                                                borderRadius: ctaRadius,
                                                boxShadow: p.isCalmDensity
                                                    ? null
                                                    : [
                                                        BoxShadow(
                                                          color:
                                                              gilt.withValues(
                                                            alpha: isPlaying
                                                                ? 0.34
                                                                : 0.22,
                                                          ),
                                                          blurRadius: 10,
                                                          offset: const Offset(
                                                              0, 3),
                                                        ),
                                                        BoxShadow(
                                                          color:
                                                              AppColors.scrimAt(
                                                            p.isDark
                                                                ? 0.28
                                                                : 0.12,
                                                          ),
                                                          blurRadius: 4,
                                                          offset: const Offset(
                                                              0, 1),
                                                        ),
                                                      ],
                                                border: Border.all(
                                                  color: onGilt.withValues(
                                                    alpha:
                                                        isPlaying ? 0.28 : 0.14,
                                                  ),
                                                  width: 0.85,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  if (isBuffering)
                                                    const SkeletonShimmer(
                                                      child: SkeletonBox(
                                                        width: 14,
                                                        height: 14,
                                                        radius: 7,
                                                      ),
                                                    )
                                                  else
                                                    Icon(
                                                      isPlaying
                                                          ? Icons.pause_rounded
                                                          : Icons
                                                              .play_arrow_rounded,
                                                      color: onGilt,
                                                      size: 19,
                                                    ),
                                                  if (!isPlaying) ...[
                                                    const SizedBox(width: 5),
                                                    Flexible(
                                                      child: Text(
                                                        context.l10n
                                                            .radioListenNow,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          color: onGilt,
                                                          fontSize:
                                                              AppFontSize.label,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          letterSpacing: 0.1,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (isPlaying) ...[
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Container(
                                          constraints: const BoxConstraints(
                                            minHeight: 34,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: p.accent
                                                .withValues(alpha: 0.14),
                                            borderRadius: ctaRadius,
                                            border: Border.all(
                                              color: p.accent
                                                  .withValues(alpha: 0.35),
                                              width: 0.85,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              _MiniEqualizerBars(
                                                isPlaying: true,
                                                color: p.accent,
                                              ),
                                              const SizedBox(width: 6),
                                              Flexible(
                                                child: Text(
                                                  context
                                                      .l10n.radioLiveShortBadge,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: p.accent,
                                                    fontSize:
                                                        AppFontSize.caption,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: 0.3,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Animated outer border: hairline at rest, accent on air.
                        Positioned.fill(
                          child: IgnorePointer(
                            child: AnimatedContainer(
                              duration: context.motion(PulsrMotion.layout),
                              decoration: BoxDecoration(
                                borderRadius: AppRadii.r24All,
                                border: Border.all(
                                  color: isPlaying
                                      ? p.accent.withValues(alpha: 0.72)
                                      : Color.alphaBlend(
                                          gilt.withValues(
                                            alpha: p.isDark ? 0.16 : 0.22,
                                          ),
                                          p.hairline,
                                        ),
                                  width: isPlaying ? 1.4 : 0.9,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
