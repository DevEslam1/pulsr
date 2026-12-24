// lib/features/library/presentation/tabs/library_collections_tabs.dart
// ignore_for_file: unused_element_parameter
part of '../library_screen.dart';

mixin LibraryCollectionsTabs on State<LibraryScreen> {
  List<AlbumsTableData>? _albumsRef;
  LibraryTabSortSpec? _albumsSortRef;
  List<AlbumsTableData> _sortedAlbumsCache = const [];

  List<ArtistsTableData>? _artistsRef;
  LibraryTabSortSpec? _artistsSortRef;
  List<ArtistsTableData> _sortedArtistsCache = const [];

  List<GenreItem>? _genresRef;
  LibraryTabSortSpec? _genresSortRef;
  List<GenreItem> _sortedGenresCache = const [];

  List<YearItem>? _yearsRef;
  LibraryTabSortSpec? _yearsSortRef;
  List<YearItem> _sortedYearsCache = const [];

  List<AlbumsTableData> _getSortedAlbums(
    List<AlbumsTableData> raw,
    LibraryTabSortSpec sort,
  ) {
    if (identical(_albumsRef, raw) && _albumsSortRef == sort) {
      return _sortedAlbumsCache;
    }
    _albumsRef = raw;
    _albumsSortRef = sort;
    _sortedAlbumsCache = LibraryTabSort.sortAlbums(raw, sort);
    return _sortedAlbumsCache;
  }

  List<ArtistsTableData> _getSortedArtists(
    List<ArtistsTableData> raw,
    LibraryTabSortSpec sort,
  ) {
    if (identical(_artistsRef, raw) && _artistsSortRef == sort) {
      return _sortedArtistsCache;
    }
    _artistsRef = raw;
    _artistsSortRef = sort;
    _sortedArtistsCache = LibraryTabSort.sortArtists(raw, sort);
    return _sortedArtistsCache;
  }

  List<GenreItem> _getSortedGenres(
    List<GenreItem> raw,
    LibraryTabSortSpec sort,
  ) {
    if (identical(_genresRef, raw) && _genresSortRef == sort) {
      return _sortedGenresCache;
    }
    _genresRef = raw;
    _genresSortRef = sort;
    _sortedGenresCache = LibraryTabSort.sortGenres(raw, sort);
    return _sortedGenresCache;
  }

  List<YearItem> _getSortedYears(
    List<YearItem> raw,
    LibraryTabSortSpec sort,
  ) {
    if (identical(_yearsRef, raw) && _yearsSortRef == sort) {
      return _sortedYearsCache;
    }
    _yearsRef = raw;
    _yearsSortRef = sort;
    _sortedYearsCache = LibraryTabSort.sortYears(raw, sort);
    return _sortedYearsCache;
  }

  // ================= ALBUMS (adaptive grid / list) =================
  Widget _buildAlbumsTab(BuildContext context, LibraryState state) {
    final p = context.palette;
    final albumSort = _tabSortFor('albums');
    final albums = _getSortedAlbums(state.albums, albumSort);

    if (albums.isEmpty && state.errorMessage != null) {
      return _buildLibraryErrorState(context, state);
    }
    if (albums.isEmpty) {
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
        title: context.l10n.noAlbumsFound,
        subtitle: context.l10n.noSongsSubtitle,
        icon: Icons.album_rounded,
      );
    }

    final isGrid = state.viewMode == LibraryViewMode.grid;

    return RefreshIndicator(
      color: p.accent,
      backgroundColor: p.surfaceContainer,
      onRefresh: () => _handleRefresh(context),
      child: AnimatedSwitcher(
        duration: context.motion(const Duration(milliseconds: 240)),
        switchInCurve: context.motionCurve(PulsrMotion.enter),
        switchOutCurve: context.motionCurve(PulsrMotion.exit),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: child,
        ),
        child: isGrid
            ? GridView.builder(
                key: const ValueKey('albums_grid'),
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                addAutomaticKeepAlives: false,
                addRepaintBoundaries: true,
                padding: EdgeInsetsDirectional.fromSTEB(
                  Adaptive.pagePadding(context),
                  AppSpacing.sm,
                  Adaptive.pagePadding(context),
                  PulsrLayoutMetrics.scrollBottom(context),
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount:
                      PulsrAdaptiveGrid.columns(context, type: GridType.albums),
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.78,
                ),
                itemCount: albums.length,
                itemBuilder: (context, index) {
                  final album = albums[index];
                  return StaggeredReveal(
                    index: index,
                    groupKey: '${state.sortBy}-${state.ascending}',
                    child: Material(
                      color: p.surfaceCard,
                      borderRadius: AppRadii.r18All,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        borderRadius: AppRadii.r18All,
                        onTap: () => context.pushDebounced(
                          '/album?id=${album.id}',
                          extra: album,
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: AppRadii.r18All,
                            border: Border.all(
                              color: p.hairline,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Stack(
                                  children: [
                                    Positioned.fill(
                                      child: Hero(
                                        tag: 'album_${album.id}',
                                        child: CachedArtwork(
                                          id: album.id,
                                          type: ArtworkType.ALBUM,
                                          remoteUrl: album.artworkUri,
                                          size: double.infinity,
                                          borderRadius: 17,
                                        ),
                                      ),
                                    ),
                                    if (album.songCount > 0)
                                      PositionedDirectional(
                                        end: 8,
                                        bottom: 8,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.scrimAt(0.65),
                                            borderRadius: AppRadii.r6All,
                                          ),
                                          child: Text(
                                            '${album.songCount}',
                                            style: TextStyle(
                                              fontSize: AppFontSize.caption,
                                              fontWeight: FontWeight.w800,
                                              color: context
                                                  .playerSurfacePalette
                                                  .highContrastInk,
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
                                      album.title,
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
                                      '${album.artist} • ${context.l10n.tracksCount(album.songCount)}',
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
              )
            : ListView.builder(
                key: const ValueKey('albums_list'),
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                addAutomaticKeepAlives: false,
                addRepaintBoundaries: true,
                padding: EdgeInsets.only(
                  bottom: PulsrLayoutMetrics.scrollBottom(context),
                  top: AppSpacing.xs,
                ),
                itemCount: albums.length,
                itemBuilder: (context, index) {
                  final album = albums[index];
                  return StaggeredReveal(
                    index: index,
                    groupKey: '${state.sortBy}-${state.ascending}',
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: Adaptive.pagePadding(context),
                        vertical: AppSpacing.xxs,
                      ),
                      child: Material(
                        color: p.surfaceCard,
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.r16All,
                          side: BorderSide(color: p.hairline),
                        ),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.r16All,
                          ),
                          leading: Hero(
                            tag: 'album_${album.id}',
                            child: CachedArtwork(
                              id: album.id,
                              type: ArtworkType.ALBUM,
                              remoteUrl: album.artworkUri,
                              size: 48,
                              borderRadius: 12,
                            ),
                          ),
                          title: Text(
                            album.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: AppFontSize.body,
                              color: p.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            '${album.artist} • ${context.l10n.tracksCount(album.songCount)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: AppFontSize.label,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: p.textTertiary,
                          ),
                          onTap: () => context.pushDebounced(
                            '/album?id=${album.id}',
                            extra: album,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  // ================= ARTISTS =================
  Widget _buildArtistsTab(BuildContext context, LibraryState state) {
    final p = context.palette;
    final artists = _getSortedArtists(
      state.artists,
      _tabSortFor('artists'),
    );

    if (artists.isEmpty && state.errorMessage != null) {
      return _buildLibraryErrorState(context, state);
    }
    if (artists.isEmpty) {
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
        title: context.l10n.browseNoArtistsFound,
        subtitle: context.l10n.noSongsSubtitle,
        icon: Icons.person_outline_rounded,
      );
    }

    final isGrid = state.viewMode == LibraryViewMode.grid;

    return RefreshIndicator(
      color: p.accent,
      backgroundColor: p.surfaceContainer,
      onRefresh: () => _handleRefresh(context),
      child: AnimatedSwitcher(
        duration: context.motion(const Duration(milliseconds: 240)),
        switchInCurve: context.motionCurve(PulsrMotion.enter),
        switchOutCurve: context.motionCurve(PulsrMotion.exit),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: child,
        ),
        child: isGrid
            ? GridView.builder(
                key: const ValueKey('artists_grid_view'),
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                addAutomaticKeepAlives: false,
                addRepaintBoundaries: true,
                padding: EdgeInsetsDirectional.fromSTEB(
                  Adaptive.pagePadding(context),
                  AppSpacing.sm,
                  Adaptive.pagePadding(context),
                  PulsrLayoutMetrics.scrollBottom(context),
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: PulsrAdaptiveGrid.columns(
                    context,
                    type: GridType.artists,
                  ),
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.80,
                ),
                itemCount: artists.length,
                itemBuilder: (context, index) {
                  final artist = artists[index];
                  return StaggeredReveal(
                    index: index,
                    groupKey: '${state.sortBy}-${state.ascending}',
                    child: Material(
                      color: p.surfaceCard,
                      borderRadius: AppRadii.r18All,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        borderRadius: AppRadii.r18All,
                        onTap: () => context.pushDebounced(
                          '/artist?id=${artist.id}',
                          extra: artist,
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.s10),
                          decoration: BoxDecoration(
                            borderRadius: AppRadii.r18All,
                            border: Border.all(
                              color: p.hairline,
                            ),
                          ),
                          child: Column(
                            children: [
                              Expanded(
                                child: Hero(
                                  tag: 'artist_${artist.id}',
                                  child: CachedArtwork(
                                    id: artist.id,
                                    type: ArtworkType.ARTIST,
                                    size: double.infinity,
                                    borderRadius: 999,
                                    fallbackIcon: Icons.person_rounded,
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                artist.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: AppFontSize.bodySmall,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                context.l10n.tracksCount(artist.songCount),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.textSecondary,
                                  fontSize: AppFontSize.caption,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              )
            : ListView.builder(
                key: const ValueKey('artists_list_view'),
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                addAutomaticKeepAlives: false,
                addRepaintBoundaries: true,
                padding: EdgeInsets.only(
                  bottom: PulsrLayoutMetrics.scrollBottom(context),
                  top: AppSpacing.xs,
                ),
                itemCount: artists.length,
                itemBuilder: (context, index) {
                  final artist = artists[index];
                  return StaggeredReveal(
                    index: index,
                    groupKey: '${state.sortBy}-${state.ascending}',
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: Adaptive.pagePadding(context),
                        vertical: AppSpacing.xxs,
                      ),
                      child: Material(
                        color: p.surfaceCard,
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.r16All,
                          side: BorderSide(color: p.hairline),
                        ),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.r16All,
                          ),
                          leading: Hero(
                            tag: 'artist_${artist.id}',
                            child: CachedArtwork(
                              id: artist.id,
                              type: ArtworkType.ARTIST,
                              size: 48,
                              borderRadius: 999,
                              fallbackIcon: Icons.person_rounded,
                            ),
                          ),
                          title: Text(
                            artist.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: AppFontSize.body,
                              color: p.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            context.l10n.tracksCount(artist.songCount),
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: AppFontSize.label,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: p.textTertiary,
                          ),
                          onTap: () => context.pushDebounced(
                            '/artist?id=${artist.id}',
                            extra: artist,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  // ================= FOLDERS / GENRES / YEARS =================
  Widget _buildFoldersTab(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        BlocBuilder<LibraryCubit, LibraryState>(
          buildWhen: (prev, curr) => prev.folders.length != curr.folders.length,
          builder: (context, state) {
            final count = state.folders.length;
            final isEnglish =
                Localizations.localeOf(context).languageCode == 'en';
            final countLabel = count == 1 && isEnglish
                ? '1 folder'
                : '$count ${context.l10n.folders.toLowerCase()}';
            return _buildLayoutToggleHeader(
              context,
              hierarchySelected: _folderTree,
              flatLabel: context.l10n.browseList,
              hierarchyLabel: context.l10n.browseTree,
              flatIcon: Icons.view_list_rounded,
              hierarchyIcon: Icons.account_tree_rounded,
              onChanged: _setFolderTree,
              leading: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s10,
                  vertical: AppSpacing.s6,
                ),
                decoration: BoxDecoration(
                  color: p.surfaceContainer.withValues(alpha: 0.7),
                  borderRadius: AppRadii.r12All,
                  border: Border.all(
                    color: p.hairline,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.folder_rounded,
                      size: 15,
                      color: p.accent,
                    ),
                    const SizedBox(width: AppSpacing.s6),
                    Text(
                      countLabel,
                      style: TextStyle(
                        fontSize: AppFontSize.caption,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        Expanded(
          child: Builder(
            builder: (context) {
              final folderSort = _tabSortFor('folders');
              return _folderTree
                  ? FolderTreeBrowserTab(
                      sortBy: folderSort.sortBy,
                      ascending: folderSort.ascending,
                    )
                  : FolderBrowserTab(
                      sortBy: folderSort.sortBy,
                      ascending: folderSort.ascending,
                      onSortChanged: (sortBy, asc) =>
                          _setTabSort('folders', sortBy, asc),
                    );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildGenresTab(BuildContext context, LibraryState state) {
    final p = context.palette;
    final genres = _getSortedGenres(
      state.genres,
      _tabSortFor('genres'),
    );

    if (genres.isEmpty && state.errorMessage != null) {
      return _buildLibraryErrorState(context, state);
    }
    if (genres.isEmpty) {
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
        title: context.l10n.browseNoGenresFound,
        subtitle: context.l10n.browseScanForGenres,
        icon: Icons.category_rounded,
      );
    }

    return Column(
      children: [
        _buildLayoutToggleHeader(
          context,
          hierarchySelected: _genreHierarchy,
          flatLabel: context.l10n.browseFlat,
          hierarchyLabel: context.l10n.browseCategories,
          flatIcon: Icons.grid_view_rounded,
          hierarchyIcon: Icons.category_rounded,
          onChanged: _setGenreHierarchy,
          leading: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s10,
              vertical: AppSpacing.s6,
            ),
            decoration: BoxDecoration(
              color: p.surfaceContainer.withValues(alpha: 0.7),
              borderRadius: AppRadii.r12All,
              border: Border.all(
                color: p.hairline,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.category_rounded,
                  size: 15,
                  color: p.accent,
                ),
                const SizedBox(width: AppSpacing.s6),
                Text(
                  '${genres.length} ${context.l10n.genres.toLowerCase()}',
                  style: TextStyle(
                    fontSize: AppFontSize.caption,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                    letterSpacing: -0.1,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: _genreHierarchy
              ? GenreHierarchyView(genres: genres)
              : _chipCategoryGrid(
                  context,
                  count: genres.length,
                  builder: (context, i) {
                    final g = genres[i];
                    return CategoryCard(
                      icon: Icons.style_rounded,
                      title: g.name,
                      subtitle: context.l10n.tracksCount(g.songCount),
                      color: p.accent,
                      onTap: () => context.pushDebounced(
                        '/genre?name=${Uri.encodeComponent(g.name)}',
                        extra: g,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildLayoutToggleHeader(
    BuildContext context, {
    required bool hierarchySelected,
    required String flatLabel,
    required String hierarchyLabel,
    required IconData flatIcon,
    required IconData hierarchyIcon,
    required ValueChanged<bool> onChanged,
    Widget? leading,
  }) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        Adaptive.pagePadding(context),
        AppSpacing.sm,
        Adaptive.pagePadding(context),
        AppSpacing.xxs,
      ),
      child: Row(
        children: [
          if (leading != null) ...[
            leading,
            const Spacer(),
          ] else
            const Spacer(),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: p.surfaceContainer,
              borderRadius: AppRadii.r12All,
              border: Border.all(
                color: p.hairline,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _LayoutToggleButton(
                  icon: flatIcon,
                  label: flatLabel,
                  selected: !hierarchySelected,
                  onTap: () => onChanged(false),
                ),
                _LayoutToggleButton(
                  icon: hierarchyIcon,
                  label: hierarchyLabel,
                  selected: hierarchySelected,
                  onTap: () => onChanged(true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildYearsTab(BuildContext context, LibraryState state) {
    final years = _getSortedYears(
      state.years,
      _tabSortFor('years'),
    );
    if (years.isEmpty && state.errorMessage != null) {
      return _buildLibraryErrorState(context, state);
    }
    if (years.isEmpty) {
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
        title: context.l10n.browseNoYearsFound,
        subtitle: context.l10n.noSongsSubtitle,
        icon: Icons.calendar_today_rounded,
      );
    }
    final p = context.palette;
    return _chipCategoryGrid(
      context,
      count: years.length,
      builder: (context, i) {
        final y = years[i];
        return CategoryCard(
          icon: Icons.calendar_today_rounded,
          title: '${y.year}',
          subtitle: context.l10n.tracksCount(y.songCount),
          color: p.info,
          onTap: () => context.pushDebounced('/year?year=${y.year}', extra: y),
        );
      },
    );
  }

  Widget _chipCategoryGrid(
    BuildContext context, {
    required int count,
    required Widget Function(BuildContext, int) builder,
  }) {
    final p = context.palette;
    final textScale =
        MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
    return RefreshIndicator(
      color: p.accent,
      backgroundColor: p.surfaceContainer,
      onRefresh: () => _handleRefresh(context),
      child: GridView.builder(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        addAutomaticKeepAlives: false,
        addRepaintBoundaries: true,
        padding: EdgeInsetsDirectional.fromSTEB(
          Adaptive.pagePadding(context),
          AppSpacing.sm,
          Adaptive.pagePadding(context),
          PulsrLayoutMetrics.scrollBottom(context),
        ),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: PulsrAdaptiveGrid.dynamicColumns(
            context,
            minItemWidth: 160,
            maxColumns: 6,
          ),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          mainAxisExtent: (68.0 * textScale).roundToDouble(),
        ),
        itemCount: count,
        itemBuilder: builder,
      ),
    );
  }

  // Requires: provided by the composing class (same library).
  bool get _folderTree;

  // Requires: provided by the composing class (same library).
  bool get _genreHierarchy;

  // Requires: provided by the composing class (same library).
  Future<void> _handleRefresh(BuildContext context);

  // Requires: provided by the composing class (same library).
  void _setFolderTree(bool value);

  // Requires: provided by the composing class (same library).
  void _setGenreHierarchy(bool value);

  // Requires: provided by the composing class (same library).
  LibraryTabSortSpec _tabSortFor(String tabName);

  // Requires: provided by the composing class (same library).
  void _setTabSort(String tabName, String sortBy, bool ascending);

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
}
