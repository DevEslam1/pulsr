// lib/features/ytm_browse/presentation/ytm_browse_screen.dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:pulsr/core/constants/app_colors.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';
import 'package:pulsr/core/motion/pulsr_motion.dart';
import 'package:pulsr/core/network/remote_target_policy.dart';
import 'package:pulsr/core/responsive/pulsr_layout_metrics.dart';

import '../../../../core/di/injection.dart';
import '../../../core/errors/ytm_error_classifier.dart';
import '../../../../core/services/ytm_browse_service.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/utils/adaptive.dart';
import '../../../../core/utils/l10n_extensions.dart';
import '../../../../core/widgets/cached_artwork.dart';
import '../../../../core/widgets/pulsr_back_button.dart';
import '../../../../core/widgets/pulsr_bottom_sheet.dart';
import '../../../../core/widgets/pulsr_empty_state.dart';
import '../../../../core/widgets/pulsr_page_pop_scope.dart';
import '../../../../core/widgets/pulsr_progress.dart';
import '../../../../core/widgets/pulsr_refresh_indicator.dart';
import '../../../../core/widgets/shimmer_skeleton.dart';
import '../../../data/db/app_database.dart';
import '../../auth/presentation/ytm_online_recovery_banner.dart';
import '../../player/cubit/player_cubit.dart';
import '../../player/cubit/player_state.dart';
import '../../playlist_detail/presentation/online_playlist_detail_screen.dart';
import '../../sheets/add_to_playlist_sheet.dart';
import '../../ytm_search/cubit/ytm_download_cubit.dart';
import '../../ytm_search/presentation/widgets/ytm_download_button.dart';
import '../../ytm_search/presentation/ytm_search_screen.dart';
import '../cubit/ytm_browse_cubit.dart';
import '../cubit/ytm_browse_state.dart';

import '../../../core/utils/pulsr_haptics.dart';

class YtmBrowseScreen extends StatelessWidget {
  const YtmBrowseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final hasDownloadCubit = getIt.isRegistered<YtmDownloadCubit>();
    if (!hasDownloadCubit) {
      return BlocProvider(
        create: (_) => YtmBrowseCubit(getIt<YtmBrowseService>())..load(),
        child: const _YtmBrowseView(),
      );
    }

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => YtmBrowseCubit(getIt<YtmBrowseService>())..load(),
        ),
        BlocProvider<YtmDownloadCubit>.value(
          value: getIt<YtmDownloadCubit>(),
        ),
      ],
      child: const _YtmBrowseView(),
    );
  }
}

class _YtmBrowseView extends StatefulWidget {
  const _YtmBrowseView();

  @override
  State<_YtmBrowseView> createState() => _YtmBrowseViewState();
}

class _YtmBrowseViewState extends State<_YtmBrowseView> {
  String? _selectedSectionKey;
  final Map<YtmBrowseSection,
          ({List<SongsTableData?> itemSongs, List<SongsTableData> queueSongs})>
      _sectionSongsCache = {};

  static String _sectionKey(YtmBrowseSection section) =>
      section.id.isNotEmpty ? section.id : section.title;

  ({List<SongsTableData?> itemSongs, List<SongsTableData> queueSongs})
      _songsForSection(YtmBrowseSection section) {
    return _sectionSongsCache.putIfAbsent(section, () {
      final itemSongs = <SongsTableData?>[];
      final queueSongs = <SongsTableData>[];
      for (final item in section.items) {
        if (_isTrackItem(item)) {
          final song = item.toYtmTrack().toSongData();
          itemSongs.add(song);
          queueSongs.add(song);
        } else {
          itemSongs.add(null);
        }
      }
      return (
        itemSongs: List<SongsTableData?>.unmodifiable(itemSongs),
        queueSongs: List<SongsTableData>.unmodifiable(queueSongs),
      );
    });
  }

  static double _scaledBrowseCarouselHeight(
      BuildContext context, bool isTablet) {
    final cardWidth = isTablet ? 180.0 : 142.0;
    final imgHeight = (cardWidth * 0.92).roundToDouble();
    final scaler = MediaQuery.textScalerOf(context);
    final titleHeight = scaler.scale(AppFontSize.bodySmall) * 1.35;
    final subtitleHeight = scaler.scale(AppFontSize.caption) * 1.35;
    return imgHeight +
        AppSpacing.xs * 2 +
        titleHeight +
        AppSpacing.s2 +
        subtitleHeight +
        AppSpacing.s6;
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<YtmBrowseCubit, YtmBrowseState>(
      builder: (context, state) {
        final p = context.palette;
        final cubit = context.read<YtmBrowseCubit>();
        final busy = state.isLoading || state.isRefreshing;
        final updatedLabel = _updatedLabel(context, state.lastUpdatedAt);

        return PulsrPagePopScope(
          child: Scaffold(
            backgroundColor: p.bg,
            appBar: AppBar(
              backgroundColor: p.surface,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              leading: const PulsrBackButton(),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.l10n.ytmExplore,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: AppFontSize.titleLarge,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  if (updatedLabel != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: state.hasStaleFailure ? p.error : p.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s6),
                        Flexible(
                          child: Text(
                            updatedLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textTertiary,
                              fontSize: AppFontSize.caption,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              actions: [
                IconButton(
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  icon: Icon(
                    Icons.search_rounded,
                    color: p.textPrimary,
                    size: 22,
                  ),
                  tooltip: context.l10n.searchYtm,
                  onPressed: () {
                    PulsrHaptics.lightImpact();
                    context.push('/ytm-search');
                  },
                ),
                Container(
                  margin: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.surfaceContainerHigh.withValues(alpha: 0.65),
                    border: Border.all(
                      color: p.hairline.withValues(alpha: 0.65),
                    ),
                  ),
                  child: IconButton(
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    icon: busy
                        ? PulsrProgressBar.circular(
                            size: 18,
                            strokeWidth: 2,
                            color: p.accent,
                          )
                        : Icon(
                            Icons.refresh_rounded,
                            color: p.textPrimary,
                            size: 20,
                          ),
                    tooltip: context.l10n.refresh,
                    onPressed: busy
                        ? null
                        : () {
                            PulsrHaptics.lightImpact();
                            cubit.load(force: true);
                          },
                  ),
                ),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(2.5),
                child: SizedBox(
                  height: 2.5,
                  child: busy
                      ? PulsrProgressBar.indeterminate(
                          height: 2.5,
                          color: p.accent,
                          backgroundColor: Colors.transparent,
                        )
                      : null,
                ),
              ),
            ),
            body: _buildBody(context, state, cubit),
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    YtmBrowseState state,
    YtmBrowseCubit cubit,
  ) {
    final p = context.palette;
    final busy = state.isLoading || state.isRefreshing;

    if (state.isLoading && state.sections.isEmpty) {
      return const SkeletonList(padding: EdgeInsets.only(top: AppSpacing.xs));
    }

    if (state.hasFailure && state.sections.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.s20),
          child: ConstrainedBox(
            constraints: Adaptive.contentConstraints(context),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_off_rounded, size: 48, color: p.error),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  context.l10n.browseFailedLoadFeed,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: AppFontSize.title,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                YtmOnlineRecoveryBanner(
                  signal: _blockSignalFor(state.failureReason),
                  message: _failureCopy(context, state.failureReason),
                  onRetry: () => cubit.load(force: true),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (state.sections.isEmpty) {
      return PulsrEmptyState(
        icon: Icons.explore_off_rounded,
        title: context.l10n.browseNoRecommendations,
        subtitle: context.l10n.browseSearchSongsHint,
        primaryActionLabel: context.l10n.retry,
        primaryActionIcon: Icons.refresh_rounded,
        onPrimaryAction: () => cubit.load(force: true),
      );
    }

    _sectionSongsCache.removeWhere((k, _) => !state.sections.contains(k));
    final hasSelected = _selectedSectionKey != null &&
        state.sections.any((s) => _sectionKey(s) == _selectedSectionKey);
    final activeFilterKey = hasSelected ? _selectedSectionKey : null;
    final visibleSections = activeFilterKey == null
        ? state.sections
        : state.sections
            .where((s) => _sectionKey(s) == activeFilterKey)
            .toList(growable: false);
    final isTablet = Adaptive.isTablet(context);

    return Column(
      children: [
        if (state.hasStaleFailure)
          _StaleFeedBanner(
            message: _failureCopy(context, state.failureReason),
            retryLabel: context.l10n.retry,
            onRetry: () => cubit.load(force: true),
          ),
        if (state.sections.length > 1)
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s20,
                vertical: AppSpacing.xxs,
              ),
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                  child: ChoiceChip(
                    key: const ValueKey('browse_filter_all'),
                    label: Text(context.l10n.all),
                    selected: activeFilterKey == null,
                    onSelected: (_) {
                      PulsrHaptics.selectionClick();
                      setState(() => _selectedSectionKey = null);
                    },
                  ),
                ),
                for (final section in state.sections)
                  Padding(
                    padding:
                        const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                    child: ChoiceChip(
                      key: ValueKey('browse_filter_${_sectionKey(section)}'),
                      label: Text(section.title),
                      selected: activeFilterKey == _sectionKey(section),
                      onSelected: (_) {
                        PulsrHaptics.selectionClick();
                        setState(
                            () => _selectedSectionKey = _sectionKey(section));
                      },
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: PulsrRefreshIndicator(
            onRefresh: () => cubit.load(force: true),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: Adaptive.contentConstraints(context),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: EdgeInsets.only(
                    top: AppSpacing.md,
                    bottom: PulsrLayoutMetrics.scrollBottom(context),
                  ),
                  itemCount: visibleSections.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: AppSpacing.lg),
                  itemBuilder: (context, index) {
                    final section = visibleSections[index];
                    final sectionFailure = state.sectionFailure(section.id);
                    final sectionRefreshing =
                        state.isSectionRefreshing(section.id);
                    // Reuse pre-converted SongsTableData per section so
                    // scrolling/rebuilding never re-converts section.items.
                    final cachedSongs = _songsForSection(section);
                    final itemSongs = cachedSongs.itemSongs;
                    final queueSongs = cachedSongs.queueSongs;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s20,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      section.title,
                                      style: TextStyle(
                                        color: p.textPrimary,
                                        fontSize: AppFontSize.title,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                    if (section.subtitle != null) ...[
                                      const SizedBox(height: AppSpacing.s2),
                                      Text(
                                        section.subtitle!,
                                        style: TextStyle(
                                          color: p.textSecondary,
                                          fontSize: AppFontSize.label,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (queueSongs.isNotEmpty) ...[
                                _SectionIconButton(
                                  icon: Icons.play_arrow_rounded,
                                  iconColor: p.accent,
                                  palette: p,
                                  tooltip: context.l10n.playAll,
                                  onPressed: () {
                                    PulsrHaptics.selectionClick();
                                    context.read<PlayerCubit>().playSong(
                                          queueSongs.first,
                                          queue: queueSongs,
                                        );
                                  },
                                ),
                                const SizedBox(width: AppSpacing.xs),
                              ],
                              if (section.id.isNotEmpty)
                                sectionRefreshing
                                    ? Padding(
                                        padding:
                                            const EdgeInsets.all(AppSpacing.xs),
                                        child: PulsrProgressBar.circular(
                                          size: 18,
                                          strokeWidth: 2,
                                          color: p.accent,
                                        ),
                                      )
                                    : _SectionIconButton(
                                        icon: Icons.refresh_rounded,
                                        iconColor: p.textSecondary,
                                        tooltip: context.l10n.refresh,
                                        palette: p,
                                        onPressed: busy
                                            ? null
                                            : () {
                                                PulsrHaptics.lightImpact();
                                                cubit.refreshSection(section);
                                              },
                                      ),
                            ],
                          ),
                        ),
                        if (sectionFailure != null)
                          Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              AppSpacing.s20,
                              AppSpacing.xs,
                              AppSpacing.s20,
                              0,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xxs,
                              ),
                              decoration: BoxDecoration(
                                color: p.error.withValues(alpha: 0.08),
                                borderRadius: AppRadii.r12All,
                                border: Border.all(
                                  color: p.error.withValues(alpha: 0.28),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.error_outline_rounded,
                                    size: 15,
                                    color: p.error,
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  Expanded(
                                    child: Text(
                                      _failureCopy(context, sectionFailure),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: p.textSecondary,
                                        fontSize: AppFontSize.caption,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: sectionRefreshing
                                        ? null
                                        : () => cubit.refreshSection(section),
                                    style: TextButton.styleFrom(
                                      minimumSize: const Size(48, 32),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.xs,
                                      ),
                                    ),
                                    child: Text(
                                      context.l10n.retry,
                                      style: TextStyle(
                                        color: p.error,
                                        fontSize: AppFontSize.caption,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: AppSpacing.sm),
                        SizedBox(
                          height:
                              _scaledBrowseCarouselHeight(context, isTablet),
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.s20,
                            ),
                            itemCount: section.items.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: AppSpacing.s14),
                            itemBuilder: (context, i) {
                              final item = section.items[i];
                              final song = itemSongs[i];
                              return _BrowseTrackCard(
                                item: item,
                                song: song,
                                queueSongs: queueSongs,
                                palette: p,
                                formatDuration: _formatDuration,
                                onContainerTap: song == null
                                    ? () => _openBrowseContainer(context, item)
                                    : null,
                                onLongPress: song == null
                                    ? null
                                    : () => _showBrowseItemSheet(
                                          context,
                                          song,
                                          p,
                                        ),
                              );
                            },
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static bool _isTrackItem(YtmBrowseItem item) =>
      item.type.isEmpty || item.type == 'song' || item.type == 'video';

  void _openBrowseContainer(BuildContext context, YtmBrowseItem item) {
    PulsrHaptics.selectionClick();
    if (item.type == 'artist') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => YtmSearchScreen(
            initialQuery: item.title,
            autofocus: false,
          ),
        ),
      );
      return;
    }

    final args = OnlinePlaylistDetailArgs(
      playlistId: item.id,
      title: item.title,
      subtitle: item.subtitle,
      artworkUrl: item.artworkUrl,
      kind: OnlineLibraryKind.custom,
    );
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/online-playlist', extra: args);
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => OnlinePlaylistDetailScreen(args: args),
        ),
      );
    }
  }

  Future<void> _showBrowseItemSheet(
    BuildContext context,
    SongsTableData song,
    PulsrPalette p,
  ) {
    PulsrHaptics.mediumImpact();
    return PulsrSheetHelper.showPulsrSheet<void>(
      context: context,
      builder: (sheetCtx) => PulsrBottomSheet(
        leading: SizedBox(
          width: 44,
          height: 44,
          child: CachedArtwork(
            id: song.id,
            remoteUrl: song.remoteArtworkUrl ?? song.artworkUri,
            albumId: song.albumId,
            type: ArtworkType.AUDIO,
            size: 44,
            borderRadius: 10,
          ),
        ),
        title: Text(
          song.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          song.artist,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.playlist_play_rounded, color: p.accent),
              title: Text(context.l10n.playNext),
              onTap: () {
                Navigator.of(sheetCtx).pop();
                context.read<PlayerCubit>().playNext(song);
              },
            ),
            ListTile(
              leading: Icon(Icons.queue_music_rounded, color: p.accent),
              title: Text(context.l10n.addToQueue),
              onTap: () {
                Navigator.of(sheetCtx).pop();
                context.read<PlayerCubit>().addAllToQueue([song]);
              },
            ),
            if (getIt.isRegistered<YtmDownloadCubit>())
              ListTile(
                leading: Icon(Icons.download_rounded, color: p.accent),
                title: Text(context.l10n.browseDownloadOffline),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  getIt<YtmDownloadCubit>().download(song);
                },
              ),
            ListTile(
              leading: Icon(Icons.playlist_add_rounded, color: p.accent),
              title: Text(context.l10n.addToPlaylist),
              onTap: () {
                Navigator.of(sheetCtx).pop();
                AddToPlaylistSheet.show(context, song: song);
              },
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  String? _updatedLabel(BuildContext context, DateTime? at) {
    if (at == null) return null;
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(at),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return '${context.l10n.browseUpdatedPrefix} $time';
  }

  String _failureCopy(BuildContext context, YtmBrowseFailureReason? reason) {
    switch (reason) {
      case YtmBrowseFailureReason.offline:
        return context.l10n.errYtmNoConnection;
      case YtmBrowseFailureReason.geoBlocked:
        return context.l10n.errYtmRegionRestricted;
      case YtmBrowseFailureReason.botBlocked:
        return context.l10n.errYtmVerify;
      case YtmBrowseFailureReason.unavailable:
        return context.l10n.errYtmUnavailable;
      case YtmBrowseFailureReason.empty:
        return context.l10n.noSongsFound;
      case YtmBrowseFailureReason.unknown:
      case null:
        return context.l10n.downloadErrorNetwork;
    }
  }

  YtmBlockSignal? _blockSignalFor(YtmBrowseFailureReason? reason) {
    switch (reason) {
      case YtmBrowseFailureReason.offline:
        return YtmBlockSignal.networkUnavailable;
      case YtmBrowseFailureReason.geoBlocked:
        return YtmBlockSignal.geoBlocked;
      case YtmBrowseFailureReason.botBlocked:
        return YtmBlockSignal.botChallenge;
      case YtmBrowseFailureReason.unavailable:
        return YtmBlockSignal.videoGone;
      case YtmBrowseFailureReason.empty:
      case YtmBrowseFailureReason.unknown:
      case null:
        return null;
    }
  }
}

class _SectionIconButton extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final PulsrPalette palette;
  final String? tooltip;
  final VoidCallback? onPressed;

  const _SectionIconButton({
    required this.icon,
    required this.iconColor,
    required this.palette,
    this.tooltip,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: palette.surfaceContainerHighest.withValues(alpha: 0.55),
        border: Border.all(
          color: palette.hairline.withValues(alpha: 0.6),
        ),
      ),
      child: IconButton(
        tooltip: tooltip,
        constraints: const BoxConstraints(
          minWidth: AppSpacing.minTouchTarget,
          minHeight: AppSpacing.minTouchTarget,
        ),
        padding: EdgeInsets.zero,
        icon: Icon(icon, size: 18, color: iconColor),
        onPressed: onPressed,
      ),
    );
  }
}

class _BrowseTrackCard extends StatelessWidget {
  final YtmBrowseItem item;
  final SongsTableData? song;
  final List<SongsTableData> queueSongs;
  final PulsrPalette palette;
  final String Function(Duration) formatDuration;
  final VoidCallback? onContainerTap;
  final VoidCallback? onLongPress;

  const _BrowseTrackCard({
    required this.item,
    required this.song,
    required this.queueSongs,
    required this.palette,
    required this.formatDuration,
    this.onContainerTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final trackSong = song;
    if (trackSong == null) {
      return _buildCard(context, isActive: false, trackSong: null);
    }
    return BlocSelector<PlayerCubit, PlayerState, bool>(
      selector: (state) {
        final current = state.currentSong;
        if (current == null) return false;
        if (current.id == trackSong.id) return true;
        return current.remoteId != null &&
            current.remoteId!.isNotEmpty &&
            current.remoteId == trackSong.remoteId;
      },
      builder: (context, isActive) =>
          _buildCard(context, isActive: isActive, trackSong: trackSong),
    );
  }

  Widget _buildCard(
    BuildContext context, {
    required bool isActive,
    required SongsTableData? trackSong,
  }) {
    final p = palette;
    final cardWidth = Adaptive.isTablet(context) ? 180.0 : 142.0;
    final imgHeight = (cardWidth * 0.92).roundToDouble();
    final safeArtwork = item.artworkUrl != null &&
            RemoteTargetPolicy.isHttpUrl(item.artworkUrl!)
        ? item.artworkUrl
        : null;
    return Semantics(
      button: true,
      selected: isActive,
      label: trackSong != null
          ? context.l10n.songByArtist(item.title, item.subtitle)
          : '${item.title} ${item.subtitle}'.trim(),
      child: AnimatedContainer(
        duration: context.motion(PulsrMotion.state),
        curve: context.motionCurve(PulsrMotion.enter),
        width: cardWidth,
        decoration: BoxDecoration(
          color: isActive
              ? Color.alphaBlend(
                  p.accent.withValues(alpha: 0.10),
                  p.surfaceCard,
                )
              : p.surfaceCard,
          borderRadius: AppRadii.r16All,
          border: Border.all(
            color: isActive
                ? p.accent.withValues(alpha: 0.65)
                : p.hairline.withValues(alpha: 0.65),
            width: isActive ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: isActive
                  ? p.accent.withValues(alpha: p.isDark ? 0.22 : 0.12)
                  : AppColors.scrimAt(p.isDark ? 0.22 : 0.05),
              blurRadius: isActive ? 14 : 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () {
              if (trackSong != null) {
                PulsrHaptics.selectionClick();
                context
                    .read<PlayerCubit>()
                    .playSong(trackSong, queue: queueSongs);
              } else {
                onContainerTap?.call();
              }
            },
            onLongPress: onLongPress,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    SizedBox(
                      width: cardWidth,
                      height: imgHeight,
                      child: CachedArtwork(
                        id: trackSong?.id ?? item.id.hashCode,
                        remoteUrl: safeArtwork,
                        albumId: trackSong?.albumId,
                        type: ArtworkType.AUDIO,
                        size: cardWidth,
                        borderRadius: 0,
                        cacheWidth: (cardWidth * 2).round(),
                        cacheHeight: (imgHeight * 2).round(),
                        title: item.title,
                        artist: item.subtitle,
                      ),
                    ),
                    // Bottom gradient for badge legibility
                    PositionedDirectional(
                      start: 0,
                      end: 0,
                      bottom: 0,
                      height: 42,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.55),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (trackSong != null && item.hasKnownDuration)
                      PositionedDirectional(
                        bottom: 6,
                        start: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.scrimAt(0.70),
                            borderRadius: AppRadii.circular(6),
                          ),
                          child: Text(
                            formatDuration(item.duration),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: AppFontSize.caption,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    PositionedDirectional(
                      bottom: 6,
                      end: 6,
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.s6),
                        decoration: BoxDecoration(
                          color: isActive ? p.accent : AppColors.scrimAt(0.75),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.3),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                        child: Icon(
                          trackSong == null
                              ? switch (item.type) {
                                  'artist' => Icons.person_rounded,
                                  'album' => Icons.album_rounded,
                                  _ => Icons.playlist_play_rounded,
                                }
                              : (isActive
                                  ? Icons.graphic_eq_rounded
                                  : Icons.play_arrow_rounded),
                          color: isActive ? p.onAccent : Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                    if (trackSong != null)
                      PositionedDirectional(
                        top: 4,
                        end: 4,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.scrimAt(0.60),
                            shape: BoxShape.circle,
                          ),
                          child: YtmDownloadButton(
                            song: trackSong,
                            iconSize: 16,
                            iconColor: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isActive ? p.accent : p.textPrimary,
                          fontSize: AppFontSize.bodySmall,
                          fontWeight:
                              isActive ? FontWeight.w800 : FontWeight.w700,
                          letterSpacing: -0.15,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s2),
                      Text(
                        item.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: AppFontSize.caption,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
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

/// Non-blocking error strip shown when a refresh fails but a previous feed is
/// still on screen.
class _StaleFeedBanner extends StatelessWidget {
  const _StaleFeedBanner({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.s20,
        AppSpacing.xs,
        AppSpacing.s20,
        0,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.s6,
      ),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          p.error.withValues(alpha: p.isDark ? 0.14 : 0.08),
          p.surfaceContainerHigh,
        ),
        borderRadius: AppRadii.r16All,
        border: Border.all(color: p.error.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: p.error.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.error.withValues(alpha: 0.15),
            ),
            child: Icon(Icons.cloud_off_rounded, color: p.error, size: 16),
          ),
          const SizedBox(width: AppSpacing.s10),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: AppFontSize.caption,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              minimumSize: const Size(AppSpacing.minTouchTarget, 32),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            ),
            child: Text(
              retryLabel,
              style: TextStyle(
                color: p.error,
                fontSize: AppFontSize.caption,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
