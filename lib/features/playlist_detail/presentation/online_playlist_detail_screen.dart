// lib/features/playlist_detail/presentation/online_playlist_detail_screen.dart
import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pulsr/core/constants/app_colors.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';
import 'package:pulsr/core/motion/pulsr_motion.dart';
import 'package:pulsr/core/responsive/pulsr_layout_metrics.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/di/injection.dart';
import '../../../core/errors/failures.dart';
import '../../../core/services/ytm_account_service.dart';
import '../../../core/services/ytm_service.dart';
import '../../../core/theme/aura_theme.dart';
import '../../../core/utils/adaptive.dart';
import '../../../core/utils/error_logger.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/utils/playlist_reorder_utils.dart';
import '../../../core/utils/search_algorithm_utils.dart';
import '../../../core/widgets/cached_artwork.dart';
import '../../../core/widgets/pulsr_back_button.dart';
import '../../../core/widgets/pulsr_dialog.dart';
import '../../../core/widgets/pulsr_empty_state.dart';
import '../../../core/widgets/pulsr_page_pop_scope.dart';
import '../../../core/widgets/pulsr_progress.dart';
import '../../../core/widgets/pulsr_refresh_indicator.dart';
import '../../../core/widgets/pulsr_search_field.dart';
import '../../../core/widgets/pulsr_toast.dart';
import '../../../core/widgets/shimmer_skeleton.dart';
import '../../../core/widgets/song_tile.dart';
import '../../../data/db/tables.dart' show OnlineLibraryKind;
import '../../../domain/models/ytm_track.dart';
import '../../../domain/usecases/playlist_usecases.dart';
import '../../player/cubit/player_cubit.dart';
import '../../playlists/cubit/playlist_cubit.dart';
import '../../sheets/song_options_sheet.dart';
import '../../ytm_search/cubit/ytm_download_cubit.dart';
import '../../ytm_search/presentation/widgets/ytm_download_button.dart';

import '../../../core/utils/pulsr_haptics.dart';

part 'online_playlist_detail_hero.dart';
part 'online_playlist_detail_widgets.dart';

class OnlinePlaylistDetailArgs {
  final String playlistId;
  final String? title;
  final String? subtitle;
  final String? artworkUrl;
  final List<YtmTrack>? initialTracks;

  /// One of [OnlineLibraryKind]; used to classify the local cache entry.
  final String kind;
  final String? heroTag;

  const OnlinePlaylistDetailArgs({
    required this.playlistId,
    this.title,
    this.subtitle,
    this.artworkUrl,
    this.initialTracks,
    this.kind = OnlineLibraryKind.custom,
    this.heroTag,
  });
}

class OnlinePlaylistDetailScreen extends StatefulWidget {
  final OnlinePlaylistDetailArgs args;
  final bool isEmbedded;

  const OnlinePlaylistDetailScreen({
    super.key,
    required this.args,
    this.isEmbedded = false,
  });

  @override
  State<OnlinePlaylistDetailScreen> createState() =>
      _OnlinePlaylistDetailScreenState();
}

class _OnlinePlaylistDetailScreenState
    extends State<OnlinePlaylistDetailScreen> {
  static const String _renamedOnlinePrefsKey = 'renamed_online_playlist_ids';

  late String _title;
  late String _subtitle;
  String? _artworkUrl;
  List<YtmTrack> _tracks = [];
  bool _isLoading = false;
  bool _isDownloading = false;
  bool _isSaving = false;
  bool _isOfflineCache = false;
  bool _hasCustomOrder = false;
  bool _hasCustomLocalTitle = false;
  DateTime? _cachedAt;
  String? _errorMessage;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  late String _cachePlaylistId;
  late String _kind;
  StreamSubscription<Result<List<YtmTrack>>>? _cacheSub;

  final Set<String> _selectedVideoIds = {};
  bool _isReordering = false;
  List<YtmTrack>? _pendingCachedTracks;
  int _reorderedDuringLock = 0;

  PlaylistUseCases get _useCases => getIt<PlaylistUseCases>();

  @override
  void initState() {
    super.initState();
    _initFromArgs();
  }

  void _initFromArgs() {
    _cachePlaylistId = canonicalYtmPlaylistId(widget.args.playlistId);
    _kind = widget.args.kind;
    _title = widget.args.title ?? 'YouTube Music Playlist';
    _subtitle = widget.args.subtitle ?? 'Online Playlist';
    _artworkUrl = widget.args.artworkUrl;
    _tracks = widget.args.initialTracks != null &&
            widget.args.initialTracks!.isNotEmpty
        ? List<YtmTrack>.from(widget.args.initialTracks!)
        : [];
    _artworkUrl ??= _tracks.firstOrNull?.artworkUrl;
    _hasCustomLocalTitle = false;
    _hasCustomOrder = false;
    _cachedAt = null;
    _errorMessage = null;
    _isLoading = false;
    _isDownloading = false;
    _isSaving = false;
    _orderSaveVersion++;
    _isOfflineCache = false;
    _selectedVideoIds.clear();
    _isReordering = false;
    _pendingCachedTracks = null;
    _reorderedDuringLock = 0;

    _subscribeToCachedTracks();
    unawaited(_bootstrap());
  }

  @override
  void didUpdateWidget(covariant OnlinePlaylistDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldId = canonicalYtmPlaylistId(oldWidget.args.playlistId);
    final newId = canonicalYtmPlaylistId(widget.args.playlistId);
    if (oldId != newId || oldWidget.args.kind != widget.args.kind) {
      _fetchGen++;
      _cacheSub?.cancel();
      _cacheSub = null;
      _searchController.clear();
      _searchDebounce?.cancel();
      _initFromArgs();
      setState(() {
        _searchQuery = '';
      });
    }
  }

  Timer? _searchDebounce;
  List<String> _normalizedTrackIndex = const [];
  List<YtmTrack> _normalizedForTracks = const [];

  bool _disposed = false;
  int _fetchGen = 0;

  @override
  void dispose() {
    _disposed = true;
    _searchDebounce?.cancel();
    _cacheSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _subscribeToCachedTracks() {
    try {
      _cacheSub = _useCases.watchOnlinePlaylistTracks(_cachePlaylistId).listen(
        (result) {
          if (_disposed || !mounted) return;
          result.fold((_) {}, (tracks) {
            if (tracks.isEmpty) return;
            if (_isReordering) {
              _pendingCachedTracks = tracks;
              return;
            }
            setState(() {
              _tracks = tracks;
              _isLoading = false;
              final ids = {for (final track in tracks) track.videoId};
              _selectedVideoIds.removeWhere((id) => !ids.contains(id));
            });
          });
        },
        onError: (_) {},
      );
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to subscribe to cached playlist tracks',
        error: e,
        stackTrace: st,
        category: 'OnlinePlaylistDetail',
      );
    }
  }

  Future<void> _bootstrap() async {
    final hadPreview = _tracks.isNotEmpty;
    await _loadCachedPlaylist();
    if (_disposed || !mounted) return;

    final cachedAt = _cachedAt;
    final cacheIsFresh = cachedAt != null &&
        DateTime.now().difference(cachedAt) < const Duration(minutes: 10);
    if (_tracks.isNotEmpty && cacheIsFresh) {
      _warmStreamHead();
      return;
    }
    await _fetchTracks(isBackgroundRefresh: hadPreview || _tracks.isNotEmpty);
  }

  void _warmStreamHead() {
    if (!mounted || _tracks.isEmpty) return;
    context.read<PlayerCubit>().warmStreams(
      [for (final t in _tracks.take(3)) t.toSongData()],
    );
  }

  Future<bool> _isLocallyRenamed() async {
    if (_hasCustomLocalTitle) return true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final ids = prefs.getStringList(_renamedOnlinePrefsKey) ?? const [];
      return ids.contains(_cachePlaylistId);
    } catch (_) {
      return _hasCustomLocalTitle;
    }
  }

  Future<void> _markLocallyRenamed() async {
    _hasCustomLocalTitle = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final ids = List<String>.from(
        prefs.getStringList(_renamedOnlinePrefsKey) ?? const [],
      );
      if (!ids.contains(_cachePlaylistId)) {
        ids.add(_cachePlaylistId);
        await prefs.setStringList(_renamedOnlinePrefsKey, ids);
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to persist renamed online playlist ID',
          error: e, stackTrace: st, category: 'OnlinePlaylistDetail');
    }
  }

  Future<void> _loadCachedPlaylist() async {
    try {
      final isRenamed = await _isLocallyRenamed();
      final meta = await _useCases.getOnlinePlaylist(_cachePlaylistId);
      final cachedTracks =
          await _useCases.getOnlinePlaylistTracks(_cachePlaylistId);
      if (_disposed || !mounted) return;

      meta.fold((_) {}, (row) {
        if (row == null) return;
        setState(() {
          if (row.title.isNotEmpty) {
            _title = row.title;
            if (isRenamed ||
                (widget.args.title != null && widget.args.title != row.title)) {
              _hasCustomLocalTitle = true;
            }
          }
          if (widget.args.subtitle == null && row.author.isNotEmpty) {
            _subtitle = row.author;
          }
          _artworkUrl ??= row.artworkUrl;
          _hasCustomOrder = row.hasCustomOrder;
          _cachedAt = row.cachedAt;
        });
      });

      cachedTracks.fold((_) {}, (tracks) {
        if (tracks.isEmpty) return;
        setState(() {
          _tracks = tracks;
          _isLoading = false;
        });
      });
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to load cached online playlist',
        error: e,
        stackTrace: st,
        category: 'OnlinePlaylistDetail',
      );
    }
  }

  Future<void> _fetchTracks({bool isBackgroundRefresh = false}) async {
    if (_disposed || !mounted) return;
    final gen = ++_fetchGen;
    if (!isBackgroundRefresh) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    final rawPlaylistId = widget.args.playlistId;
    try {
      final accountService = getIt.isRegistered<YtmAccountService>()
          ? getIt<YtmAccountService>()
          : null;
      bool isTimeout = false;
      YtmPlaylistDetails? details;
      try {
        details = await accountService
            ?.fetchPlaylistDetails(
              rawPlaylistId,
              maxTracks: kYtmMaxPlaylistTracks,
            )
            .timeout(const Duration(seconds: 30));
      } on TimeoutException {
        isTimeout = true;
        debugPrint(
          '[ONLINE_PLAYLIST] fetchPlaylistDetails timed out for $rawPlaylistId',
        );
      }

      if (_disposed || !mounted || gen != _fetchGen) return;

      List<YtmTrack> fetchedTracks = details?.tracks ?? const [];

      if (fetchedTracks.isEmpty) {
        final ytmService = getIt<YtmService>();
        try {
          fetchedTracks = await ytmService
              .getPlaylistTracks(
                rawPlaylistId,
                limit: kYtmMaxPlaylistTracks,
              )
              .timeout(const Duration(seconds: 30));
        } on TimeoutException {
          isTimeout = true;
          debugPrint(
            '[ONLINE_PLAYLIST] getPlaylistTracks timed out for $rawPlaylistId',
          );
          fetchedTracks = const [];
        }
      }

      if (_disposed || !mounted || gen != _fetchGen) return;

      if (fetchedTracks.isEmpty) {
        if (_tracks.isNotEmpty) {
          setState(() {
            _isLoading = false;
            _isOfflineCache = true;
            _errorMessage = null;
          });
          if (!isBackgroundRefresh && mounted) {
            PulsrToast.show(
              context,
              message: isTimeout
                  ? 'Connection timed out. Check your network and try again.'
                  : context.l10n.browseCouldNotLoadTracks,
              isError: true,
            );
          }
          return;
        }
        if (!isBackgroundRefresh) {
          setState(() {
            _isLoading = false;
            _errorMessage = isTimeout
                ? 'Connection timed out. Check your network and try again.'
                : context.l10n.browseCouldNotLoadTracks;
          });
        }
        return;
      }

      final unique = <String, YtmTrack>{};
      for (final track in fetchedTracks) {
        if (track.videoId.isEmpty) continue;
        unique.putIfAbsent(track.videoId, () => track);
      }
      if (unique.isEmpty) {
        if (_tracks.isNotEmpty) {
          setState(() {
            _isLoading = false;
            _isOfflineCache = true;
          });
          if (!isBackgroundRefresh && mounted) {
            PulsrToast.show(
              context,
              message: context.l10n.browseCouldNotLoadTracks,
              isError: true,
            );
          }
          return;
        }
        if (!isBackgroundRefresh) {
          setState(() {
            _isLoading = false;
            _errorMessage = context.l10n.browseCouldNotLoadTracks;
          });
        }
        return;
      }

      final preserveCustomTitle = await _isLocallyRenamed();
      if (_disposed || !mounted || gen != _fetchGen) return;

      var resolvedTitle = _title;
      var resolvedSubtitle = _subtitle;
      var resolvedArtwork = _artworkUrl;
      if (details != null) {
        if (!preserveCustomTitle &&
            details.title.isNotEmpty &&
            details.title != 'YouTube Playlist' &&
            details.title != 'Playlist') {
          resolvedTitle = details.title;
        }
        if (details.author.isNotEmpty &&
            details.author != 'YouTube Music' &&
            details.author != 'Auto Playlist' &&
            !details.author.toLowerCase().startsWith('playlist ')) {
          resolvedSubtitle = details.author;
        }
        resolvedArtwork = details.artworkUrl ?? unique.values.first.artworkUrl;
      } else {
        resolvedArtwork ??= unique.values.first.artworkUrl;
      }

      var orderedTracks = unique.values.toList(growable: false);
      try {
        await _useCases.cacheOnlinePlaylist(
          playlistId: _cachePlaylistId,
          kind: _kind,
          title: resolvedTitle,
          author: resolvedSubtitle,
          artworkUrl: resolvedArtwork,
          tracks: orderedTracks,
        );
        final cached =
            await _useCases.getOnlinePlaylistTracks(_cachePlaylistId);
        cached.fold((_) {}, (tracks) {
          if (tracks.isNotEmpty) orderedTracks = tracks;
        });
        final meta = await _useCases.getOnlinePlaylist(_cachePlaylistId);
        meta.fold((_) {}, (row) {
          if (row != null) _hasCustomOrder = row.hasCustomOrder;
        });
      } catch (e, st) {
        debugPrint('[ONLINE_PLAYLIST] Cache write failed: $e\n$st');
      }

      if (_disposed || !mounted || gen != _fetchGen) return;

      setState(() {
        _tracks = orderedTracks;
        _isLoading = false;
        _isOfflineCache = false;
        _errorMessage = null;
        _title = resolvedTitle;
        _subtitle = resolvedSubtitle;
        _artworkUrl = resolvedArtwork;
      });
      try {
        context.read<PlaylistCubit?>()?.syncUpdatedPlaylistFromDetail(
              playlistId: _cachePlaylistId,
              kind: _kind,
              title: resolvedTitle,
              author: resolvedSubtitle,
              artworkUrl: resolvedArtwork,
              tracks: orderedTracks,
            );
      } catch (e, st) {
        ErrorLogger.log('Failed to cache refreshed online playlist tracks',
            error: e, stackTrace: st, category: 'OnlinePlaylistDetail');
      }
      _warmStreamHead();
    } catch (e) {
      if (_disposed || !mounted || gen != _fetchGen) return;
      if (_tracks.isNotEmpty) {
        setState(() {
          _isLoading = false;
          _isOfflineCache = true;
          _errorMessage = null;
        });
        if (!isBackgroundRefresh && mounted) {
          PulsrToast.show(
            context,
            message: e is TimeoutException
                ? 'Connection timed out. Check your network and try again.'
                : context.l10n.browseCouldNotLoadTracks,
            isError: true,
          );
        }
        return;
      }
      setState(() {
        _isLoading = false;
        _errorMessage = e is TimeoutException
            ? 'Connection timed out. Check your network and try again.'
            : '${context.l10n.playlistLoadFailed} $e';
      });
    }
  }

  void _playAll({bool shuffle = false}) {
    if (_tracks.isEmpty) return;
    PulsrHaptics.mediumImpact();
    final songs = _tracks.map((t) => t.toSongData()).toList();
    if (shuffle) {
      songs.shuffle();
    }
    context.read<PlayerCubit>().playSong(songs.first, queue: songs);
  }

  Future<void> _downloadAll() async {
    if (_tracks.isEmpty || _isDownloading) return;
    PulsrHaptics.selectionClick();
    final playlistId = widget.args.playlistId;
    final playlistTitle = _title;
    setState(() => _isDownloading = true);
    try {
      final l10n = context.l10n;
      var tracks = _tracks;
      try {
        final fullTracks = await getIt<YtmService>()
            .getPlaylistTracks(
              playlistId,
              limit: kYtmMaxPlaylistTracks,
            )
            .timeout(const Duration(seconds: 30));
        if (fullTracks.isNotEmpty) tracks = fullTracks;
      } catch (e) {
        debugPrint(
          '[ONLINE_PLAYLIST] Full track fetch for download failed: $e',
        );
      }
      if (_disposed || !mounted) return;

      final songs = tracks.map((t) => t.toSongData()).toList();
      final downloadCubit = getIt.isRegistered<YtmDownloadCubit>()
          ? getIt<YtmDownloadCubit>()
          : null;
      if (downloadCubit == null) return;
      final report = await downloadCubit.downloadAllDetailed(songs);

      final summary = report.queued > 0
          ? l10n.queuedFromTitle(report.queued, playlistTitle)
          : l10n.allDownloaded(playlistTitle);
      final extras = describeBatchOutcomeExtras(
        l10n,
        capped: report.capped,
        skippedLocal: report.skippedLocal,
        failed: report.failed,
        firstError: report.firstError,
      );
      if (mounted) {
        PulsrToast.show(
          context,
          message: '$summary$extras',
          duration: const Duration(seconds: 4),
        );
      }
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  Future<void> _saveToLocalPlaylists() async {
    if (_tracks.isEmpty || _isSaving) return;
    PulsrHaptics.selectionClick();
    final playlistId = widget.args.playlistId;
    final playlistTitle = _title;
    setState(() => _isSaving = true);
    final saveFailedText = context.l10n.saveFailed;
    final loc = context.l10n;
    try {
      final playlistUseCases = getIt<PlaylistUseCases>();

      var tracksToSave = _tracks;
      try {
        final accountService = getIt.isRegistered<YtmAccountService>()
            ? getIt<YtmAccountService>()
            : null;
        if (accountService != null) {
          final details = await accountService
              .fetchPlaylistDetails(
                playlistId,
                maxTracks: kYtmMaxPlaylistTracks,
              )
              .timeout(const Duration(seconds: 30));
          if (details != null && details.tracks.isNotEmpty) {
            tracksToSave = details.tracks;
          }
        } else {
          final fullTracks = await getIt<YtmService>()
              .getPlaylistTracks(
                playlistId,
                limit: kYtmMaxPlaylistTracks,
              )
              .timeout(const Duration(seconds: 30));
          if (fullTracks.isNotEmpty) tracksToSave = fullTracks;
        }
      } catch (e) {
        debugPrint('[ONLINE_PLAYLIST] Full fetch for save failed: $e');
      }
      if (_disposed || !mounted) return;

      tracksToSave = _applyCurrentOrder(tracksToSave);

      final songIds = <int>[];
      for (final track in tracksToSave) {
        final persistRes =
            await playlistUseCases.ensureSongPersisted(track.toSongData());
        persistRes.fold((_) {}, songIds.add);
      }
      if (songIds.isEmpty) {
        if (mounted) {
          PulsrToast.show(context, message: saveFailedText, isError: true);
        }
        return;
      }

      final playlistRes = await playlistUseCases.createPlaylist(playlistTitle);
      final createdId = playlistRes.fold((l) => null, (r) => r);

      if (createdId == null) {
        if (mounted) {
          PulsrToast.show(context, message: saveFailedText, isError: true);
        }
        return;
      }

      final addRes =
          await playlistUseCases.addSongsToPlaylist(createdId, songIds);
      final addFailure = addRes.fold((f) => f.message, (_) => null);
      if (addFailure != null) {
        await playlistUseCases.deletePlaylist(createdId);
        if (mounted) {
          PulsrToast.show(context, message: saveFailedText, isError: true);
        }
        return;
      }

      if (mounted) {
        PulsrToast.show(
          context,
          message: loc.savedToLocal(playlistTitle, songIds.length),
          isSuccess: true,
        );
      }
    } catch (_) {
      if (mounted) {
        PulsrToast.show(
          context,
          message: saveFailedText,
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  List<YtmTrack> _applyCurrentOrder(List<YtmTrack> fresh) {
    if (fresh.isEmpty || _tracks.isEmpty) return fresh;
    final freshById = <String, YtmTrack>{
      for (final track in fresh) track.videoId: track,
    };
    final ordered = <YtmTrack>[];
    for (final track in _tracks) {
      final updated = freshById.remove(track.videoId);
      if (updated != null) ordered.add(updated);
    }
    for (final track in fresh) {
      final remaining = freshById.remove(track.videoId);
      if (remaining != null) ordered.add(remaining);
    }
    return ordered;
  }

  Future<void> _enterReorderMode() async {
    if (_tracks.isEmpty || _isReordering) return;
    PulsrHaptics.selectionClick();

    try {
      final cached = await _useCases.getOnlinePlaylistTracks(_cachePlaylistId);
      final hasEntries =
          cached.fold((_) => false, (tracks) => tracks.isNotEmpty);
      if (!hasEntries && _tracks.isNotEmpty) {
        await _useCases.cacheOnlinePlaylist(
          playlistId: _cachePlaylistId,
          kind: _kind,
          title: _title,
          author: _subtitle,
          artworkUrl: _artworkUrl,
          tracks: _tracks,
          fullSnapshot: false,
        );
      }
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to seed reorder cache for online playlist',
        error: e,
        stackTrace: st,
        category: 'OnlinePlaylistDetail',
      );
    }
    if (_disposed || !mounted) return;

    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _isReordering = true;
      _selectedVideoIds.clear();
    });
  }

  void _exitReorderMode() {
    PulsrHaptics.selectionClick();
    final pending = _pendingCachedTracks;
    final reordered = _reorderedDuringLock > 0;
    _pendingCachedTracks = null;
    _reorderedDuringLock = 0;
    setState(() {
      _isReordering = false;
      _selectedVideoIds.clear();
      if (!reordered && pending != null && pending.isNotEmpty) {
        _tracks = pending;
      }
    });
  }

  void _toggleReorderSelection(String videoId) {
    PulsrHaptics.selectionClick();
    setState(() {
      if (!_selectedVideoIds.add(videoId)) {
        _selectedVideoIds.remove(videoId);
      }
    });
  }

  void _selectAllForReorder(bool select) {
    PulsrHaptics.selectionClick();
    setState(() {
      _selectedVideoIds.clear();
      if (select) {
        _selectedVideoIds.addAll(_tracks.map((t) => t.videoId));
      }
    });
  }

  bool _sameTrackOrder(List<YtmTrack> a, List<YtmTrack> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].videoId != b[i].videoId) return false;
    }
    return true;
  }

  Future<void> _orderSaveChain = Future.value();
  int _orderSaveVersion = 0;

  void _setState(VoidCallback fn) => setState(fn);


  void _ensureNormalizedIndex() {
    if (identical(_normalizedForTracks, _tracks)) return;
    _normalizedForTracks = _tracks;
    _normalizedTrackIndex = [
      for (final t in _tracks)
        '${SearchAlgorithmUtils.normalize(t.title)} ${SearchAlgorithmUtils.normalize(t.artist)}',
    ];
  }

  void _onSearchChanged(String val) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 120), () {
      if (!_disposed && mounted) {
        setState(() => _searchQuery = val);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final trimmedQuery = _searchQuery.trim();
    final List<YtmTrack> filtered;
    if (trimmedQuery.isEmpty) {
      filtered = _tracks;
    } else {
      _ensureNormalizedIndex();
      final q = SearchAlgorithmUtils.normalize(trimmedQuery);
      filtered = [
        for (var i = 0; i < _tracks.length; i++)
          if (_normalizedTrackIndex[i].contains(q)) _tracks[i],
      ];
    }

    final totalDurationMs =
        _tracks.fold<int>(0, (sum, t) => sum + t.duration.inMilliseconds);

    final Widget content;
    if (_isReordering && _tracks.isNotEmpty) {
      content = _buildReorderContent(p);
    } else {
      content = Column(
        children: [
          if (_isLoading && _tracks.isNotEmpty)
            Semantics(
              liveRegion: true,
              label: context.l10n.pageLoadingProgress,
              child: PulsrProgressBar.indeterminate(
                height: 2,
                color: p.accent,
                backgroundColor: Colors.transparent,
              ),
            ),
          Expanded(
            child: PulsrRefreshIndicator(
              onRefresh: _fetchTracks,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: Adaptive.pagePadding(context),
                        vertical: AppSpacing.sm,
                      ),
                      child: _buildHeroCard(context, p, totalDurationMs),
                    ),
                  ),
                  if (_tracks.isNotEmpty)
                    SliverToBoxAdapter(
                      child: PulsrSearchField(
                        controller: _searchController,
                        debounceDuration: Duration.zero,
                        hintText: context.l10n.browseSearchWithinPlaylist,
                        margin: EdgeInsetsDirectional.fromSTEB(
                          Adaptive.pagePadding(context),
                          AppSpacing.xxs,
                          Adaptive.pagePadding(context),
                          AppSpacing.xs,
                        ),
                        onChanged: _onSearchChanged,
                        onClear: () {
                          _searchDebounce?.cancel();
                          setState(() => _searchQuery = '');
                        },
                      ),
                    ),
                  if (_isLoading && _tracks.isEmpty)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                        child: SkeletonList(
                          padding:
                              EdgeInsets.symmetric(horizontal: AppSpacing.md),
                        ),
                      ),
                    )
                  else if (_errorMessage != null && _tracks.isEmpty)
                    SliverToBoxAdapter(
                      child: PulsrEmptyState(
                        icon: Icons.cloud_off_rounded,
                        title: context.l10n.playlistLoadFailed,
                        subtitle: _errorMessage!,
                        primaryActionLabel: context.l10n.retry,
                        primaryActionIcon: Icons.refresh_rounded,
                        onPrimaryAction: _fetchTracks,
                      ),
                    )
                  else if (filtered.isEmpty)
                    SliverToBoxAdapter(
                      child: PulsrEmptyState(
                        icon: Icons.search_off_rounded,
                        title: _searchQuery.isNotEmpty
                            ? '${context.l10n.browseNoSongsMatch} "$_searchQuery"'
                            : context.l10n.browsePlaylistHasNoSongs,
                      ),
                    )
                  else
                    SliverList.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final track = filtered[index];
                        final song = track.toSongData();
                        return SongTile(
                          key: ValueKey('online_${track.videoId}'),
                          song: song,
                          index: index,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              YtmDownloadButton(song: song, iconSize: 18),
                              IconButton(
                                constraints: const BoxConstraints(
                                  minWidth: AppSpacing.minTouchTarget,
                                  minHeight: AppSpacing.minTouchTarget,
                                ),
                                icon: Icon(
                                  Icons.more_vert_rounded,
                                  size: 18,
                                  color: p.textTertiary,
                                ),
                                tooltip: MaterialLocalizations.of(context)
                                    .moreButtonTooltip,
                                onPressed: () =>
                                    SongOptionsSheet.show(context, song: song),
                              ),
                            ],
                          ),
                          onTap: () {
                            final songs =
                                filtered.map((t) => t.toSongData()).toList();
                            context.read<PlayerCubit>().playSong(
                                  song,
                                  queue: songs,
                                  queueIndex: index,
                                );
                          },
                        );
                      },
                    ),
                  SliverPadding(
                    padding: EdgeInsets.only(
                      bottom: PulsrLayoutMetrics.scrollBottom(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    if (widget.isEmbedded) {
      return content;
    }

    return PulsrPagePopScope(
      child: Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(
          leading: _isReordering
              ? IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: context.l10n.cancel,
                  onPressed: _exitReorderMode,
                )
              : const PulsrBackButton(),
          backgroundColor: p.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: Semantics(
            header: true,
            child: Text(
              _isReordering ? context.l10n.reorderSongs : _title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          actions: [
            if (_isReordering)
              TextButton.icon(
                onPressed: _exitReorderMode,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: Text(context.l10n.reorderDone),
              )
            else ...[
              IconButton(
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget,
                ),
                icon: const Icon(Icons.edit_rounded, size: 20),
                tooltip: context.l10n.browseRenamePlaylist,
                onPressed: _showRenameDialog,
              ),
              IconButton(
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget,
                ),
                icon: const Icon(Icons.refresh_rounded, size: 20),
                tooltip: context.l10n.browseRefreshPlaylist,
                onPressed: _fetchTracks,
              ),
            ],
          ],
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: Adaptive.contentConstraints(context),
            child: content,
          ),
        ),
      ),
    );
  }
}
