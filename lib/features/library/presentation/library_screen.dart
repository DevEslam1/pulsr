// lib/features/library/presentation/library_screen.dart
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:pulsr/core/constants/app_colors.dart';
import 'package:pulsr/core/widgets/pulsr_toast.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';
import 'package:pulsr/core/responsive/pulsr_layout_metrics.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/config/app_config.dart';
import '../../../core/motion/pulsr_motion.dart';
import '../../../core/responsive/adaptive_grid.dart';
import '../../../core/router/safe_navigation.dart';
import '../../../core/services/sound_feedback_service.dart';
import '../../../core/services/ytm_service.dart';
import '../../../core/theme/aura_theme.dart';
import '../../../core/utils/adaptive.dart';
import '../../../core/utils/error_logger.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/utils/song_classification.dart';
import '../../../core/widgets/cached_artwork.dart';
import '../../../core/widgets/pulsr_bottom_sheet.dart';
import '../../../core/widgets/pulsr_dialog.dart';
import '../../../core/widgets/pulsr_dismissible.dart';
import '../../../core/widgets/pulsr_empty_state.dart';
import '../../../core/widgets/pulsr_pill_tab_bar.dart';
import '../../../core/widgets/pulsr_switch.dart';
import '../../../core/widgets/shimmer_skeleton.dart';
import '../../../core/widgets/song_tile.dart';
import '../../../core/widgets/source_scope_switcher.dart';
import '../../../core/widgets/staggered_reveal.dart';
import '../../../data/db/app_database.dart';
import '../../../domain/models/genre_item.dart';
import '../../../domain/models/year_item.dart';
import '../../auth/cubit/auth_cubit.dart';
import '../../auth/presentation/ytm_web_login_sheet.dart';
import '../../player/cubit/player_cubit.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../sheets/add_to_playlist_sheet.dart';
import '../../sheets/song_options_sheet.dart';
import '../../sheets/sort_filter_sheet.dart';
import '../../ytm_search/cubit/ytm_download_cubit.dart';
import '../cubit/library_cubit.dart';
import '../cubit/library_state.dart';
import 'library_quality_utils.dart';
import 'library_tab_sort.dart';
import 'widgets/alphabet_quick_scroll.dart';
import 'widgets/category_card.dart';
import 'widgets/favorites_slivers.dart';
import 'widgets/folder_browser_tab.dart';
import 'widgets/folder_tree_browser_tab.dart';
import 'widgets/genre_hierarchy_view.dart';

import '../../../core/utils/pulsr_haptics.dart';
part 'tabs/library_songs_tab.dart';
part 'tabs/library_collections_tabs.dart';
part 'tabs/library_favorites_tab.dart';
part 'library_screen_actions_part.dart';

enum LibraryTabItem {
  songs,
  downloaded,
  albums,
  artists,
  favorites,
  folders,
  genres,
  years;

  static const List<LibraryTabItem> defaultTabs = [
    LibraryTabItem.songs,
    LibraryTabItem.albums,
    LibraryTabItem.artists,
    LibraryTabItem.favorites,
  ];

  String title(BuildContext context) {
    switch (this) {
      case LibraryTabItem.songs:
        return context.l10n.songs;
      case LibraryTabItem.downloaded:
        return context.l10n.downloaded;
      case LibraryTabItem.albums:
        return context.l10n.albums;
      case LibraryTabItem.artists:
        return context.l10n.artists;
      case LibraryTabItem.favorites:
        return context.l10n.favorites;
      case LibraryTabItem.folders:
        return context.l10n.folders;
      case LibraryTabItem.genres:
        return context.l10n.genres;
      case LibraryTabItem.years:
        return context.l10n.years;
    }
  }

  String subtitle(BuildContext context, LibraryState state) {
    switch (this) {
      case LibraryTabItem.songs:
        return context.l10n.songsCount(state.songs.length);
      case LibraryTabItem.downloaded:
        return '${state.downloadedSongs.length} ${context.l10n.downloaded.toLowerCase()}';
      case LibraryTabItem.albums:
        return '${state.albums.length} ${context.l10n.albums.toLowerCase()}';
      case LibraryTabItem.artists:
        return '${state.artists.length} ${context.l10n.artists.toLowerCase()}';
      case LibraryTabItem.favorites:
        return context.l10n.songsCount(state.favorites.length);
      case LibraryTabItem.folders:
        return '${state.folders.length} ${context.l10n.folders.toLowerCase()}';
      case LibraryTabItem.genres:
        return '${state.genres.length} ${context.l10n.genres.toLowerCase()}';
      case LibraryTabItem.years:
        return '${state.years.length} ${context.l10n.years.toLowerCase()}';
    }
  }

  IconData get icon {
    switch (this) {
      case LibraryTabItem.songs:
        return Icons.music_note_rounded;
      case LibraryTabItem.downloaded:
        return Icons.download_done_rounded;
      case LibraryTabItem.albums:
        return Icons.album_rounded;
      case LibraryTabItem.artists:
        return Icons.person_rounded;
      case LibraryTabItem.favorites:
        return Icons.favorite_rounded;
      case LibraryTabItem.folders:
        return Icons.folder_rounded;
      case LibraryTabItem.genres:
        return Icons.category_rounded;
      case LibraryTabItem.years:
        return Icons.calendar_today_rounded;
    }
  }

  Color color(PulsrPalette p) {
    switch (this) {
      case LibraryTabItem.songs:
        return p.accent;
      case LibraryTabItem.downloaded:
        return AppColors.tabDownloaded;
      case LibraryTabItem.albums:
        return AppColors.tabAlbums;
      case LibraryTabItem.artists:
        return AppColors.tabArtists;
      case LibraryTabItem.favorites:
        return AppColors.tabFavorites;
      case LibraryTabItem.folders:
        return AppColors.tabFolders;
      case LibraryTabItem.genres:
        return AppColors.tabGenres;
      case LibraryTabItem.years:
        return AppColors.tabYears;
    }
  }
}

class LibraryScreen extends StatefulWidget {
  final String? initialTabName;
  const LibraryScreen({super.key, this.initialTabName});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen>
    with
        TickerProviderStateMixin,
        LibrarySongsTab,
        LibraryCollectionsTabs,
        LibraryFavoritesTab {
  late TabController _tabController;
  @override
  final ScrollController _songsScrollController = ScrollController();
  @override
  int _favTabFilter = 0; // 0: Local, 1: Online

  int _lastPersistedTab = 0;

  static const String _genreHierarchyPrefKey = 'library_genre_hierarchy';
  static const String _folderTreePrefKey = 'library_folder_tree';
  static const String _activeTabsPrefKey = 'library_active_tabs';
  static const String _tabNamePrefKey = 'library_selected_tab_name';
  static const String _tabIndexPrefKey = 'library_tab_index';

  List<LibraryTabItem> _activeTabs = List.from(LibraryTabItem.defaultTabs);

  @override
  bool _genreHierarchy = false;
  @override
  bool _folderTree = false;

  List<SongsTableData>? _losslessSongsRef;
  int _cachedLosslessCount = 0;

  double? _tabScrollAvailWidth;
  double? _tabScrollTextScale;
  TextDirection? _tabScrollDirection;
  Locale? _tabScrollLocale;
  String? _tabScrollTabsSig;
  int? _tabScrollDownloadedCount;
  int? _tabScrollFavoritesCount;
  bool _cachedNeedsScrollableTabs = false;

  final Map<String, LibraryTabSortSpec> _tabSorts = Map.of(
    LibraryTabSort.defaults,
  );

  @override
  LibraryTabSortSpec _tabSortFor(String tabName) =>
      _tabSorts[tabName] ?? LibraryTabSort.defaultFor(tabName);

  @override
  void _setTabSort(String tabName, String sortBy, bool ascending) {
    final spec = LibraryTabSortSpec(sortBy: sortBy, ascending: ascending);
    setState(() {
      _tabSorts[tabName] = spec;
    });
    unawaited(_persistTabSort(tabName, spec));
  }

  Future<void> _persistTabSort(
    String tabName,
    LibraryTabSortSpec spec,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        LibraryTabSort.sortByPrefKey(tabName),
        spec.sortBy,
      );
      await prefs.setBool(
        LibraryTabSort.ascendingPrefKey(tabName),
        spec.ascending,
      );
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to persist tab sort preference',
        error: e,
        stackTrace: st,
        category: 'Library',
      );
    }
  }

  @override
  final TextEditingController _importYtmController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _activeTabs.length, vsync: this);
    _tabController.addListener(_onTabChanged);
    _songsScrollController.addListener(_onSongsScrollNearBottom);
    _loadLayoutPreferences();
  }

  Timer? _persistTabTimer;

  /// Remember the user's last library surface so reopening Library resumes
  /// where they left off (e.g. Albums) instead of always snapping to Songs.
  LibraryTabItem? get _activeTab {
    final index = _tabController.index;
    if (index < 0 || index >= _activeTabs.length) return null;
    return _activeTabs[index];
  }

  /// Select-all is scoped to what the current tab is actually showing. The
  /// Songs tab selects the library (bounded); Favorites and Downloaded
  /// select rows from their own filtered lists; collection tabs do nothing.
  bool get _canSelectAllOnActiveTab {
    final tab = _activeTab;
    return tab == null ||
        tab == LibraryTabItem.songs ||
        tab == LibraryTabItem.downloaded ||
        tab == LibraryTabItem.favorites;
  }

  ValueListenable<int?>? _safeTotalSongNotifier(LibraryCubit cubit) {
    try {
      return cubit.totalSongCount;
    } catch (_) {
      return null;
    }
  }

  void _selectAllInCurrentTab(LibraryState state, LibraryCubit cubit) {
    switch (_activeTab) {
      case LibraryTabItem.favorites:
        final favorites = state.favorites.where(
          (s) =>
              _favTabFilter == 0 ? !_isOnlineFavorite(s) : _isOnlineFavorite(s),
        );
        cubit.selectSongs(favorites.map((s) => s.id));
      case LibraryTabItem.downloaded:
        cubit.selectSongs(state.downloadedSongs.map((s) => s.id));
      case LibraryTabItem.songs:
      case null:
        cubit.selectAllSongs();
      case LibraryTabItem.albums:
      case LibraryTabItem.artists:
      case LibraryTabItem.folders:
      case LibraryTabItem.genres:
      case LibraryTabItem.years:
        return;
    }
  }

  void _onTabChanged() {
    if (!mounted) return;
    if (_tabController.indexIsChanging) return;
    final index = _tabController.index;
    setState(() {});
    if (index == _lastPersistedTab) return;
    // Selection is scoped to the list it started in. Carrying it into another
    // tab would let a batch action hit rows the user can no longer see.
    context.read<LibraryCubit>().clearSelection();
    _persistTabTimer?.cancel();
    _persistTabTimer = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      unawaited(_persistSelectedTab());
    });
  }

  Future<void> _persistSelectedTab() async {
    if (_tabController.indexIsChanging) return;
    final index = _tabController.index;
    if (index == _lastPersistedTab) return;
    _lastPersistedTab = index;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_tabIndexPrefKey, index);
      if (index >= 0 && index < _activeTabs.length) {
        await prefs.setString(_tabNamePrefKey, _activeTabs[index].name);
      }
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to persist library tab index',
        error: e,
        stackTrace: st,
        category: 'Library',
      );
    }
  }

  void _rebuildTabController({int initialIndex = 0}) {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    final safeIndex = initialIndex.clamp(0, _activeTabs.length - 1);
    _tabController = TabController(
      length: _activeTabs.length,
      vsync: this,
      initialIndex: safeIndex,
    );
    _lastPersistedTab = safeIndex;
    _tabController.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    _persistTabTimer?.cancel();
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _songsScrollController.removeListener(_onSongsScrollNearBottom);
    _songsScrollController.dispose();
    _importYtmController.dispose();
    super.dispose();
  }

  Future<void> _loadLayoutPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;

      final savedTabNames = prefs.getStringList(_activeTabsPrefKey);
      if (savedTabNames != null && savedTabNames.isNotEmpty) {
        final loaded = savedTabNames
            .map((name) {
              for (final item in LibraryTabItem.values) {
                if (item.name == name) return item;
              }
              return null;
            })
            .whereType<LibraryTabItem>()
            .toList();
        if (loaded.isNotEmpty) {
          _activeTabs = loaded;
        }
      }

      final savedTabName = prefs.getString(_tabNamePrefKey);
      int targetIndex = 0;
      if (widget.initialTabName != null) {
        final reqName = widget.initialTabName!;
        final reqItem = LibraryTabItem.values
            .cast<LibraryTabItem?>()
            .firstWhere((t) => t?.name == reqName, orElse: () => null);
        if (reqItem != null && !_activeTabs.contains(reqItem)) {
          _activeTabs.add(reqItem);
        }
        final found = _activeTabs.indexWhere((t) => t.name == reqName);
        if (found != -1) targetIndex = found;
      } else if (savedTabName != null) {
        final found = _activeTabs.indexWhere((t) => t.name == savedTabName);
        if (found != -1) targetIndex = found;
      } else {
        final savedTab = prefs.getInt(_tabIndexPrefKey);
        if (savedTab != null &&
            savedTab >= 0 &&
            savedTab < _activeTabs.length) {
          targetIndex = savedTab;
        }
      }

      if (!mounted) return;

      setState(() {
        if (_tabController.length != _activeTabs.length ||
            _tabController.index != targetIndex) {
          _rebuildTabController(initialIndex: targetIndex);
        }
        _genreHierarchy = prefs.getBool(_genreHierarchyPrefKey) ?? false;
        _folderTree = prefs.getBool(_folderTreePrefKey) ?? false;
        for (final entry in LibraryTabSort.defaults.entries) {
          final savedBy =
              prefs.getString(LibraryTabSort.sortByPrefKey(entry.key));
          final savedAsc =
              prefs.getBool(LibraryTabSort.ascendingPrefKey(entry.key));
          if (savedBy != null || savedAsc != null) {
            _tabSorts[entry.key] = LibraryTabSortSpec(
              sortBy: savedBy ?? entry.value.sortBy,
              ascending: savedAsc ?? entry.value.ascending,
            );
          }
        }
      });
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to load library preferences',
        error: e,
        stackTrace: st,
        category: 'Library',
      );
    }
  }

  @override
  void didUpdateWidget(LibraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabName != null &&
        widget.initialTabName != oldWidget.initialTabName) {
      _switchToTabByName(widget.initialTabName!);
    }
  }

  void _switchToTabByName(String name) {
    final tabItem = LibraryTabItem.values
        .cast<LibraryTabItem?>()
        .firstWhere((t) => t?.name == name, orElse: () => null);
    if (tabItem != null && !_activeTabs.contains(tabItem)) {
      setState(() {
        _activeTabs.add(tabItem);
        _rebuildTabController(initialIndex: _activeTabs.length - 1);
      });
      return;
    }
    final index = _activeTabs.indexWhere((t) => t.name == name);
    if (index != -1 && index != _tabController.index) {
      _tabController.animateTo(index);
    }
  }

  void _toggleTab(LibraryTabItem tab) {
    final currentTabItem =
        (_tabController.index >= 0 && _tabController.index < _activeTabs.length)
            ? _activeTabs[_tabController.index]
            : null;

    final isPresent = _activeTabs.contains(tab);
    if (isPresent) {
      if (_activeTabs.length <= 1) {
        PulsrHaptics.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.libraryAtLeastOneTab),
            duration: const Duration(seconds: 2),
          ),
        );
        return;
      }
      PulsrHaptics.lightImpact();
      setState(() {
        _activeTabs.remove(tab);
        int newIndex = 0;
        if (currentTabItem != null) {
          final found = _activeTabs.indexOf(currentTabItem);
          if (found != -1) {
            newIndex = found;
          } else {
            newIndex =
                (_tabController.index - 1).clamp(0, _activeTabs.length - 1);
          }
        }
        _rebuildTabController(initialIndex: newIndex);
      });
    } else {
      PulsrHaptics.mediumImpact();
      setState(() {
        _activeTabs.add(tab);

        int newIndex = 0;
        if (currentTabItem != null) {
          final found = _activeTabs.indexOf(currentTabItem);
          if (found != -1) newIndex = found;
        }
        _rebuildTabController(initialIndex: newIndex);
      });
    }

    unawaited(_persistActiveTabs());
  }

  void _onReorderTabs(int oldIndex, int newIndex) {
    if (oldIndex == newIndex) return;
    PulsrHaptics.selectionClick();
    final currentTabItem =
        (_tabController.index >= 0 && _tabController.index < _activeTabs.length)
            ? _activeTabs[_tabController.index]
            : null;

    setState(() {
      final item = _activeTabs.removeAt(oldIndex);
      _activeTabs.insert(newIndex, item);

      int newCurrentIndex = 0;
      if (currentTabItem != null) {
        final found = _activeTabs.indexOf(currentTabItem);
        if (found != -1) newCurrentIndex = found;
      }
      _rebuildTabController(initialIndex: newCurrentIndex);
    });

    unawaited(_persistActiveTabs());
  }

  Future<void> _persistActiveTabs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _activeTabsPrefKey,
        _activeTabs.map((t) => t.name).toList(),
      );
      if (_tabController.index >= 0 &&
          _tabController.index < _activeTabs.length) {
        await prefs.setString(
          _tabNamePrefKey,
          _activeTabs[_tabController.index].name,
        );
        await prefs.setInt(_tabIndexPrefKey, _tabController.index);
      }
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to persist active library tabs',
        error: e,
        stackTrace: st,
        category: 'Library',
      );
    }
  }

  void _resetDefaultTabs() {
    PulsrHaptics.mediumImpact();
    setState(() {
      _activeTabs = List.from(LibraryTabItem.defaultTabs);
      _rebuildTabController(initialIndex: 0);
    });
    unawaited(_persistActiveTabs());
  }

  @override
  void _setGenreHierarchy(bool value) {
    if (_genreHierarchy == value) return;
    setState(() => _genreHierarchy = value);
    _persistLayoutPref(_genreHierarchyPrefKey, value);
  }

  @override
  void _setFolderTree(bool value) {
    if (_folderTree == value) return;
    setState(() => _folderTree = value);
    _persistLayoutPref(_folderTreePrefKey, value);
  }

  Future<void> _persistLayoutPref(String key, bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to persist layout preference',
        error: e,
        stackTrace: st,
        category: 'Library',
      );
    }
  }

  void _onSongsScrollNearBottom() {
    if (!_songsScrollController.hasClients) return;
    final pos = _songsScrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 800) {
      try {
        context.read<LibraryCubit>().loadMoreSongs();
      } catch (e, st) {
        ErrorLogger.log(
          'Failed to load more songs',
          error: e,
          stackTrace: st,
          category: 'Library',
        );
      }
    }
  }

  @override
  void _scrollToLetter(String letter, List<SongsTableData> songs) {
    final index = libraryRailLetterIndex(letter, songs);
    if (index == -1 || !_songsScrollController.hasClients) return;
    // BUG-05: use the same column count as the actual list grid, and include the
    // list's top padding so the target row is not hidden under it.
    final trackCols = PulsrAdaptiveGrid.songColumns(context);
    const topPadding = AppSpacing.xs;
    final double target;
    if (trackCols > 1) {
      // Grid rows scale with text size to avoid clipping at large text scales.
      final row = index ~/ trackCols;
      target = topPadding + row * (_songGridTileExtent(context) + 4.0);
    } else {
      final maxScroll = _songsScrollController.position.maxScrollExtent;
      target =
          songs.length > 1 ? (index / (songs.length - 1)) * maxScroll : 0.0;
    }
    final maxScroll = _songsScrollController.position.maxScrollExtent;
    _songsScrollController.animateTo(
      target.clamp(0.0, maxScroll),
      duration: context.motionMs(260),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<LibraryCubit, LibraryState>(
      listenWhen: (prev, curr) =>
          (curr.infoMessage != null && prev.infoMessage != curr.infoMessage) ||
          (curr.errorMessage != null && prev.errorMessage != curr.errorMessage),
      listener: (context, state) {
        // Surface failures emitted by any stream (songs/albums/artists/
        // folders) instead of silently rendering the "No songs found" empty
        // state, then consume the message so it is not replayed.
        final error = state.errorMessage;
        if (error != null && error.isNotEmpty) {
          final hasContent = state.songs.isNotEmpty ||
              state.albums.isNotEmpty ||
              state.artists.isNotEmpty;
          if (hasContent) {
            // A refresh over existing content failed: keep the content and
            // report it without destroying the screen.
            PulsrToast.show(
              context,
              message: error,
              icon: Icons.error_outline_rounded,
              isError: true,
            );
            context.read<LibraryCubit>().clearError();
          }
          // With no content the active tab renders a persistent, retryable
          // error card. Clearing the error here used to turn that into
          // "No songs found" + a Scan CTA, which is the single most
          // misleading state in the app.
          return;
        }
        // M-6: Surface infoMessage (e.g. song-cap notifications) as a SnackBar.
        final msg = state.infoMessage;
        if (msg == null || msg.isEmpty) return;
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: context.palette.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      msg,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              duration: const Duration(seconds: 4),
              behavior: SnackBarBehavior.floating,
            ),
          );
      },
      builder: (context, state) {
        final cubit = context.read<LibraryCubit>();
        final playerCubit = context.read<PlayerCubit>();
        final isMultiSelect = state.isMultiSelectMode;
        final activeTab = _activeTab;
        final isSongsTab =
            activeTab == null || activeTab == LibraryTabItem.songs;
        final activeSort = isSongsTab
            ? LibraryTabSortSpec(
                sortBy: state.sortBy,
                ascending: state.ascending,
              )
            : _tabSortFor(activeTab.name);
        final defaultSort = isSongsTab
            ? const LibraryTabSortSpec(sortBy: 'title', ascending: true)
            : LibraryTabSort.defaultFor(activeTab.name);
        final isSortedCustom = activeSort != defaultSort;
        final sortLabel =
            LibraryTabSort.labelForKey(context, activeSort.sortBy);
        if (!identical(_losslessSongsRef, state.songs)) {
          _losslessSongsRef = state.songs;
          _cachedLosslessCount = state.songs.where(isLosslessSong).length;
        }
        final losslessCount = _cachedLosslessCount;
        final p = context.palette;
        final screenWidth = MediaQuery.sizeOf(context).width;
        final pagePad = Adaptive.pagePadding(context);
        final headerTextScale =
            MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.35);
        final controlBarHeight = (44.0 * headerTextScale)
            .roundToDouble()
            .clamp(AppSpacing.minTouchTarget, 58.0);
        final tabBarHeight = PulsrLayoutMetrics.fieldHeight(context);

        return Scaffold(
          backgroundColor: p.bg,
          appBar: isMultiSelect
              ? AppBar(
                  backgroundColor: p.bg,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  leading: IconButton(
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: context.l10n.close,
                    onPressed: cubit.clearSelection,
                  ),
                  title: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s10,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: p.accent.withValues(alpha: 0.14),
                      borderRadius: AppRadii.r10All,
                    ),
                    child: Text(
                      context.l10n.selectedCount(state.selectedSongIds.length),
                      style: TextStyle(
                        color: p.accent,
                        fontSize: AppFontSize.body,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  actions: [
                    if (_canSelectAllOnActiveTab)
                      IconButton(
                        constraints: const BoxConstraints(
                          minWidth: AppSpacing.minTouchTarget,
                          minHeight: AppSpacing.minTouchTarget,
                        ),
                        icon: const Icon(Icons.select_all_rounded),
                        tooltip: context.l10n.selectAllAction,
                        onPressed: () => _selectAllInCurrentTab(state, cubit),
                      ),
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor: p.accent.withValues(alpha: 0.18),
                        foregroundColor: p.accent,
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.r10All,
                        ),
                      ),
                      icon: const Icon(Icons.tune_rounded, size: 18),
                      label: Text(
                        context.l10n.batchActionsSheetTitle,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      onPressed: () => _showBatchActionsSheet(
                        context,
                        state,
                        cubit,
                        playerCubit,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                )
              : AppBar(
                  backgroundColor: p.bg,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  toolbarHeight: (68.0 * headerTextScale).roundToDouble(),
                  titleSpacing: pagePad,
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.l10n.navLibrary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: AppFontSize.titleXL,
                          fontWeight: FontWeight.w800,
                          letterSpacing: AppTracking.heading,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Builder(
                              builder: (context) {
                                final totalNotifier =
                                    _safeTotalSongNotifier(cubit);
                                Widget buildCounts(int songsCount) => Text(
                                      '${context.l10n.songsCount(songsCount)} · '
                                      '${context.l10n.albumsCount(state.albums.length)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: p.textSecondary,
                                        fontSize: AppFontSize.caption,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    );
                                if (totalNotifier == null) {
                                  return buildCounts(state.songs.length);
                                }
                                return ValueListenableBuilder<int?>(
                                  valueListenable: totalNotifier,
                                  builder: (context, total, _) =>
                                      buildCounts(total ?? state.songs.length),
                                );
                              },
                            ),
                          ),
                          if (losslessCount > 0) ...[
                            const SizedBox(width: AppSpacing.xs),
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.s6,
                                  vertical: AppSpacing.s2,
                                ),
                                decoration: BoxDecoration(
                                  color: p.accent.withValues(alpha: 0.12),
                                  borderRadius: AppRadii.r6All,
                                  border: Border.all(
                                    color: p.accent.withValues(alpha: 0.22),
                                  ),
                                ),
                                child: Text(
                                  context.l10n
                                      .flacHiResCountLabel(losslessCount),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.accent,
                                    fontSize: AppFontSize.caption,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                  actions: [
                    Semantics(
                      button: true,
                      label: context.l10n.moreOptions,
                      child: Tooltip(
                        message: context.l10n.moreOptions,
                        child: Material(
                          color: AppColors.fadeStopTransparent,
                          child: InkWell(
                            key: const ValueKey('library_overflow_menu'),
                            customBorder: const CircleBorder(),
                            onTap: () =>
                                _showSortAndViewSheet(context, state, cubit),
                            child: SizedBox(
                              width: AppSpacing.minTouchTarget,
                              height: AppSpacing.minTouchTarget,
                              child: Center(
                                child: Container(
                                  width: AppSpacing.s40,
                                  height: AppSpacing.s40,
                                  decoration: BoxDecoration(
                                    color: p.surfaceContainer,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: p.isDark
                                          ? Colors.white.withValues(alpha: 0.06)
                                          : p.hairline,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.more_vert_rounded,
                                    size: 20,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: (pagePad - AppSpacing.xxs)
                          .clamp(0.0, double.infinity),
                    ),
                  ],
                  bottom: PreferredSize(
                    preferredSize: Size.fromHeight(
                      AppSpacing.xs +
                          controlBarHeight +
                          AppSpacing.sm +
                          tabBarHeight +
                          AppSpacing.xxs,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: Adaptive.contentConstraints(context),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Padding(
                              padding: EdgeInsetsDirectional.fromSTEB(
                                pagePad,
                                AppSpacing.xs,
                                pagePad,
                                AppSpacing.sm,
                              ),
                              child: SizedBox(
                                height: controlBarHeight,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Semantics(
                                        button: true,
                                        label: context.l10n.search,
                                        child: Material(
                                          color: p.surfaceContainer,
                                          borderRadius: AppRadii.r20All,
                                          clipBehavior: Clip.antiAlias,
                                          child: InkWell(
                                            key: const ValueKey(
                                              'library_search_action',
                                            ),
                                            borderRadius: AppRadii.r20All,
                                            onTap: () =>
                                                context.push('/search'),
                                            child: Container(
                                              height: controlBarHeight,
                                              padding:
                                                  const EdgeInsetsDirectional
                                                      .only(
                                                start: AppSpacing.s14,
                                                end: AppSpacing.sm,
                                              ),
                                              decoration: BoxDecoration(
                                                borderRadius: AppRadii.r20All,
                                                border: Border.all(
                                                  color: p.isDark
                                                      ? Colors.white
                                                          .withValues(
                                                            alpha: 0.06,
                                                          )
                                                      : p.hairline,
                                                ),
                                              ),
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    Icons.search_rounded,
                                                    size: 19,
                                                    color: p.textSecondary,
                                                  ),
                                                  const SizedBox(
                                                    width: AppSpacing.xs,
                                                  ),
                                                  Expanded(
                                                    child: Text(
                                                      context.l10n
                                                          .searchPlaceholder,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: p.textTertiary,
                                                        fontSize: AppFontSize
                                                            .bodySmall,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Semantics(
                                      button: true,
                                      label:
                                          '${context.l10n.sortBy}: $sortLabel',
                                      child: Tooltip(
                                        message:
                                            '${context.l10n.sortBy}: $sortLabel',
                                        child: Material(
                                          color: isSortedCustom
                                              ? p.accent.withValues(alpha: 0.14)
                                              : p.surfaceContainer,
                                          borderRadius: AppRadii.r20All,
                                          clipBehavior: Clip.antiAlias,
                                          child: InkWell(
                                            key: const ValueKey(
                                              'library_sort_filter_pill',
                                            ),
                                            borderRadius: AppRadii.r20All,
                                            onTap: () => _showSortAndViewSheet(
                                              context,
                                              state,
                                              cubit,
                                            ),
                                            child: ConstrainedBox(
                                              constraints: BoxConstraints(
                                                minWidth:
                                                    AppSpacing.minTouchTarget,
                                                minHeight: controlBarHeight,
                                                maxWidth: screenWidth < 360
                                                    ? 116
                                                    : 148,
                                              ),
                                              child: Container(
                                                height: controlBarHeight,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: AppSpacing.sm,
                                                ),
                                                decoration: BoxDecoration(
                                                  borderRadius: AppRadii.r20All,
                                                  border: Border.all(
                                                    color: isSortedCustom
                                                        ? p.accent.withValues(
                                                            alpha: 0.35,
                                                          )
                                                        : p.hairline,
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      Icons.sort_rounded,
                                                      size: 17,
                                                      color: isSortedCustom
                                                          ? p.accent
                                                          : p.textPrimary,
                                                    ),
                                                    const SizedBox(
                                                      width: AppSpacing.s6,
                                                    ),
                                                    Flexible(
                                                      child: Text(
                                                        sortLabel,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          color: isSortedCustom
                                                              ? p.accent
                                                              : p.textPrimary,
                                                          fontSize:
                                                              AppFontSize.label,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(
                                                      width: AppSpacing.xxs,
                                                    ),
                                                    Icon(
                                                      activeSort.ascending
                                                          ? Icons
                                                              .arrow_upward_rounded
                                                          : Icons
                                                              .arrow_downward_rounded,
                                                      size: 14,
                                                      color: isSortedCustom
                                                          ? p.accent
                                                          : p.textSecondary,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Padding(
                              padding: EdgeInsetsDirectional.fromSTEB(
                                pagePad,
                                0,
                                pagePad,
                                AppSpacing.xxs,
                              ),
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  final isScrollable = _needsScrollableTabs(
                                    context,
                                    state,
                                    constraints.maxWidth,
                                  );
                                  return PulsrPillTabBar(
                                    tabBarKey: ValueKey(
                                      'library_tab_bar_${isScrollable}_${_activeTabs.map((t) => t.name).join('_')}',
                                    ),
                                    controller: _tabController,
                                    isScrollable: isScrollable,
                                    scrollEdgeFade: isScrollable,
                                    physics: const BouncingScrollPhysics(),
                                    tabs: _activeTabs
                                        .map((tab) => _buildTabItem(
                                            context, tab, state, p))
                                        .toList(),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
          body: Center(
            child: ConstrainedBox(
              constraints: Adaptive.contentConstraints(context),
              // Children are keyed by tab name in _buildTabView, so reordering
              // the active tabs moves elements instead of destroying their
              // state. The view itself must NOT carry an order-dependent key.
              child: TabBarView(
                controller: _tabController,
                children: _activeTabs
                    .map(
                      (tab) => _buildTabView(
                        context,
                        tab,
                        state,
                        cubit,
                        playerCubit,
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        );
      },
    );
  }

  bool _needsScrollableTabs(
    BuildContext context,
    LibraryState state,
    double availableWidth,
  ) {
    if (_activeTabs.length <= 1) return false;
    final scaler = MediaQuery.textScalerOf(context);
    final textScale = scaler.scale(1.0);
    final direction = Directionality.of(context);
    final locale = Localizations.maybeLocaleOf(context);
    final tabsSig = _activeTabs.map((t) => t.name).join(',');
    final downloadedCount = state.downloadedSongs.length;
    final favoritesCount = state.favorites.length;
    if (_tabScrollAvailWidth == availableWidth &&
        _tabScrollTextScale == textScale &&
        _tabScrollDirection == direction &&
        _tabScrollLocale == locale &&
        _tabScrollTabsSig == tabsSig &&
        _tabScrollDownloadedCount == downloadedCount &&
        _tabScrollFavoritesCount == favoritesCount) {
      return _cachedNeedsScrollableTabs;
    }

    final usableWidth = (availableWidth - 2.0).clamp(0.0, double.infinity);
    final slotWidth = usableWidth / _activeTabs.length;
    const labelStyle = TextStyle(
      fontSize: AppFontSize.label,
      fontWeight: FontWeight.w700,
    );
    const badgeStyle = TextStyle(
      fontSize: AppFontSize.caption,
      fontWeight: FontWeight.w800,
    );

    var needsScroll = false;
    for (final tab in _activeTabs) {
      final labelPainter = TextPainter(
        text: TextSpan(text: tab.title(context), style: labelStyle),
        textDirection: direction,
        maxLines: 1,
        textScaler: scaler,
      )..layout();
      var itemWidth = labelPainter.width + AppSpacing.md;
      labelPainter.dispose();

      final count = switch (tab) {
        LibraryTabItem.downloaded => downloadedCount,
        LibraryTabItem.favorites => favoritesCount,
        _ => 0,
      };
      if (count > 0) {
        final badgePainter = TextPainter(
          text: TextSpan(text: '$count', style: badgeStyle),
          textDirection: direction,
          maxLines: 1,
          textScaler: scaler,
        )..layout();
        itemWidth += badgePainter.width + AppSpacing.s6 * 3;
        badgePainter.dispose();
      }
      if (itemWidth > slotWidth) {
        needsScroll = true;
        break;
      }
    }
    _tabScrollAvailWidth = availableWidth;
    _tabScrollTextScale = textScale;
    _tabScrollDirection = direction;
    _tabScrollLocale = locale;
    _tabScrollTabsSig = tabsSig;
    _tabScrollDownloadedCount = downloadedCount;
    _tabScrollFavoritesCount = favoritesCount;
    _cachedNeedsScrollableTabs = needsScroll;
    return needsScroll;
  }

  Widget _buildTabItem(
    BuildContext context,
    LibraryTabItem tab,
    LibraryState state,
    PulsrPalette p,
  ) {
    final tabIndex = _activeTabs.indexOf(tab);
    return Tab(
      child: Semantics(
        onLongPressHint: context.l10n.libraryManageTabs,
        onLongPress: () {
          _showManageTabsSheet(context, state);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: () {
            PulsrHaptics.mediumImpact();
            _showManageTabsSheet(context, state);
          },
          child: AnimatedBuilder(
            animation: _tabController,
            builder: (context, _) {
              final isSelected = _tabController.index == tabIndex;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
                child: _buildTabItemContent(
                  context,
                  tab,
                  state,
                  p,
                  isSelected: isSelected,
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTabItemContent(
    BuildContext context,
    LibraryTabItem tab,
    LibraryState state,
    PulsrPalette p, {
    required bool isSelected,
  }) {
    final tabAccent = tab.color(p);
    final badgeBg = isSelected
        ? p.onAccent.withValues(alpha: 0.22)
        : tabAccent.withValues(alpha: 0.16);
    final badgeFg = isSelected ? p.onAccent : tabAccent;

    switch (tab) {
      case LibraryTabItem.songs:
        return Text(context.l10n.songs, maxLines: 1);
      case LibraryTabItem.downloaded:
        final count = state.downloadedSongs.length;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.l10n.downloaded, maxLines: 1),
            if (count > 0) ...[
              const SizedBox(width: AppSpacing.s6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s6,
                  vertical: AppSpacing.s2,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: AppRadii.r6All,
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: AppFontSize.caption,
                    fontWeight: FontWeight.w800,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ],
        );
      case LibraryTabItem.albums:
        return Text(context.l10n.albums, maxLines: 1);
      case LibraryTabItem.artists:
        return Text(context.l10n.artists, maxLines: 1);
      case LibraryTabItem.favorites:
        final favCount = state.favorites.length;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.l10n.favorites, maxLines: 1),
            if (favCount > 0) ...[
              const SizedBox(width: AppSpacing.s6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s6,
                  vertical: AppSpacing.s2,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: AppRadii.r6All,
                ),
                child: Text(
                  '$favCount',
                  style: TextStyle(
                    fontSize: AppFontSize.caption,
                    fontWeight: FontWeight.w800,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ],
        );
      case LibraryTabItem.folders:
        return Text(context.l10n.folders, maxLines: 1);
      case LibraryTabItem.genres:
        return Text(context.l10n.genres, maxLines: 1);
      case LibraryTabItem.years:
        return Text(context.l10n.years, maxLines: 1);
    }
  }

  Widget _buildTabView(
    BuildContext context,
    LibraryTabItem tab,
    LibraryState state,
    LibraryCubit cubit,
    PlayerCubit playerCubit,
  ) {
    final Widget tabContent = switch (tab) {
      LibraryTabItem.songs =>
        _buildSongsTab(context, state, cubit, playerCubit),
      LibraryTabItem.downloaded =>
        _buildDownloadedTab(context, state, cubit, playerCubit),
      LibraryTabItem.albums => _buildAlbumsTab(context, state),
      LibraryTabItem.artists => _buildArtistsTab(context, state),
      LibraryTabItem.favorites =>
        _buildFavoritesTab(context, state, playerCubit),
      LibraryTabItem.folders => _buildFoldersTab(context),
      LibraryTabItem.genres => _buildGenresTab(context, state),
      LibraryTabItem.years => _buildYearsTab(context, state),
    };
    return KeyedSubtree(
      key: PageStorageKey('library_tab_${tab.name}'),
      child: tabContent,
    );
  }


  @override
  Future<void> _handleRefresh(BuildContext context) async {
    final settingsCubit = context.read<SettingsCubit>();
    final libraryCubit = context.read<LibraryCubit>();
    final count = await settingsCubit.rescanLibrary();
    if (context.mounted) {
      await libraryCubit.init();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.scanResult(count)),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override

  /// Persistent, retryable failure state for the library tabs.
  ///
  /// Retry re-subscribes the Drift streams via [LibraryCubit.init] rather than
  /// running a full disk rescan: a failure is a stream/DB problem, not a
  /// missing-files problem.
  Widget _buildLibraryErrorState(
    BuildContext context,
    LibraryState state,
  ) {
    final message = state.errorMessage ?? context.l10n.somethingWentWrong;
    return PulsrEmptyState(
      icon: Icons.error_outline_rounded,
      iconColor: context.palette.error,
      title: context.l10n.somethingWentWrong,
      subtitle: message,
      primaryActionLabel: context.l10n.retry,
      primaryActionIcon: Icons.refresh_rounded,
      onPrimaryAction: () => context.read<LibraryCubit>().init(),
    );
  }

  @override
  Widget _buildEmpty(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    String? actionLabel,
    IconData? actionIcon,
    VoidCallback? onAction,
  }) {
    final p = context.palette;
    return RefreshIndicator(
      color: p.accent,
      backgroundColor: p.surfaceContainer,
      onRefresh: () => _handleRefresh(context),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight,
            ),
            child: Center(
              child: PulsrEmptyState(
                icon: icon,
                title: title,
                subtitle: subtitle,
                primaryActionLabel: actionLabel ?? context.l10n.scanStorage,
                primaryActionIcon:
                    actionIcon ?? Icons.center_focus_strong_rounded,
                onPrimaryAction: onAction ?? () => _handleRefresh(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LayoutToggleButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _LayoutToggleButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final activeBg = p.isDark
        ? Color.alphaBlend(
            p.accent.withValues(alpha: 0.16),
            p.surfaceElevated,
          )
        : p.surface;
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: context.motionMs(200),
        curve: context.motionCurve(PulsrMotion.enter),
        decoration: BoxDecoration(
          color: selected ? activeBg : AppColors.fadeStopTransparent,
          borderRadius: AppRadii.r10All,
          border: selected
              ? Border.all(
                  color: p.isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : p.hairline,
                  width: 0.8,
                )
              : null,
        ),
        child: Material(
          color: AppColors.fadeStopTransparent,
          child: InkWell(
            borderRadius: AppRadii.r10All,
            onTap: () {
              PulsrHaptics.selectionClick();
              onTap();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s10,
                vertical: AppSpacing.s6,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 15,
                    color: selected ? p.accent : p.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.s6),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: AppFontSize.caption,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected ? p.textPrimary : p.textSecondary,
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
