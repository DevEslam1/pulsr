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

        // Deep surface canvas subtly tinted with the active song's Aura accent.
        final surfaceStart = Color.alphaBlend(
          gilt.withValues(alpha: p.isDark ? 0.08 : 0.06),
          p.surfaceContainerHigh,
        );
        final surfaceEnd = Color.alphaBlend(
          gilt.withValues(alpha: p.isDark ? 0.04 : 0.02),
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
                                color: gilt.withValues(alpha: 0.22),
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
                    // Text column gets generous width while staying clear of
                    // the focal subject on the trailing side.
                    final trailingReserved = (constraints.maxWidth *
                            (isWide ? 0.34 : (isCompact ? 0.34 : 0.37)))
                        .clamp(100.0, 180.0)
                        .toDouble();
                    final leadingPadding = isCompact ? 16.0 : 18.0;
                    // Deep neutral scrim subtly harmonized with the active Aura accent.
                    final scrimBase = p.isDark
                        ? Color.alphaBlend(
                            gilt.withValues(alpha: 0.05),
                            AppColors.radioScrimBase,
                          )
                        : p.surfaceContainerHigh;

                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        // ── 100% Full-bleed panoramic artwork across the card ──
                        Positioned.fill(
                          child: isNetwork
                              ? CachedArtwork(
                                  id: 0,
                                  remoteUrl: item.artworkAsset,
                                  size: constraints.maxWidth,
                                  fallbackIcon: Icons.radio_rounded,
                                )
                              : AnimatedBuilder(
                                  animation: pageController,
                                  builder: (context, _) {
                                    double v = 0.0;
                                    if (PulsrMotion.shouldAnimate(context) &&
                                        pageController.hasClients &&
                                        pageController
                                            .position.haveDimensions) {
                                      v = ((pageController.page ??
                                                  pageController.initialPage
                                                      .toDouble()) -
                                              pageIndex)
                                          .clamp(-1.0, 1.0)
                                          .toDouble();
                                    }
                                    final ax = isHomeCard
                                        ? (0.85 - v * 0.22)
                                            .clamp(-1.0, 1.0)
                                            .toDouble()
                                        : (v * -0.22)
                                            .clamp(-1.0, 1.0)
                                            .toDouble();
                                    return Image.asset(
                                      item.artworkAsset,
                                      fit: BoxFit.cover,
                                      alignment: Alignment(
                                        ax,
                                        isHomeCard ? -0.12 : -0.15,
                                      ),
                                      errorBuilder: (_, __, ___) => Container(
                                        color: gilt.withValues(alpha: 0.14),
                                        child: Icon(
                                          Icons.radio_rounded,
                                          size: 44,
                                          color: gilt.withValues(alpha: 0.35),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                        // ── Seamless cinematic directional scrim (zero seam) ──
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: AlignmentDirectional.centerStart,
                                  end: AlignmentDirectional.centerEnd,
                                  colors: [
                                    scrimBase.withValues(
                                      alpha: p.isDark ? 0.90 : 0.88,
                                    ),
                                    scrimBase.withValues(
                                      alpha: p.isDark ? 0.76 : 0.72,
                                    ),
                                    scrimBase.withValues(
                                      alpha: p.isDark ? 0.34 : 0.24,
                                    ),
                                    AppColors.fadeStopTransparent,
                                  ],
                                  stops: const [0.0, 0.38, 0.64, 0.92],
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Subtle bottom vignette for depth & clean card edge.
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    AppColors.fadeStopTransparent,
                                    scrimBase.withValues(
                                      alpha: p.isDark ? 0.45 : 0.18,
                                    ),
                                  ],
                                  stops: const [0.55, 1.0],
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Top specular hairline with a warm champagne sheen.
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
                                        ? AppColors.specularAt(0.10)
                                        : AppColors.scrimAt(0.04),
                                    gilt.withValues(
                                        alpha: isPlaying ? 0.55 : 0.30),
                                    p.isDark
                                        ? AppColors.specularAt(0.10)
                                        : AppColors.scrimAt(0.04),
                                    AppColors.fadeStopTransparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        // ── Editorial column ─────────────────────────────────
                        ClipRect(
                          child: Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                              leadingPadding,
                              14,
                              trailingReserved,
                              14,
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
                                                : gilt.withValues(alpha: 0.12),
                                            borderRadius:
                                                AppRadii.circular(999),
                                            border: Border.all(
                                              color: isPlaying
                                                  ? p.accent
                                                      .withValues(alpha: 0.40)
                                                  : gilt.withValues(
                                                      alpha: 0.24),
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
                                                  color: gilt,
                                                ),
                                                const SizedBox(width: 4.5),
                                                Flexible(
                                                  child: Text(
                                                    badgeText ?? defaultBadge,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: gilt,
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
                                    fontSize: AppFontSize.bodyLarge - 1.0,
                                    fontWeight: FontWeight.w800,
                                    height: 1.2,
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
