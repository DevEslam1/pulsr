part of 'folder_detail_screen.dart';

extension _FolderDetailWidgets on _FolderDetailScreenState {
  void _showFolderOptionsMenu(
    BuildContext context,
    List<SongsTableData> songs,
    PulsrPalette p,
  ) {
    PulsrHaptics.lightImpact();
    final displayPath = widget.folder.path
        .replaceAll('\\', '/')
        .replaceFirst(RegExp(r'^/storage/emulated/\d+/'), '');

    PulsrSheetHelper.showPulsrSheet(
      context: context,
      builder: (ctx) => PulsrBottomSheet(
        title: Text(
          widget.folder.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          displayPath.isNotEmpty ? displayPath : widget.folder.path,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AppSpacing.s6),
            if (songs.isNotEmpty) ...[
              PulsrSheetActionTile(
                icon: Icons.playlist_play_rounded,
                iconColor: p.accent,
                title: context.l10n.playNext,
                onTap: () async {
                  final cubit = context.read<PlayerCubit>();
                  Navigator.pop(ctx);
                  for (final s in songs.reversed) {
                    await cubit.playNext(s);
                  }
                },
              ),
              PulsrSheetActionTile(
                icon: Icons.queue_music_rounded,
                iconColor: p.accent,
                title: context.l10n.addToQueue,
                onTap: () {
                  final cubit = context.read<PlayerCubit>();
                  Navigator.pop(ctx);
                  cubit.addAllToQueue(songs);
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s20,
                  vertical: AppSpacing.s6,
                ),
                child: Divider(
                  height: 1,
                  color: p.isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : p.hairline,
                ),
              ),
            ],
            PulsrSheetActionTile(
              icon: Icons.copy_rounded,
              title: context.l10n.browseCopy,
              onTap: () {
                Navigator.pop(ctx);
                _copyFolderPath();
              },
            ),
            PulsrSheetActionTile(
              icon: _isExcluded
                  ? Icons.visibility_rounded
                  : Icons.visibility_off_rounded,
              iconColor: _isExcluded ? p.accent : null,
              isDestructive: !_isExcluded,
              title: _isExcluded
                  ? context.l10n.browseIncludeInScan
                  : context.l10n.browseExcludeFromScan,
              onTap: () {
                Navigator.pop(ctx);
                _toggleExclusion();
              },
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ),
      ),
    );
  }

  Widget _actionButtons(BuildContext context, List<SongsTableData> songs) {
    final p = context.palette;
    final allFavorited = _isAllFavorited(songs);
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
                : () {
                    PulsrHaptics.mediumImpact();
                    context
                        .read<PlayerCubit>()
                        .playSong(songs.first, queue: songs);
                  },
            icon: const Icon(Icons.play_arrow_rounded, size: 22),
            label: Text(
              context.l10n.playAll,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              backgroundColor: p.surfaceContainerHigh,
              foregroundColor: p.textPrimary,
              side: BorderSide(
                color: p.isDark
                    ? Colors.white.withValues(alpha: 0.07)
                    : p.hairline,
              ),
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s12),
              shape: RoundedRectangleBorder(
                borderRadius: AppRadii.r14All,
              ),
            ),
            onPressed: songs.isEmpty
                ? null
                : () {
                    PulsrHaptics.mediumImpact();
                    final shuffled = List<SongsTableData>.from(songs)
                      ..shuffle();
                    context
                        .read<PlayerCubit>()
                        .playSong(shuffled.first, queue: shuffled);
                  },
            icon: Icon(Icons.shuffle_rounded, color: p.accent, size: 20),
            label: Text(
              context.l10n.shuffle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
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
            foregroundColor: allFavorited ? p.favorite : p.textPrimary,
            side: BorderSide(
              color: p.isDark
                  ? Colors.white.withValues(alpha: 0.07)
                  : p.hairline,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.r14All,
            ),
          ),
          onPressed: songs.isEmpty ? null : () => _toggleFavoriteFolder(songs),
          icon: Icon(
            allFavorited
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            color: allFavorited ? p.favorite : p.textPrimary,
            size: 20,
          ),
          tooltip: allFavorited
              ? context.l10n.removeFromFavorites
              : context.l10n.favorite,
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
            side: BorderSide(
              color: p.isDark
                  ? Colors.white.withValues(alpha: 0.07)
                  : p.hairline,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.r14All,
            ),
          ),
          onPressed: () => _showFolderOptionsMenu(context, songs, p),
          icon: const Icon(Icons.info_outline_rounded, size: 20),
          tooltip: context.l10n.browseOpenFolderDetails,
        ),
      ],
    );
  }

  List<({int id, int? albumId, String? remoteUrl})> _extractDistinctArts(
    List<SongsTableData> songs,
  ) {
    final List<({int id, int? albumId, String? remoteUrl})> distinctArts = [];
    final Set<String> seen = {};
    for (final s in songs) {
      final key = s.artworkUri ?? '${s.albumId ?? s.id}';
      if (seen.add(key)) {
        distinctArts.add((
          id: s.id,
          albumId: s.albumId,
          remoteUrl: s.remoteArtworkUrl ?? s.artworkUri,
        ));
        if (distinctArts.length == 4) break;
      }
    }
    return distinctArts;
  }

  Widget _buildExcludedBadge(BuildContext context, PulsrPalette p) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: p.error.withValues(alpha: 0.94),
        borderRadius: AppRadii.r10All,
        boxShadow: [
          BoxShadow(
            color: p.scrimMedium,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.visibility_off_rounded,
            size: 14,
            color: p.onError,
          ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              context.l10n.folderPersistentExcludedBadge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: p.onError,
                fontSize: AppFontSize.caption,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoverArt(
    BuildContext context,
    List<SongsTableData> songs,
    PulsrPalette p,
    double size,
  ) {
    final distinctArts = _extractDistinctArts(songs);

    Widget content;
    if (distinctArts.length >= 4) {
      final half = size / 2;
      content = SizedBox(
        width: size,
        height: size,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: CachedArtwork(
                    id: distinctArts[0].id,
                    albumId: distinctArts[0].albumId,
                    remoteUrl: distinctArts[0].remoteUrl,
                    size: half,
                    borderRadius: 0,
                  ),
                ),
                Expanded(
                  child: CachedArtwork(
                    id: distinctArts[1].id,
                    albumId: distinctArts[1].albumId,
                    remoteUrl: distinctArts[1].remoteUrl,
                    size: half,
                    borderRadius: 0,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: CachedArtwork(
                    id: distinctArts[2].id,
                    albumId: distinctArts[2].albumId,
                    remoteUrl: distinctArts[2].remoteUrl,
                    size: half,
                    borderRadius: 0,
                  ),
                ),
                Expanded(
                  child: CachedArtwork(
                    id: distinctArts[3].id,
                    albumId: distinctArts[3].albumId,
                    remoteUrl: distinctArts[3].remoteUrl,
                    size: half,
                    borderRadius: 0,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    } else if (distinctArts.isNotEmpty) {
      content = CachedArtwork(
        id: distinctArts.first.id,
        albumId: distinctArts.first.albumId,
        remoteUrl: distinctArts.first.remoteUrl,
        size: size,
        borderRadius: AppRadii.r20,
        highQuality: true,
      );
    } else {
      content = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              p.accentContainer,
              p.surfaceContainer,
            ],
          ),
        ),
        child: Center(
          child: Icon(
            _isExcluded ? Icons.folder_off_rounded : Icons.folder_rounded,
            size: size * 0.42,
            color: _isExcluded ? p.error : p.accent,
          ),
        ),
      );
    }

    return Semantics(
      image: true,
      label: widget.folder.name,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: AppRadii.r20All,
          border: Border.all(
            color: p.hairline,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.scrimAt(0.32),
              blurRadius: 24,
              spreadRadius: -4,
              offset: const Offset(0, 12),
            ),
            BoxShadow(
              color: p.accent.withValues(alpha: 0.14),
              blurRadius: 36,
              spreadRadius: -6,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: AppRadii.r20All,
          child: Stack(
            fit: StackFit.expand,
            children: [
              content,
              if (_isExcluded)
                Container(
                  color: AppColors.scrimAt(0.55),
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  child: Center(child: _buildExcludedBadge(context, p)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _heroSubtitle(
    BuildContext context,
    List<SongsTableData> songs,
    int totalDurationMs,
  ) {
    final stats =
        '${context.l10n.tracksCount(songs.length)} • ${_formatTotalDuration(totalDurationMs)}';
    if (songs.isEmpty) return stats;
    final artists = songs
        .map((s) => s.artist.trim())
        .where((a) => a.isNotEmpty)
        .toSet();
    if (artists.length == 1) {
      return '${artists.first} • $stats';
    }
    return stats;
  }

  Widget _buildSongRow(
    BuildContext context,
    List<SongsTableData> songs,
    int index,
    PulsrPalette p,
  ) {
    final song = songs[index];
    final folderNameLower = widget.folder.name.trim().toLowerCase();
    final albumTrimmed = song.album.trim();
    final showAlbumInSubtitle = albumTrimmed.isNotEmpty &&
        albumTrimmed.toLowerCase() != folderNameLower;
    final subtitleText = showAlbumInSubtitle
        ? '${song.artist} • $albumTrimmed'
        : song.artist;
    final hasExplicitArtwork =
        (song.remoteArtworkUrl != null && song.remoteArtworkUrl!.isNotEmpty) ||
            (song.artworkUri != null && song.artworkUri!.isNotEmpty);

    return BlocSelector<PlayerCubit, PlayerState,
        ({bool isActive, bool isPlaying})>(
      selector: (state) {
        final isActive = state.currentSong?.id == song.id;
        return (isActive: isActive, isPlaying: isActive && state.isPlaying);
      },
      builder: (context, playback) {
        final isActive = playback.isActive;
        final isPlaying = playback.isPlaying;
        final trackNum = (song.trackNumber != null && song.trackNumber! > 0)
            ? song.trackNumber!
            : index + 1;

        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: Adaptive.pagePadding(context),
            vertical: 1.5,
          ),
          child: AnimatedContainer(
            duration: context.motion(PulsrMotion.state),
            curve: context.motionCurve(PulsrMotion.enter),
            decoration: BoxDecoration(
              color: isActive
                  ? p.accent.withValues(alpha: p.isDark ? 0.12 : 0.09)
                  : AppColors.fadeStopTransparent,
              borderRadius: AppRadii.r14All,
            ),
            child: Material(
              color: AppColors.fadeStopTransparent,
              child: InkWell(
                borderRadius: AppRadii.r14All,
                onTap: () {
                  PulsrHaptics.selectionClick();
                  context.read<PlayerCubit>().playSong(song, queue: songs);
                },
                onLongPress: () {
                  PulsrHaptics.mediumImpact();
                  SongOptionsSheet.show(context, song: song);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.s8,
                  ),
                  child: Row(
                    children: [
                      if (hasExplicitArtwork)
                        SizedBox(
                          width: 44,
                          height: 44,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CachedArtwork(
                                id: song.id,
                                albumId: song.albumId,
                                remoteUrl:
                                    song.remoteArtworkUrl ?? song.artworkUri,
                                size: 44,
                                borderRadius: AppRadii.r10,
                              ),
                              if (isActive)
                                Container(
                                  decoration: BoxDecoration(
                                    color: AppColors.scrimAt(0.52),
                                    borderRadius: AppRadii.r10All,
                                  ),
                                  child: Center(
                                    child: NowPlayingIndicator(
                                      color: p.accent,
                                      isPlaying: isPlaying,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        )
                      else
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isActive
                                ? p.accent.withValues(alpha: 0.16)
                                : p.surfaceContainer.withValues(alpha: 0.65),
                            borderRadius: AppRadii.r10All,
                          ),
                          child: isActive
                              ? NowPlayingIndicator(
                                  color: p.accent,
                                  isPlaying: isPlaying,
                                )
                              : Text(
                                  trackNum.toString().padLeft(2, '0'),
                                  style: TextStyle(
                                    color: p.textTertiary,
                                    fontSize: AppFontSize.caption,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                        ),
                      const SizedBox(width: AppSpacing.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isActive ? p.accent : p.textPrimary,
                                fontWeight: isActive
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                fontSize: AppFontSize.callout,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitleText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: AppFontSize.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (song.isFavorite) ...[
                        const SizedBox(width: AppSpacing.xxs),
                        Icon(
                          Icons.favorite_rounded,
                          size: 14,
                          color: p.favorite,
                        ),
                      ],
                      if (song.durationMs > 0) ...[
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          _formatTrackDuration(song.durationMs),
                          style: TextStyle(
                            color: isActive ? p.accent : p.textTertiary,
                            fontSize: AppFontSize.caption,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ],
                      IconButton(
                        constraints: const BoxConstraints(
                          minWidth: AppSpacing.minTouchTarget,
                          minHeight: AppSpacing.minTouchTarget,
                        ),
                        tooltip:
                            MaterialLocalizations.of(context).moreButtonTooltip,
                        icon: Icon(
                          Icons.more_horiz_rounded,
                          size: 20,
                          color: isActive ? p.accent : p.textTertiary,
                        ),
                        onPressed: () {
                          PulsrHaptics.lightImpact();
                          SongOptionsSheet.show(context, song: song);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSplitHero(
    BuildContext context,
    List<SongsTableData> songs,
    PulsrPalette p,
    int totalDurationMs,
  ) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final isShort = screenHeight < 480;
    final coverSize = isShort
        ? (screenHeight * 0.28).clamp(96.0, 130.0)
        : (screenHeight * 0.28).clamp(130.0, 230.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildCoverArt(context, songs, p, coverSize),
        const SizedBox(height: AppSpacing.xs),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Text(
            widget.folder.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize:
                      isShort ? AppFontSize.subtitle : AppFontSize.titleLarge,
                  letterSpacing: -0.3,
                  color: p.textPrimary,
                ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          _heroSubtitle(context, songs, totalDurationMs),
          style: TextStyle(
            color: p.textSecondary,
            fontSize: AppFontSize.caption,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: _actionButtons(context, songs),
        ),
        const SizedBox(height: AppSpacing.xs),
        _buildBreadcrumbs(context, p, widget.folder.path, compact: true),
      ],
    );
  }

  Widget _buildSplitTrackList(
    BuildContext context,
    List<SongsTableData> songs,
    PulsrPalette p,
  ) {
    if (songs.isEmpty) {
      return SliverToBoxAdapter(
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
      );
    }

    final maxWidth = PulsrLayoutMetrics.contentMaxWidth(context);
    final constraints = BoxConstraints(maxWidth: maxWidth);

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: constraints,
              child: _buildTrackSectionHeader(
                context,
                songs,
                p,
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
              ),
            ),
          ),
        ),
        SliverList.separated(
          itemCount: songs.length,
          separatorBuilder: (_, __) => Center(
            child: ConstrainedBox(
              constraints: constraints,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 68),
                child: Divider(
                  height: 1,
                  thickness: 0.5,
                  color: p.hairline.withValues(alpha: 0.35),
                ),
              ),
            ),
          ),
          itemBuilder: (context, i) => Center(
            child: ConstrainedBox(
              constraints: constraints,
              child: _buildSongRow(context, songs, i, p),
            ),
          ),
        ),
      ],
    );
  }
}
