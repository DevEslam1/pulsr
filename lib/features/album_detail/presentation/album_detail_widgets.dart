part of 'album_detail_screen.dart';

extension _AlbumDetailWidgets on _AlbumDetailScreenState {
  Widget _buildAlbumMetaRow(
    BuildContext context, {
    required int trackCount,
    required int totalDurationMs,
    required int? releaseYear,
    required bool hasHiRes,
    required bool hasLossless,
    required PulsrPalette p,
  }) {
    final durationLabel = totalDurationMs > 0
        ? Formatters.formatDuration(Duration(milliseconds: totalDurationMs))
        : null;

    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: 4,
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (releaseYear != null)
          Text(
            '$releaseYear •',
            style: TextStyle(
              color: p.textSecondary,
              fontSize: AppFontSize.caption,
              fontWeight: FontWeight.w600,
            ),
          ),
        Text(
          '${context.l10n.tracksCount(trackCount)}'
          '${durationLabel != null ? " • $durationLabel" : ""}',
          style: TextStyle(
            color: p.textSecondary,
            fontSize: AppFontSize.caption,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (hasLossless)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: p.info.withValues(alpha: 0.16),
              borderRadius: AppRadii.r6All,
              border: Border.all(
                color: p.info.withValues(alpha: 0.35),
              ),
            ),
            child: Text(
              hasHiRes
                  ? context.l10n.badgeHiRes.toUpperCase()
                  : context.l10n.badgeLossless.toUpperCase(),
              style: TextStyle(
                color: p.info,
                fontSize: AppFontSize.caption,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
          ),
      ],
    );
  }

  Widget _actionButtons(BuildContext context, List<SongsTableData> songs) {
    final p = context.palette;
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: p.accent,
              foregroundColor: p.onAccent,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s12),
              shape: RoundedRectangleBorder(
                borderRadius: AppRadii.r14All,
              ),
            ),
            onPressed: songs.isEmpty
                ? null
                : () => context
                    .read<PlayerCubit>()
                    .playSong(songs.first, queue: songs),
            icon: const Icon(Icons.play_arrow_rounded, size: 22),
            label: Text(
              context.l10n.playAll,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              backgroundColor: p.surfaceContainerHigh,
              foregroundColor: p.textPrimary,
              side: BorderSide(color: p.hairline),
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s12),
              shape: RoundedRectangleBorder(
                borderRadius: AppRadii.r14All,
              ),
            ),
            onPressed: songs.isEmpty
                ? null
                : () {
                    final shuffled = List<SongsTableData>.from(songs)
                      ..shuffle();
                    context
                        .read<PlayerCubit>()
                        .playSong(shuffled.first, queue: shuffled);
                  },
            icon: Icon(Icons.shuffle_rounded, color: p.accent, size: 20),
            label: Text(
              context.l10n.shuffle,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }

  Widget _queueActionsHeader(BuildContext context, List<SongsTableData> songs) {
    final p = context.palette;
    final hasSelection = _selectedIds.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Row(
        children: [
          if (hasSelection)
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Semantics(
                  liveRegion: true,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s10,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: p.accent.withValues(alpha: 0.15),
                      borderRadius: AppRadii.r10All,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          size: 14,
                          color: p.accent,
                        ),
                        const SizedBox(width: AppSpacing.xxs),
                        Flexible(
                          child: Text(
                            context.l10n.selectedCount(_selectedIds.length),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.accent,
                              fontSize: AppFontSize.caption,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: Text(
                context.l10n.queue.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.textTertiary,
                  fontSize: AppFontSize.caption,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          const SizedBox(width: AppSpacing.xs),
          CollectionSortControl<_AlbumSort>(
            currentSort: _sort,
            ascending: _sortAscending,
            options: [
              CollectionSortOption(
                value: _AlbumSort.track,
                label: context.l10n.sortTrackNumber,
                icon: Icons.format_list_numbered_rounded,
              ),
              CollectionSortOption(
                value: _AlbumSort.title,
                label: context.l10n.sortAZ,
                icon: Icons.sort_by_alpha_rounded,
              ),
              CollectionSortOption(
                value: _AlbumSort.duration,
                label: context.l10n.sortDuration,
                icon: Icons.schedule_rounded,
              ),
            ],
            onSortChanged: (v) {
              _setState(() {
                _sort = v;
                _cachedSort = null;
              });
              _persistSort(v, _sortAscending);
            },
            onDirectionChanged: (asc) {
              _setState(() {
                _sortAscending = asc;
                _cachedSortAscending = null;
              });
              _persistSort(_sort, asc);
            },
          ),
          const SizedBox(width: AppSpacing.xxs),
          // Album-level queue & multi-select actions.
          PopupMenuButton<String>(
            icon: Icon(Icons.more_horiz_rounded, color: p.textSecondary),
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.r14All,
              side: BorderSide(color: p.hairline),
            ),
            color: p.surfaceContainerHigh,
            onSelected: (v) async {
              final cubit = context.read<PlayerCubit>();
              final target = _selectedIds.isEmpty
                  ? songs
                  : songs.where((s) => _selectedIds.contains(s.id)).toList();
              if (v == 'select') {
                PulsrHaptics.lightImpact();
                if (songs.isNotEmpty) {
                  _setState(() => _selectedIds.add(songs.first.id));
                }
              } else if (v == 'select_all') {
                PulsrHaptics.lightImpact();
                _setState(() => _selectedIds.addAll(songs.map((s) => s.id)));
              } else if (v == 'add') {
                PulsrHaptics.mediumImpact();
                await cubit.addAllToQueue(target);
                if (mounted) {
                  _setState(() => _selectedIds.clear());
                }
              } else if (v == 'next' && target.isNotEmpty) {
                PulsrHaptics.mediumImpact();
                for (final s in target.reversed) {
                  await cubit.playNext(s);
                }
                if (mounted) {
                  _setState(() => _selectedIds.clear());
                }
              } else if (v == 'clear') {
                PulsrHaptics.lightImpact();
                _setState(() => _selectedIds.clear());
              }
            },
            itemBuilder: (c) => [
              if (_selectedIds.isEmpty)
                PopupMenuItem(
                  value: 'select',
                  child: Row(
                    children: [
                      Icon(
                        Icons.checklist_rounded,
                        size: 18,
                        color: p.accent,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(context.l10n.selectTracks),
                    ],
                  ),
                )
              else
                PopupMenuItem(
                  value: _selectedIds.length == songs.length
                      ? 'clear'
                      : 'select_all',
                  child: Row(
                    children: [
                      Icon(
                        _selectedIds.length == songs.length
                            ? Icons.deselect_rounded
                            : Icons.select_all_rounded,
                        size: 18,
                        color: p.accent,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        _selectedIds.length == songs.length
                            ? context.l10n.deselectAllAction
                            : context.l10n.selectAllAction,
                      ),
                    ],
                  ),
                ),
              PopupMenuItem(
                value: 'add',
                child: Row(
                  children: [
                    Icon(
                      Icons.queue_music_rounded,
                      size: 18,
                      color: p.textSecondary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(context.l10n.addToQueue),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'next',
                child: Row(
                  children: [
                    Icon(
                      Icons.playlist_play_rounded,
                      size: 18,
                      color: p.accent,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(context.l10n.playNext),
                  ],
                ),
              ),
              if (_selectedIds.isNotEmpty)
                PopupMenuItem(
                  value: 'clear',
                  child: Row(
                    children: [
                      Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: p.error,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text('${context.l10n.clear} (${_selectedIds.length})'),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBulkActionsBar(
    BuildContext context,
    List<SongsTableData> allSongs,
  ) {
    final p = context.palette;
    final l10n = context.l10n;
    final isVisible = _selectedIds.isNotEmpty;
    final selectedSongs = isVisible
        ? allSongs.where((s) => _selectedIds.contains(s.id)).toList()
        : const <SongsTableData>[];

    final shouldAnimate = PulsrMotion.shouldAnimate(context);

    return AnimatedSwitcher(
      duration:
          shouldAnimate ? context.motion(PulsrDurations.layout) : Duration.zero,
      reverseDuration:
          shouldAnimate ? context.motion(PulsrDurations.layout) : Duration.zero,
      switchInCurve: context.motionCurve(PulsrMotion.enter),
      switchOutCurve: context.motionCurve(PulsrMotion.exit),
      transitionBuilder: (child, animation) {
        return SizeTransition(
          sizeFactor: animation,
          child: FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 1),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
        );
      },
      child: isVisible
          ? SafeArea(
              key: const ValueKey('album_bulk_actions_bar'),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: p.surfaceContainer,
                  border: Border(top: BorderSide(color: p.hairline)),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.scrimAt(0.1),
                      blurRadius: 8,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: p.accent),
                      icon: const Icon(Icons.playlist_play_rounded, size: 20),
                      label: Text(l10n.playNext),
                      onPressed: selectedSongs.isEmpty
                          ? null
                          : () async {
                              PulsrHaptics.mediumImpact();
                              final cubit = context.read<PlayerCubit>();
                              for (final s in selectedSongs.reversed) {
                                await cubit.playNext(s);
                              }
                              if (mounted) {
                                _setState(() => _selectedIds.clear());
                              }
                            },
                    ),
                    TextButton.icon(
                      style:
                          TextButton.styleFrom(foregroundColor: p.textPrimary),
                      icon: const Icon(Icons.queue_music_rounded, size: 20),
                      label: Text(l10n.addToQueue),
                      onPressed: selectedSongs.isEmpty
                          ? null
                          : () async {
                              PulsrHaptics.mediumImpact();
                              final cubit = context.read<PlayerCubit>();
                              await cubit.addAllToQueue(selectedSongs);
                              if (mounted) {
                                _setState(() => _selectedIds.clear());
                              }
                            },
                    ),
                    TextButton.icon(
                      style:
                          TextButton.styleFrom(foregroundColor: p.textPrimary),
                      icon: const Icon(Icons.playlist_add_rounded, size: 20),
                      label: Text(l10n.addToPlaylist),
                      onPressed: selectedSongs.isEmpty
                          ? null
                          : () async {
                              PulsrHaptics.lightImpact();
                              await AddToPlaylistSheet.show(
                                context,
                                song: selectedSongs.first,
                                songs: selectedSongs,
                              );
                              if (mounted) {
                                _setState(() => _selectedIds.clear());
                              }
                            },
                    ),
                    IconButton(
                      tooltip: l10n.cancel,
                      icon: Icon(Icons.close_rounded,
                          size: 20, color: p.textSecondary),
                      onPressed: () {
                        PulsrHaptics.lightImpact();
                        _setState(() => _selectedIds.clear());
                      },
                    ),
                  ],
                ),
              ),
            )
          : const SizedBox.shrink(
              key: ValueKey('album_bulk_actions_bar_empty'),
            ),
    );
  }

  Widget _buildSongItem(
    BuildContext context,
    List<SongsTableData> queue,
    _AlbumTrackRow row,
    int index,
  ) {
    final p = context.palette;
    final playerCubit = context.read<PlayerCubit>();
    final song = row.song;
    final discHeader = row.discHeader;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (discHeader != null)
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              Adaptive.pagePadding(context),
              AppSpacing.sm,
              Adaptive.pagePadding(context),
              AppSpacing.xxs,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s10,
                vertical: AppSpacing.xxs,
              ),
              decoration: BoxDecoration(
                color: p.surfaceContainer,
                borderRadius: AppRadii.r8All,
                border: Border.all(color: p.hairline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.album_rounded,
                    size: 14,
                    color: p.accent,
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Text(
                    discHeader,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: AppFontSize.caption,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        PulsrDismissible(
          key: ValueKey('album_song_${song.id}'),
          startToEndLabel: context.l10n.playNext,
          dismissDirection: DismissDirection.startToEnd,
          backgroundBuilder: (context, isConfirming) =>
              PulsrDismissible.buildActionBackground(
            context: context,
            icon: Icons.playlist_play_rounded,
            label: context.l10n.playNext,
            color: p.accent,
            backgroundColor: p.accentContainer,
            isConfirming: isConfirming,
          ),
          onConfirm: (direction) async {
            if (direction == DismissDirection.startToEnd) {
              await playerCubit.playNext(song);
            }
            return false;
          },
          child: SongTile(
            song: song,
            index: index,
            showArtwork: false,
            // Batch multi-select (gap 07-04): long-press toggles,
            // tap plays (or toggles when selection active).
            selected: _selectedIds.contains(song.id),
            onLongPress: () {
              PulsrHaptics.lightImpact();
              _setState(() {
                if (_selectedIds.contains(song.id)) {
                  _selectedIds.remove(song.id);
                } else {
                  _selectedIds.add(song.id);
                }
              });
            },
            onTap: () {
              if (_selectedIds.isNotEmpty) {
                PulsrHaptics.lightImpact();
                _setState(() {
                  if (_selectedIds.contains(song.id)) {
                    _selectedIds.remove(song.id);
                  } else {
                    _selectedIds.add(song.id);
                  }
                });
              } else {
                playerCubit.playSong(song, queue: queue);
              }
            },
            onMorePressed: () => SongOptionsSheet.show(context, song: song),
          ),
        ),
      ],
    );
  }

  // Left pane (tablet/landscape split): artwork, title, metadata and the
  // play/shuffle actions. The artwork keeps the same Hero tag used by the phone
  // SliverAppBar so list->detail and mini->player hero flights are unaffected.
  Widget _buildSplitHero(
    BuildContext context,
    AlbumsTableData album,
    List<SongsTableData> songs, {
    required int totalDurationMs,
    required bool hasHiRes,
    required bool hasLossless,
    required int? releaseYear,
  }) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            // Scale the primary artwork to the pane while staying crisp.
            final artSize = (constraints.maxWidth * 0.7).clamp(140.0, 280.0);
            final isHighContrast = p.isHighContrast ||
                (MediaQuery.maybeHighContrastOf(context) ?? false);
            return Container(
              decoration: BoxDecoration(
                borderRadius: AppRadii.r24All,
                boxShadow: p.isCalmDensity || isHighContrast
                    ? null
                    : [
                        BoxShadow(
                          color: AppColors.scrimAt(p.isDark ? 0.45 : 0.18),
                          blurRadius: 28,
                          offset: const Offset(0, 10),
                        ),
                      ],
              ),
              child: Hero(
                tag: widget.heroTag ?? 'album_${album.id}',
                child: Semantics(
                  image: true,
                  label: album.title,
                  child: CachedArtwork(
                    id: album.id,
                    type: ArtworkType.ALBUM,
                    remoteUrl: album.artworkUri,
                    size: artSize,
                    borderRadius: 24,
                    highQuality: true,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          album.title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
              ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          album.artist,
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: _actionButtons(context, songs),
        ),
      ],
    );
  }

  // Right pane (tablet/landscape split): queue header + track list, reusing the
  // same item builder as the phone sliver list.
  Widget _buildTrackListBody(BuildContext context, List<_AlbumTrackRow> rows) {
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Semantics(
          liveRegion: true,
          child: PulsrEmptyState(
            icon: Icons.music_off_rounded,
            title: context.l10n.browseNoTracks,
            subtitle: context.l10n.browseNoTracksFound,
          ),
        ),
      );
    }
    final queue = [for (final row in rows) row.song];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: Adaptive.pagePadding(context),
          ),
          child: _queueActionsHeader(context, queue),
        ),
        const SizedBox(height: AppSpacing.xs),
        for (int i = 0; i < rows.length; i++)
          _buildSongItem(context, queue, rows[i], i),
      ],
    );
  }
}

class _AlbumLoadingView extends StatelessWidget {
  final AlbumsTableData album;
  final double expandedHeight;
  final double artworkSize;

  const _AlbumLoadingView({
    required this.album,
    required this.expandedHeight,
    required this.artworkSize,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PulsrPagePopScope(
      child: Scaffold(
        backgroundColor: p.bg,
        body: Semantics(
          liveRegion: true,
          child: Center(
            child: ConstrainedBox(
              constraints: PulsrLayoutMetrics.contentConstraints(context),
              child: CustomScrollView(
                slivers: [
                  SliverAppBar(
                    leading: const PulsrBackButton(),
                    expandedHeight: expandedHeight,
                    pinned: true,
                    elevation: 0,
                    scrolledUnderElevation: 0,
                    backgroundColor: p.bg,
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
                                          p.bg.computeLuminance() < 0.001))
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
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              SkeletonBox(
                                width: artworkSize,
                                height: artworkSize,
                                radius: 24,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              const SkeletonBox(width: 180, height: 22),
                              const SizedBox(height: AppSpacing.xxs),
                              const SkeletonBox(width: 120, height: 14),
                              const SizedBox(height: AppSpacing.md),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(top: AppSpacing.md),
                      child: SkeletonList(itemCount: 6),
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
}

class _AlbumErrorView extends StatelessWidget {
  final VoidCallback onRetry;

  const _AlbumErrorView({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PulsrPagePopScope(
      child: Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(
          backgroundColor: p.bg,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: const PulsrBackButton(),
        ),
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: PulsrEmptyState(
              icon: Icons.error_outline_rounded,
              iconColor: p.error,
              title: context.l10n.couldNotLoadAlbumSongs,
              subtitle: context.l10n.libraryReadError,
              primaryActionLabel: context.l10n.retry,
              primaryActionIcon: Icons.refresh_rounded,
              onPrimaryAction: onRetry,
            ),
          ),
        ),
      ),
    );
  }
}
