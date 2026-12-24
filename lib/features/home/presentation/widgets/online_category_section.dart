import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/responsive/responsive_values.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/utils/adaptive.dart';
import '../../../../core/utils/l10n_extensions.dart';
import '../../../../core/widgets/async_state_builder.dart';
import '../../../../core/widgets/pulsr_scroll_edge_fade.dart';
import '../../../../core/widgets/pulsr_static_grid.dart';
import '../../../../core/widgets/pulsr_section_header.dart';
import '../../../../core/widgets/shimmer_skeleton.dart';
import '../../../../core/widgets/song_tile.dart';
import '../../../../core/widgets/staggered_reveal.dart';
import '../../../../domain/models/ytm_track.dart';
import '../../../player/cubit/player_cubit.dart';
import '../../../player/cubit/player_state.dart';
import '../../cubit/home_cubit.dart';
import '../../../sheets/song_options_sheet.dart';
import '../../../ytm_search/cubit/ytm_download_cubit.dart';
import '../../../ytm_search/presentation/widgets/ytm_download_button.dart';
import 'home_card_metrics.dart';
import 'trending_card.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';

class OnlineCategorySection extends StatefulWidget {
  final String title;
  final Future<List<YtmTrack>>? future;
  final HomeCategoryState? categoryState;
  final PlayerCubit playerCubit;
  final VoidCallback onRetry;
  final bool asSliver;

  const OnlineCategorySection({
    super.key,
    required this.title,
    this.future,
    this.categoryState,
    required this.playerCubit,
    required this.onRetry,
    this.asSliver = false,
  }) : assert(future != null || categoryState != null);

  @override
  State<OnlineCategorySection> createState() => _OnlineCategorySectionState();
}

class _OnlineCategorySectionState extends State<OnlineCategorySection> {
  /// One background pre-resolve of the list head per loaded category, keyed on
  /// title + first track's stable ID so unrelated rebuilds don't re-trigger it.
  String? _warmedFirstKey;

  Widget _buildStatusNotice(
    BuildContext context, {
    required PulsrPalette p,
    required IconData icon,
    required String message,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg, vertical: AppSpacing.lg),
      child: Center(
        child: Column(
          children: [
            Icon(icon, color: p.textTertiary, size: 38),
            const SizedBox(height: AppSpacing.s10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: p.textSecondary, fontSize: AppFontSize.bodySmall),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextButton.icon(
              onPressed: widget.onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.l10n.retry),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSkeleton(BuildContext context, double size, bool isTablet) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PulsrSectionHeader(title: widget.title),
        SizedBox(
          height: scaledCarouselHeight(context, isTablet),
          child: PulsrScrollEdgeFade(
            extent: 40,
            fadeColor: context.palette.bg,
            child: SkeletonShimmer(
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                addAutomaticKeepAlives: false,
                addRepaintBoundaries: true,
                padding: EdgeInsetsDirectional.fromSTEB(
                  Adaptive.pagePadding(context),
                  AppSpacing.s2,
                  Adaptive.pagePadding(context),
                  0,
                ),
                itemCount: 4,
                itemBuilder: (context, index) => Padding(
                  padding:
                      const EdgeInsetsDirectional.only(end: AppSpacing.s14),
                  child: SizedBox(
                    width: size,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(
                          width: size,
                          height: size,
                          radius: AppRadii.r18,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        SkeletonLine(width: size * 0.78, height: 13),
                        const SizedBox(height: AppSpacing.s4),
                        SkeletonLine(width: size * 0.48, height: 11),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _wrapSliverIfNeeded(Widget child) =>
      widget.asSliver ? SliverToBoxAdapter(child: child) : child;

  static const int _featuredCarouselCount = 6;

  Widget _buildLoaded(
      BuildContext context, List<YtmTrack> tracks, bool isTablet) {
    final songs = [for (final track in tracks) track.toSongData()];
    if (songs.isNotEmpty) {
      final firstId = songs.first.remoteId ?? '${songs.first.id}';
      final warmKey = '${widget.title}|$firstId';
      if (_warmedFirstKey != warmKey) {
        _warmedFirstKey = warmKey;
        // Warm the top couple of a carousel (kept low: home renders several
        // carousels, so a larger count would burst resolves across them).
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            widget.playerCubit.warmStreams(songs, count: 2);
          }
        });
      }
    }
    final ytmCubit = getIt.isRegistered<YtmDownloadCubit>()
        ? getIt<YtmDownloadCubit>()
        : null;
    final gridColumns = context.trackGridColumns;
    final isFallback = widget.categoryState?.isFallback == true;
    final featuredSongs = songs.length > _featuredCarouselCount
        ? songs.take(_featuredCarouselCount).toList(growable: false)
        : songs;
    final remainingSongs = songs.length > _featuredCarouselCount
        ? songs.skip(_featuredCarouselCount).toList(growable: false)
        : const [];
    final p = context.palette;

    final headerAndCarousel = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PulsrSectionHeader(title: widget.title),
        if (isFallback)
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              Adaptive.pagePadding(context),
              0,
              Adaptive.pagePadding(context),
              AppSpacing.xs,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.xxs,
              ),
              decoration: BoxDecoration(
                color: p.surfaceContainerHigh.withValues(alpha: 0.7),
                borderRadius: AppRadii.r12All,
                border: Border.all(
                  color: p.hairline.withValues(alpha: 0.65),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.trending_up_rounded,
                    size: 13,
                    color: p.textTertiary,
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Flexible(
                    child: Text(
                      context.l10n.browseTopChartsSongs,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.textSecondary,
                        fontSize: AppFontSize.caption,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        BlocSelector<PlayerCubit, PlayerState,
            ({int? songId, String? remoteId, bool isPlaying})>(
          bloc: widget.playerCubit,
          selector: (state) => (
            songId: state.currentSong?.id,
            remoteId: state.currentSong?.remoteId,
            isPlaying: state.isPlaying,
          ),
          builder: (context, playback) {
            return SizedBox(
              height: scaledCarouselHeight(context, isTablet),
              child: PulsrScrollEdgeFade(
                extent: 40,
                fadeColor: context.palette.bg,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  addAutomaticKeepAlives: false,
                  addRepaintBoundaries: true,
                  padding: EdgeInsetsDirectional.fromSTEB(
                    Adaptive.pagePadding(context),
                    AppSpacing.s2,
                    Adaptive.pagePadding(context),
                    0,
                  ),
                  itemCount: featuredSongs.length,
                  itemBuilder: (context, index) {
                    final song = featuredSongs[index];
                    final isCurrent = (song.remoteId != null &&
                            song.remoteId!.isNotEmpty &&
                            playback.remoteId == song.remoteId) ||
                        (playback.songId != null && playback.songId == song.id);
                    return StaggeredReveal(
                      index: index,
                      horizontal: true,
                      groupKey: songs.isEmpty ? '' : '${songs.first.id}',
                      child: TrendingCard(
                        song: song,
                        isCurrent: isCurrent,
                        isPlaying: playback.isPlaying,
                        onTap: () =>
                            widget.playerCubit.playSong(song, queue: songs),
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
        if (remainingSongs.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          PulsrSectionHeader(
              title:
                  '${context.l10n.browseTopChartsSongs} (${remainingSongs.length})'),
        ],
      ],
    );

    Widget buildSongItem(BuildContext context, int i) {
      final song = remainingSongs[i];
      return StaggeredReveal(
        index: i,
        groupKey: songs.isEmpty ? '' : '${songs.first.id}',
        child: SongTile(
          song: song,
          index: i + _featuredCarouselCount,
          onTap: () => widget.playerCubit.playSong(song, queue: songs),
          trailing: YtmDownloadButton(song: song),
          onMorePressed: () => SongOptionsSheet.show(context, song: song),
        ),
      );
    }

    final mainAxisExtent = (72.0 *
            MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5))
        .roundToDouble();

    final Widget content;
    if (widget.asSliver) {
      content = SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(child: headerAndCarousel),
          if (remainingSongs.isNotEmpty)
            if (gridColumns > 1)
              SliverPadding(
                padding: EdgeInsets.symmetric(
                    horizontal: Adaptive.pagePadding(context)),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: gridColumns,
                    mainAxisExtent: mainAxisExtent,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 4,
                  ),
                  itemCount: remainingSongs.length,
                  itemBuilder: buildSongItem,
                ),
              )
            else
              SliverList.builder(
                itemCount: remainingSongs.length,
                itemBuilder: buildSongItem,
              ),
        ],
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          headerAndCarousel,
          if (remainingSongs.isNotEmpty)
            if (gridColumns > 1)
              PulsrStaticGrid(
                crossAxisCount: gridColumns,
                mainAxisExtent: mainAxisExtent,
                crossAxisSpacing: 10,
                mainAxisSpacing: 4,
                padding: EdgeInsets.symmetric(
                    horizontal: Adaptive.pagePadding(context)),
                itemCount: remainingSongs.length,
                itemBuilder: buildSongItem,
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: remainingSongs.length,
                itemBuilder: buildSongItem,
              ),
        ],
      );
    }
    if (ytmCubit != null) {
      return BlocProvider<YtmDownloadCubit>.value(
        value: ytmCubit,
        child: content,
      );
    }
    return content;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isTablet = Adaptive.isTablet(context);
    final size = context.responsive
        .value(compact: 138.0, medium: 150.0, expanded: 158.0);
    final typedState = widget.categoryState;

    if (typedState != null) {
      switch (typedState.status) {
        case HomeCategoryStatus.initial:
        case HomeCategoryStatus.loading:
          return _wrapSliverIfNeeded(_buildSkeleton(context, size, isTablet));
        case HomeCategoryStatus.offline:
          return _wrapSliverIfNeeded(_buildStatusNotice(
            context,
            p: p,
            icon: Icons.wifi_off_rounded,
            message: context.l10n.homeOfflineNotice,
          ));
        case HomeCategoryStatus.error:
          return _wrapSliverIfNeeded(_buildStatusNotice(
            context,
            p: p,
            icon: Icons.cloud_off_rounded,
            message: context.l10n.loadSongsFailed(widget.title),
          ));
        case HomeCategoryStatus.empty:
          return _wrapSliverIfNeeded(_buildStatusNotice(
            context,
            p: p,
            icon: Icons.music_off_rounded,
            message: context.l10n.noSongsFound,
          ));
        case HomeCategoryStatus.loaded:
          return _buildLoaded(context, typedState.tracks, isTablet);
      }
    }

    return FutureBuilder<List<YtmTrack>>(
      future: widget.future,
      builder: (context, snapshot) {
        final unavailable = _wrapSliverIfNeeded(_buildStatusNotice(
          context,
          p: p,
          icon: Icons.wifi_tethering_error_rounded,
          message: context.l10n.loadSongsFailed(widget.title),
        ));

        return AsyncStateBuilder<List<YtmTrack>>(
          snapshot: snapshot,
          loadingWidget:
              _wrapSliverIfNeeded(_buildSkeleton(context, size, isTablet)),
          onError: (_) => unavailable,
          emptyWidget: unavailable,
          isEmpty: (tracks) => tracks.isEmpty,
          onData: (tracks) => _buildLoaded(context, tracks, isTablet),
        );
      },
    );
  }
}
