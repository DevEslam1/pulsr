part of 'search_screen.dart';

// ==================== LOCAL RESULTS ====================
class _LocalResults extends StatelessWidget {
  final SearchState state;
  final VoidCallback onClear;
  final ValueChanged<String> onOpenArtist;
  final ValueChanged<String> onOpenAlbum;

  const _LocalResults({
    required this.state,
    required this.onClear,
    required this.onOpenArtist,
    required this.onOpenAlbum,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final cubit = context.read<SearchCubit>();
    final player = context.read<PlayerCubit>();
    final pending = cubit.isDebouncing;
    final artistNotifier = _safeArtistResults(cubit);
    final albumNotifier = _safeAlbumResults(cubit);
    return ListenableBuilder(
      listenable: Listenable.merge([
        if (artistNotifier != null) artistNotifier,
        if (albumNotifier != null) albumNotifier,
      ]),
      builder: (context, _) {
        final directArtists =
            artistNotifier?.value ?? const <ArtistsTableData>[];
        final directAlbums = albumNotifier?.value ?? const <AlbumsTableData>[];
        final filter = state.selectedFilter;
        final derived = _deriveEntities(state.results);
        final allArtists = (filter == 'All' || filter == 'Artists')
            ? _mergeArtistEntities(directArtists, derived.artists)
            : const <_DerivedEntity>[];
        final allAlbums = (filter == 'All' || filter == 'Albums')
            ? _mergeAlbumEntities(directAlbums, derived.albums)
            : const <_DerivedEntity>[];
        final artists = allArtists.take(10).toList();
        final albums = allAlbums.take(10).toList();
        final hasAnyEntityMatch = artists.isNotEmpty || albums.isNotEmpty;

        if ((state.isLoading || pending) &&
            state.results.isEmpty &&
            !hasAnyEntityMatch) {
          return const SkeletonList(
              padding: EdgeInsets.only(top: AppSpacing.xs));
        }
        final error = state.errorMessage;
        if (error != null && state.results.isEmpty && !hasAnyEntityMatch) {
          return PulsrEmptyState(
            icon: Icons.error_outline_rounded,
            title: context.l10n.somethingWentWrong,
            subtitle: resolveUiErrorMessage(context, error),
            primaryActionLabel: context.l10n.retry,
            primaryActionIcon: Icons.refresh_rounded,
            onPrimaryAction: cubit.retry,
          );
        }
        if (state.results.isEmpty && !hasAnyEntityMatch) {
          return PulsrEmptyState(
            icon: Icons.search_off_rounded,
            title: context.l10n.noResultsFound,
            subtitle:
                '${context.l10n.noResultsSubtitle} "${state.query.trim()}"',
            primaryActionLabel: context.l10n.clearSearchQuery,
            primaryActionIcon: Icons.backspace_rounded,
            onPrimaryAction: onClear,
          );
        }

        return RefreshIndicator(
          color: p.accent,
          backgroundColor: p.surfaceContainer,
          onRefresh: cubit.refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              if (artists.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: _buildSectionHeader(
                    context: context,
                    icon: Icons.person_rounded,
                    title: context.l10n.artists,
                    count: allArtists.length,
                    isLoading: false,
                    p: p,
                  ),
                ),
                SliverToBoxAdapter(
                  child: _EntityRail(
                    entities: artists,
                    query: state.query,
                    round: true,
                    onTap: onOpenArtist,
                  ),
                ),
              ],
              if (albums.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: _buildSectionHeader(
                    context: context,
                    icon: Icons.album_rounded,
                    title: context.l10n.albums,
                    count: allAlbums.length,
                    isLoading: false,
                    p: p,
                  ),
                ),
                SliverToBoxAdapter(
                  child: _EntityRail(
                    entities: albums,
                    query: state.query,
                    round: false,
                    onTap: onOpenAlbum,
                  ),
                ),
              ],
              if (state.results.isNotEmpty || !hasAnyEntityMatch) ...[
                SliverToBoxAdapter(
                  child: _buildSectionHeader(
                    context: context,
                    icon: Icons.music_note_rounded,
                    title: context.l10n.songs,
                    count: state.results.length,
                    isLoading: state.isLoading,
                    p: p,
                  ),
                ),
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final song = state.results[index];
                      return HighlightedSongTile(
                        song: song,
                        query: state.query,
                        subtitleOverride: '${song.artist} • ${song.album}',
                        onTap: () {
                          cubit.commitQuery();
                          cubit.recordPlayedSong(song);
                          player.playSong(song, queue: state.results);
                        },
                        onMorePressed: () =>
                            SongOptionsSheet.show(context, song: song),
                      );
                    },
                    childCount: state.results.length,
                  ),
                ),
              ],
              SliverToBoxAdapter(
                child: ValueListenableBuilder<bool>(
                  valueListenable: cubit.hasMoreResults,
                  builder: (context, hasMore, _) => hasMore
                      ? _ShowMoreButton(
                          expanded: false,
                          onPressed: cubit.showMoreResults,
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              SliverToBoxAdapter(
                child:
                    SizedBox(height: PulsrLayoutMetrics.scrollBottom(context)),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DerivedEntity {
  final String name;
  final int songId;
  final int? artistId;
  final int? albumId;
  final String? artworkUrl;
  final ArtworkType artworkType;

  const _DerivedEntity({
    required this.name,
    required this.songId,
    this.artistId,
    this.albumId,
    this.artworkUrl,
    this.artworkType = ArtworkType.AUDIO,
  });
}

ValueNotifier<List<ArtistsTableData>>? _safeArtistResults(SearchCubit cubit) {
  try {
    return cubit.artistResults;
  } catch (_) {
    return null;
  }
}

ValueNotifier<List<AlbumsTableData>>? _safeAlbumResults(SearchCubit cubit) {
  try {
    return cubit.albumResults;
  } catch (_) {
    return null;
  }
}

List<_DerivedEntity> _mergeArtistEntities(
  List<ArtistsTableData> direct,
  List<_DerivedEntity> derived,
) {
  if (direct.isEmpty) return derived;
  final derivedByName = {
    for (final e in derived) e.name.toLowerCase(): e,
  };
  final merged = <_DerivedEntity>[];
  final seen = <String>{};
  for (final a in direct) {
    final name = a.name.trim();
    if (name.isEmpty || !seen.add(name.toLowerCase())) continue;
    final fromSongs = derivedByName[name.toLowerCase()];
    merged.add(_DerivedEntity(
      name: name,
      songId: fromSongs?.songId ?? a.id,
      artistId: a.id,
      albumId: fromSongs?.albumId,
      artworkUrl: a.artworkUri ?? fromSongs?.artworkUrl,
      artworkType: fromSongs != null ? ArtworkType.AUDIO : ArtworkType.ARTIST,
    ));
  }
  for (final e in derived) {
    if (seen.add(e.name.toLowerCase())) {
      merged.add(e);
    }
  }
  return merged;
}

List<_DerivedEntity> _mergeAlbumEntities(
  List<AlbumsTableData> direct,
  List<_DerivedEntity> derived,
) {
  if (direct.isEmpty) return derived;
  final derivedByName = {
    for (final e in derived) e.name.toLowerCase(): e,
  };
  final merged = <_DerivedEntity>[];
  final seen = <String>{};
  for (final al in direct) {
    final name = al.title.trim();
    if (name.isEmpty || !seen.add(name.toLowerCase())) continue;
    final fromSongs = derivedByName[name.toLowerCase()];
    merged.add(_DerivedEntity(
      name: name,
      songId: fromSongs?.songId ?? al.id,
      albumId: al.id,
      artworkUrl: al.artworkUri ?? fromSongs?.artworkUrl,
      artworkType: fromSongs != null ? ArtworkType.AUDIO : ArtworkType.ALBUM,
    ));
  }
  for (final e in derived) {
    if (seen.add(e.name.toLowerCase())) {
      merged.add(e);
    }
  }
  return merged;
}

({List<_DerivedEntity> artists, List<_DerivedEntity> albums}) _deriveEntities(
  List<SongsTableData> results,
) {
  final artists = <_DerivedEntity>[];
  final albums = <_DerivedEntity>[];
  final seenA = <String>{};
  final seenB = <String>{};
  for (final s in results) {
    final a = s.artist.trim();
    if (a.isNotEmpty && seenA.add(a.toLowerCase())) {
      artists.add(
        _DerivedEntity(
          name: a,
          songId: s.id,
          albumId: s.albumId,
          artworkUrl: s.remoteArtworkUrl ?? s.artworkUri,
        ),
      );
    }
    final b = s.album.trim();
    if (b.isNotEmpty && seenB.add(b.toLowerCase())) {
      albums.add(
        _DerivedEntity(
          name: b,
          songId: s.id,
          albumId: s.albumId,
          artworkUrl: s.remoteArtworkUrl ?? s.artworkUri,
        ),
      );
    }
  }
  return (artists: artists, albums: albums);
}

/// Horizontal rail of artist / album cards with representative artwork.
class _EntityRail extends StatelessWidget {
  final List<_DerivedEntity> entities;
  final String query;
  final bool round;
  final ValueChanged<String> onTap;

  const _EntityRail({
    required this.entities,
    required this.query,
    required this.round,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final scale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
    return SizedBox(
      height: 124 + (scale - 1.0) * 30,
      child: PulsrScrollEdgeFade(
        fadeColor: p.bg,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.symmetric(
            horizontal: Adaptive.pagePadding(context),
            vertical: AppSpacing.xxs,
          ),
          itemCount: entities.length,
          separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
          itemBuilder: (context, i) {
            final item = entities[i];
            return Semantics(
              button: true,
              label: item.name,
              child: InkWell(
                borderRadius: AppRadii.r16All,
                onTap: () {
                  PulsrHaptics.selectionClick();
                  onTap(item.name);
                },
                child: Container(
                  width: 88,
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: p.surfaceContainer.withValues(alpha: 0.55),
                    borderRadius: AppRadii.r16All,
                    border: Border.all(color: p.hairline),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 56,
                        height: 56,
                        child: CachedArtwork(
                          id: item.songId,
                          remoteUrl: item.artworkUrl,
                          albumId: item.albumId,
                          type: item.artworkType,
                          size: 56,
                          borderRadius: round ? 28 : 14,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      PulsrHighlightedText(
                        text: item.name,
                        query: query,
                        baseStyle: TextStyle(
                          color: p.textPrimary,
                          fontSize: AppFontSize.label,
                          fontWeight: FontWeight.w600,
                        ),
                        matchStyle: TextStyle(
                          color: p.accent,
                          fontSize: AppFontSize.label,
                          fontWeight: FontWeight.w800,
                        ),
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ==================== UNIFIED SEARCH RESULTS ====================
class _UnifiedSearchResults extends StatefulWidget {
  final String query;
  final VoidCallback onClear;
  final VoidCallback onCommit;
  final ValueChanged<String> onOpenArtist;
  final ValueChanged<String> onOpenAlbum;

  const _UnifiedSearchResults({
    required this.query,
    required this.onClear,
    required this.onCommit,
    required this.onOpenArtist,
    required this.onOpenAlbum,
  });

  @override
  State<_UnifiedSearchResults> createState() => _UnifiedSearchResultsState();
}

class _UnifiedSearchResultsState extends State<_UnifiedSearchResults> {
  static const int _localPreview = 5;
  static const int _onlinePreview = 10;
  bool _expandLocal = false;
  bool _expandOnline = false;

  @override
  void didUpdateWidget(covariant _UnifiedSearchResults old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query) {
      _expandLocal = false;
      _expandOnline = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final player = context.read<PlayerCubit>();
    final isOffline = context.select<SettingsCubit?, bool>(
      (c) => c?.state.offlineOnlyMode ?? false,
    );

    return BlocBuilder<SearchCubit, SearchState>(
      builder: (context, local) {
        return BlocBuilder<YtmSearchCubit, YtmSearchState>(
          builder: (context, ytm) {
            final localCubit = context.read<SearchCubit>();
            final ytmCubit = context.read<YtmSearchCubit>();
            final artistNotifier = _safeArtistResults(localCubit);
            final albumNotifier = _safeAlbumResults(localCubit);
            return ListenableBuilder(
              listenable: Listenable.merge([
                if (artistNotifier != null) artistNotifier,
                if (albumNotifier != null) albumNotifier,
              ]),
              builder: (context, _) {
                final localPending = localCubit.isDebouncing;
                final onlinePending = ytmCubit.isDebouncing;
                final localDone = !local.isLoading && !localPending;
                final onlineDone =
                    isOffline || (!ytm.isLoading && !onlinePending);
                final onlineEmpty = isOffline ||
                    (ytm.results.isEmpty && ytm.hasSearched && !onlinePending);

                final localSongs = local.results;
                final localShown = _expandLocal
                    ? localSongs
                    : localSongs.take(_localPreview).toList();
                final onlineTracks = ytm.results;
                final onlineSongs = [
                  for (final t in onlineTracks) t.toSongData()
                ];
                final onlineShown = _expandOnline
                    ? onlineSongs.length
                    : onlineSongs.length.clamp(0, _onlinePreview);

                final filter = local.selectedFilter;
                final directArtists = artistNotifier?.value ?? const [];
                final directAlbums = albumNotifier?.value ?? const [];
                final entities = _deriveEntities(localSongs);
                final allArtists = (filter == 'All' || filter == 'Artists')
                    ? _mergeArtistEntities(directArtists, entities.artists)
                    : const <_DerivedEntity>[];
                final allAlbums = (filter == 'All' || filter == 'Albums')
                    ? _mergeAlbumEntities(directAlbums, entities.albums)
                    : const <_DerivedEntity>[];
                final artists = allArtists.take(8).toList();
                final albums = allAlbums.take(8).toList();
                final hasAnyLocalEntity =
                    artists.isNotEmpty || albums.isNotEmpty;

                if (localDone &&
                    onlineDone &&
                    local.results.isEmpty &&
                    !hasAnyLocalEntity &&
                    onlineEmpty &&
                    ytm.errorMessage == null &&
                    local.errorMessage == null) {
                  return PulsrEmptyState(
                    icon: Icons.search_off_rounded,
                    title: context.l10n.noResultsFound,
                    subtitle:
                        '${context.l10n.noResultsSubtitle} "${widget.query}"',
                    primaryActionLabel: context.l10n.clearSearchQuery,
                    primaryActionIcon: Icons.backspace_rounded,
                    onPrimaryAction: widget.onClear,
                  );
                }

                final localPaneSlivers = <Widget>[
                  if (artists.isNotEmpty) ...[
                    SliverToBoxAdapter(
                      child: _buildSectionHeader(
                        context: context,
                        icon: Icons.person_rounded,
                        title: context.l10n.artists,
                        count: allArtists.length,
                        isLoading: false,
                        p: p,
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: _EntityRail(
                        entities: artists,
                        query: widget.query,
                        round: true,
                        onTap: widget.onOpenArtist,
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.xs),
                    ),
                  ],
                  if (albums.isNotEmpty) ...[
                    SliverToBoxAdapter(
                      child: _buildSectionHeader(
                        context: context,
                        icon: Icons.album_rounded,
                        title: context.l10n.albums,
                        count: allAlbums.length,
                        isLoading: false,
                        p: p,
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: _EntityRail(
                        entities: albums,
                        query: widget.query,
                        round: false,
                        onTap: widget.onOpenAlbum,
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.xs),
                    ),
                  ],
                  SliverToBoxAdapter(
                    child: _buildSectionHeader(
                      context: context,
                      icon: Icons.library_music_rounded,
                      title: context.l10n.localMusic,
                      count: localSongs.length,
                      isLoading: local.isLoading,
                      p: p,
                    ),
                  ),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: AppSpacing.xxs),
                  ),
                  if (local.errorMessage != null && localSongs.isEmpty)
                    SliverToBoxAdapter(
                      child: _buildErrorSectionCard(
                        context: context,
                        errorMessage: resolveUiErrorMessage(
                          context,
                          local.errorMessage!,
                        ),
                        onRetry: context.read<SearchCubit>().retry,
                        p: p,
                      ),
                    )
                  else if ((local.isLoading || localPending) &&
                      localSongs.isEmpty)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        child: SkeletonList(itemCount: 3),
                      ),
                    )
                  else if (localSongs.isEmpty && !localPending)
                    SliverToBoxAdapter(
                      child: _buildEmptySectionCard(
                        context: context,
                        icon: Icons.library_music_outlined,
                        message: context.l10n.noLocalSongsMatch(widget.query),
                        p: p,
                      ),
                    )
                  else ...[
                    SliverList.builder(
                      itemCount: localShown.length,
                      itemBuilder: (context, index) {
                        final song = localShown[index];
                        return HighlightedSongTile(
                          song: song,
                          query: widget.query,
                          subtitleOverride: '${song.artist} • ${song.album}',
                          onTap: () {
                            widget.onCommit();
                            context.read<SearchCubit>().recordPlayedSong(song);
                            player.playSong(song, queue: localSongs);
                          },
                          onMorePressed: () =>
                              SongOptionsSheet.show(context, song: song),
                        );
                      },
                    ),
                    if (localSongs.length > _localPreview)
                      SliverToBoxAdapter(
                        child: _ShowMoreButton(
                          expanded: _expandLocal,
                          onPressed: () =>
                              setState(() => _expandLocal = !_expandLocal),
                        ),
                      ),
                    if (_expandLocal)
                      SliverToBoxAdapter(
                        child: ValueListenableBuilder<bool>(
                          valueListenable:
                              context.read<SearchCubit>().hasMoreResults,
                          builder: (context, hasMore, _) => hasMore
                              ? _ShowMoreButton(
                                  expanded: false,
                                  onPressed: () => context
                                      .read<SearchCubit>()
                                      .showMoreResults(),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                  ],
                ];

                final onlinePaneSlivers = <Widget>[
                  SliverToBoxAdapter(
                    child: _buildSectionHeader(
                      context: context,
                      icon: Icons.public_rounded,
                      title: context.l10n.onlineStream,
                      count: onlineTracks.length,
                      isLoading: ytm.isLoading,
                      p: p,
                    ),
                  ),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: AppSpacing.xxs),
                  ),
                  if (isOffline)
                    SliverToBoxAdapter(
                      child: _buildEmptySectionCard(
                        context: context,
                        icon: Icons.wifi_off_rounded,
                        message: context.l10n.offlineOnlyMode,
                        p: p,
                      ),
                    )
                  else if ((ytm.isLoading || onlinePending) &&
                      onlineTracks.isEmpty)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        child: SkeletonList(itemCount: 4),
                      ),
                    )
                  else if (ytm.errorMessage != null)
                    SliverToBoxAdapter(
                      child: _buildErrorSectionCard(
                        context: context,
                        errorMessage: resolveUiErrorMessage(
                          context,
                          ytm.errorMessage!,
                        ),
                        onRetry:
                            context.read<YtmSearchCubit>().retryAfterCooldown,
                        p: p,
                      ),
                    )
                  else if (onlineTracks.isEmpty &&
                      ytm.hasSearched &&
                      !onlinePending)
                    SliverToBoxAdapter(
                      child: _buildEmptySectionCard(
                        context: context,
                        icon: Icons.search_off_rounded,
                        message: context.l10n.noOnlineSongsMatch(widget.query),
                        p: p,
                      ),
                    )
                  else ...[
                    SliverList.builder(
                      itemCount: onlineShown,
                      itemBuilder: (context, i) {
                        final song = onlineSongs[i];
                        return HighlightedSongTile(
                          song: song,
                          query: widget.query,
                          subtitleOverride: onlineTracks[i].artist,
                          onTap: () {
                            context.read<YtmSearchCubit>().commitQuery();
                            context.read<SearchCubit>().recordPlayedSong(song);
                            player.playSong(song, queue: onlineSongs);
                          },
                          onLongPress: () =>
                              _showOnlineTrackActions(context, song, p),
                          onMorePressed: () =>
                              _showOnlineTrackActions(context, song, p),
                          trailing: YtmDownloadButton(song: song),
                        );
                      },
                    ),
                    if (onlineSongs.length > _onlinePreview)
                      SliverToBoxAdapter(
                        child: _ShowMoreButton(
                          expanded: _expandOnline,
                          onPressed: () =>
                              setState(() => _expandOnline = !_expandOnline),
                        ),
                      ),
                    if (ytm.loadMoreFailed)
                      SliverToBoxAdapter(
                        child: Center(
                          child: TextButton.icon(
                            onPressed: () =>
                                context.read<YtmSearchCubit>().loadMore(),
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: Text(context.l10n.retry),
                          ),
                        ),
                      )
                    else if (ytm.isLoading && onlineTracks.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.sm,
                          ),
                          child: Center(
                            child: PulsrProgressBar.circular(
                              size: 20,
                              strokeWidth: 2.2,
                              color: p.accent,
                            ),
                          ),
                        ),
                      ),
                  ],
                ];

                bool handleOnlineScroll(ScrollNotification notification) {
                  final ytmCubit = context.read<YtmSearchCubit>();
                  if (notification.metrics.extentAfter < 400 &&
                      ytmCubit.hasMore &&
                      !ytm.isLoading &&
                      !ytm.loadMoreFailed &&
                      (_expandOnline ||
                          onlineTracks.length <= _onlinePreview)) {
                    unawaited(ytmCubit.loadMore());
                  }
                  return false;
                }

                Future<void> handleRefresh() async {
                  if (!isOffline) {
                    context.read<YtmSearchCubit>().onQueryChanged(widget.query);
                  }
                  await context.read<SearchCubit>().refresh();
                }

                final isSplit = PulsrLayoutMetrics.isSplitView(context) ||
                    Adaptive.isTabletLandscape(context);

                if (isSplit) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: RefreshIndicator(
                          color: p.accent,
                          backgroundColor: p.surfaceContainer,
                          onRefresh: () =>
                              context.read<SearchCubit>().refresh(),
                          child: CustomScrollView(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            slivers: [
                              SliverPadding(
                                padding: EdgeInsets.only(
                                  bottom:
                                      PulsrLayoutMetrics.scrollBottom(context),
                                  top: AppSpacing.xxs,
                                ),
                                sliver: SliverMainAxisGroup(
                                  slivers: localPaneSlivers,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      VerticalDivider(
                        color: p.hairline,
                        width: 1,
                        thickness: 1,
                      ),
                      Expanded(
                        child: RefreshIndicator(
                          color: p.accent,
                          backgroundColor: p.surfaceContainer,
                          onRefresh: () => isOffline
                              ? Future<void>.value()
                              : context.read<YtmSearchCubit>().retry(),
                          child: NotificationListener<ScrollNotification>(
                            onNotification: handleOnlineScroll,
                            child: CustomScrollView(
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: BouncingScrollPhysics(),
                              ),
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              slivers: [
                                SliverPadding(
                                  padding: EdgeInsets.only(
                                    bottom: PulsrLayoutMetrics.scrollBottom(
                                      context,
                                    ),
                                    top: AppSpacing.xxs,
                                  ),
                                  sliver: SliverMainAxisGroup(
                                    slivers: onlinePaneSlivers,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }

                return RefreshIndicator(
                  color: p.accent,
                  backgroundColor: p.surfaceContainer,
                  onRefresh: handleRefresh,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: handleOnlineScroll,
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      slivers: [
                        SliverPadding(
                          padding: EdgeInsets.only(
                            bottom: PulsrLayoutMetrics.scrollBottom(context),
                            top: AppSpacing.xxs,
                          ),
                          sliver: SliverMainAxisGroup(
                            slivers: [
                              ...localPaneSlivers,
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                    vertical: AppSpacing.sm,
                                  ),
                                  child: Divider(color: p.hairline, height: 1),
                                ),
                              ),
                              ...onlinePaneSlivers,
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _ShowMoreButton extends StatelessWidget {
  final bool expanded;
  final VoidCallback onPressed;

  const _ShowMoreButton({required this.expanded, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final label = expanded ? context.l10n.showLess : context.l10n.showMore;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Semantics(
          button: true,
          expanded: expanded,
          label: label,
          excludeSemantics: true,
          child: Material(
            color: p.surfaceContainer,
            borderRadius: AppRadii.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                PulsrHaptics.selectionClick();
                onPressed();
              },
              child: Container(
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.s6,
                ),
                decoration: BoxDecoration(
                  borderRadius: AppRadii.circular(20),
                  border: Border.all(color: p.hairline),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      expanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: p.accent,
                    ),
                    const SizedBox(width: AppSpacing.s6),
                    Text(
                      label,
                      style: TextStyle(
                        color: p.accent,
                        fontSize: AppFontSize.caption,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
