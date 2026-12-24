import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/responsive/pulsr_layout_metrics.dart';
import '../../../../core/utils/adaptive.dart';
import '../../../../core/utils/l10n_extensions.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p_path;
import 'package:on_audio_query/on_audio_query.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/widgets/cached_artwork.dart';
import '../../../../core/widgets/shimmer_skeleton.dart';
import '../../../../core/widgets/song_tile.dart';
import '../../../../data/db/app_database.dart';
import '../../../../domain/usecases/folder_usecases.dart';
import '../../../player/cubit/player_cubit.dart';
import '../../../sheets/song_options_sheet.dart';
import '../../cubit/library_cubit.dart';
import '../../cubit/library_state.dart';
import 'package:pulsr/core/constants/app_colors.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_typography.dart';
import 'package:pulsr/core/motion/pulsr_motion.dart';

class FolderTreeBrowserTab extends StatefulWidget {
  final String sortBy;
  final bool ascending;

  const FolderTreeBrowserTab({
    super.key,
    this.sortBy = 'name',
    this.ascending = true,
  });

  @override
  State<FolderTreeBrowserTab> createState() => _FolderTreeBrowserTabState();
}

class _FolderTreeBrowserTabState extends State<FolderTreeBrowserTab> {
  String? _currentPath;
  final ScrollController _breadcrumbController = ScrollController();

  void _navigateTo(String path) {
    setState(() => _currentPath = path);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_breadcrumbController.hasClients) return;
      _breadcrumbController.animateTo(
        _breadcrumbController.position.maxScrollExtent,
        duration: context.motion(PulsrDurations.layout),
        curve: context.motionCurve(PulsrMotion.enter),
      );
    });
  }

  @override
  void initState() {
    super.initState();
    final state = context.read<LibraryCubit>().state;
    _rootInitializedFromFolders = state.folders.isNotEmpty;
    _currentPath = _findRootFolder(_rootCandidates(state)) ??
        _findRootFolder(_getFolders(state));
  }

  bool _rootInitializedFromFolders = false;

  List<FolderItem>? _cachedFoldersRef;
  Set<String>? _cachedFolders;
  List<SongsTableData>? _cachedSongsRef;

  /// The tree is built from the full repository folder hierarchy
  /// ([LibraryState.folders]) plus every ancestor directory, not from the
  /// paginated songs window. The songs fallback only covers the brief window
  /// before the hierarchy query completes (or a repository failure).
  Set<String> _getFolders(LibraryState state) {
    final source = state.folders;
    if (source.isNotEmpty) {
      if (identical(_cachedFoldersRef, source) && _cachedFolders != null) {
        return _cachedFolders!;
      }
      _cachedFoldersRef = source;
      _cachedFolders = _extractFoldersFromItems(source);
      return _cachedFolders!;
    }
    final songs = state.songs;
    if (identical(_cachedSongsRef, songs) && _cachedFolders != null) {
      return _cachedFolders!;
    }
    _cachedSongsRef = songs;
    _cachedFolders = _extractFolders(songs);
    return _cachedFolders!;
  }

  /// Song-bearing folders from the full hierarchy plus their ancestors, so
  /// intermediate directories still render as navigable tiles.
  Set<String> _extractFoldersFromItems(List<FolderItem> folders) {
    final result = <String>{};
    for (final item in folders) {
      var dir = p_path.posix.normalize(item.path.replaceAll('\\', '/'));
      while (dir.isNotEmpty && dir != '.' && dir != '/') {
        result.add(dir);
        final parent = p_path.posix.dirname(dir);
        if (parent == dir) break;
        dir = parent;
      }
    }
    return result;
  }

  Set<String> _extractFolders(List<SongsTableData> songs) {
    final folders = <String>{};
    for (final song in songs) {
      if (!song.path.startsWith('ytmusic://') &&
          !song.path.startsWith('content://')) {
        final normalized =
            p_path.posix.normalize(song.path.replaceAll('\\', '/'));
        final dir = p_path.posix.dirname(normalized);
        if (dir.isNotEmpty && dir != '.') folders.add(dir);
      }
    }
    return folders;
  }

  /// Root candidates are folders that actually contain songs (from the full
  /// hierarchy), so a common ancestor such as `/storage/emulated/0` is not
  /// promoted to the root. Falls back to all extracted dirs when the hierarchy
  /// has not loaded yet.
  Set<String> _rootCandidates(LibraryState state) {
    if (state.folders.isEmpty) return _getFolders(state);
    return state.folders
        .map((f) => p_path.posix.normalize(f.path.replaceAll('\\', '/')))
        .where((f) => f.isNotEmpty && f != '.' && f != '/')
        .toSet();
  }

  String? _findRootFolder(Set<String> folders) {
    if (folders.isEmpty) return null;
    final sorted = folders.toList()
      ..sort((a, b) {
        final depthA =
            a.split(RegExp(r'[\\/]')).where((s) => s.isNotEmpty).length;
        final depthB =
            b.split(RegExp(r'[\\/]')).where((s) => s.isNotEmpty).length;
        if (depthA != depthB) return depthA.compareTo(depthB);
        return a.length.compareTo(b.length);
      });
    return sorted.first;
  }

  List<FolderItem>? _repFoldersRef;
  Map<String, FolderItem> _repByDirCache = const {};

  List<SongsTableData>? _childSongsRawRef;
  bool? _childSongsAscRef;
  List<SongsTableData> _sortedChildSongsCache = const [];

  Map<String, FolderItem> _representativeByDir(List<FolderItem> folders) {
    if (identical(_repFoldersRef, folders)) {
      return _repByDirCache;
    }
    _repFoldersRef = folders;
    final map = <String, FolderItem>{};
    for (final item in folders) {
      var dir = p_path.posix.normalize(item.path.replaceAll('\\', '/'));
      while (dir.isNotEmpty && dir != '.' && dir != '/') {
        map.putIfAbsent(dir, () => item);
        final parent = p_path.posix.dirname(dir);
        if (parent == dir) break;
        dir = parent;
      }
    }
    _repByDirCache = map;
    return map;
  }

  List<SongsTableData> _getSortedChildSongs(
    List<SongsTableData> rawSongs,
    bool ascending,
  ) {
    if (identical(_childSongsRawRef, rawSongs) &&
        _childSongsAscRef == ascending) {
      return _sortedChildSongsCache;
    }
    _childSongsRawRef = rawSongs;
    _childSongsAscRef = ascending;
    final keyed = [
      for (final s in rawSongs) (song: s, lowerTitle: s.title.toLowerCase()),
    ];
    keyed.sort((a, b) {
      final cmp = a.lowerTitle.compareTo(b.lowerTitle);
      return ascending ? cmp : -cmp;
    });
    _sortedChildSongsCache = [for (final k in keyed) k.song];
    return _sortedChildSongsCache;
  }

  // One subscription per visited folder; rebuilding for theme/selection must
  // not resubscribe to the database watch.
  String? _songsStreamPath;
  Stream<Result<List<SongsTableData>>>? _songsStream;

  Stream<Result<List<SongsTableData>>> _folderSongsStream(
      LibraryCubit cubit, String path) {
    if (_songsStreamPath == path && _songsStream != null) {
      return _songsStream!;
    }
    _songsStreamPath = path;
    _songsStream = cubit.watchFolderSongs(path);
    return _songsStream!;
  }

  @override
  void dispose() {
    _breadcrumbController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final cubit = context.read<LibraryCubit>();

    return BlocConsumer<LibraryCubit, LibraryState>(
      listenWhen: (prev, curr) =>
          !identical(prev.folders, curr.folders) ||
          (curr.folders.isEmpty && !identical(prev.songs, curr.songs)),
      buildWhen: (prev, curr) =>
          !identical(prev.folders, curr.folders) ||
          (curr.folders.isEmpty && !identical(prev.songs, curr.songs)),
      listener: (context, state) {
        // The hierarchy usually arrives after the songs stream. When it does,
        // snap the initial root to a song-bearing folder instead of leaving the
        // tree parked on a shared ancestor such as /storage/emulated/0.
        if (!_rootInitializedFromFolders && state.folders.isNotEmpty) {
          _rootInitializedFromFolders = true;
          final preferred = _findRootFolder(_rootCandidates(state));
          if (preferred != null) {
            setState(() => _currentPath = preferred);
            return;
          }
        }
        // Reconcile folder path asynchronously via listener instead of
        // mutating state during build().
        final folders = _getFolders(state);
        if (_currentPath != null && !folders.contains(_currentPath)) {
          setState(() {
            _currentPath = _findRootFolder(_rootCandidates(state));
          });
        } else if (_currentPath == null && folders.isNotEmpty) {
          setState(() {
            _currentPath = _findRootFolder(_rootCandidates(state));
          });
        }
      },
      builder: (context, state) {
        final folders = _getFolders(state);
        if (folders.isEmpty) {
          return Center(
            child: Text(
              context.l10n.noMusicIndexed,
              style: TextStyle(color: p.textSecondary),
            ),
          );
        }

        final representatives = _representativeByDir(state.folders);
        final effectivePath = _currentPath ??
            _findRootFolder(_rootCandidates(state)) ??
            _findRootFolder(folders) ??
            '';
        final currentDir =
            p_path.posix.normalize(effectivePath.replaceAll('\\', '/'));
        final childFolders = folders.where((f) {
          final normF = p_path.posix.normalize(f.replaceAll('\\', '/'));
          return normF != currentDir &&
              p_path.posix.dirname(normF) == currentDir;
        }).toList()
          ..sort((a, b) {
            int cmp;
            if (widget.sortBy == 'songCount') {
              final ca = representatives[
                          p_path.posix.normalize(a.replaceAll('\\', '/'))]
                      ?.songCount ??
                  0;
              final cb = representatives[
                          p_path.posix.normalize(b.replaceAll('\\', '/'))]
                      ?.songCount ??
                  0;
              cmp = ca.compareTo(cb);
            } else {
              cmp = p_path.posix
                  .basename(a)
                  .toLowerCase()
                  .compareTo(p_path.posix.basename(b).toLowerCase());
            }
            if (cmp != 0) return widget.ascending ? cmp : -cmp;
            return p_path.posix
                .basename(a)
                .toLowerCase()
                .compareTo(p_path.posix.basename(b).toLowerCase());
          });

        // Breadcrumb parts (posix: MediaStore paths are always /-separated).
        final breadcrumbs = p_path.posix.split(currentDir);

        return StreamBuilder<Result<List<SongsTableData>>>(
          stream: _folderSongsStream(cubit, currentDir),
          builder: (context, snapshot) {
            final result = snapshot.data;
            final rawSongs = result == null
                ? const <SongsTableData>[]
                : result.fold(
                    (_) => const <SongsTableData>[], (songs) => songs);
            final childSongs = _getSortedChildSongs(rawSongs, widget.ascending);

            return Column(
              children: [
                // Breadcrumbs bar
                Container(
                  height: math.max(
                    AppSpacing.minTouchTarget,
                    MediaQuery.textScalerOf(context).scale(42.0),
                  ),
                  margin: EdgeInsets.symmetric(
                    horizontal: Adaptive.pagePadding(context),
                    vertical: AppSpacing.xxs,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s8,
                    vertical: AppSpacing.s4,
                  ),
                  decoration: BoxDecoration(
                    color: p.surfaceContainer,
                    borderRadius: AppRadii.r12All,
                    border: Border.all(
                      color: p.hairline,
                    ),
                  ),
                  child: ListView.separated(
                    controller: _breadcrumbController,
                    scrollDirection: Axis.horizontal,
                    itemCount: breadcrumbs.length,
                    separatorBuilder: (_, __) => Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: p.textTertiary,
                    ),
                    itemBuilder: (context, index) {
                      final crumbPath =
                          p_path.posix.joinAll(breadcrumbs.take(index + 1));
                      final isLast = index == breadcrumbs.length - 1;

                      return Center(
                        child: Semantics(
                          button: !isLast,
                          child: InkWell(
                            onTap: isLast ? null : () => _navigateTo(crumbPath),
                            borderRadius: AppRadii.r8All,
                            child: Container(
                              constraints: const BoxConstraints(
                                minHeight: AppSpacing.minTouchTarget,
                              ),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.s8,
                                vertical: AppSpacing.s4,
                              ),
                              decoration: BoxDecoration(
                                color: isLast
                                    ? p.accent.withValues(alpha: 0.16)
                                    : AppColors.fadeStopTransparent,
                                borderRadius: AppRadii.r8All,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (index == 0) ...[
                                    Icon(
                                      Icons.folder_open_rounded,
                                      size: 13,
                                      color:
                                          isLast ? p.accent : p.textSecondary,
                                    ),
                                    const SizedBox(width: AppSpacing.s4),
                                  ],
                                  Text(
                                    breadcrumbs[index],
                                    style: TextStyle(
                                      color:
                                          isLast ? p.accent : p.textSecondary,
                                      fontWeight: isLast
                                          ? FontWeight.w700
                                          : FontWeight.w600,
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
                  ),
                ),

                // Content list (sub-folders + files)
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsetsDirectional.fromSTEB(
                          Adaptive.pagePadding(context),
                          AppSpacing.xs,
                          Adaptive.pagePadding(context),
                          PulsrLayoutMetrics.scrollBottom(context),
                        ),
                        sliver: SliverMainAxisGroup(
                          slivers: [
                            // Parent folder button
                            if (breadcrumbs.length > 1)
                              SliverToBoxAdapter(
                                child: Container(
                                  margin: const EdgeInsets.only(
                                      bottom: AppSpacing.xs),
                                  child: Material(
                                    color: p.surfaceContainer,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: AppRadii.r14All,
                                      side: BorderSide(
                                        color: p.hairline,
                                      ),
                                    ),
                                    child: ListTile(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: AppRadii.r14All,
                                      ),
                                      leading: Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color:
                                              p.accent.withValues(alpha: 0.14),
                                          borderRadius: AppRadii.r10All,
                                        ),
                                        child: Icon(
                                          Icons.arrow_upward_rounded,
                                          color: p.accent,
                                          size: 20,
                                        ),
                                      ),
                                      title: Text(
                                        context.l10n.parentDirectory,
                                        style: TextStyle(
                                          color: p.textPrimary,
                                          fontWeight: FontWeight.w700,
                                          fontSize: AppFontSize.bodySmall,
                                        ),
                                      ),
                                      subtitle: Text(
                                        p_path.posix.basename(
                                            p_path.posix.dirname(currentDir)),
                                        style: TextStyle(
                                          color: p.textTertiary,
                                          fontSize: AppFontSize.caption,
                                        ),
                                      ),
                                      trailing: Icon(
                                        Icons.chevron_left_rounded,
                                        color: p.textTertiary,
                                      ),
                                      onTap: () {
                                        _navigateTo(
                                            p_path.posix.dirname(currentDir));
                                      },
                                    ),
                                  ),
                                ),
                              ),

                            // Subfolders (virtualized lazily).
                            if (childFolders.isNotEmpty)
                              SliverList.builder(
                                itemCount: childFolders.length,
                                itemBuilder: (context, index) {
                                  final sub = childFolders[index];
                                  final item = representatives[p_path.posix
                                      .normalize(sub.replaceAll('\\', '/'))];

                                  final int? songId =
                                      item?.representativeSongId;
                                  final int? albumId =
                                      item?.representativeAlbumId;
                                  final String? remoteUrl =
                                      item?.representativeRemoteUrl ??
                                          item?.representativeArtworkUri;

                                  final hasArtwork =
                                      (songId != null && songId > 0) ||
                                          (remoteUrl != null &&
                                              remoteUrl.isNotEmpty);

                                  return Container(
                                    key: ValueKey('folder_tree_sub_$sub'),
                                    margin:
                                        const EdgeInsets.symmetric(vertical: 3),
                                    child: Material(
                                      color: p.surfaceContainer,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: AppRadii.r14All,
                                        side: BorderSide(
                                          color: p.hairline,
                                        ),
                                      ),
                                      child: ListTile(
                                        shape: RoundedRectangleBorder(
                                          borderRadius: AppRadii.r14All,
                                        ),
                                        leading: hasArtwork
                                            ? CachedArtwork(
                                                id: songId ?? 0,
                                                albumId: albumId,
                                                remoteUrl: remoteUrl,
                                                type: ArtworkType.AUDIO,
                                                size: 44,
                                                borderRadius: AppRadii.r10,
                                                fallbackIcon:
                                                    Icons.folder_rounded,
                                              )
                                            : Container(
                                                width: 44,
                                                height: 44,
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    colors: [
                                                      p.accentContainer,
                                                      p.surfaceContainerHigh,
                                                    ],
                                                    begin: Alignment.topLeft,
                                                    end: Alignment.bottomRight,
                                                  ),
                                                  borderRadius: AppRadii.r10All,
                                                  border: Border.all(
                                                    color: p.accent
                                                        .withValues(alpha: 0.2),
                                                  ),
                                                ),
                                                child: Icon(
                                                  Icons.folder_rounded,
                                                  color: p.accent,
                                                  size: 22,
                                                ),
                                              ),
                                        title: Text(
                                          p_path.posix.basename(sub),
                                          style: TextStyle(
                                            color: p.textPrimary,
                                            fontWeight: FontWeight.w700,
                                            fontSize: AppFontSize.bodySmall,
                                          ),
                                        ),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (item != null)
                                              IconButton(
                                                icon: Icon(
                                                  Icons.open_in_new_rounded,
                                                  color: p.textSecondary,
                                                  size: 18,
                                                ),
                                                tooltip: context.l10n
                                                    .browseOpenFolderDetails,
                                                constraints:
                                                    const BoxConstraints(
                                                  minWidth:
                                                      AppSpacing.minTouchTarget,
                                                  minHeight:
                                                      AppSpacing.minTouchTarget,
                                                ),
                                                onPressed: () {
                                                  context.push(
                                                    '/folder?path=${Uri.encodeComponent(item.path)}&name=${Uri.encodeComponent(item.name)}',
                                                    extra: item,
                                                  );
                                                },
                                              ),
                                            Icon(
                                              Icons.chevron_right_rounded,
                                              color: p.textTertiary,
                                              size: 20,
                                            ),
                                          ],
                                        ),
                                        onTap: () => _navigateTo(sub),
                                      ),
                                    ),
                                  );
                                },
                              ),

                            // Songs in current folder (repository watch, not the
                            // paginated library page).
                            if (snapshot.connectionState ==
                                    ConnectionState.waiting &&
                                result == null)
                              const SliverToBoxAdapter(
                                child: Padding(
                                  padding: EdgeInsets.only(top: AppSpacing.md),
                                  child: SkeletonList(itemCount: 3),
                                ),
                              ),
                            if (childSongs.isNotEmpty)
                              SliverList.builder(
                                itemCount: childSongs.length,
                                itemBuilder: (context, i) => SongTile(
                                  key: ValueKey(
                                      'folder_tree_song_${childSongs[i].id}'),
                                  song: childSongs[i],
                                  onTap: () {
                                    context.read<PlayerCubit>().playSong(
                                        childSongs[i],
                                        queue: childSongs);
                                  },
                                  onMorePressed: () => SongOptionsSheet.show(
                                      context,
                                      song: childSongs[i]),
                                ),
                              ),

                            if (childFolders.isEmpty &&
                                childSongs.isEmpty &&
                                snapshot.connectionState !=
                                    ConnectionState.waiting)
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpacing.xl),
                                  child: Center(
                                    child: Text(context.l10n.folderEmpty,
                                        style:
                                            TextStyle(color: p.textSecondary)),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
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
