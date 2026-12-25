import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:pulsr/core/constants/app_colors.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';
import 'package:pulsr/core/motion/pulsr_motion.dart';
import 'package:pulsr/core/responsive/pulsr_layout_metrics.dart';

import '../../../core/config/app_config.dart';
import '../../../core/di/injection.dart';
import '../../../core/errors/error_message_resolver.dart';
import '../../../core/theme/aura_theme.dart';
import '../../../core/utils/error_logger.dart';
import '../../../core/utils/adaptive.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/widgets/cached_artwork.dart';
import '../../../core/widgets/highlighted_text.dart';
import '../../../core/widgets/pulsr_back_button.dart';
import '../../../core/widgets/pulsr_bottom_sheet.dart';
import '../../../core/widgets/pulsr_chip.dart';
import '../../../core/widgets/pulsr_empty_state.dart';
import '../../../core/widgets/pulsr_progress.dart';
import '../../../core/widgets/pulsr_refresh_indicator.dart';
import '../../../core/widgets/pulsr_scroll_edge_fade.dart';
import '../../../core/widgets/pulsr_segmented_control.dart';
import '../../../core/widgets/source_scope_switcher.dart';
import '../../../core/widgets/shimmer_skeleton.dart';
import '../../../data/db/app_database.dart';
import '../../library/cubit/library_cubit.dart';
import '../../player/cubit/player_cubit.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../sheets/add_to_playlist_sheet.dart';
import '../../sheets/song_options_sheet.dart';
import '../../ytm_search/cubit/ytm_download_cubit.dart';
import '../../ytm_search/cubit/ytm_search_cubit.dart';
import '../../ytm_search/cubit/ytm_search_state.dart';
import '../../ytm_search/presentation/widgets/ytm_download_button.dart';
import '../cubit/search_cubit.dart';
import '../cubit/search_state.dart';
import 'widgets/highlighted_song_tile.dart';

import '../../../core/utils/pulsr_haptics.dart';

export '../../../core/widgets/source_scope_switcher.dart' show SourceScope;

part 'search_online_results.dart';
part 'search_start_page.dart';
part 'search_screen_results_part.dart';

/// Canonical scope selector for [SearchScreen].
///
/// Aliases [SourceScope] (`all`, `local`, `online`) so callers can pass
/// `initialScope: SearchScope.online` directly without enum conversion.
typedef SearchScope = SourceScope;

const List<String> _onlineTags = [
  'Top Hits',
  'Trending',
  'Lo-Fi Beats',
  'Pop',
  'Hip-Hop',
  'Rock Classics',
  'Chillout',
  'Electronic',
];

/// Unified search screen covering Local, Online (YouTube Music), and All scopes.
///
/// ### Route & Constructor Contract (Wave 3 `HomeScreen` & deep links)
/// - **Shell route**: `/search` accepts optional query parameters:
///   - `q`: prefilled search query string.
///   - `scope`: `all`, `local`, or `online` (parsed via [parseScopeParam]).
///   - `autofocus`: `true` or `1` to focus the search input on arrival.
///   - Use [SearchScreen.routeLocation] to construct deep links safely, e.g.:
///     `context.go(SearchScreen.routeLocation(scope: SearchScope.online, autofocus: true))`
/// - **Legacy route**: `/ytm-search` renders `YtmSearchScreen`, a thin wrapper
///   around `SearchScreen(initialScope: SearchScope.online, autofocus: true, showBackButton: true)`
///   so existing pushed navigation keeps a back button with zero broken deep links.
///
/// Everything that talks to [YtmSearchCubit] lives in [_SearchView], which sits
/// *below* the optional online [MultiBlocProvider].
class SearchScreen extends StatelessWidget {
  final String? initialQuery;
  final SearchScope? initialScope;
  final bool autofocus;
  final bool showBackButton;

  /// Optional override for whether online (YouTube Music) search is enabled.
  /// Defaults to [AppConfig.ytmEnabled].
  final bool? enableOnlineOverride;

  const SearchScreen({
    super.key,
    this.initialQuery,
    this.initialScope,
    this.autofocus = false,
    this.showBackButton = false,
    this.enableOnlineOverride,
  });

  /// Canonical GoRouter location builder for `/search` deep links.
  static String routeLocation({
    String? query,
    SearchScope? scope,
    bool autofocus = false,
  }) {
    final params = <String, String>{};
    final trimmedQuery = query?.trim();
    if (trimmedQuery != null && trimmedQuery.isNotEmpty) {
      params['q'] = trimmedQuery;
    }
    if (scope != null) {
      params['scope'] = scope.name;
    }
    if (autofocus) {
      params['autofocus'] = 'true';
    }
    return Uri(
      path: '/search',
      queryParameters: params.isEmpty ? null : params,
    ).toString();
  }

  /// Parses a `?scope=` route parameter (`all`, `local`, `online`).
  static SearchScope? parseScopeParam(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) return null;
    for (final scope in SearchScope.values) {
      if (scope.name == normalized) return scope;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final allowOnline = enableOnlineOverride ?? AppConfig.ytmEnabled;
    final view = _SearchView(
      initialQuery: initialQuery,
      initialScope: initialScope,
      autofocus: autofocus,
      showBackButton: showBackButton,
      allowOnline: allowOnline,
    );
    if (!allowOnline) return view;

    final hasYtmSearch = context.read<YtmSearchCubit?>() != null;
    final hasYtmDownload = context.read<YtmDownloadCubit?>() != null;
    final providers = <BlocProvider>[
      if (!hasYtmSearch && getIt.isRegistered<YtmSearchCubit>())
        BlocProvider<YtmSearchCubit>(create: (_) => getIt<YtmSearchCubit>()),
      if (!hasYtmDownload && getIt.isRegistered<YtmDownloadCubit>())
        BlocProvider<YtmDownloadCubit>.value(value: getIt<YtmDownloadCubit>()),
    ];
    if (providers.isEmpty) return view;

    return MultiBlocProvider(
      providers: providers,
      child: view,
    );
  }
}

class _SearchView extends StatefulWidget {
  final String? initialQuery;
  final SearchScope? initialScope;
  final bool autofocus;
  final bool showBackButton;
  final bool allowOnline;

  const _SearchView({
    this.initialQuery,
    this.initialScope,
    this.autofocus = false,
    this.showBackButton = false,
    required this.allowOnline,
  });

  @override
  State<_SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<_SearchView> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();

  /// Current scope: All / Local / Online.
  late SourceScope _scope;
  int get _tab => _scope.index;
  set _tab(int value) => _scope = SourceScope.values[value.clamp(0, 2)];

  /// Mirrors the text field so Online-tab typing triggers immediate UI updates.
  String _text = '';
  bool _hasFocus = false;

  List<String> _suggestions = const [];
  bool _showSuggestions = false;
  Timer? _suggestTimer;
  StreamSubscription? _settingsSub;
  String? _lastAppliedQueryParam;
  String? _lastAppliedRouteUri;
  bool _scopeExplicitlySet = false;

  @override
  void initState() {
    super.initState();
    _scope = widget.initialScope ?? SourceScope.all;
    _scopeExplicitlySet = widget.initialScope != null;
    _focus.addListener(_onFocusChanged);

    final initial = widget.initialQuery;
    if (initial != null && initial.trim().isNotEmpty) {
      _lastAppliedQueryParam = initial;
      _prefill(initial);
    }

    _settingsSub = context.read<SettingsCubit?>()?.stream.listen((settings) {
      if (settings.offlineOnlyMode && _tab == 2 && mounted) {
        setState(() => _tab = 0);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final hasLocal = context.read<SearchCubit?>() != null;
    if (!widget.allowOnline && _tab != 1) {
      _tab = 1;
    } else if (!hasLocal && widget.allowOnline && _tab != 2) {
      _tab = 2;
    }

    Uri? uri;
    try {
      uri = GoRouterState.of(context).uri;
    } catch (_) {
      uri = null;
    }
    if (uri == null) return;

    final uriString = uri.toString();
    final routeChanged = uriString != _lastAppliedRouteUri;
    if (routeChanged) {
      _lastAppliedRouteUri = uriString;

      final requestedScope =
          SearchScreen.parseScopeParam(uri.queryParameters['scope']);
      if (requestedScope != null) {
        _scopeExplicitlySet = true;
        if (requestedScope == SearchScope.online && !widget.allowOnline) {
          _scope = SearchScope.local;
        } else if (requestedScope != SearchScope.online && !hasLocal) {
          _scope = SearchScope.online;
        } else {
          _scope = requestedScope;
        }
      }

      final rawAutofocus =
          uri.queryParameters['autofocus']?.trim().toLowerCase();
      if (rawAutofocus == 'true' || rawAutofocus == '1') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _focus.requestFocus();
        });
      }
    }

    final q = uri.queryParameters['q'];
    if (q != null && q.trim().isNotEmpty && q != _lastAppliedQueryParam) {
      _lastAppliedQueryParam = q;
      _prefill(q);
    }
  }

  @override
  void dispose() {
    _settingsSub?.cancel();
    _suggestTimer?.cancel();
    _focus.removeListener(_onFocusChanged);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  // ── Provider helpers ────────────────────────────────────────────────
  bool _hasLocalSearch() => context.read<SearchCubit?>() != null;

  bool _isOnlineAvailable({bool listen = true}) {
    if (!widget.allowOnline) return false;
    final hasYtm = context.read<YtmSearchCubit?>() != null;
    if (!hasYtm) return false;
    final offlineOnlyMode = listen
        ? context.select<SettingsCubit?, bool>(
            (c) => c?.state.offlineOnlyMode ?? false,
          )
        : (context.read<SettingsCubit?>()?.state.offlineOnlyMode ?? false);
    return !offlineOnlyMode;
  }

  int _effectiveTab({bool listen = true}) {
    final online = _isOnlineAvailable(listen: listen);
    final local = _hasLocalSearch();
    if (!online) return 1;
    if (!local) return 2;
    return _tab;
  }

  // ── Query handling ──────────────────────────────────────────────────
  void _prefill(String q) {
    _controller.value = TextEditingValue(
      text: q,
      selection: TextSelection.collapsed(offset: q.length),
    );
    _text = q;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _dispatchQuery(q, immediate: true);
    });
  }

  void _dispatchQuery(String value, {bool immediate = false}) {
    final online = _isOnlineAvailable(listen: false);
    final tab = _effectiveTab(listen: false);

    if (tab == 0 || tab == 1) {
      context.read<SearchCubit?>()?.onQueryChanged(value, immediate: immediate);
    }
    if ((tab == 0 || tab == 2) && online) {
      if (value.isEmpty) {
        context.read<YtmSearchCubit?>()?.clearQuery();
      } else {
        context.read<YtmSearchCubit?>()?.onQueryChanged(value);
      }
    }

    if (!immediate && (tab == 0 || tab == 1) && _hasLocalSearch()) {
      _scheduleSuggestions(value);
    } else {
      _hideSuggestions();
    }
  }

  void _onChanged(String value) {
    setState(() => _text = value);
    _dispatchQuery(value);
  }

  void _onSubmitted(String value) {
    _focus.unfocus();
    _hideSuggestions();
    if (value.trim().isEmpty) return;
    _dispatchQuery(value, immediate: true);
    final tab = _effectiveTab(listen: false);
    if (tab != 2) {
      context.read<SearchCubit?>()?.commitQuery(value);
    } else {
      context.read<YtmSearchCubit?>()?.commitQuery(value);
    }
  }

  void _scheduleSuggestions(String value) {
    _suggestTimer?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      _hideSuggestions();
      return;
    }
    final localCubit = context.read<SearchCubit?>();
    if (localCubit == null) return;
    _suggestTimer = Timer(const Duration(milliseconds: 180), () async {
      if (!mounted) return;
      final results = await localCubit.suggestionsFor(trimmed);
      if (!mounted || _controller.text.trim() != trimmed) return;
      setState(() {
        _suggestions = results;
        _showSuggestions = _focus.hasFocus && results.isNotEmpty;
      });
    });
  }

  void _hideSuggestions() {
    _suggestTimer?.cancel();
    if (_showSuggestions || _suggestions.isNotEmpty) {
      setState(() {
        _showSuggestions = false;
        _suggestions = const [];
      });
    }
  }

  void _onFocusChanged() {
    final focused = _focus.hasFocus;
    if (_hasFocus != focused || (!focused && _showSuggestions)) {
      setState(() {
        _hasFocus = focused;
        if (!focused) _showSuggestions = false;
      });
    }
  }

  /// Populates the search box with [term] without unfocusing so the user can
  /// keep refining their query.
  void _fillQueryOnly(String term) {
    PulsrHaptics.selectionClick();
    final next = '$term ';
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    setState(() => _text = next);
    _focus.requestFocus();
    _dispatchQuery(next);
  }

  /// Runs [term] immediately. [commit] stores it in recent searches.
  void _applySearch(String term, {bool commit = true}) {
    PulsrHaptics.selectionClick();
    _controller.value = TextEditingValue(
      text: term,
      selection: TextSelection.collapsed(offset: term.length),
    );
    setState(() => _text = term);
    _hideSuggestions();
    _focus.unfocus();
    _dispatchQuery(term, immediate: true);
    if (commit) {
      if (_effectiveTab(listen: false) != 2) {
        context.read<SearchCubit?>()?.commitQuery(term);
      } else {
        context.read<YtmSearchCubit?>()?.commitQuery(term);
      }
    }
  }

  void _applySavedSearch(String entry) {
    PulsrHaptics.selectionClick();
    final d = SearchCubit.decodeSavedSearch(entry);
    _controller.value = TextEditingValue(
      text: d.query,
      selection: TextSelection.collapsed(offset: d.query.length),
    );
    setState(() => _text = d.query);
    _hideSuggestions();
    _focus.unfocus();
    context.read<SearchCubit?>()?.applySavedSearch(d.query, d.filter);
    if (_effectiveTab(listen: false) == 0) {
      context.read<YtmSearchCubit?>()?.onQueryChanged(d.query);
    }
  }

  void _clear() {
    PulsrHaptics.lightImpact();
    _controller.clear();
    _lastAppliedQueryParam = null;
    _hideSuggestions();
    setState(() => _text = '');
    context.read<SearchCubit?>()?.clearQuery();
    if (_isOnlineAvailable(listen: false)) {
      context.read<YtmSearchCubit?>()?.clearQuery();
    }
    _focus.requestFocus();
  }

  void _onTabChanged(int index) {
    if (_tab == index) return;
    PulsrHaptics.selectionClick();
    setState(() => _tab = index);
    _hideSuggestions();
    if (_text.trim().isNotEmpty) _dispatchQuery(_text, immediate: true);
  }

  void _openArtist(String name) {
    try {
      final cubitArtists = context.read<SearchCubit?>()?.artistResults.value;
      final cubitMatch = cubitArtists
          ?.where((a) => a.name.toLowerCase() == name.toLowerCase())
          .firstOrNull;
      if (cubitMatch != null) {
        context.push('/artist?id=${cubitMatch.id}', extra: cubitMatch);
        return;
      }
    } catch (e, st) {
      ErrorLogger.log('Direct artist search navigation lookup failed',
          error: e, stackTrace: st, category: 'SearchScreen');
    }
    try {
      final lib = context.read<LibraryCubit>().state.artists;
      final match = lib.cast<dynamic>().firstWhere(
          (a) => (a?.name as String?)?.toLowerCase() == name.toLowerCase(),
          orElse: () => null);
      if (match != null) {
        context.push('/artist?id=${match.id}', extra: match);
        return;
      }
    } catch (_) {
      // Fallback to search query when LibraryCubit or GoRouter is unavailable.
    }
    context.read<SearchCubit?>()?.applySavedSearch(name, 'Artists');
    _controller.value = TextEditingValue(
      text: name,
      selection: TextSelection.collapsed(offset: name.length),
    );
    setState(() => _text = name);
  }

  void _openAlbum(String name) {
    try {
      final cubitAlbums = context.read<SearchCubit?>()?.albumResults.value;
      final cubitMatch = cubitAlbums
          ?.where((a) => a.title.toLowerCase() == name.toLowerCase())
          .firstOrNull;
      if (cubitMatch != null) {
        context.push('/album?id=${cubitMatch.id}', extra: cubitMatch);
        return;
      }
    } catch (e, st) {
      ErrorLogger.log('Direct album search navigation lookup failed',
          error: e, stackTrace: st, category: 'SearchScreen');
    }
    try {
      final lib = context.read<LibraryCubit>().state.albums;
      final match = lib.cast<dynamic>().firstWhere(
          (a) => (a?.title as String?)?.toLowerCase() == name.toLowerCase(),
          orElse: () => null);
      if (match != null) {
        context.push('/album?id=${match.id}', extra: match);
        return;
      }
    } catch (_) {
      // Fallback to search query when LibraryCubit or GoRouter is unavailable.
    }
    context.read<SearchCubit?>()?.applySavedSearch(name, 'Albums');
    _controller.value = TextEditingValue(
      text: name,
      selection: TextSelection.collapsed(offset: name.length),
    );
    setState(() => _text = name);
  }

  // ── Build ───────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final showOnline = _isOnlineAvailable();
    final hasLocal = _hasLocalSearch();
    final tab = _effectiveTab();
    final pad = Adaptive.pagePadding(context);
    final compactHeader = _hasFocus || _text.trim().isNotEmpty;
    final shouldAnimate = PulsrMotion.shouldAnimate(context);

    return Scaffold(
      appBar: widget.showBackButton
          ? AppBar(
              backgroundColor: p.bg,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              leading: const PulsrBackButton(),
              title: Semantics(
                header: true,
                child: Text(
                  tab == 2
                      ? context.l10n.browseYouTubeMusic
                      : context.l10n.search,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: AppFontSize.titleLarge,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            )
          : null,
      body: SafeArea(
        top: !widget.showBackButton,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: Adaptive.contentConstraints(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!widget.showBackButton) ...[
                  if (!shouldAnimate || !context.motionEnabled)
                    (compactHeader
                        ? const SizedBox(height: AppSpacing.xs)
                        : _buildEditorialHeader(context, p, pad))
                  else
                    AnimatedSize(
                      duration: context.motion(PulsrMotion.state),
                      curve: context.motionCurve(PulsrMotion.enter),
                      alignment: Alignment.topCenter,
                      child: compactHeader
                          ? const SizedBox(height: AppSpacing.xs)
                          : _buildEditorialHeader(context, p, pad),
                    ),
                ],
                const SizedBox(height: AppSpacing.xs),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: pad),
                  child: _buildSearchField(context, p, tab),
                ),
                _buildProgressBar(p, tab),
                if (showOnline && hasLocal) ...[
                  const SizedBox(height: AppSpacing.xs),
                  if (_scopeExplicitlySet)
                    PulsrSegmentedControl(
                      margin: EdgeInsets.symmetric(horizontal: pad),
                      selectedIndex: _scope.index,
                      onChanged: _onTabChanged,
                      segments: [
                        PulsrSegment(
                          label: context.l10n.all,
                          icon: Icons.dashboard_rounded,
                        ),
                        PulsrSegment(
                          label: context.l10n.local,
                          icon: Icons.folder_rounded,
                        ),
                        PulsrSegment(
                          label: context.l10n.online,
                          icon: Icons.cloud_rounded,
                        ),
                      ],
                    )
                  else
                    SourceScopeSwitcher(
                      persistKey: 'search',
                      includeAll: true,
                      margin: EdgeInsets.symmetric(horizontal: pad),
                      selectedScope: _scope,
                      onChanged: (next) => _onTabChanged(next.index),
                    ),
                ],
                if (tab != 2 && hasLocal) _buildFilterBar(p, pad),
                Expanded(child: _buildBody(context, p, showOnline, tab)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEditorialHeader(
    BuildContext context,
    PulsrPalette p,
    double pad,
  ) {
    return Semantics(
      header: true,
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          pad,
          AppSpacing.md,
          pad,
          AppSpacing.xs,
        ),
        child: Text(
          context.l10n.search,
          style: TextStyle(
            color: p.textPrimary,
            fontSize: AppFontSize.titleXL,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            height: 1.1,
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField(BuildContext context, PulsrPalette p, int tab) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: AppRadii.r16All,
          borderSide: BorderSide(color: c, width: w),
        );
    final restingBorderColor = p.isHighContrast
        ? p.borderStrong
        : (p.isDark ? Colors.white.withValues(alpha: 0.07) : p.hairline);
    final focusedBorderColor = p.isHighContrast
        ? p.accent
        : p.accent.withValues(alpha: 0.65);

    final hint = tab == 2
        ? context.l10n.searchOnline
        : tab == 1
            ? context.l10n.searchPlaceholder
            : context.l10n.searchLocalOnlineHint;
    final focusGlowDuration = PulsrMotion.shouldAnimate(context)
        ? context.motion(PulsrMotion.state)
        : Duration.zero;

    return Semantics(
      textField: true,
      label: hint,
      child: AnimatedContainer(
        duration: focusGlowDuration,
        decoration: BoxDecoration(
          borderRadius: AppRadii.r16All,
          boxShadow: _hasFocus
              ? [
                  BoxShadow(
                    color: p.accent.withValues(alpha: 0.12),
                    blurRadius: 14,
                    spreadRadius: 1,
                  ),
                ]
              : const [],
        ),
        child: TextField(
          controller: _controller,
          focusNode: _focus,
          autofocus: widget.autofocus,
          textInputAction: TextInputAction.search,
          autocorrect: false,
          style: TextStyle(
            color: p.textPrimary,
            fontSize: AppFontSize.body,
            fontWeight: FontWeight.w600,
          ),
          onChanged: _onChanged,
          onSubmitted: _onSubmitted,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              color: p.textTertiary,
              fontSize: AppFontSize.body,
              fontWeight: FontWeight.w500,
            ),
            filled: true,
            fillColor: p.surfaceContainer,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            border: border(restingBorderColor),
            enabledBorder: border(restingBorderColor),
            focusedBorder: border(focusedBorderColor, 1.25),
            prefixIcon: Icon(
              Icons.search_rounded,
              color: _hasFocus ? p.accent : p.textTertiary,
            ),
            suffixIcon: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _controller,
              builder: (context, val, _) {
                if (val.text.isEmpty) {
                  return const SizedBox.shrink();
                }
                return IconButton(
                  key: const ValueKey('clear_btn'),
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  icon: Icon(Icons.cancel_rounded, color: p.textSecondary),
                  tooltip: context.l10n.clear,
                  onPressed: _clear,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgressBar(PulsrPalette p, int tab) {
    if (tab == 2) {
      final ytmCubit = context.read<YtmSearchCubit?>();
      if (ytmCubit == null) {
        return const Padding(
          padding: EdgeInsets.only(top: AppSpacing.xxs),
          child: SizedBox(height: 2),
        );
      }
      return BlocBuilder<YtmSearchCubit, YtmSearchState>(
        buildWhen: (a, b) => a.isLoading != b.isLoading || a.query != b.query,
        builder: (context, state) {
          final active = (state.isLoading || ytmCubit.isDebouncing) &&
              (state.query.trim().isNotEmpty || _text.trim().isNotEmpty);
          return Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: SizedBox(
              height: 2,
              child: active
                  ? Semantics(
                      liveRegion: true,
                      label: context.l10n.search,
                      child: PulsrProgressBar.indeterminate(
                        height: 2,
                        color: p.accent,
                        backgroundColor: Colors.transparent,
                      ),
                    )
                  : null,
            ),
          );
        },
      );
    }

    final localCubit = context.read<SearchCubit?>();
    if (localCubit == null) {
      return const Padding(
        padding: EdgeInsets.only(top: AppSpacing.xxs),
        child: SizedBox(height: 2),
      );
    }

    return BlocBuilder<SearchCubit, SearchState>(
      buildWhen: (a, b) => a.isLoading != b.isLoading,
      builder: (context, state) {
        final active = tab != 2 && state.isLoading && _text.trim().isNotEmpty;
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xxs),
          child: SizedBox(
            height: 2,
            child: active
                ? Semantics(
                    liveRegion: true,
                    label: context.l10n.search,
                    child: PulsrProgressBar.indeterminate(
                      height: 2,
                      color: p.accent,
                      backgroundColor: Colors.transparent,
                    ),
                  )
                : null,
          ),
        );
      },
    );
  }

  Widget _buildFilterBar(PulsrPalette p, double pad) {
    return BlocBuilder<SearchCubit, SearchState>(
      buildWhen: (a, b) =>
          a.selectedFilter != b.selectedFilter || a.query != b.query,
      builder: (context, state) {
        final cubit = context.read<SearchCubit>();
        return SizedBox(
          height: AppSpacing.minTouchTarget + (AppSpacing.xs * 2),
          child: PulsrScrollEdgeFade(
            fadeColor: p.bg,
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: pad,
                vertical: AppSpacing.xs,
              ),
              children: [
                for (final filter in SearchCubit.filterOptions)
                  Padding(
                    padding:
                        const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                    child: _buildChip(context, state, filter, p),
                  ),
                if (state.query.trim().isNotEmpty)
                  ValueListenableBuilder<List<String>>(
                    valueListenable: cubit.savedSearches,
                    builder: (context, _, __) {
                      final saved =
                          cubit.isSaved(state.query, state.selectedFilter);
                      return PulsrChip(
                        icon: saved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_add_outlined,
                        label: context.l10n.saveSearch,
                        variant: PulsrChipVariant.action,
                        onTap: () {
                          PulsrHaptics.selectionClick();
                          if (saved) {
                            cubit.removeSavedSearch(
                              SearchCubit.encodeSavedSearch(
                                state.query.trim(),
                                state.selectedFilter,
                              ),
                            );
                          } else {
                            cubit.saveCurrentSearch();
                          }
                        },
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildChip(
      BuildContext context, SearchState state, String filter, PulsrPalette p) {
    final selected = state.selectedFilter == filter;
    return PulsrChip(
      label: _filterLabel(context, filter),
      selected: selected,
      variant: PulsrChipVariant.filter,
      onTap: () {
        PulsrHaptics.selectionClick();
        context.read<SearchCubit>().setFilter(filter);
      },
    );
  }

  String _filterLabel(BuildContext context, String filter) =>
      _localizedFilterLabel(context, filter);

  Widget _buildBody(
      BuildContext context, PulsrPalette p, bool showOnline, int tab) {
    final text = _text.trim();
    final hasLocal = _hasLocalSearch();
    final Widget content;

    if (showOnline && tab == 2) {
      content = BlocBuilder<YtmSearchCubit, YtmSearchState>(
        builder: (context, ytmState) {
          final ytm = context.read<YtmSearchCubit>();
          final hasActiveOnline = text.isNotEmpty ||
              ytmState.query.trim().isNotEmpty ||
              ytmState.isLoading ||
              ytm.isDebouncing ||
              ytmState.results.isNotEmpty ||
              ytmState.errorMessage != null ||
              ytmState.hasSearched;
          if (hasActiveOnline) {
            return _OnlineResults(
              onSelectTag: (t) => _applySearch(t, commit: false),
            );
          }
          return ValueListenableBuilder<List<String>>(
            valueListenable: ytm.historyNotifier,
            builder: (context, onlineHistory, _) {
              if (onlineHistory.isEmpty) {
                return _OnlineResults(
                  onSelectTag: (t) => _applySearch(t, commit: false),
                );
              }
              return _StartPage(
                history: const [],
                showOnline: showOnline,
                tab: tab,
                onRecent: _applySearch,
                onFillQuery: _fillQueryOnly,
                onTag: (t) => _applySearch(t, commit: false),
                onSaved: _applySavedSearch,
              );
            },
          );
        },
      );
    } else if (text.isEmpty) {
      content = hasLocal
          ? BlocBuilder<SearchCubit, SearchState>(
              buildWhen: (a, b) => a.history != b.history,
              builder: (context, state) => _StartPage(
                history: state.history,
                showOnline: showOnline,
                tab: tab,
                onRecent: _applySearch,
                onFillQuery: _fillQueryOnly,
                onTag: (t) => _applySearch(t, commit: false),
                onSaved: _applySavedSearch,
              ),
            )
          : _StartPage(
              history: const [],
              showOnline: showOnline,
              tab: tab,
              onRecent: _applySearch,
              onFillQuery: _fillQueryOnly,
              onTag: (t) => _applySearch(t, commit: false),
              onSaved: _applySavedSearch,
            );
    } else if (showOnline && tab == 0 && hasLocal) {
      content = _UnifiedSearchResults(
        query: text,
        onClear: _clear,
        onCommit: () => context.read<SearchCubit?>()?.commitQuery(text),
        onOpenArtist: _openArtist,
        onOpenAlbum: _openAlbum,
      );
    } else {
      content = BlocBuilder<SearchCubit, SearchState>(
        builder: (context, state) => _LocalResults(
          state: state,
          onClear: _clear,
          onOpenArtist: _openArtist,
          onOpenAlbum: _openAlbum,
        ),
      );
    }

    final showCard =
        _showSuggestions && _suggestions.isNotEmpty && text.isNotEmpty;
    return Stack(
      children: [
        Positioned.fill(child: content),
        if (showCard)
          PositionedDirectional(
            top: AppSpacing.xxs,
            start: Adaptive.pagePadding(context),
            end: Adaptive.pagePadding(context),
            child: _SuggestionsCard(
              query: text,
              suggestions: _suggestions,
              onSelect: (s) => _applySearch(s),
              onFill: _fillQueryOnly,
            ),
          ),
      ],
    );
  }
}

// ==================== SHARED SECTION WIDGETS ====================
Widget _buildSectionHeader({
  required BuildContext context,
  required IconData icon,
  required String title,
  required int count,
  required bool isLoading,
  required PulsrPalette p,
}) {
  return Semantics(
    header: true,
    label: '$title ($count)',
    child: Padding(
      padding: EdgeInsets.symmetric(
        horizontal: Adaptive.pagePadding(context),
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: p.accent.withValues(alpha: 0.14),
                borderRadius: AppRadii.circular(8),
              ),
              child: Icon(icon, size: 16, color: p.accent),
            ),
          ),
          const SizedBox(width: AppSpacing.s8),
          Text(
            title,
            style: TextStyle(
              fontSize: AppFontSize.bodyLarge,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const Spacer(),
          if (isLoading)
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(p.accent),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s8,
                vertical: AppSpacing.s2,
              ),
              decoration: BoxDecoration(
                color: p.surfaceContainer,
                borderRadius: AppRadii.r12All,
                border: Border.all(color: p.hairline),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: AppFontSize.caption,
                  fontWeight: FontWeight.w700,
                  color: p.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

Widget _buildEmptySectionCard({
  required BuildContext context,
  required IconData icon,
  required String message,
  required PulsrPalette p,
}) {
  return Semantics(
    liveRegion: true,
    child: Container(
      margin: EdgeInsets.symmetric(
        horizontal: Adaptive.pagePadding(context),
        vertical: AppSpacing.xs,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: p.surfaceContainer.withValues(alpha: 0.5),
        borderRadius: AppRadii.r12All,
        border: Border.all(color: p.hairline),
      ),
      child: Row(
        children: [
          ExcludeSemantics(child: Icon(icon, size: 20, color: p.textTertiary)),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: AppFontSize.caption,
                color: p.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _buildErrorSectionCard({
  required BuildContext context,
  required String errorMessage,
  required VoidCallback onRetry,
  required PulsrPalette p,
}) {
  return Semantics(
    liveRegion: true,
    child: Container(
      margin: EdgeInsets.symmetric(
        horizontal: Adaptive.pagePadding(context),
        vertical: AppSpacing.xs,
      ),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: p.surfaceContainer.withValues(alpha: 0.5),
        borderRadius: AppRadii.r12All,
        border: Border.all(color: p.hairline),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(Icons.cloud_off_rounded, size: 20, color: p.accent),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              errorMessage,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppFontSize.caption,
                color: p.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(
                AppSpacing.minTouchTarget,
                AppSpacing.minTouchTarget,
              ),
            ),
            onPressed: onRetry,
            child: Text(
              context.l10n.tryAgain,
              style: TextStyle(
                color: p.accent,
                fontSize: AppFontSize.caption,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _buildRecentSectionHeader({
  required BuildContext context,
  required IconData icon,
  required String title,
  required VoidCallback onClear,
  required PulsrPalette p,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Semantics(
            header: true,
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Icon(
                    icon,
                    size: 16,
                    color: p.accent.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(width: AppSpacing.s6),
                Flexible(
                  child: Text(
                    _formatSectionTitle(title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppFontSize.bodyLarge,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: p.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(
            minimumSize: const Size(
              AppSpacing.minTouchTarget,
              AppSpacing.minTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
          onPressed: onClear,
          child: Text(
            context.l10n.clear,
            style: TextStyle(
              fontSize: AppFontSize.label,
              fontWeight: FontWeight.w600,
              color: p.textSecondary,
            ),
          ),
        ),
      ],
    ),
  );
}

String _formatSectionTitle(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return raw;
  final isAllCapsAscii =
      RegExp(r'^[A-Z0-9\s\-&/]+$').hasMatch(trimmed) &&
          RegExp(r'[A-Z]').hasMatch(trimmed);
  if (!isAllCapsAscii) return trimmed;
  return trimmed
      .split(RegExp(r'\s+'))
      .map((w) =>
          w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
      .join(' ');
}

String _localizedFilterLabel(BuildContext context, String filter) {
  switch (filter) {
    case 'All':
      return context.l10n.all;
    case 'Songs':
      return context.l10n.songs;
    case 'Artists':
      return context.l10n.artists;
    case 'Albums':
      return context.l10n.albums;
    case 'FLAC':
      return context.l10n.browseFlac;
    case 'Lossless':
      return context.l10n.browseLossless;
    default:
      return filter;
  }
}

String _localizedTag(BuildContext context, String tag) {
  switch (tag) {
    case 'Rock':
      return context.l10n.browseRock;
    case 'Pop':
      return context.l10n.browsePop;
    case 'Hip-Hop':
      return context.l10n.browseHipHop;
    case 'Acoustic':
      return context.l10n.browseAcoustic;
    case 'FLAC':
      return context.l10n.browseFlac;
    case 'Lossless':
      return context.l10n.browseLossless;
    case 'Jazz':
      return context.l10n.browseJazz;
    case 'Electronic':
      return context.l10n.browseElectronic;
    case 'Top Hits':
      return context.l10n.browseTopHits;
    case 'Trending':
      return context.l10n.browseTrending;
    case 'Lo-Fi Beats':
      return context.l10n.browseLofiBeats;
    case 'Rock Classics':
      return context.l10n.browseRockClassics;
    case 'Chillout':
      return context.l10n.browseChillout;
    default:
      return tag;
  }
}
