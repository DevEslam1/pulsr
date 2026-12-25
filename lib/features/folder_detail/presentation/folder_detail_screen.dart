// lib/features/folder_detail/presentation/folder_detail_screen.dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart' hide State;
import 'package:go_router/go_router.dart';
import 'package:pulsr/core/constants/app_colors.dart';
import 'package:pulsr/core/motion/pulsr_motion.dart';

import '../../../core/constants/app_radii.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/di/injection.dart';
import '../../../core/errors/failures.dart';
import '../../../core/presentation/widgets/collection_sort_control.dart';
import '../../../core/responsive/breakpoints.dart';
import '../../../core/responsive/detail_scaffold.dart';
import '../../../core/responsive/pulsr_layout_metrics.dart';
import '../../../core/theme/aura_theme.dart';
import '../../../core/utils/error_logger.dart';
import '../../../core/utils/adaptive.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/widgets/async_state_builder.dart';
import '../../../core/widgets/cached_artwork.dart';
import '../../../core/widgets/pulsr_back_button.dart';
import '../../../core/widgets/pulsr_bottom_sheet.dart';
import '../../../core/widgets/pulsr_empty_state.dart';
import '../../../core/widgets/pulsr_page_pop_scope.dart';
import '../../../core/widgets/pulsr_toast.dart';
import '../../../core/widgets/shimmer_skeleton.dart';
import '../../../core/widgets/song_tile.dart';
import '../../../data/db/app_database.dart';
import '../../../domain/usecases/folder_usecases.dart';
import '../../library/cubit/library_cubit.dart';
import '../../player/cubit/player_cubit.dart';
import '../../player/cubit/player_state.dart';
import '../../sheets/song_options_sheet.dart';

import '../../../core/utils/pulsr_haptics.dart';

part 'folder_detail_sections.dart';
part 'folder_detail_screen_widgets_part.dart';

enum _FolderSortMode {
  natural,
  title,
  artist,
  duration,
}

class FolderDetailScreen extends StatefulWidget {
  final FolderItem folder;
  final FolderUseCases? folderUseCases;

  const FolderDetailScreen({
    super.key,
    required this.folder,
    this.folderUseCases,
  });

  @override
  State<FolderDetailScreen> createState() => _FolderDetailScreenState();
}

class _FolderDetailScreenState extends State<FolderDetailScreen> {
  late FolderUseCases _useCase;
  late final ScrollController _scrollController;
  late Stream<Result<List<SongsTableData>>> _songsStream;
  late bool _isExcluded;
  bool _showCollapsedTitle = false;
  bool _favoriteAllBusy = false;
  _FolderSortMode _sortMode = _FolderSortMode.natural;
  bool _sortAscending = true;

  @override
  void initState() {
    super.initState();
    _useCase = widget.folderUseCases ?? getIt<FolderUseCases>();
    _updateStream();
    _isExcluded = widget.folder.isExcluded;
    _scrollController = ScrollController()..addListener(_onScroll);
  }

  @override
  void didUpdateWidget(FolderDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final pathChanged = oldWidget.folder.path != widget.folder.path;
    final useCaseChanged = oldWidget.folderUseCases != widget.folderUseCases;
    final excludedChanged =
        oldWidget.folder.isExcluded != widget.folder.isExcluded;
    if (pathChanged || useCaseChanged || excludedChanged) {
      _useCase = widget.folderUseCases ?? getIt<FolderUseCases>();
      setState(() {
        _isExcluded = widget.folder.isExcluded;
        if (pathChanged || useCaseChanged) {
          _updateStream();
        }
      });
    }
  }

  void _updateStream() {
    _songsStream = _useCase.watchFolderSongs(widget.folder.path).distinct();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final offset =
        _scrollController.hasClients ? _scrollController.offset : 0.0;
    final show = offset > 160;
    if (show != _showCollapsedTitle) {
      setState(() => _showCollapsedTitle = show);
    }
  }

  static int _naturalStringCompare(String a, String b) {
    final tokenRegex = RegExp(r'\d+|\D+');
    final aParts = tokenRegex.allMatches(a).map((m) => m.group(0)!).toList();
    final bParts = tokenRegex.allMatches(b).map((m) => m.group(0)!).toList();
    final len = aParts.length < bParts.length ? aParts.length : bParts.length;
    for (var i = 0; i < len; i++) {
      final pa = aParts[i];
      final pb = bParts[i];
      final na = int.tryParse(pa);
      final nb = int.tryParse(pb);
      final cmp = (na != null && nb != null)
          ? na.compareTo(nb)
          : pa.toLowerCase().compareTo(pb.toLowerCase());
      if (cmp != 0) return cmp;
    }
    return aParts.length.compareTo(bParts.length);
  }

  static String _filenameOf(SongsTableData song) {
    final normalized = song.path.replaceAll('\\', '/');
    final slash = normalized.lastIndexOf('/');
    final base = slash >= 0 ? normalized.substring(slash + 1) : normalized;
    return base.isNotEmpty ? base : song.title;
  }

  List<SongsTableData> _sortedSongs(List<SongsTableData> raw) {
    final copy = List<SongsTableData>.from(raw);
    copy.sort((a, b) {
      int cmp;
      switch (_sortMode) {
        case _FolderSortMode.natural:
          cmp = _naturalStringCompare(_filenameOf(a), _filenameOf(b));
          if (cmp == 0) {
            cmp = a.title.toLowerCase().compareTo(b.title.toLowerCase());
          }
          break;
        case _FolderSortMode.title:
          cmp = a.title.toLowerCase().compareTo(b.title.toLowerCase());
          break;
        case _FolderSortMode.artist:
          cmp = a.artist.toLowerCase().compareTo(b.artist.toLowerCase());
          if (cmp == 0) {
            cmp = a.title.toLowerCase().compareTo(b.title.toLowerCase());
          }
          break;
        case _FolderSortMode.duration:
          cmp = a.durationMs.compareTo(b.durationMs);
          break;
      }
      return _sortAscending ? cmp : -cmp;
    });
    return copy;
  }

  Future<void> _toggleExclusion() async {
    final prevExcluded = _isExcluded;
    final newExcluded = !prevExcluded;
    setState(() => _isExcluded = newExcluded);

    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;

    LibraryCubit? libraryCubit;
    try {
      libraryCubit = context.read<LibraryCubit>();
    } catch (e, st) {
      ErrorLogger.log('LibraryCubit unavailable in FolderDetailScreen',
          error: e, stackTrace: st, category: 'FolderDetail');
    }

    Result<void> result;
    try {
      if (libraryCubit != null) {
        result = await libraryCubit.toggleFolderExclusion(widget.folder.path);
      } else {
        result = await _useCase.toggleExcludeFolder(widget.folder.path);
      }
    } catch (e) {
      result = Left(DatabaseFailure(e.toString()));
    }

    if (!mounted) return;
    final failureMessage = result.fold<String?>((l) => l.message, (_) => null);
    if (failureMessage != null) {
      setState(() => _isExcluded = prevExcluded);
      scaffoldMessenger.showSnackBar(
        SnackBar(content: Text(failureMessage)),
      );
      return;
    }

    scaffoldMessenger.showSnackBar(
      SnackBar(
        content: Text(
          newExcluded ? l10n.folderExcluded : l10n.folderIncluded,
        ),
        action: SnackBarAction(
          label: l10n.undo,
          onPressed: () async {
            if (mounted) setState(() => _isExcluded = prevExcluded);
            try {
              if (libraryCubit != null) {
                await libraryCubit.toggleFolderExclusion(widget.folder.path);
              } else {
                await _useCase.toggleExcludeFolder(widget.folder.path);
              }
            } catch (_) {
              if (mounted) setState(() => _isExcluded = newExcluded);
            }
          },
        ),
      ),
    );
  }

  String _formatTotalDuration(int totalMs) {
    final l = context.l10n;
    final d = Duration(milliseconds: totalMs);
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    if (hours > 0) {
      return l.durationHoursMinutes(hours, minutes);
    }
    return l.durationMinutesOnly(minutes);
  }

  String _formatTrackDuration(int ms) {
    if (ms <= 0) return '--:--';
    final totalSeconds = ms ~/ 1000;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  bool _isAllFavorited(List<SongsTableData> songs) =>
      songs.isNotEmpty && songs.every((s) => s.isFavorite);

  Future<void> _toggleFavoriteFolder(List<SongsTableData> songs) async {
    if (songs.isEmpty || _favoriteAllBusy) return;
    _favoriteAllBusy = true;
    PulsrHaptics.lightImpact();
    try {
      LibraryCubit? libraryCubit;
      try {
        libraryCubit = context.read<LibraryCubit>();
      } catch (e, st) {
        ErrorLogger.log('LibraryCubit unavailable for folder favorite toggle',
            error: e, stackTrace: st, category: 'FolderDetail');
      }
      if (libraryCubit == null) return;

      final allFavorited = _isAllFavorited(songs);
      final targetFavorite = !allFavorited;
      final affected =
          songs.where((s) => s.isFavorite != targetFavorite).toList();
      if (affected.isNotEmpty) {
        await libraryCubit.setSongsFavorite(affected, targetFavorite);
      }

      if (mounted) {
        PulsrToast.show(
          context,
          message: allFavorited
              ? context.l10n.removeFromFavorites
              : context.l10n.favorite,
          icon: allFavorited
              ? Icons.favorite_border_rounded
              : Icons.favorite_rounded,
        );
      }
    } finally {
      _favoriteAllBusy = false;
    }
  }

  void _copyFolderPath() {
    PulsrHaptics.selectionClick();
    Clipboard.setData(ClipboardData(text: widget.folder.path));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${context.l10n.browseCopy}: ${widget.folder.name}'),
      ),
    );
  }

  static String _normalizeFolderPath(String path) {
    var normalized = path.replaceAll('\\', '/').toLowerCase().trim();
    while (normalized.endsWith('/') && normalized.length > 1) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }

  bool _isPathExcluded(String path) {
    try {
      final folders = context.read<LibraryCubit>().state.folders;
      final normalized = _normalizeFolderPath(path);
      if (normalized.isEmpty) return false;
      for (final folder in folders) {
        if (!folder.isExcluded) continue;
        final excludedNorm = _normalizeFolderPath(folder.path);
        if (excludedNorm.isEmpty) continue;
        if (normalized == excludedNorm ||
            normalized.startsWith('$excludedNorm/')) {
          return true;
        }
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to inspect folder favorite state',
          error: e, stackTrace: st, category: 'FolderDetail');
    }
    return false;
  }

  Widget _buildTrackSectionHeader(
    BuildContext context,
    List<SongsTableData> songs,
    PulsrPalette p, {
    required EdgeInsetsGeometry padding,
  }) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    context.l10n.songs,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: AppFontSize.title,
                          letterSpacing: -0.3,
                          color: p.textPrimary,
                        ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: p.surfaceContainer,
                    borderRadius: AppRadii.r10All,
                    border: Border.all(
                      color: p.isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : p.hairline,
                    ),
                  ),
                  child: Text(
                    '${songs.length}',
                    style: TextStyle(
                      color: p.textSecondary,
                      fontSize: AppFontSize.caption,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (songs.length > 1) ...[
            const SizedBox(width: AppSpacing.xs),
            CollectionSortControl<_FolderSortMode>(
              currentSort: _sortMode,
              ascending: _sortAscending,
              options: [
                CollectionSortOption(
                  value: _FolderSortMode.natural,
                  label: context.l10n.sortTrackNumber,
                  icon: Icons.format_list_numbered_rounded,
                ),
                CollectionSortOption(
                  value: _FolderSortMode.title,
                  label: context.l10n.sortTitle,
                  icon: Icons.sort_by_alpha_rounded,
                ),
                CollectionSortOption(
                  value: _FolderSortMode.artist,
                  label: context.l10n.sortArtist,
                  icon: Icons.person_outline_rounded,
                ),
                CollectionSortOption(
                  value: _FolderSortMode.duration,
                  label: context.l10n.sortDuration,
                  icon: Icons.schedule_rounded,
                ),
              ],
              onSortChanged: (mode) {
                setState(() => _sortMode = mode);
              },
              onDirectionChanged: (asc) {
                setState(() => _sortAscending = asc);
              },
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final folder = widget.folder;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isLandscape = PulsrBreakpoint.isLandscape(context);
    final isTablet = Adaptive.isTablet(context);
    final isWide = screenWidth >= PulsrLayoutMetrics.splitViewBreakpoint;

    final shouldSplit = isLandscape || (isTablet && isWide);

    final textScale =
        MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.3);
    final headerHeight = (screenHeight * (isTablet ? 0.30 : 0.31) * textScale)
        .clamp(256.0, isTablet ? 350.0 : 284.0);

    return PulsrPagePopScope(
      child: Scaffold(
        backgroundColor: p.bg,
        body: StreamBuilder<Result<List<SongsTableData>>>(
          stream: _songsStream,
          builder: (context, snapshot) {
            Widget buildContent(List<SongsTableData> rawSongs) {
              final songs = _sortedSongs(rawSongs);
              final totalDurationMs =
                  songs.fold<int>(0, (sum, s) => sum + s.durationMs);

              if (shouldSplit) {
                return DetailScaffold(
                  leading: const PulsrBackButton(),
                  leftPaneFlex: isLandscape ? 4.2 : 4.0,
                  rightPaneFlex: isLandscape ? 5.8 : 6.0,
                  hero: _buildSplitHero(context, songs, p, totalDurationMs),
                  sliverBody: _buildSplitTrackList(context, songs, p),
                );
              }

              return CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverAppBar(
                    expandedHeight: headerHeight,
                    pinned: true,
                    elevation: 0,
                    backgroundColor: p.bg,
                    surfaceTintColor: AppColors.fadeStopTransparent,
                    leading: const PulsrBackButton(),
                    title: AnimatedOpacity(
                      duration: context.motion(PulsrMotion.state),
                      opacity: _showCollapsedTitle ? 1.0 : 0.0,
                      child: Text(
                        folder.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: AppFontSize.subtitle,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    centerTitle: true,
                    actions: [
                      IgnorePointer(
                        ignoring: !_showCollapsedTitle,
                        child: AnimatedOpacity(
                          duration: context.motion(PulsrMotion.state),
                          opacity: _showCollapsedTitle ? 1.0 : 0.0,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (songs.isNotEmpty)
                                IconButton(
                                  constraints: const BoxConstraints(
                                    minWidth: AppSpacing.minTouchTarget,
                                    minHeight: AppSpacing.minTouchTarget,
                                  ),
                                  tooltip: context.l10n.playAll,
                                  icon: Icon(
                                    Icons.play_circle_fill_rounded,
                                    color: p.accent,
                                    size: 28,
                                  ),
                                  onPressed: () {
                                    PulsrHaptics.mediumImpact();
                                    context
                                        .read<PlayerCubit>()
                                        .playSong(songs.first, queue: songs);
                                  },
                                ),
                              IconButton(
                                icon: Icon(
                                  Icons.more_horiz_rounded,
                                  color: p.textPrimary,
                                ),
                                tooltip: context.l10n.browseOpenFolderDetails,
                                onPressed: () =>
                                    _showFolderOptionsMenu(context, songs, p),
                              ),
                              const SizedBox(width: AppSpacing.xxs),
                            ],
                          ),
                        ),
                      ),
                    ],
                    flexibleSpace: LayoutBuilder(
                      builder: (context, constraints) {
                        final safeTop = MediaQuery.paddingOf(context).top;
                        final minExtent = kToolbarHeight + safeTop;
                        final maxExtent = headerHeight;
                        final delta = maxExtent - minExtent;
                        final currentExtent = constraints.maxHeight;
                        final t = delta > 0
                            ? ((maxExtent - currentExtent) / delta)
                                .clamp(0.0, 1.0)
                            : 0.0;
                        final heroContentOpacity =
                            (1.0 - (t * 2.2)).clamp(0.0, 1.0);

                        return FlexibleSpaceBar(
                          collapseMode: CollapseMode.parallax,
                          background: Stack(
                            fit: StackFit.expand,
                            children: [
                              // Subtle ambient radial glow behind the framed cover
                              Positioned.fill(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: RadialGradient(
                                      center: const Alignment(0, -0.35),
                                      radius: 1.05,
                                      colors: [
                                        p.accent.withValues(
                                          alpha: p.isDark ? 0.22 : 0.12,
                                        ),
                                        p.bg.withValues(alpha: 0.92),
                                        p.bg,
                                      ],
                                      stops: const [0.0, 0.65, 1.0],
                                    ),
                                  ),
                                ),
                              ),
                              if (_isExcluded)
                                PositionedDirectional(
                                  top: MediaQuery.paddingOf(context).top + 12,
                                  end: AppSpacing.md,
                                  child: _buildExcludedBadge(context, p),
                                ),
                              PositionedDirectional(
                                start: AppSpacing.lg,
                                end: AppSpacing.lg,
                                bottom: AppSpacing.sm,
                                child: Opacity(
                                  opacity: heroContentOpacity,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _buildCoverArt(
                                        context,
                                        songs,
                                        p,
                                        isTablet ? 128 : 112,
                                      ),
                                      const SizedBox(height: AppSpacing.s12),
                                      Text(
                                        folder.name,
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: screenWidth < 360
                                              ? AppFontSize.titleMedium
                                              : (isTablet
                                                  ? AppFontSize.displayLarge
                                                  : AppFontSize.titleLarge),
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.4,
                                          height: 1.18,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: AppSpacing.s4),
                                      Text(
                                        _heroSubtitle(
                                          context,
                                          songs,
                                          totalDurationMs,
                                        ),
                                        textAlign: TextAlign.center,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: p.textSecondary,
                                          fontSize: AppFontSize.caption,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Center(
                      child: ConstrainedBox(
                        constraints:
                            PulsrLayoutMetrics.contentConstraints(context),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: EdgeInsetsDirectional.fromSTEB(
                                Adaptive.pagePadding(context),
                                AppSpacing.s10,
                                Adaptive.pagePadding(context),
                                AppSpacing.xs,
                              ),
                              child: _actionButtons(context, songs),
                            ),
                            _buildBreadcrumbs(context, p, folder.path),
                            _buildTrackSectionHeader(
                              context,
                              songs,
                              p,
                              padding: EdgeInsetsDirectional.fromSTEB(
                                Adaptive.pagePadding(context),
                                AppSpacing.s10,
                                Adaptive.pagePadding(context),
                                AppSpacing.s6,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (songs.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Semantics(
                          liveRegion: true,
                          child: PulsrEmptyState(
                            icon: Icons.music_off_rounded,
                            title: context.l10n.browseNoTracksFound,
                            subtitle: context.l10n.browseNoTracksInFolder,
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.only(
                        bottom: PulsrLayoutMetrics.scrollBottom(context),
                      ),
                      sliver: SliverList.separated(
                        itemCount: songs.length,
                        separatorBuilder: (_, __) => Center(
                          child: ConstrainedBox(
                            constraints:
                                PulsrLayoutMetrics.contentConstraints(context),
                            child: Padding(
                              padding: EdgeInsetsDirectional.only(
                                start: 54 + Adaptive.pagePadding(context),
                                end: Adaptive.pagePadding(context),
                              ),
                              child: Divider(
                                height: 1,
                                thickness: 0.5,
                                color: p.isDark
                                    ? Colors.white.withValues(alpha: 0.05)
                                    : p.hairline.withValues(alpha: 0.35),
                              ),
                            ),
                          ),
                        ),
                        itemBuilder: (context, index) => Center(
                          child: ConstrainedBox(
                            constraints:
                                PulsrLayoutMetrics.contentConstraints(context),
                            child: _buildSongRow(context, songs, index, p),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            }

            final errorView = Semantics(
              liveRegion: true,
              child: PulsrEmptyState(
                icon: Icons.error_outline_rounded,
                iconColor: p.error,
                title: context.l10n.couldNotLoadFolderSongs,
                subtitle: context.l10n.libraryReadError,
                primaryActionLabel: context.l10n.retry,
                primaryActionIcon: Icons.refresh_rounded,
                onPrimaryAction: () => setState(_updateStream),
              ),
            );

            return AsyncStateBuilder<Result<List<SongsTableData>>>(
              snapshot: snapshot,
              loadingWidget: Semantics(
                liveRegion: true,
                child: const SkeletonList(
                  padding: EdgeInsets.only(top: AppSpacing.xl),
                ),
              ),
              emptyWidget: buildContent(const []),
              onError: (_) => errorView,
              onData: (result) => result.fold(
                (_) => errorView,
                buildContent,
              ),
            );
          },
        ),
      ),
    );
  }
}
