import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/responsive/adaptive_grid.dart';
import '../../../../core/utils/adaptive.dart';
import '../../../../core/utils/l10n_extensions.dart';
import '../../../../core/widgets/pulsr_static_grid.dart';
import '../../../../core/widgets/pulsr_section_header.dart';
import '../../../../core/widgets/shimmer_skeleton.dart';
import '../../../../core/widgets/song_tile.dart';
import '../../../../core/widgets/staggered_reveal.dart';
import '../../../../data/db/app_database.dart';
import '../../../../domain/usecases/folder_usecases.dart';
import '../../../../domain/usecases/get_songs_usecase.dart';
import '../../../library/cubit/library_cubit.dart';
import '../../../player/cubit/player_cubit.dart';
import '../../../sheets/song_options_sheet.dart';
import 'empty_library.dart';
import 'section_error.dart';
import 'package:pulsr/core/constants/app_spacing.dart';

class RecentlyAddedSection extends StatefulWidget {
  final GetSongsUseCase getSongsUseCase;
  final bool asSliver;

  const RecentlyAddedSection({
    super.key,
    required this.getSongsUseCase,
    this.asSliver = false,
  });

  @override
  State<RecentlyAddedSection> createState() => _RecentlyAddedSectionState();
}

class _RecentlyAddedSectionState extends State<RecentlyAddedSection> {
  static const int _pageSize = 50;

  /// Upper bound for the queue built on tap. Matches the player's max queue
  /// size, so playback continues through the section instead of falling off
  /// into radio autoplay after the visible window.
  static const int _queueLimit = 500;

  /// How close (in logical pixels) the end of the loaded list must get to the
  /// viewport bottom before the next page is fetched automatically.
  static const double _autoLoadExtent = 400;

  int _currentLimit = _pageSize;
  bool _isLoadingMore = false;

  /// Set from the latest emission: only when the window was filled may more
  /// rows exist, so scroll events cannot grow the limit forever.
  bool _hasMore = false;
  Timer? _loadMoreTimeoutTimer;
  ScrollPosition? _outerPosition;
  Stream<Result<List<SongsTableData>>>? _songsStream;
  int? _streamLimit;
  List<String> _streamExcluded = const [];

  List<String> _readExcludedFolders(BuildContext context) {
    final folders = context.select<LibraryCubit?, List<FolderItem>?>(
      (c) => c?.state.folders,
    );
    if (folders == null || folders.isEmpty) return const [];
    return [
      for (final f in folders)
        if (f.isExcluded) f.path,
    ];
  }

  @override
  void didUpdateWidget(covariant RecentlyAddedSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.getSongsUseCase, widget.getSongsUseCase)) {
      _songsStream = null;
      _streamLimit = null;
      _streamExcluded = const [];
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The section is rendered inside the home page's outer scroll view (it is
    // not itself scrollable), so listen to that position to auto-load the
    // next page as the user reaches the end of the list.
    final position = Scrollable.maybeOf(context)?.position;
    if (!identical(position, _outerPosition)) {
      _outerPosition?.removeListener(_maybeAutoLoad);
      _outerPosition = position;
      _outerPosition?.addListener(_maybeAutoLoad);
    }
  }

  @override
  void dispose() {
    _outerPosition?.removeListener(_maybeAutoLoad);
    _loadMoreTimeoutTimer?.cancel();
    super.dispose();
  }

  void _loadMore() {
    if (_isLoadingMore || !_hasMore) return;
    _loadMoreTimeoutTimer?.cancel();
    setState(() {
      _isLoadingMore = true;
      _currentLimit += _pageSize;
    });
    // Safety net in case the stream never emits for the new limit.
    _loadMoreTimeoutTimer = Timer(const Duration(seconds: 5), () {
      if (mounted && _isLoadingMore) {
        setState(() => _isLoadingMore = false);
      }
    });
  }

  /// Replaces the old manual load-more button: once the end of the loaded
  /// list gets within [_autoLoadExtent] of the viewport bottom, fetch the
  /// next page.
  void _maybeAutoLoad() {
    if (!mounted || _isLoadingMore || !_hasMore) return;
    if (widget.asSliver) {
      final position = _outerPosition;
      if (position == null || !position.hasContentDimensions) return;
      if (position.extentAfter <= _autoLoadExtent) {
        _loadMore();
      }
      return;
    }
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return;
    final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
    final viewportBottom = MediaQuery.sizeOf(context).height;
    if (bottom <= viewportBottom + _autoLoadExtent) {
      _loadMore();
    }
  }

  /// The section is windowed (50 rows at a time), but playback should
  /// continue through the whole list in the same order. Fetch the full list
  /// for the queue and fall back to the visible window if that fails.
  Future<void> _playFromSection(
    PlayerCubit playerCubit,
    SongsTableData song,
    List<SongsTableData> visibleSongs,
  ) async {
    var queue = visibleSongs;
    final excluded = _streamExcluded;
    try {
      final result = excluded.isEmpty
          ? await widget.getSongsUseCase.getRecentlyAdded(limit: _queueLimit)
          : await widget.getSongsUseCase.getRecentlyAdded(
              limit: _queueLimit,
              excludedFolders: excluded,
            );
      final full = result.fold<List<SongsTableData>?>((_) => null, (r) => r);
      if (full != null && full.isNotEmpty) {
        queue = full;
      }
    } catch (_) {
      // Keep the already-loaded window as the queue.
    }
    await playerCubit.playSong(song, queue: queue);
  }

  void _clearLoadingMore() {
    _loadMoreTimeoutTimer?.cancel();
    if (!_isLoadingMore) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isLoadingMore) {
        setState(() => _isLoadingMore = false);
      }
    });
  }

  Widget _buildAutoLoadIndicator(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: SkeletonShimmer(
        child: SkeletonSongRow(artworkSize: 44),
      ),
    );
  }

  Widget _wrapSliverIfNeeded(Widget child) =>
      widget.asSliver ? SliverToBoxAdapter(child: child) : child;

  @override
  Widget build(BuildContext context) {
    final playerCubit = context.read<PlayerCubit>();
    final columns = PulsrAdaptiveGrid.songColumns(context);
    final excluded = _readExcludedFolders(context);

    if (_songsStream == null ||
        _streamLimit != _currentLimit ||
        !listEquals(_streamExcluded, excluded)) {
      _streamLimit = _currentLimit;
      _streamExcluded = excluded;
      _songsStream = (excluded.isEmpty
              ? widget.getSongsUseCase.watchRecentlyAdded(limit: _currentLimit)
              : widget.getSongsUseCase.watchRecentlyAdded(
                  limit: _currentLimit,
                  excludedFolders: excluded,
                ))
          .distinct();
    }

    return StreamBuilder<Result<List<SongsTableData>>>(
      stream: _songsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          _hasMore = false;
          _clearLoadingMore();
          return _wrapSliverIfNeeded(
            SectionError(onRetry: () => setState(() {})),
          );
        }
        final result = snapshot.data;
        if (result != null && result.isLeft()) {
          _clearLoadingMore();
          return _wrapSliverIfNeeded(
            SectionError(onRetry: () => setState(() {})),
          );
        }
        final songs =
            result?.getRight().toNullable() ?? const <SongsTableData>[];

        // First frame before drift emits: show a lightweight skeleton instead
        // of flashing the "No music yet / Scan Storage" empty state.
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return _wrapSliverIfNeeded(
            SkeletonList(
              padding: EdgeInsetsDirectional.fromSTEB(
                Adaptive.pagePadding(context),
                AppSpacing.xs,
                Adaptive.pagePadding(context),
                AppSpacing.xs,
              ),
            ),
          );
        }

        if (songs.isEmpty) {
          _hasMore = false;
          _clearLoadingMore();
          return _wrapSliverIfNeeded(const EmptyLibrary());
        }

        final hasMore = songs.length >= _currentLimit;
        _hasMore = hasMore;
        // As soon as the active stream emits, clear the guard so a pending
        // auto-load does not remain stuck when reaching the end of the
        // collection.
        if (_isLoadingMore &&
            snapshot.connectionState != ConnectionState.waiting) {
          _clearLoadingMore();
        }
        // Content shorter than the viewport (e.g. a tablet in landscape)
        // keeps filling itself until the viewport is covered or the
        // collection ends.
        if (hasMore) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAutoLoad());
        }
        final loading = _isLoadingMore;
        final totalItemCount = songs.length + (loading ? 1 : 0);

        final header = PulsrSectionHeader(
          title: context.l10n.recentlyAdded,
          actionLabel: context.l10n.browseSeeAll,
          onAction: () => context.push('/library'),
          padding: EdgeInsetsDirectional.fromSTEB(
            Adaptive.pagePadding(context),
            AppSpacing.xs,
            Adaptive.pagePadding(context),
            AppSpacing.xs,
          ),
        );

        final mainAxisExtent = (72.0 *
                MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5))
            .roundToDouble();

        Widget buildSongItem(BuildContext context, int index) {
          if (index >= songs.length) {
            return _buildAutoLoadIndicator(context);
          }
          final song = songs[index];
          return StaggeredReveal(
            index: index,
            groupKey: songs.isEmpty ? '' : '${songs.first.id}',
            child: SongTile(
              song: song,
              onTap: () => _playFromSection(
                playerCubit,
                song,
                songs,
              ),
              onMorePressed: () => SongOptionsSheet.show(context, song: song),
            ),
          );
        }

        if (widget.asSliver) {
          return SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(child: header),
              if (columns > 1)
                SliverPadding(
                  padding: EdgeInsets.symmetric(
                    horizontal: Adaptive.pagePadding(context),
                  ),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisExtent: mainAxisExtent,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 4,
                    ),
                    itemCount: totalItemCount,
                    itemBuilder: buildSongItem,
                  ),
                )
              else
                SliverList.builder(
                  itemCount: totalItemCount,
                  itemBuilder: buildSongItem,
                ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            if (columns > 1)
              PulsrStaticGrid(
                crossAxisCount: columns,
                mainAxisExtent: mainAxisExtent,
                crossAxisSpacing: 10,
                mainAxisSpacing: 4,
                padding: EdgeInsets.symmetric(
                  horizontal: Adaptive.pagePadding(context),
                ),
                itemCount: totalItemCount,
                itemBuilder: buildSongItem,
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: totalItemCount,
                itemBuilder: buildSongItem,
              ),
          ],
        );
      },
    );
  }
}
