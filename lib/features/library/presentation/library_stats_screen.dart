// lib/features/library/presentation/library_stats_screen.dart
import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:pulsr/core/constants/app_colors.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';
import 'package:pulsr/core/responsive/pulsr_layout_metrics.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/di/injection.dart';
import '../../../core/theme/aura_theme.dart';
import '../../../core/utils/adaptive.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/widgets/cached_artwork.dart';
import '../../../core/widgets/pulsr_back_button.dart';
import '../../../core/widgets/pulsr_dialog.dart';
import '../../../core/widgets/pulsr_page_pop_scope.dart';
import '../../../core/widgets/pulsr_segmented_control.dart';
import '../../../core/widgets/pulsr_toast.dart';
import '../../../core/widgets/shimmer_skeleton.dart';
import '../../../data/db/app_database.dart';
import '../../../domain/repositories/music_repository_interface.dart';
import '../../player/cubit/player_cubit.dart';
import '../../sheets/song_info_sheet.dart';
import '../cubit/library_cubit.dart';
import '../cubit/library_state.dart';
import 'library_quality_utils.dart';

class LibraryStatsScreen extends StatefulWidget {
  final IMusicRepository? musicRepository;

  const LibraryStatsScreen({super.key, this.musicRepository});

  @override
  State<LibraryStatsScreen> createState() => _LibraryStatsScreenState();
}

class _LibraryStatsScreenState extends State<LibraryStatsScreen>
    with WidgetsBindingObserver {
  late final IMusicRepository? _musicRepository;

  /// Full-library snapshot for accurate totals. The live `LibraryCubit.songs`
  /// list is a paginated window, so deriving stats from it under-counts large
  /// libraries. Falls back to the window until the query completes.
  List<SongsTableData>? _allSongs;

  /// BUG-15: set when the full-library query fails so the UI can surface a
  /// retry banner instead of silently showing under-counted stats.
  String? _loadError;

  int _timeRangeIndex = 2; // 0: 7 days, 1: 30 days, 2: all time

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadTimeRangePreference();
    _musicRepository = widget.musicRepository ??
        (getIt.isRegistered<IMusicRepository>()
            ? getIt<IMusicRepository>()
            : null);
    _loadAllSongs();
  }

  Future<void> _loadTimeRangePreference() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _timeRangeIndex = prefs.getInt('stats_time_range_filter') ?? 2;
      });
    }
  }

  Future<void> _setTimeRange(int index) async {
    setState(() => _timeRangeIndex = index);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('stats_time_range_filter', index);
  }

  List<SongsTableData> _filterSongsByTimeRange(List<SongsTableData> songs) {
    if (_timeRangeIndex == 2) return songs;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final days = _timeRangeIndex == 0 ? 7 : 30;
    final cutoffMs = nowMs - (days * 24 * 60 * 60 * 1000);
    return songs.where((s) => (s.lastPlayed ?? 0) >= cutoffMs).toList();
  }

  List<SongsTableData>? _statsSongsRef;
  int? _statsTimeRangeRef;
  _LibraryStats? _statsCache;

  /// Memoized on the songs list identity plus the time-range filter so a
  /// rebuild (e.g. a LibraryState emission) does not re-sort the whole
  /// library and re-aggregate artist plays.
  _LibraryStats _computeStats(List<SongsTableData> songs) {
    if (_statsCache != null &&
        identical(_statsSongsRef, songs) &&
        _statsTimeRangeRef == _timeRangeIndex) {
      return _statsCache!;
    }

    final statsSongs = _filterSongsByTimeRange(songs);
    final totalDurationMs =
        statsSongs.fold<int>(0, (sum, s) => sum + s.durationMs);
    final seenCueContainerPaths = <String>{};
    var totalSizeBytes = 0;
    for (final s in statsSongs) {
      if (s.cueStartMs != null ||
          (s.cueFile != null && s.cueFile!.isNotEmpty)) {
        final key = s.path.replaceAll('\\', '/').toLowerCase();
        if (!seenCueContainerPaths.add(key)) continue;
      }
      totalSizeBytes += s.fileSize ?? 0;
    }
    final totalPlays = statsSongs.fold<int>(0, (sum, s) => sum + s.playCount);
    final losslessCount = statsSongs.where(isLosslessSong).length;
    final lossyCount = statsSongs.length - losslessCount;

    // Most played songs
    final topPlayed = List<SongsTableData>.from(statsSongs)
      ..sort((a, b) => b.playCount.compareTo(a.playCount));
    final topSongs = topPlayed.where((s) => s.playCount > 0).take(10).toList();

    // Top artists by total song plays (scoped by selected time range)
    final Map<String, int> artistPlayCounts = {};
    final Map<String, int> artistTrackCounts = {};
    for (final s in statsSongs) {
      final artistName = s.artist.trim();
      if (artistName.isEmpty || artistName == 'Unknown Artist') {
        continue;
      }
      artistPlayCounts[artistName] =
          (artistPlayCounts[artistName] ?? 0) + s.playCount;
      artistTrackCounts[artistName] = (artistTrackCounts[artistName] ?? 0) + 1;
    }
    final sortedArtists = artistPlayCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topArtists = sortedArtists.take(5).toList();

    // Recently played
    final recentSongs = List<SongsTableData>.from(songs)
      ..sort((a, b) => (b.lastPlayed ?? 0).compareTo(a.lastPlayed ?? 0));
    final recentlyPlayed =
        recentSongs.where((s) => (s.lastPlayed ?? 0) > 0).take(5).toList();

    final stats = _LibraryStats(
      trackCount: statsSongs.length,
      totalDurationMs: totalDurationMs,
      totalSizeBytes: totalSizeBytes,
      totalPlays: totalPlays,
      losslessCount: losslessCount,
      lossyCount: lossyCount,
      topSongs: topSongs,
      topArtists: topArtists,
      artistTrackCounts: artistTrackCounts,
      recentlyPlayed: recentlyPlayed,
    );
    _statsSongsRef = songs;
    _statsTimeRangeRef = _timeRangeIndex;
    _statsCache = stats;
    return stats;
  }

  DateTime? _lastLoadedAt;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final now = DateTime.now();
      if (_allSongs == null ||
          _allSongs!.isEmpty ||
          _lastLoadedAt == null ||
          now.difference(_lastLoadedAt!).inSeconds >= 60) {
        _loadAllSongs();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _loadAllSongs() async {
    final repo = _musicRepository;
    if (repo == null) return;
    var excluded = const <String>[];
    try {
      final excludedRes = await repo.getExcludedFolderPaths();
      excluded = excludedRes.fold((_) => <String>[], (list) => list);
    } catch (_) {
      // Stats stay usable even when the exclusion lookup fails.
    }
    final res = await repo.getAllSongs(excludedFolders: excluded);
    if (!mounted) return;
    res.fold(
      (failure) {
        if (mounted) setState(() => _loadError = failure.message);
      },
      (songs) {
        if (mounted) {
          _lastLoadedAt = DateTime.now();
          setState(() {
            _allSongs = songs;
            _loadError = null;
          });
        }
      },
    );
  }

  Future<void> _confirmClearHistory(BuildContext context) async {
    final confirmed = await PulsrDialogHelper.showConfirmDialog(
      context,
      title: context.l10n.browseClearPlayHistoryTitle,
      message: context.l10n.browseClearPlayHistoryMessage,
      icon: Icons.history_rounded,
      confirmLabel: context.l10n.browseClearHistory,
      isDestructive: true,
    );

    if (confirmed == true && context.mounted) {
      final repo = _musicRepository;
      if (repo != null) {
        final res = await repo.clearRecentlyPlayed();
        if (context.mounted) {
          res.fold(
            (err) => PulsrToast.show(
              context,
              message:
                  '${context.l10n.browseClearHistoryFailed}: ${err.message}',
              isError: true,
            ),
            (_) {
              // Clear the local snapshot's play timestamps too. Otherwise the
              // Recently Played section keeps rendering the pre-clear rows
              // until the next full reload.
              final current = _allSongs;
              if (current != null) {
                _allSongs = [
                  for (final song in current)
                    song.copyWith(lastPlayed: const Value(null)),
                ];
                _statsCache = null;
                _statsSongsRef = null;
                setState(() {});
              }
              PulsrToast.show(
                context,
                message: context.l10n.browseHistoryCleared,
                icon: Icons.history_rounded,
              );
            },
          );
        }
      }
    }
  }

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
          title: Text(
            context.l10n.listeningStats,
            style: TextStyle(
              color: p.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: AppFontSize.bodyLarge,
            ),
          ),
          actions: [
            IconButton(
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              icon: Icon(Icons.refresh_rounded, color: p.textSecondary),
              tooltip: context.l10n.refresh,
              onPressed: _loadAllSongs,
            ),
            IconButton(
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              icon: Icon(Icons.delete_sweep_rounded, color: p.textSecondary),
              tooltip: context.l10n.browseClearPlayHistory,
              onPressed: () => _confirmClearHistory(context),
            ),
          ],
        ),
        body: BlocBuilder<LibraryCubit, LibraryState>(
          buildWhen: (prev, curr) =>
              !identical(prev.artists, curr.artists) ||
              !identical(prev.albums, curr.albums) ||
              (_allSongs == null && !identical(prev.songs, curr.songs)),
          builder: (context, state) {
            if (_allSongs == null &&
                _loadError == null &&
                _musicRepository != null) {
              return SkeletonList(
                padding: EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.s20,
                  AppSpacing.sm,
                  AppSpacing.s20,
                  PulsrLayoutMetrics.scrollBottom(context),
                ),
              );
            }
            final songs = _allSongs ?? state.songs;
            final artists = state.artists;
            final albums = state.albums;

            final stats = _computeStats(songs);
            final losslessCount = stats.losslessCount;
            final lossyCount = stats.lossyCount;
            final topSongs = stats.topSongs;
            final topArtists = stats.topArtists;
            final artistTrackCounts = stats.artistTrackCounts;
            final recentlyPlayed = stats.recentlyPlayed;

            final totalHours =
                (stats.totalDurationMs / (1000 * 60 * 60)).toStringAsFixed(1);
            final totalGb = (stats.totalSizeBytes / (1024 * 1024 * 1024))
                .toStringAsFixed(2);
            final losslessPct = stats.trackCount == 0
                ? 0
                : ((losslessCount / stats.trackCount) * 100).round();
            final playsCardTitle = _timeRangeIndex == 2
                ? context.l10n.browseTotalPlays
                : '${context.l10n.browseTotalPlays} (all-time, ${_timeRangeIndex == 0 ? '7d' : '30d'} tracks)';

            return RefreshIndicator(
              color: p.accent,
              backgroundColor: p.surfaceContainer,
              onRefresh: _loadAllSongs,
              child: Center(
                child: ConstrainedBox(
                  constraints: Adaptive.contentConstraints(context),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    padding: EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.s20,
                      AppSpacing.sm,
                      AppSpacing.s20,
                      PulsrLayoutMetrics.scrollBottom(context),
                    ),
                    children: [
                      // BUG-15: surface a failed full-library load with a retry.
                      if (_loadError != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: p.surfaceContainer,
                            borderRadius: AppRadii.r16All,
                            border: Border.all(color: p.hairline),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                color: p.error,
                                size: 22,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  '${context.l10n.browseFailedToFetch}: $_loadError',
                                  style: TextStyle(
                                    color: p.textSecondary,
                                    fontSize: AppFontSize.label,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _loadAllSongs,
                                child: Text(context.l10n.retry),
                              ),
                            ],
                          ),
                        ),

                      // ---------- 4-Metric Bento Grid ----------
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final scale =
                              MediaQuery.textScalerOf(context).scale(14) / 14;
                          final columns =
                              scale > 1.5 || constraints.maxWidth < 340
                                  ? 1
                                  : constraints.maxWidth >= 700 && scale <= 1.2
                                      ? 4
                                      : 2;
                          final width = (constraints.maxWidth -
                                  AppSpacing.sm * (columns - 1)) /
                              columns;
                          return Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              SizedBox(
                                width: width,
                                child: _buildMetricCard(
                                  context,
                                  icon: Icons.music_note_rounded,
                                  title: context.l10n.browseTotalTracks,
                                  value: stats.trackCount.toString(),
                                  color: p.primary,
                                  p: p,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _buildMetricCard(
                                  context,
                                  icon: Icons.play_circle_filled_rounded,
                                  title: playsCardTitle,
                                  value: stats.totalPlays.toString(),
                                  color: p.accent,
                                  p: p,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _buildMetricCard(
                                  context,
                                  icon: Icons.access_time_filled_rounded,
                                  title: context.l10n.browseListeningTime,
                                  value:
                                      '$totalHours ${context.l10n.browseHoursShort}',
                                  color: p.warning,
                                  p: p,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _buildMetricCard(
                                  context,
                                  icon: Icons.storage_rounded,
                                  title: context.l10n.browseDiskStorage,
                                  value: '$totalGb GB',
                                  color: p.success,
                                  p: p,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // ---------- Audio Quality Tiers Card ----------
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.s18),
                        decoration: BoxDecoration(
                          color: p.surfaceCard,
                          borderRadius: AppRadii.r20All,
                          border: Border.all(color: p.hairline),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(AppSpacing.xs),
                                  decoration: BoxDecoration(
                                    color: p.info.withValues(alpha: 0.15),
                                    borderRadius: AppRadii.r10All,
                                  ),
                                  child: Icon(
                                    Icons.high_quality_rounded,
                                    color: p.info,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        context.l10n.audioQualityTiers,
                                        style: TextStyle(
                                          fontSize: AppFontSize.callout,
                                          fontWeight: FontWeight.w800,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        '${albums.length} ${context.l10n.albums} · ${artists.length} ${context.l10n.artists}',
                                        style: TextStyle(
                                          fontSize: AppFontSize.label,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.s10,
                                    vertical: AppSpacing.xxs,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.info.withValues(alpha: 0.15),
                                    borderRadius: AppRadii.r8All,
                                  ),
                                  child: Text(
                                    '$losslessPct%',
                                    style: TextStyle(
                                      fontSize: AppFontSize.label,
                                      fontWeight: FontWeight.w800,
                                      color: p.info,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.s14),
                            ClipRRect(
                              borderRadius: AppRadii.r8All,
                              child: SizedBox(
                                height: 12,
                                child: Row(
                                  children: [
                                    if (stats.trackCount > 0) ...[
                                      if (losslessCount > 0)
                                        Expanded(
                                          flex: losslessCount,
                                          child: Container(color: p.info),
                                        ),
                                      if (lossyCount > 0)
                                        Expanded(
                                          flex: lossyCount,
                                          child: Container(
                                            color: p.surfaceContainerHigh,
                                          ),
                                        ),
                                    ] else
                                      Expanded(
                                        child: Container(
                                          color: p.surfaceContainer,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Wrap(
                              spacing: 16,
                              runSpacing: 8,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: p.info,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        '${context.l10n.browseLosslessHiRes} $losslessCount ${context.l10n.browseTracks}',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: AppFontSize.label,
                                          color: p.info,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: p.textTertiary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        '${context.l10n.browseStandardLossy} $lossyCount ${context.l10n.browseTracks}',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: AppFontSize.label,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // ---------- Top Played Songs Section ----------
                      _buildSectionHeader(
                        title: context.l10n.browseMostPlayedTracks,
                        subtitle: context.l10n.browseMostPlayedTracksSubtitle,
                        icon: Icons.leaderboard_rounded,
                        p: p,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      PulsrSegmentedControl(
                        segments: [
                          PulsrSegment(
                            label: context.l10n.statsTimeRange7Days,
                            icon: Icons.date_range_rounded,
                          ),
                          PulsrSegment(
                            label: context.l10n.statsTimeRange30Days,
                            icon: Icons.calendar_month_rounded,
                          ),
                          PulsrSegment(
                            label: context.l10n.statsTimeRangeAllTime,
                            icon: Icons.all_inclusive_rounded,
                          ),
                        ],
                        selectedIndex: _timeRangeIndex,
                        onChanged: _setTimeRange,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (topSongs.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.s20),
                          decoration: BoxDecoration(
                            color: p.surfaceCard,
                            borderRadius: AppRadii.r16All,
                            border: Border.all(color: p.hairline),
                          ),
                          child: Center(
                            child: Text(
                              context.l10n.noPlayHistory,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: AppFontSize.bodySmall,
                              ),
                            ),
                          ),
                        )
                      else
                        ...List.generate(topSongs.length, (index) {
                          final song = topSongs[index];
                          return _buildSongLeaderboardTile(
                            context,
                            rank: index + 1,
                            song: song,
                            queue: topSongs,
                            p: p,
                          );
                        }),
                      const SizedBox(height: AppSpacing.lg),

                      // ---------- Top Artists Section ----------
                      if (topArtists.isNotEmpty) ...[
                        _buildSectionHeader(
                          title: context.l10n.browseTopArtists,
                          subtitle: context.l10n.browseTopArtistsSubtitle,
                          icon: Icons.person_search_rounded,
                          p: p,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Material(
                          color: p.surfaceCard,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.r18All,
                            side: BorderSide(color: p.hairline),
                          ),
                          child: Column(
                            children: List.generate(topArtists.length, (idx) {
                              final entry = topArtists[idx];
                              final artistName = entry.key;
                              final plays = entry.value;
                              final trackCount =
                                  artistTrackCounts[artistName] ?? 0;
                              final isLast = idx == topArtists.length - 1;
                              final rankColor = _getRankColor(idx + 1, p);

                              return Column(
                                children: [
                                  ListTile(
                                    leading: CircleAvatar(
                                      radius: 18,
                                      backgroundColor:
                                          rankColor.withValues(alpha: 0.15),
                                      child: Text(
                                        '#${idx + 1}',
                                        style: TextStyle(
                                          color: rankColor,
                                          fontWeight: FontWeight.w800,
                                          fontSize: AppFontSize.label,
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      artistName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: p.textPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: AppFontSize.body,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '$trackCount ${context.l10n.browseTracksInLibrary}',
                                      style: TextStyle(
                                        color: p.textSecondary,
                                        fontSize: AppFontSize.label,
                                      ),
                                    ),
                                    trailing: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.s10,
                                        vertical: AppSpacing.xxs,
                                      ),
                                      decoration: BoxDecoration(
                                        color: p.accent.withValues(alpha: 0.15),
                                        borderRadius: AppRadii.r12All,
                                      ),
                                      child: Text(
                                        '$plays ${context.l10n.browsePlays}',
                                        style: TextStyle(
                                          color: p.accent,
                                          fontSize: AppFontSize.label,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (!isLast)
                                    Divider(
                                      color: p.hairline,
                                      height: 1,
                                      indent: 56,
                                    ),
                                ],
                              );
                            }),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],

                      // ---------- Recently Played Section ----------
                      if (recentlyPlayed.isNotEmpty) ...[
                        _buildSectionHeader(
                          title: context.l10n.recentlyPlayed,
                          subtitle: context.l10n.browseLatestTracksSubtitle,
                          icon: Icons.history_rounded,
                          p: p,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        ...List.generate(recentlyPlayed.length, (index) {
                          final song = recentlyPlayed[index];
                          return _buildSongLeaderboardTile(
                            context,
                            rank: null,
                            song: song,
                            queue: recentlyPlayed,
                            p: p,
                          );
                        }),
                      ],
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

  Widget _buildSectionHeader({
    required String title,
    required String subtitle,
    required IconData icon,
    required PulsrPalette p,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.xs),
          decoration: BoxDecoration(
            color: p.accent.withValues(alpha: 0.15),
            borderRadius: AppRadii.r10All,
          ),
          child: Icon(icon, color: p.accent, size: 20),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: AppFontSize.bodyLarge,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: AppFontSize.label,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color _getRankColor(int rank, PulsrPalette p) {
    switch (rank) {
      case 1:
        return AppColors.dacGold; // Gold
      case 2:
        return p.textSecondary; // Silver
      case 3:
        return p.warning; // Bronze
      default:
        return p.accent;
    }
  }

  Widget _buildSongLeaderboardTile(
    BuildContext context, {
    required int? rank,
    required SongsTableData song,
    required List<SongsTableData> queue,
    required PulsrPalette p,
  }) {
    final rankColor = rank != null ? _getRankColor(rank, p) : p.accent;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Material(
        color: AppColors.fadeStopTransparent,
        child: InkWell(
          borderRadius: AppRadii.r14All,
          onTap: () {
            context.read<PlayerCubit>().playSong(song, queue: queue);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: p.surfaceCard,
              borderRadius: AppRadii.r14All,
              border: Border.all(color: p.hairline),
            ),
            child: Row(
              children: [
                if (rank != null) ...[
                  Container(
                    width: AppSpacing.s28,
                    height: AppSpacing.s28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: rank <= 3
                          ? rankColor.withValues(alpha: 0.15)
                          : AppColors.fadeStopTransparent,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '#$rank',
                      style: TextStyle(
                        fontSize: AppFontSize.label,
                        fontWeight: FontWeight.w800,
                        color: rankColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
                CachedArtwork(
                  id: song.id,
                  remoteUrl: song.remoteArtworkUrl ?? song.artworkUri,
                  albumId: song.albumId,
                  type: ArtworkType.AUDIO,
                  size: 44,
                  borderRadius: AppRadii.r10,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppFontSize.body,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s2),
                      Text(
                        song.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppFontSize.label,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (song.playCount > 0) ...[
                  const SizedBox(width: AppSpacing.xs),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: p.accent.withValues(alpha: 0.15),
                      borderRadius: AppRadii.r8All,
                    ),
                    child: Text(
                      '${song.playCount} ${context.l10n.browsePlays}',
                      style: TextStyle(
                        fontSize: AppFontSize.caption,
                        fontWeight: FontWeight.w700,
                        color: p.accent,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: AppSpacing.xxs),
                IconButton(
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: p.textTertiary,
                    size: 20,
                  ),
                  tooltip: context.l10n.browseMoreOptions,
                  onPressed: () => SongInfoSheet.show(context, song: song),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMetricCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String value,
    required Color color,
    required PulsrPalette p,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: p.surfaceCard,
        borderRadius: AppRadii.r18All,
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.xs),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: AppRadii.r10All,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            value,
            style: TextStyle(
              fontSize: AppFontSize.titleLarge,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(
              fontSize: AppFontSize.label,
              color: p.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _LibraryStats {
  final int trackCount;
  final int totalDurationMs;
  final int totalSizeBytes;
  final int totalPlays;
  final int losslessCount;
  final int lossyCount;
  final List<SongsTableData> topSongs;
  final List<MapEntry<String, int>> topArtists;
  final Map<String, int> artistTrackCounts;
  final List<SongsTableData> recentlyPlayed;

  const _LibraryStats({
    required this.trackCount,
    required this.totalDurationMs,
    required this.totalSizeBytes,
    required this.totalPlays,
    required this.losslessCount,
    required this.lossyCount,
    required this.topSongs,
    required this.topArtists,
    required this.artistTrackCounts,
    required this.recentlyPlayed,
  });
}
