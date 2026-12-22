import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:pulsr/core/constants/app_colors.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/di/injection.dart';
import '../../../core/errors/failures.dart';
import '../../../core/motion/pulsr_motion.dart';
import '../../../core/presentation/widgets/collection_sort_control.dart';
import '../../../core/responsive/breakpoints.dart';
import '../../../core/responsive/detail_scaffold.dart';
import '../../../core/responsive/pulsr_layout_metrics.dart';
import '../../../core/theme/aura_theme.dart';
import '../../../core/utils/adaptive.dart';
import '../../../core/utils/error_logger.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/utils/pulsr_haptics.dart';
import '../../../core/widgets/async_state_builder.dart';
import '../../../core/widgets/cached_artwork.dart';
import '../../../core/widgets/pulsr_back_button.dart';
import '../../../core/widgets/pulsr_dismissible.dart';
import '../../../core/widgets/pulsr_empty_state.dart';
import '../../../core/widgets/pulsr_page_pop_scope.dart';
import '../../../core/widgets/shimmer_skeleton.dart';
import '../../../core/widgets/song_tile.dart';
import '../../../data/db/app_database.dart';
import '../../../domain/usecases/get_albums_usecase.dart';
import '../../library/domain/album_disc_grouping.dart';
import '../../library/presentation/library_quality_utils.dart';
import '../../player/cubit/player_cubit.dart';
import '../../sheets/add_to_playlist_sheet.dart';
import '../../sheets/song_options_sheet.dart';

part 'album_detail_widgets.dart';

class AlbumDetailScreen extends StatefulWidget {
  final AlbumsTableData album;
  final GetAlbumsUseCase? getAlbumsUseCase;
  final String? heroTag;

  const AlbumDetailScreen({
    super.key,
    required this.album,
    this.getAlbumsUseCase,
    this.heroTag,
  });

  @override
  State<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

enum _AlbumSort { track, title, duration }

/// One row of the album track list: a song plus the disc header drawn above
/// it. Header placement comes from [groupAlbumDiscs], never from comparing
/// neighbouring rows.
class _AlbumTrackRow {
  const _AlbumTrackRow({required this.song, this.discHeader});

  final SongsTableData song;

  /// Localized `Disc <n>` / `Unnumbered` label, or null when no header is
  /// drawn above this row.
  final String? discHeader;
}

class _AlbumDetailScreenState extends State<AlbumDetailScreen> {
  late GetAlbumsUseCase _useCase;
  late final ScrollController _scrollController;
  bool _showCollapsedTitle = false;
  double _expandedHeight = 280.0;
  _AlbumSort _sort = _AlbumSort.track;
  bool _sortAscending = true;
  final Set<int> _selectedIds = {};

  // Recreated on retry only, so rebuilds (sort changes, selection, theme) do
  // not resubscribe to the DB watch stream.
  late Stream<Result<List<SongsTableData>>> _songsStream;
  Stream<Result<List<AlbumsTableData>>>? _albumsStream;

  @override
  void initState() {
    super.initState();
    _useCase = widget.getAlbumsUseCase ?? getIt<GetAlbumsUseCase>();
    _scrollController = ScrollController()..addListener(_onScroll);
    _updateStream();
    _loadSortPreference();
  }

  @override
  void didUpdateWidget(AlbumDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.album.id != widget.album.id ||
        oldWidget.getAlbumsUseCase != widget.getAlbumsUseCase) {
      _useCase = widget.getAlbumsUseCase ?? getIt<GetAlbumsUseCase>();
      setState(() {
        _selectedIds.clear();
        _cachedRawSongs = null;
        _sort = _AlbumSort.track;
        _sortAscending = true;
        _updateStream();
      });
      _loadSortPreference();
    }
  }

  void _updateStream() {
    _songsStream = _useCase.watchAlbumSongs(widget.album.id).distinct();
    try {
      _albumsStream = _useCase.watchAlbums().distinct();
    } catch (_) {
      // Unstubbed in isolated widget tests; falls back to widget.album.
      _albumsStream = null;
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final threshold = _expandedHeight - kToolbarHeight - 48;
    final show = _scrollController.offset > threshold;
    if (show != _showCollapsedTitle) {
      setState(() => _showCollapsedTitle = show);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  String _sortPrefsKey(int albumId) => 'album_sort_$albumId';
  String _sortAscendingPrefsKey(int albumId) => 'album_sort_asc_$albumId';

  Future<void> _loadSortPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_sortPrefsKey(widget.album.id));
      final storedAsc = prefs.getBool(_sortAscendingPrefsKey(widget.album.id));
      if (mounted) {
        setState(() {
          if (stored != null) {
            final matches =
                _AlbumSort.values.where((e) => e.name == stored).toList();
            if (matches.isNotEmpty) {
              _sort = matches.first;
            }
          }
          if (storedAsc != null) {
            _sortAscending = storedAsc;
          }
        });
      }
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to load saved album sort',
        error: e,
        stackTrace: st,
        category: 'AlbumDetail',
      );
    } finally {
      if (mounted) {
        setState(() {
          _cachedRawSongs = null;
          _cachedSort = null;
          _cachedSortAscending = null;
        });
      }
    }
  }

  Future<void> _persistSort(_AlbumSort sort, bool ascending) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_sortPrefsKey(widget.album.id), sort.name);
      await prefs.setBool(_sortAscendingPrefsKey(widget.album.id), ascending);
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to persist album sort',
        error: e,
        stackTrace: st,
        category: 'AlbumDetail',
      );
    }
  }

  List<SongsTableData>? _cachedRawSongs;
  _AlbumSort? _cachedSort;
  bool? _cachedSortAscending;
  List<SongsTableData> _cachedSortedSongs = const [];

  List<SongsTableData> _sorted(List<SongsTableData> songs) {
    if (identical(_cachedRawSongs, songs) &&
        _cachedSort == _sort &&
        _cachedSortAscending == _sortAscending) {
      return _cachedSortedSongs;
    }
    final out = List<SongsTableData>.of(songs);
    switch (_sort) {
      case _AlbumSort.title:
        out.sort(
          (a, b) => _sortAscending
              ? a.title.toLowerCase().compareTo(b.title.toLowerCase())
              : b.title.toLowerCase().compareTo(a.title.toLowerCase()),
        );
      case _AlbumSort.duration:
        out.sort(
          (a, b) => _sortAscending
              ? a.durationMs.compareTo(b.durationMs)
              : b.durationMs.compareTo(a.durationMs),
        );
      case _AlbumSort.track:
        final groups = groupAlbumDiscs<SongsTableData>([
          for (final song in out)
            AlbumDiscTrack<SongsTableData>(
              track: song,
              id: song.id.toString(),
              title: song.title,
              discNumber: song.discNumber,
              trackNumber: song.trackNumber,
            ),
        ]);
        final ordered = <SongsTableData>[
          for (final g in groups) ...g.tracks,
        ];
        out
          ..clear()
          ..addAll(_sortAscending ? ordered : ordered.reversed);
        break;
    }
    _cachedRawSongs = songs;
    _cachedSort = _sort;
    _cachedSortAscending = _sortAscending;
    _cachedSortedSongs = out;
    return out;
  }

  /// Display rows for the track list.
  ///
  /// Disc/track order comes from [groupAlbumDiscs], the single grouping
  /// implementation; title and duration sorts keep the plain sorted list and
  /// never interleave disc headers. Headers are drawn only for multi-disc
  /// albums, so a single-disc album renders exactly as before.
  List<_AlbumTrackRow> _trackRows(
    BuildContext context,
    List<SongsTableData> songs,
  ) {
    if (_sort != _AlbumSort.track || !_sortAscending) {
      return [for (final song in songs) _AlbumTrackRow(song: song)];
    }
    final groups = groupAlbumDiscs<SongsTableData>([
      for (final song in songs)
        AlbumDiscTrack<SongsTableData>(
          track: song,
          id: song.id.toString(),
          title: song.title,
          discNumber: song.discNumber,
          trackNumber: song.trackNumber,
        ),
    ]);
    return [
      for (final group in groups)
        for (var i = 0; i < group.tracks.length; i++)
          _AlbumTrackRow(
            song: group.tracks[i],
            discHeader: groups.isMultiDisc && i == 0
                ? _discHeader(context, group)
                : null,
          ),
    ];
  }

  /// Localized header for [group].
  String _discHeader(
    BuildContext context,
    AlbumDiscGroup<SongsTableData> group,
  ) {
    final disc = group.discNumber;
    return disc == null
        ? context.l10n.browseDiscUnnumbered
        : '${context.l10n.browseDisc} $disc';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isTablet = Adaptive.isTablet(context);

    final expandedHeight = isTablet
        ? (MediaQuery.sizeOf(context).height * 0.42).clamp(290.0, 390.0)
        : PulsrLayoutMetrics.heroHeight(context);
    _expandedHeight = expandedHeight;
    final artworkSize = (expandedHeight * 0.52).clamp(120.0, 210.0);

    final shouldSplit = PulsrBreakpoint.isLandscape(context) ||
        (Adaptive.isTablet(context) && context.screenWidth >= 800);

    return StreamBuilder<Result<List<AlbumsTableData>>>(
      stream: _albumsStream,
      builder: (context, albumSnap) {
        final liveAlbums = albumSnap.data?.fold(
              (_) => const <AlbumsTableData>[],
              (albums) => albums,
            ) ??
            const <AlbumsTableData>[];
        AlbumsTableData album = widget.album;
        for (final candidate in liveAlbums) {
          if (candidate.id == widget.album.id) {
            album = candidate;
            break;
          }
        }

        return StreamBuilder<Result<List<SongsTableData>>>(
          stream: _songsStream,
          builder: (context, snapshot) {
            Widget buildSongsView(List<SongsTableData> rawSongs) {
              final songs = _sorted(rawSongs);
              // `rows` is the rendered order; the queue follows it so a tap plays
              // in the order the user sees.
              final rows = _trackRows(context, songs);
              final orderedSongs = [for (final row in rows) row.song];
              final totalDurationMs = songs.fold<int>(
                0,
                (acc, s) => acc + s.durationMs,
              );
              final hasHiRes = songs.any(isHiResSong);
              final hasLossless = hasHiRes || songs.any(isLosslessSong);
              final releaseYear = songs
                  .map((s) => s.year)
                  .whereType<int>()
                  .cast<int?>()
                  .firstWhere((y) => y != null && y > 0, orElse: () => null);

              // Tablet / landscape: adopt the shared adaptive master-detail split so the
              // horizontal space shows artwork + actions beside the track list.
              if (shouldSplit) {
                return PulsrPagePopScope(
                  onPop: _selectedIds.isNotEmpty
                      ? () {
                          setState(() => _selectedIds.clear());
                        }
                      : null,
                  child: DetailScaffold(
                    titleText: album.title,
                    bottomNavigationBar:
                        _buildBulkActionsBar(context, orderedSongs),
                    onRefresh: () async {
                      if (mounted) setState(_updateStream);
                    },
                    hero: _buildSplitHero(
                      context,
                      album,
                      orderedSongs,
                      totalDurationMs: totalDurationMs,
                      hasHiRes: hasHiRes,
                      hasLossless: hasLossless,
                      releaseYear: releaseYear,
                    ),
                    body: _buildTrackListBody(context, rows),
                  ),
                );
              }

              // Phone / portrait: collapsing SliverAppBar layout.
              return PulsrPagePopScope(
                onPop: _selectedIds.isNotEmpty
                    ? () {
                        setState(() => _selectedIds.clear());
                      }
                    : null,
                child: Scaffold(
                  backgroundColor: p.bg,
                  bottomNavigationBar:
                      _buildBulkActionsBar(context, orderedSongs),
                  body: Center(
                    child: ConstrainedBox(
                      constraints:
                          PulsrLayoutMetrics.contentConstraints(context),
                      child: RefreshIndicator(
                        color: p.accent,
                        backgroundColor: p.surfaceContainer,
                        onRefresh: () async {
                          if (mounted) setState(_updateStream);
                        },
                        child: CustomScrollView(
                          controller: _scrollController,
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          slivers: [
                            SliverAppBar(
                              leading: const PulsrBackButton(),
                              expandedHeight: expandedHeight,
                              pinned: true,
                              elevation: 0,
                              scrolledUnderElevation: 0,
                              backgroundColor: p.bg,
                              surfaceTintColor: Colors.transparent,
                              centerTitle: true,
                              title: ExcludeSemantics(
                                excluding: !_showCollapsedTitle,
                                child: AnimatedOpacity(
                                  key:
                                      const Key('album_detail_collapsed_title'),
                                  duration: context.motion(PulsrMotion.state),
                                  opacity: _showCollapsedTitle ? 1.0 : 0.0,
                                  child: Text(
                                    widget.album.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: AppFontSize.subtitle,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              actions: [
                                IgnorePointer(
                                  ignoring: !_showCollapsedTitle,
                                  child: ExcludeSemantics(
                                    excluding: !_showCollapsedTitle,
                                    child: AnimatedOpacity(
                                      duration:
                                          context.motion(PulsrMotion.state),
                                      opacity: _showCollapsedTitle ? 1.0 : 0.0,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (songs.isNotEmpty)
                                            IconButton(
                                              constraints: const BoxConstraints(
                                                minWidth:
                                                    AppSpacing.minTouchTarget,
                                                minHeight:
                                                    AppSpacing.minTouchTarget,
                                              ),
                                              icon: Icon(
                                                Icons.play_circle_fill_rounded,
                                                color: p.accent,
                                                size: 28,
                                              ),
                                              tooltip: context.l10n.playAll,
                                              onPressed: () {
                                                PulsrHaptics.mediumImpact();
                                                context
                                                    .read<PlayerCubit>()
                                                    .playSong(
                                                      orderedSongs.first,
                                                      queue: orderedSongs,
                                                    );
                                              },
                                            ),
                                          const SizedBox(width: AppSpacing.xxs),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              flexibleSpace: FlexibleSpaceBar(
                                background: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        (p.isHighContrast ||
                                                (MediaQuery.maybeHighContrastOf(
                                                        context) ??
                                                    false) ||
                                                (p.isDark &&
                                                    p.bg.computeLuminance() <
                                                        0.001))
                                            ? p.bg
                                            : p.accent.withValues(
                                                alpha: p.isDark ? 0.16 : 0.10,
                                              ),
                                        p.bg,
                                      ],
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                    ),
                                  ),
                                  child: SafeArea(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.lg,
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          Container(
                                            decoration: BoxDecoration(
                                              borderRadius: AppRadii.r24All,
                                              boxShadow: p.isCalmDensity ||
                                                      p.isHighContrast ||
                                                      (MediaQuery
                                                              .maybeHighContrastOf(
                                                                  context) ??
                                                          false)
                                                  ? null
                                                  : [
                                                      BoxShadow(
                                                        color:
                                                            AppColors.scrimAt(
                                                          p.isDark
                                                              ? 0.45
                                                              : 0.18,
                                                        ),
                                                        blurRadius: 28,
                                                        offset:
                                                            const Offset(0, 10),
                                                      ),
                                                    ],
                                            ),
                                            child: Hero(
                                              tag: widget.heroTag ??
                                                  'album_${album.id}',
                                              child: Semantics(
                                                image: true,
                                                label: album.title,
                                                child: CachedArtwork(
                                                  id: album.id,
                                                  type: ArtworkType.ALBUM,
                                                  remoteUrl: album.artworkUri,
                                                  size: artworkSize,
                                                  borderRadius: 24,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: AppSpacing.sm),
                                          Text(
                                            album.title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                            style: Theme.of(context)
                                                .textTheme
                                                .headlineSmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: -0.3,
                                                  color: p.textPrimary,
                                                ),
                                          ),
                                          const SizedBox(
                                              height: AppSpacing.xxs),
                                          Text(
                                            album.artist,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: p.accent,
                                              fontWeight: FontWeight.w700,
                                              fontSize: AppFontSize.bodySmall,
                                            ),
                                          ),
                                          const SizedBox(height: AppSpacing.xs),
                                          _buildAlbumMetaRow(
                                            context,
                                            trackCount: songs.length,
                                            totalDurationMs: totalDurationMs,
                                            releaseYear: releaseYear,
                                            hasHiRes: hasHiRes,
                                            hasLossless: hasLossless,
                                            p: p,
                                          ),
                                          const SizedBox(height: AppSpacing.md),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsetsDirectional.fromSTEB(
                                  Adaptive.pagePadding(context),
                                  AppSpacing.xs,
                                  Adaptive.pagePadding(context),
                                  AppSpacing.xs,
                                ),
                                child: _actionButtons(context, orderedSongs),
                              ),
                            ),
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: Adaptive.pagePadding(context),
                                ),
                                child:
                                    _queueActionsHeader(context, orderedSongs),
                              ),
                            ),
                            SliverPadding(
                              padding: EdgeInsets.only(
                                top: AppSpacing.xxs,
                                bottom:
                                    PulsrLayoutMetrics.scrollBottom(context),
                              ),
                              sliver: rows.isEmpty
                                  ? SliverToBoxAdapter(
                                      child: Padding(
                                        padding:
                                            const EdgeInsets.all(AppSpacing.xl),
                                        child: Semantics(
                                          liveRegion: true,
                                          child: PulsrEmptyState(
                                            icon: Icons.music_off_rounded,
                                            title: context.l10n.browseNoTracks,
                                            subtitle: context
                                                .l10n.browseNoTracksFound,
                                          ),
                                        ),
                                      ),
                                    )
                                  : SliverList.builder(
                                      addAutomaticKeepAlives: false,
                                      addRepaintBoundaries: true,
                                      itemCount: rows.length,
                                      itemBuilder: (context, index) {
                                        return _buildSongItem(
                                          context,
                                          orderedSongs,
                                          rows[index],
                                          index,
                                        );
                                      },
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            final emptyView = buildSongsView(const []);

            return AsyncStateBuilder<Result<List<SongsTableData>>>(
              snapshot: snapshot,
              loadingWidget: _AlbumLoadingView(
                album: album,
                expandedHeight: expandedHeight,
                artworkSize: artworkSize,
              ),
              emptyWidget: emptyView,
              onError: (_) =>
                  _AlbumErrorView(onRetry: () => setState(_updateStream)),
              onData: (result) => result.fold(
                (_) => _AlbumErrorView(onRetry: () => setState(_updateStream)),
                buildSongsView,
              ),
            );
          },
        );
      },
    );
  }

  void _setState(VoidCallback fn) => setState(fn);
}
