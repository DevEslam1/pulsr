// lib/features/library/presentation/tabs/library_songs_tab.dart
part of '../library_screen.dart';

final RegExp _railAsciiLetter = RegExp(r'^[A-Z]$');
final RegExp _leadingArticlePattern =
    RegExp(r'^(?:the|an|a)\s+', caseSensitive: false);

/// Resolves the first list index for an alphabet-rail letter. Strips leading
/// English articles ("The", "An", "A") when followed by a remainder, and uses '#'
/// for every title whose effective initial is not an ASCII letter (digits,
/// symbols, non-Latin scripts).
@visibleForTesting
int libraryRailLetterIndex(String letter, List<SongsTableData> songs) {
  return songs.indexWhere((song) {
    final trimmed = song.title.trim();
    if (trimmed.isEmpty) return letter == '#';
    final stripped = trimmed.replaceFirst(_leadingArticlePattern, '').trim();
    final effective = stripped.isNotEmpty ? stripped : trimmed;
    final initial = effective[0].toUpperCase();
    if (letter == '#') return !_railAsciiLetter.hasMatch(initial);
    return initial == letter;
  });
}

mixin LibrarySongsTab on State<LibraryScreen> {
  /// Ensures the list head is pre-resolved exactly once per screen, so the
  /// first online taps don't pay the network resolve. Warms the top few online
  /// tracks (staggered inside [warmStreams]) rather than just the first, since
  /// a user often taps a little way down a freshly opened list.
  bool _warmedHeadOnline = false;
  // BUG-04: identity signature of the list head, so a rescan that inserts new
  // online tracks at the top re-arms the pre-warm instead of short-circuiting
  // forever on `_warmedHeadOnline`.
  int? _warmedHeadSignature;

  List<SongsTableData>? _downloadedRef;
  LibraryTabSortSpec? _downloadedSortRef;
  List<SongsTableData> _sortedDownloadedCache = const [];
  int _downloadedTotalBytesCache = 0;

  void _ensureDownloadedMemo(
    List<SongsTableData> raw,
    LibraryTabSortSpec sort,
  ) {
    if (identical(_downloadedRef, raw) && _downloadedSortRef == sort) return;
    _downloadedRef = raw;
    _downloadedSortRef = sort;
    _sortedDownloadedCache = LibraryTabSort.sortSongs(raw, sort);
    var total = 0;
    for (final s in raw) {
      total += s.fileSize ?? 0;
    }
    _downloadedTotalBytesCache = total;
  }

  void _warmHeadOnlineIfNeeded(
    List<SongsTableData> songs,
    PlayerCubit playerCubit,
  ) {
    if (songs.isEmpty) return;
    final signature = Object.hashAll(songs.take(20).map((s) => s.id));
    if (_warmedHeadOnline && _warmedHeadSignature == signature) return;
    _warmedHeadOnline = true;
    _warmedHeadSignature = signature;
    final online = [
      for (final s in songs)
        if (s.source == SongSource.youtube &&
            s.isDownloaded != true &&
            (s.remoteId?.isNotEmpty ?? false))
          s,
    ];
    if (online.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        playerCubit.warmStreams(online, count: 3);
      }
    });
  }

  /// Computes the tablet multi-column [SongTile] row height so 1.0x stays
  /// compact (72dp) while large accessibility text scales (up to 2.0x) grow
  /// cleanly instead of clipping or overflowing vertically.
  double _songGridTileExtent(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    if (textScale <= 1.0) return 72.0;
    final scaledTextHeight =
        (AppFontSize.body + AppFontSize.label) * textScale * 1.45;
    return (scaledTextHeight + 28.0)
        .ceilToDouble()
        .clamp(72.0, double.infinity);
  }

  // ================= SONGS =================
  Widget _buildSongsTab(
    BuildContext context,
    LibraryState state,
    LibraryCubit cubit,
    PlayerCubit playerCubit,
  ) {
    final p = context.palette;
    final songs = state.songs;
    _warmHeadOnlineIfNeeded(songs, playerCubit);
    if (songs.isEmpty && state.errorMessage != null) {
      return _buildLibraryErrorState(context, state);
    }
    if (songs.isEmpty) {
      if (state.isLoading) {
        return SkeletonList(
          padding: EdgeInsetsDirectional.fromSTEB(
            Adaptive.pagePadding(context),
            AppSpacing.sm,
            Adaptive.pagePadding(context),
            PulsrLayoutMetrics.scrollBottom(context),
          ),
        );
      }
      return _buildEmpty(
        context,
        title: context.l10n.noSongsFound,
        subtitle: context.l10n.noSongsSubtitle,
        icon: Icons.music_note_rounded,
      );
    }

    final isGrid = state.viewMode == LibraryViewMode.grid;
    final hasMore = cubit.hasMoreSongs;
    final pagePad = Adaptive.pagePadding(context);
    final listEdgeInset =
        (pagePad - AppSpacing.xs - AppSpacing.s10).clamp(0.0, double.infinity);

    Widget buildLoadMoreTile() {
      if (!state.isLoadingMore) return const SizedBox.shrink();
      return const SkeletonShimmer(
        child: SkeletonSongRow(artworkSize: 40),
      );
    }

    Widget buildQuickActionBar() {
      return Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          pagePad,
          AppSpacing.sm,
          pagePad,
          AppSpacing.xs,
        ),
        child: Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('library_songs_play_all'),
                onPressed: () =>
                    playerCubit.playSong(songs.first, queue: songs),
                icon: const Icon(Icons.play_arrow_rounded, size: 20),
                label: Text(
                  context.l10n.playAll,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, AppSpacing.minTouchTarget),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.s10,
                  ),
                  backgroundColor: p.accent,
                  foregroundColor: p.onAccent,
                  elevation: 0,
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: AppFontSize.body,
                    fontWeight: FontWeight.w700,
                    letterSpacing: AppTracking.title,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.s10),
            Expanded(
              child: FilledButton.tonalIcon(
                key: const ValueKey('library_songs_shuffle'),
                onPressed: () {
                  final shuffled = List<SongsTableData>.from(songs)..shuffle();
                  playerCubit.playSong(shuffled.first, queue: shuffled);
                },
                icon: const Icon(Icons.shuffle_rounded, size: 18),
                label: Text(
                  context.l10n.shuffle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, AppSpacing.minTouchTarget),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.s10,
                  ),
                  backgroundColor: p.surfaceContainer,
                  foregroundColor: p.textPrimary,
                  elevation: 0,
                  side: BorderSide(color: p.hairline),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: AppFontSize.body,
                    fontWeight: FontWeight.w700,
                    letterSpacing: AppTracking.title,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (isGrid) {
      return RefreshIndicator(
        color: p.accent,
        backgroundColor: p.surfaceContainer,
        onRefresh: () => _handleRefresh(context),
        child: Column(
          children: [
            buildQuickActionBar(),
            Expanded(
              child: GridView.builder(
                // Grid shares the list's scroll controller so the same near-bottom
                // listener grows the paginated window instead of hard-stopping at
                // the first page (500 rows).
                controller: _songsScrollController,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                addAutomaticKeepAlives: false,
                addRepaintBoundaries: true,
                padding: EdgeInsetsDirectional.fromSTEB(
                  Adaptive.pagePadding(context),
                  AppSpacing.xs,
                  Adaptive.pagePadding(context),
                  PulsrLayoutMetrics.scrollBottom(context),
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: PulsrAdaptiveGrid.dynamicColumns(
                    context,
                    minItemWidth: 160,
                    minColumns: 2,
                    maxColumns: 6,
                  ),
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.76,
                ),
                itemCount: songs.length + (hasMore ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index >= songs.length) {
                    return Center(child: buildLoadMoreTile());
                  }
                  final song = songs[index];
                  final isSelected = state.selectedSongIds.contains(song.id);
                  final badge = songQualityBadge(song);

                  return Semantics(
                    key: ValueKey('song_grid_${song.id}'),
                    button: true,
                    selected: isSelected,
                    label: '${song.title}, ${song.artist}',
                    child: Material(
                      color: p.surfaceCard,
                      borderRadius: AppRadii.r18All,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        borderRadius: AppRadii.r18All,
                        onTap: () {
                          if (state.isMultiSelectMode) {
                            cubit.toggleSongSelection(song.id);
                          } else {
                            playerCubit.playSong(song, queue: songs);
                          }
                        },
                        onLongPress: () => cubit.toggleSongSelection(song.id),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: AppRadii.r18All,
                            border: Border.all(
                              color: isSelected ? p.accent : p.hairline,
                              width: isSelected ? 1.5 : 1.0,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Stack(
                                  children: [
                                    Positioned.fill(
                                      child: CachedArtwork(
                                        id: song.id,
                                        remoteUrl: song.remoteArtworkUrl ??
                                            song.artworkUri,
                                        albumId: song.albumId,
                                        type: ArtworkType.AUDIO,
                                        size: double.infinity,
                                        borderRadius: 17,
                                      ),
                                    ),
                                    if (isSelected)
                                      Positioned.fill(
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: p.accent
                                                .withValues(alpha: 0.45),
                                            borderRadius: AppRadii.r16All,
                                          ),
                                          child: Center(
                                            child: Icon(
                                              Icons.check_circle_rounded,
                                              color: p.onAccent,
                                              size: 36,
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (badge != null && isLosslessSong(song))
                                      PositionedDirectional(
                                        start: 8,
                                        bottom: 8,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.scrimAt(0.68),
                                            borderRadius: AppRadii.r6All,
                                          ),
                                          child: Text(
                                            badge,
                                            style: const TextStyle(
                                              fontSize: AppFontSize.caption,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.qualityBadgeCyan,
                                            ),
                                          ),
                                        ),
                                      ),
                                    PositionedDirectional(
                                      end: 6,
                                      top: 6,
                                      child: Material(
                                        color: AppColors.scrimAt(0.55),
                                        shape: const CircleBorder(),
                                        child: InkWell(
                                          customBorder: const CircleBorder(),
                                          onTap: () => SongOptionsSheet.show(
                                            context,
                                            song: song,
                                          ),
                                          child: SizedBox(
                                            width: AppSpacing.minTouchTarget,
                                            height: AppSpacing.minTouchTarget,
                                            child: Center(
                                              child: Icon(
                                                Icons.more_vert_rounded,
                                                color: context
                                                    .playerSurfacePalette
                                                    .highContrastInk,
                                                size: 18,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.xs,
                                  vertical: AppSpacing.s6,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      song.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: p.textPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: AppFontSize.bodySmall,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      song.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: p.textSecondary,
                                        fontSize: AppFontSize.label,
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
                },
              ),
            ),
          ],
        ),
      );
    }

    final alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ#'.split('');
    final trackCols = PulsrAdaptiveGrid.songColumns(context);

    Widget buildSongItem(SongsTableData song, int index) {
      return PulsrDismissible(
        key: ValueKey('song_${song.id}'),
        startToEndLabel: context.l10n.playNext,
        endToStartLabel: context.l10n.favorite,
        backgroundBuilder: (context, isConfirming) =>
            PulsrDismissible.buildActionBackground(
          context: context,
          icon: Icons.playlist_play_rounded,
          label: context.l10n.playNext,
          color: p.accent,
          backgroundColor: p.accentContainer,
          isConfirming: isConfirming,
        ),
        secondaryBackgroundBuilder: (context, isConfirming) =>
            PulsrDismissible.buildActionBackground(
          context: context,
          icon: Icons.favorite_rounded,
          label: context.l10n.favorite,
          color: p.favorite,
          backgroundColor: p.favorite.withValues(alpha: 0.2),
          isConfirming: isConfirming,
          isEnd: true,
        ),
        onConfirm: (direction) async {
          if (direction == DismissDirection.startToEnd) {
            playerCubit.playNext(song);
          } else {
            cubit.toggleFavorite(song.id);
          }
          return false;
        },
        child: SongTile(
          song: song,
          selected: state.selectedSongIds.contains(song.id),
          onTap: () {
            if (state.isMultiSelectMode) {
              cubit.toggleSongSelection(song.id);
            } else {
              playerCubit.playSong(song, queue: songs);
            }
          },
          onLongPress: () => cubit.toggleSongSelection(song.id),
          onMorePressed: () => SongOptionsSheet.show(context, song: song),
        ),
      );
    }

    // BUG-13: gate the A–Z rail on the space actually available to the list
    // area, not the full window height.
    return LayoutBuilder(
      builder: (context, constraints) {
        final showAlphabet = songs.length >= 15 &&
            state.sortBy == 'title' &&
            constraints.maxHeight >= 500;
        return RefreshIndicator(
          color: p.accent,
          backgroundColor: p.surfaceContainer,
          onRefresh: () => _handleRefresh(context),
          child: Column(
            children: [
              buildQuickActionBar(),
              Expanded(
                child: Stack(
                  children: [
                    trackCols > 1
                        ? GridView.builder(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            controller: _songsScrollController,
                            addAutomaticKeepAlives: false,
                            addRepaintBoundaries: true,
                            padding: EdgeInsetsDirectional.only(
                              bottom: PulsrLayoutMetrics.scrollBottom(context),
                              top: AppSpacing.xxs,
                              start: listEdgeInset,
                              end: listEdgeInset,
                            ),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: trackCols,
                              mainAxisExtent: _songGridTileExtent(context),
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 4,
                            ),
                            itemCount: songs.length + (hasMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= songs.length) {
                                return buildLoadMoreTile();
                              }
                              return StaggeredReveal(
                                index: index,
                                groupKey: '${state.sortBy}-${state.ascending}',
                                child: buildSongItem(songs[index], index),
                              );
                            },
                          )
                        : CustomScrollView(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            controller: _songsScrollController,
                            slivers: [
                              SliverPadding(
                                padding: EdgeInsetsDirectional.only(
                                  top: AppSpacing.xxs,
                                  start: listEdgeInset,
                                  end: listEdgeInset,
                                  bottom: hasMore
                                      ? 0
                                      : PulsrLayoutMetrics.scrollBottom(
                                          context),
                                ),
                                sliver: SliverFixedExtentList(
                                  itemExtent: _songGridTileExtent(context),
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) => StaggeredReveal(
                                      index: index,
                                      groupKey:
                                          '${state.sortBy}-${state.ascending}',
                                      child: buildSongItem(songs[index], index),
                                    ),
                                    childCount: songs.length,
                                    addAutomaticKeepAlives: false,
                                    addRepaintBoundaries: true,
                                  ),
                                ),
                              ),
                              if (hasMore)
                                SliverPadding(
                                  padding: EdgeInsetsDirectional.only(
                                    start: listEdgeInset,
                                    end: listEdgeInset,
                                    bottom: PulsrLayoutMetrics.scrollBottom(
                                        context),
                                  ),
                                  sliver: SliverToBoxAdapter(
                                    child: buildLoadMoreTile(),
                                  ),
                                ),
                            ],
                          ),
                    if (showAlphabet)
                      PositionedDirectional(
                        end: 4,
                        top: 8,
                        bottom: 150,
                        child: AlphabetQuickScroll(
                          availableLetters: alphabet,
                          onLetterSelected: (l) => _scrollToLetter(l, songs),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ================= DOWNLOADED =================
  Widget _buildDownloadedTab(
    BuildContext context,
    LibraryState state,
    LibraryCubit cubit,
    PlayerCubit playerCubit,
  ) {
    final p = context.palette;
    // Full downloaded list from the repository stream (not the paginated
    // songs window), so downloads outside page 1 stay visible and counted.
    _ensureDownloadedMemo(state.downloadedSongs, _tabSortFor('downloaded'));
    final downloaded = _sortedDownloadedCache;
    final trackCols = PulsrAdaptiveGrid.songColumns(context);

    if (downloaded.isEmpty) {
      return _buildEmpty(
        context,
        icon: Icons.cloud_download_rounded,
        title: context.l10n.noDownloadsYet,
        subtitle: context.l10n.noDownloadsYetSubtitle,
        actionLabel: context.l10n.exploreOnlineMusic,
        actionIcon: Icons.travel_explore_rounded,
        onAction: () => context.go('/'),
      );
    }

    final totalSizeBytes = _downloadedTotalBytesCache;
    final totalMb = (totalSizeBytes / (1024 * 1024)).toStringAsFixed(1);

    return RefreshIndicator(
      color: p.accent,
      backgroundColor: p.surfaceContainer,
      onRefresh: () => _handleRefresh(context),
      child: Column(
        children: [
          // ---------- Header Card with Play All & Shuffle ----------
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              Adaptive.pagePadding(context),
              AppSpacing.sm,
              Adaptive.pagePadding(context),
              AppSpacing.xs,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: p.surfaceCard,
                borderRadius: AppRadii.r18All,
                border: Border.all(color: p.hairline),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.s10),
                    decoration: BoxDecoration(
                      color: AppColors.tabDownloaded.withValues(alpha: 0.16),
                      borderRadius: AppRadii.r12All,
                    ),
                    child: const Icon(
                      Icons.download_done_rounded,
                      color: AppColors.tabDownloaded,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.offlineDownloads,
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: AppFontSize.callout,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s2),
                        Text(
                          totalSizeBytes > 0
                              ? '${context.l10n.tracksCount(downloaded.length)} • $totalMb MB'
                              : context.l10n.tracksCount(downloaded.length),
                          style: TextStyle(
                            color: p.textSecondary,
                            fontSize: AppFontSize.label,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filled(
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: p.onAccent,
                      shape: const CircleBorder(),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 22),
                    tooltip: context.l10n.playAll,
                    onPressed: () => playerCubit.playSong(
                      downloaded.first,
                      queue: downloaded,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  IconButton.filledTonal(
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: p.surfaceContainerHigh,
                      foregroundColor: p.textPrimary,
                      shape: CircleBorder(
                        side: BorderSide(color: p.hairline),
                      ),
                    ),
                    icon: const Icon(Icons.shuffle_rounded, size: 18),
                    tooltip: context.l10n.shuffle,
                    onPressed: () {
                      final shuffled = List<SongsTableData>.from(downloaded)
                        ..shuffle();
                      playerCubit.playSong(shuffled.first, queue: shuffled);
                    },
                  ),
                ],
              ),
            ),
          ),

          // ---------- List of Downloaded Songs ----------
          Expanded(
            child: trackCols > 1
                ? GridView.builder(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    addAutomaticKeepAlives: false,
                    addRepaintBoundaries: true,
                    padding: EdgeInsetsDirectional.only(
                      bottom: PulsrLayoutMetrics.scrollBottom(context),
                      top: AppSpacing.xxs,
                      start: (Adaptive.pagePadding(context) -
                              AppSpacing.xs -
                              AppSpacing.s10)
                          .clamp(0.0, double.infinity),
                      end: (Adaptive.pagePadding(context) -
                              AppSpacing.xs -
                              AppSpacing.s10)
                          .clamp(0.0, double.infinity),
                    ),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: trackCols,
                      mainAxisExtent: _songGridTileExtent(context),
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 4,
                    ),
                    itemCount: downloaded.length,
                    itemBuilder: (context, index) {
                      final song = downloaded[index];
                      return _buildDownloadedSongTile(
                        context,
                        song: song,
                        index: index,
                        downloaded: downloaded,
                        state: state,
                        cubit: cubit,
                        playerCubit: playerCubit,
                        p: p,
                      );
                    },
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    itemExtent: _songGridTileExtent(context),
                    addAutomaticKeepAlives: false,
                    addRepaintBoundaries: true,
                    padding: EdgeInsetsDirectional.only(
                      bottom: PulsrLayoutMetrics.scrollBottom(context),
                      top: AppSpacing.xxs,
                      start: AppSpacing.xxs,
                      end: AppSpacing.xxs,
                    ),
                    itemCount: downloaded.length,
                    itemBuilder: (context, index) {
                      final song = downloaded[index];
                      return _buildDownloadedSongTile(
                        context,
                        song: song,
                        index: index,
                        downloaded: downloaded,
                        state: state,
                        cubit: cubit,
                        playerCubit: playerCubit,
                        p: p,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadedSongTile(
    BuildContext context, {
    required SongsTableData song,
    required int index,
    required List<SongsTableData> downloaded,
    required LibraryState state,
    required LibraryCubit cubit,
    required PlayerCubit playerCubit,
    required PulsrPalette p,
  }) {
    return PulsrDismissible(
      key: ValueKey('dl_${song.id}'),
      startToEndLabel: context.l10n.playNext,
      endToStartLabel: context.l10n.favorite,
      backgroundBuilder: (context, isConfirming) =>
          PulsrDismissible.buildActionBackground(
        context: context,
        icon: Icons.playlist_play_rounded,
        label: context.l10n.playNext,
        color: p.accent,
        backgroundColor: p.accentContainer,
        isConfirming: isConfirming,
      ),
      secondaryBackgroundBuilder: (context, isConfirming) =>
          PulsrDismissible.buildActionBackground(
        context: context,
        icon: Icons.favorite_rounded,
        label: context.l10n.favorite,
        color: p.favorite,
        backgroundColor: p.favorite.withValues(alpha: 0.2),
        isConfirming: isConfirming,
        isEnd: true,
      ),
      onConfirm: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          playerCubit.playNext(song);
        } else {
          cubit.toggleFavorite(song.id);
        }
        return false;
      },
      child: SongTile(
        song: song,
        index: index,
        selected: state.selectedSongIds.contains(song.id),
        onTap: () {
          if (state.isMultiSelectMode) {
            cubit.toggleSongSelection(song.id);
          } else {
            playerCubit.playSong(song, queue: downloaded);
          }
        },
        onLongPress: () => cubit.toggleSongSelection(song.id),
        onMorePressed: () => SongOptionsSheet.show(context, song: song),
      ),
    );
  }

  // Requires: provided by the composing class (same library).
  Widget _buildLibraryErrorState(BuildContext context, LibraryState state);

  // Requires: provided by the composing class (same library).
  Widget _buildEmpty(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    String? actionLabel,
    IconData? actionIcon,
    VoidCallback? onAction,
  });

  // Requires: provided by the composing class (same library).
  Future<void> _handleRefresh(BuildContext context);

  // Requires: provided by the composing class (same library).
  void _scrollToLetter(String letter, List<SongsTableData> songs);

  // Requires: provided by the composing class (same library).
  ScrollController get _songsScrollController;

  // Requires: provided by the composing class (same library).
  LibraryTabSortSpec _tabSortFor(String tabName);
}
