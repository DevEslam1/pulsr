part of 'playlists_screen.dart';

extension _PlaylistsScreenDialogs on _PlaylistsScreenState {
  void _showRenameDialog(
    BuildContext context,
    PlaylistCubit cubit,
    PlaylistsTableData pl,
  ) async {
    final name = await PulsrDialogHelper.showInputDialog(
      context,
      title: context.l10n.browseRenamePlaylist,
      initialText: pl.name,
      icon: Icons.drive_file_rename_outline_rounded,
      confirmLabel: context.l10n.save,
      cancelLabel: context.l10n.cancel,
    );
    final trimmed = name?.trim() ?? '';
    if (trimmed.isNotEmpty) {
      await cubit.renamePlaylist(pl.id, trimmed);
    }
  }

  Future<void> _showExportFormatSheet(
    BuildContext context,
    PlaylistsTableData pl,
  ) async {
    final p = context.palette;
    final format = await PulsrSheetHelper.showPulsrSheet<PlaylistFormat>(
      context: context,
      builder: (ctx) => PulsrBottomSheet(
        title: Text(context.l10n.export),
        subtitle: Text(pl.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.playlist_play_rounded, color: p.accent),
              title: const Text(
                'M3U',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(context.l10n.mostCompatible),
              onTap: () => Navigator.pop(ctx, PlaylistFormat.m3u),
            ),
            ListTile(
              leading: Icon(Icons.list_alt_rounded, color: p.accent),
              title: const Text(
                'PLS',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(context.l10n.exportFormatWinampLabel),
              onTap: () => Navigator.pop(ctx, PlaylistFormat.pls),
            ),
            ListTile(
              leading: Icon(Icons.queue_music_rounded, color: p.accent),
              title: const Text(
                'WPL',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(context.l10n.exportFormatWmpLabel),
              onTap: () => Navigator.pop(ctx, PlaylistFormat.wpl),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
        ),
      ),
    );
    if (format == null || !context.mounted) return;
    await _exportPlaylistSongs(context, pl, format: format);
  }

  Future<bool> _sharePlaylistBundle(
    String name,
    List<SongsTableData> songs,
  ) async {
    final sharePrefix = context.l10n.browsePlaylistSharePrefix;
    try {
      final shareService = getIt<PlaylistShareService>();
      final json = shareService.exportPlaylist(name, songs);
      if (json.isEmpty || shareService.importPlaylist(json) == null) {
        return false;
      }

      final tempDir = await getTemporaryDirectory();
      final safeName = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final bundle = File('${tempDir.path}/$safeName.pulsr.json');
      await bundle.writeAsString(json);
      try {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(bundle.path, mimeType: 'application/json')],
            text: '$sharePrefix $name',
          ),
        );
        return true;
      } finally {
        try {
          if (await bundle.exists()) await bundle.delete();
        } catch (e, st) {
          ErrorLogger.log('Failed to delete temp playlist bundle',
              error: e, stackTrace: st, category: 'PlaylistsScreen');
        }
      }
    } catch (_) {
      return false;
    }
  }

  void _confirmDelete(
    BuildContext context,
    PlaylistCubit cubit,
    PlaylistsTableData pl,
  ) async {
    final undoLabel = context.l10n.undo;
    final deleteTitle = '${context.l10n.delete} "${pl.name}"?';
    final deleteMessage = context.l10n.browseCannotBeUndone;
    final deleteLabel = context.l10n.delete;
    final confirmed = await PulsrDialogHelper.showConfirmDialog(
      context,
      title: deleteTitle,
      message: deleteMessage,
      icon: Icons.delete_outline_rounded,
      confirmLabel: deleteLabel,
      isDestructive: true,
    );
    if (confirmed == true) {
      final plName = pl.name;
      final isSmart = pl.isSmart;
      final smartCriteria = pl.smartCriteria;
      List<int> songIds = const [];
      if (!isSmart) {
        try {
          final useCases = getIt<PlaylistUseCases>();
          final res = await useCases.watchPlaylistSongs(pl.id).first;
          songIds = res.fold(
            (_) => const <int>[],
            (songs) => [for (final s in songs) s.id],
          );
        } catch (e, st) {
          ErrorLogger.log(
            'Failed to capture playlist songs for undo',
            error: e,
            stackTrace: st,
            category: 'PlaylistsScreen',
          );
        }
      }
      final deleted = await cubit.deletePlaylist(pl.id);
      if (!context.mounted) return;
      if (!deleted) {
        PulsrToast.show(
          context,
          message: cubit.state.errorMessage ?? context.l10n.somethingWentWrong,
          isError: true,
        );
        return;
      }
      PulsrToast.show(
        context,
        message: context.l10n.playlistDeleted(plName),
        actionLabel: undoLabel,
        onActionPressed: () => cubit.restorePlaylist(
          plName,
          isSmart: isSmart,
          criteria: smartCriteria,
          songIds: songIds,
        ),
      );
    }
  }

  void _showImportSpotifyDialog(BuildContext context, PlaylistCubit cubit) {
    SpotifyImportDialog.show(
      context,
      onImportFinished: () {
        cubit.reloadPlaylists();
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ONLINE PLAYLISTS CONTENT (Under 'Your Playlists' Online Tab)
// ─────────────────────────────────────────────────────────────────────────────

class _OnlinePlaylistsContent extends StatelessWidget {
  final PlaylistCubit cubit;
  final PlayerCubit playerCubit;
  final VoidCallback onAddPlaylist;
  final void Function(OnlinePlaylistDetailArgs args)? onOpenOnlinePlaylist;

  const _OnlinePlaylistsContent({
    required this.cubit,
    required this.playerCubit,
    required this.onAddPlaylist,
    this.onOpenOnlinePlaylist,
  });

  void _openOnline(
    BuildContext context,
    OnlinePlaylistDetailArgs args, {
    required String route,
    Object? pushExtra,
  }) {
    if (onOpenOnlinePlaylist != null) {
      onOpenOnlinePlaylist!(args);
    } else {
      context.push(route, extra: pushExtra ?? args);
    }
  }

  Future<void> _downloadAccountPlaylist(
    BuildContext context,
    YtmAccountPlaylist playlist,
  ) async {
    PulsrHaptics.selectionClick();
    final l10n = context.l10n;
    final loadFailedText = l10n.playlistLoadFailed;
    if (context.mounted) {
      PulsrToast.show(
        context,
        message:
            '${l10n.browseFetching} "${playlist.title}" ${l10n.browseForDownload}…',
      );
    }

    try {
      final ytmService = getIt<YtmService>();
      final tracks = await ytmService
          .getPlaylistTracks(
            playlist.playlistId,
            limit: kYtmMaxPlaylistTracks,
          )
          .timeout(const Duration(seconds: 120));
      if (tracks.isNotEmpty) {
        final songs = tracks.map((t) => t.toSongData()).toList();
        final downloadCubit = getIt.isRegistered<YtmDownloadCubit>()
            ? getIt<YtmDownloadCubit>()
            : null;
        if (downloadCubit == null) {
          if (context.mounted) {
            PulsrToast.show(context, message: loadFailedText, isError: true);
          }
          return;
        }
        final report = await downloadCubit.downloadAllDetailed(songs);
        final queuedCount = report.queued;
        final extras = describeBatchOutcomeExtras(
          l10n,
          capped: report.capped,
          failed: report.failed,
          firstError: report.firstError,
          skippedLocal: report.skippedLocal,
        );
        if (context.mounted) {
          PulsrToast.show(
            context,
            message: queuedCount > 0
                ? '${l10n.browseQueued} $queuedCount ${l10n.browseTracksFrom} "${playlist.title}" ${l10n.browseForDownload} ${l10n.browseActiveDownloadsSuffix}$extras'
                : '${l10n.browseAllTracksFrom} "${playlist.title}" ${l10n.browseAlreadyDownloadedOffline}$extras',
            isSuccess: queuedCount > 0 && report.failed == 0,
          );
        }
      } else {
        if (context.mounted) {
          PulsrToast.show(context, message: loadFailedText, isError: true);
        }
      }
    } catch (_) {
      if (context.mounted) {
        PulsrToast.show(context, message: loadFailedText, isError: true);
      }
    }
  }

  Future<void> _downloadCustomPlaylist(
    BuildContext context,
    OnlinePlaylistEntry entry,
  ) async {
    if (entry.tracks.isEmpty) {
      PulsrToast.show(context, message: context.l10n.emptyPlaylist);
      return;
    }
    PulsrHaptics.selectionClick();
    final l10n = context.l10n;
    PulsrToast.show(
      context,
      message:
          '${l10n.browseFetching} "${entry.title}" ${l10n.browseForDownload}…',
    );
    var tracks = entry.tracks;
    try {
      final fullTracks = await getIt<YtmService>()
          .getPlaylistTracks(entry.id, limit: kYtmMaxPlaylistTracks)
          .timeout(const Duration(seconds: 120));
      if (fullTracks.isNotEmpty) tracks = fullTracks;
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to fetch full online playlist tracks; falling back to cached preview',
        error: e,
        stackTrace: st,
        category: 'PlaylistsScreen',
      );
    }
    if (!context.mounted) return;

    final songs = tracks.map((t) => t.toSongData()).toList();
    final downloadCubit = context.read<YtmDownloadCubit?>() ??
        (getIt.isRegistered<YtmDownloadCubit>()
            ? getIt<YtmDownloadCubit>()
            : null);
    if (downloadCubit == null) return;
    final report = await downloadCubit.downloadAllDetailed(songs);
    if (!context.mounted) return;
    final queuedCount = report.queued;
    final extras = describeBatchOutcomeExtras(
      context.l10n,
      capped: report.capped,
      failed: report.failed,
      firstError: report.firstError,
      skippedLocal: report.skippedLocal,
    );
    PulsrToast.show(
      context,
      message: queuedCount > 0
          ? '${context.l10n.browseQueued} $queuedCount ${context.l10n.browseTracksFrom} "${entry.title}" ${context.l10n.browseForDownload} ${context.l10n.browseActiveDownloadsSuffix}$extras'
          : '${context.l10n.browseAllTracksFrom} "${entry.title}" ${context.l10n.browseAlreadyDownloadedOffline}$extras',
      isSuccess: queuedCount > 0 && report.failed == 0,
    );
  }

  Future<void> _downloadLikedSongs(
    BuildContext context,
    List<YtmTrack> likedTracks,
  ) async {
    if (likedTracks.isEmpty) {
      PulsrToast.show(context, message: context.l10n.noLikedToDownload);
      return;
    }
    PulsrHaptics.selectionClick();
    final songs = likedTracks.map((t) => t.toSongData()).toList();
    final downloadCubit = context.read<YtmDownloadCubit?>() ??
        (getIt.isRegistered<YtmDownloadCubit>()
            ? getIt<YtmDownloadCubit>()
            : null);
    if (downloadCubit == null) return;
    final report = await downloadCubit.downloadAllDetailed(songs);
    if (!context.mounted) return;
    final queuedCount = report.queued;
    final extras = describeBatchOutcomeExtras(
      context.l10n,
      capped: report.capped,
      failed: report.failed,
      firstError: report.firstError,
      skippedLocal: report.skippedLocal,
    );
    PulsrToast.show(
      context,
      message: queuedCount > 0
          ? '${context.l10n.browseQueued} $queuedCount ${context.l10n.browseLikedSongsForDownload} ${context.l10n.browseActiveDownloadsSuffix}$extras'
          : '${context.l10n.browseAllLikedSongsDownloadedOffline}$extras',
      isSuccess: queuedCount > 0 && report.failed == 0,
    );
  }

  Future<void> _confirmRemoveCustomPlaylist(
    BuildContext context,
    OnlinePlaylistEntry entry,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final undoLabel = context.l10n.undo;
    final confirmed = await PulsrDialogHelper.showConfirmDialog(
      context,
      title: '${context.l10n.delete} "${entry.title}"?',
      message: context.l10n.browseCannotBeUndone,
      icon: Icons.delete_outline_rounded,
      confirmLabel: context.l10n.delete,
      isDestructive: true,
    );
    if (confirmed != true) return;
    cubit.removeCustomPlaylist(entry.id);
    messenger.showSnackBar(
      SnackBar(
        content: Text('${entry.title} - $undoLabel?'),
        action: SnackBarAction(
          label: undoLabel,
          onPressed: () => cubit.restoreCustomPlaylist(entry),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ytmAccount = getIt.isRegistered<YtmAccountService>()
        ? getIt<YtmAccountService>()
        : null;

    if (ytmAccount == null) return const SizedBox.shrink();

    return ValueListenableBuilder<bool>(
      valueListenable: ytmAccount.loginState,
      builder: (context, isLoggedIn, _) {
        return ValueListenableBuilder<YtmOnlineState>(
          valueListenable: cubit.ytmOnline,
          builder: (context, online, _) {
            final columns = Adaptive.gridColumns(context, minItemWidth: 170);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isLoggedIn)
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: Adaptive.pagePadding(context),
                      vertical: 12,
                    ),
                    child: PulsrCard(
                      variant: PulsrCardVariant.filled,
                      padding: const EdgeInsets.all(AppSpacing.s20),
                      borderRadius: AppRadii.r20,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            decoration: BoxDecoration(
                              color: p.accentSoft,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.cloud_sync_rounded,
                              size: 28,
                              color: p.accent,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.l10n.connectYtm,
                                  style: TextStyle(
                                    fontSize: AppFontSize.callout,
                                    fontWeight: FontWeight.w800,
                                    color: p.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xxs),
                                Text(
                                  context.l10n.signInToSync,
                                  style: TextStyle(
                                    fontSize: AppFontSize.label,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          PulsrButton(
                            label: context.l10n.signIn,
                            size: PulsrButtonSize.lg,
                            onPressed: () async {
                              final ok = await YtmWebLoginSheet.show(context);
                              if (ok == true) {
                                cubit.autoFetchOnlineLibrary(force: true);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                if (isLoggedIn && online.isCachingLibrary)
                  Padding(
                    padding: EdgeInsetsDirectional.fromSTEB(
                      Adaptive.pagePadding(context),
                      AppSpacing.xs,
                      Adaptive.pagePadding(context),
                      AppSpacing.sm,
                    ),
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.s14,
                          vertical: AppSpacing.s10,
                        ),
                        decoration: BoxDecoration(
                          color: p.surfaceContainer,
                          borderRadius: AppRadii.r14All,
                          border: Border.all(color: p.hairline),
                        ),
                        child: Row(
                          children: [
                            ExcludeSemantics(
                              child: Icon(
                                Icons.cloud_download_rounded,
                                color: p.accent,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.s10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.l10n.onlineCacheProgress(
                                      online.cacheCompleted,
                                      online.cacheTotal,
                                    ),
                                    style: TextStyle(
                                      color: p.textSecondary,
                                      fontSize: AppFontSize.label,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.s6),
                                  PulsrProgressBar(
                                    value: online.cacheTotal == 0
                                        ? null
                                        : online.cacheCompleted /
                                            online.cacheTotal,
                                    height: 4,
                                    color: p.accent,
                                    backgroundColor: p.surfaceContainerHigh,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (isLoggedIn) ...[
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: Adaptive.pagePadding(context),
                    ),
                    child: _LikedMusicOnlineCard(
                      status: online.likedStatus,
                      trackCount: online.likedTracks.length,
                      error: online.likedError,
                      onFetch: () => cubit.fetchLikedSongsPlaylist(),
                      onDownload: () =>
                          _downloadLikedSongs(context, online.likedTracks),
                      onPlay: () {
                        final args = OnlinePlaylistDetailArgs(
                          playlistId: 'VLLM',
                          title: context.l10n.likedMusic,
                          subtitle: 'YouTube Music',
                          initialTracks: online.likedTracks,
                          kind: OnlineLibraryKind.liked,
                        );
                        _openOnline(
                          context,
                          args,
                          route:
                              '/online-playlist?id=VLLM&title=${Uri.encodeComponent(context.l10n.likedMusic)}&kind=${OnlineLibraryKind.liked}',
                        );
                      },
                    ),
                  ),
                  PulsrSectionHeader(
                    title: context.l10n.accountPlaylists,
                    padding: EdgeInsetsDirectional.fromSTEB(
                      Adaptive.pagePadding(context),
                      24,
                      Adaptive.pagePadding(context),
                      10,
                    ),
                    trailing: online.accountStatus == YtmFetchStatus.loading
                        ? PulsrProgressBar.circular(
                            size: AppSpacing.s14,
                            strokeWidth: 2,
                            color: p.accent,
                          )
                        : (online.accountPlaylists.isNotEmpty
                            ? Text(
                                context.l10n.accountPlaylistCount(
                                  online.accountPlaylists.length,
                                ),
                                style: TextStyle(
                                  color: p.textTertiary,
                                  fontSize: AppFontSize.caption,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              )
                            : null),
                  ),
                  if (online.accountStatus == YtmFetchStatus.loading &&
                      online.accountPlaylists.isEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: Adaptive.pagePadding(context),
                      ),
                      child: const SkeletonList(itemCount: 4),
                    )
                  else if (online.accountStatus == YtmFetchStatus.error &&
                      online.accountPlaylists.isEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: Adaptive.pagePadding(context),
                        vertical: 10,
                      ),
                      child: Semantics(
                        liveRegion: true,
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: p.surfaceContainer,
                            borderRadius: AppRadii.r16All,
                            border: Border.all(color: p.hairline),
                          ),
                          child: Row(
                            children: [
                              ExcludeSemantics(
                                child: Icon(
                                  Icons.error_outline_rounded,
                                  color: p.error,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  online.accountError ??
                                      context.l10n
                                          .browseFailedToLoadAccountPlaylists,
                                  style: TextStyle(
                                    color: p.textSecondary,
                                    fontSize: AppFontSize.label,
                                  ),
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(
                                    AppSpacing.minTouchTarget,
                                    AppSpacing.minTouchTarget,
                                  ),
                                  tapTargetSize: MaterialTapTargetSize.padded,
                                ),
                                onPressed: () => cubit.fetchAccountPlaylists(),
                                child: Text(context.l10n.retry),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else if (online.accountPlaylists.isEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: Adaptive.pagePadding(context),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.s18),
                        decoration: BoxDecoration(
                          color: p.surfaceContainer,
                          borderRadius: AppRadii.r18All,
                          border: Border.all(color: p.hairline),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.playlist_remove_rounded,
                              color: p.textTertiary,
                              size: 26,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                context.l10n.noAccountPlaylists,
                                style: TextStyle(
                                  color: p.textSecondary,
                                  fontSize: AppFontSize.bodySmall,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: Adaptive.pagePadding(context),
                      ),
                      child: PulsrStaticGrid(
                        crossAxisCount: columns,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: 1.0,
                        itemCount: online.accountPlaylists.length,
                        itemBuilder: (context, i) {
                          final pl = online.accountPlaylists[i];
                          return _AccountPlaylistCard(
                            playlist: pl,
                            onTap: () => _openOnline(
                              context,
                              OnlinePlaylistDetailArgs(
                                playlistId: pl.playlistId,
                                title: pl.title,
                                subtitle: pl.subtitle,
                                artworkUrl: pl.artworkUrl,
                                kind: OnlineLibraryKind.account,
                              ),
                              route:
                                  '/online-playlist?id=${Uri.encodeComponent(pl.playlistId)}&title=${Uri.encodeComponent(pl.title)}&kind=${OnlineLibraryKind.account}',
                              pushExtra: pl,
                            ),
                            onDownload: () =>
                                _downloadAccountPlaylist(context, pl),
                          );
                        },
                      ),
                    ),
                ],
                if (online.customPlaylists.isNotEmpty ||
                    online.customStatus == YtmFetchStatus.error ||
                    online.customStatus == YtmFetchStatus.loading) ...[
                  PulsrSectionHeader(
                    title: context.l10n.addedPlaylists,
                    padding: EdgeInsetsDirectional.fromSTEB(
                      Adaptive.pagePadding(context),
                      24,
                      Adaptive.pagePadding(context),
                      10,
                    ),
                  ),
                  if (online.customStatus == YtmFetchStatus.error &&
                      online.customPlaylists.isEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: Adaptive.pagePadding(context),
                        vertical: 10,
                      ),
                      child: Semantics(
                        liveRegion: true,
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: p.surfaceContainer,
                            borderRadius: AppRadii.r16All,
                            border: Border.all(color: p.hairline),
                          ),
                          child: Row(
                            children: [
                              ExcludeSemantics(
                                child: Icon(
                                  Icons.error_outline_rounded,
                                  color: p.error,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  online.customError ??
                                      context.l10n.browseFailedToFetch,
                                  style: TextStyle(
                                    color: p.textSecondary,
                                    fontSize: AppFontSize.label,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else if (online.customStatus == YtmFetchStatus.loading &&
                      online.customPlaylists.isEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: Adaptive.pagePadding(context),
                      ),
                      child: const SkeletonList(itemCount: 2),
                    )
                  else if (online.customPlaylists.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: Adaptive.pagePadding(context),
                      ),
                      child: PulsrStaticGrid(
                        crossAxisCount: columns,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: 1.0,
                        itemCount: online.customPlaylists.length,
                        itemBuilder: (context, i) {
                          final pl = online.customPlaylists[i];
                          return _OnlinePlaylistCard(
                            entry: pl,
                            onTap: () => _openOnline(
                              context,
                              OnlinePlaylistDetailArgs(
                                playlistId: pl.id,
                                title: pl.title,
                                subtitle: pl.uploader,
                                artworkUrl: pl.tracks.firstOrNull?.artworkUrl,
                                initialTracks: pl.tracks,
                                kind: OnlineLibraryKind.custom,
                              ),
                              route:
                                  '/online-playlist?id=${Uri.encodeComponent(pl.id)}&title=${Uri.encodeComponent(pl.title)}&kind=${OnlineLibraryKind.custom}',
                              pushExtra: pl,
                            ),
                            onDownload: () =>
                                _downloadCustomPlaylist(context, pl),
                            onRemove: () =>
                                _confirmRemoveCustomPlaylist(context, pl),
                          );
                        },
                      ),
                    ),
                ],
                Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    Adaptive.pagePadding(context),
                    16,
                    Adaptive.pagePadding(context),
                    0,
                  ),
                  child: Semantics(
                    button: true,
                    label: context.l10n.addYtmUrl,
                    child: InkWell(
                      onTap: () {
                        PulsrHaptics.selectionClick();
                        onAddPlaylist();
                      },
                      borderRadius: AppRadii.r18All,
                      child: DashedBorderCard(
                        color: AppColors.ytRed,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const ExcludeSemantics(
                              child: Icon(
                                Icons.add_rounded,
                                color: AppColors.ytRed,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              context.l10n.addYtmUrl,
                              style: const TextStyle(
                                color: AppColors.ytRed,
                                fontWeight: FontWeight.w800,
                                fontSize: AppFontSize.body,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
