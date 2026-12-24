import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/bloc/base_cubit.dart';
import '../../../core/errors/app_error.dart';
import '../../../core/errors/ytm_error_classifier.dart';
import '../../../core/services/file_intent_handler.dart';
import '../../../core/services/ytm_search_cache.dart';
import '../../../core/services/ytm_service.dart';
import '../../../core/utils/error_logger.dart';
import '../../../core/utils/ytm_rate_limiter.dart';
import '../../../core/utils/l10n_holder.dart';
import '../../../domain/models/ytm_track.dart';
import 'ytm_search_state.dart';

// FIX-A01: Migrate to PulsrCubit
@injectable
class YtmSearchCubit extends PulsrCubit<YtmSearchState> {
  final YtmService _service;
  final YtmSearchCache _cache;
  Timer? _debounceTimer;

  /// True while [state.results] came from [YtmSearchCache] instead of the
  /// network. The screen shows a neutral "saved results" strip; the results
  /// themselves stay fully playable/downloadable.
  bool _showingCachedResults = false;
  bool get showingCachedResults => _showingCachedResults;

  int _generation = 0;
  // Single-flight poToken refresh shared across concurrent bot-blocked queries
  Future<bool>? _poTokenRefreshFuture;

  /// Page size for load-more. The native extractor caps a single search at 200
  /// (YtmExtractorPlugin.MAX_SEARCH_LIMIT); each load-more raises the limit by
  /// one page and de-dupes the appended tracks by videoId.
  static const int _searchPageSize = 30;
  static const int _maxSearchLimit = 200;
  int _nextLimit = _searchPageSize;
  bool _hasMore = false;

  /// True while a query change is waiting out the debounce. The UI keeps the
  /// skeleton (or the previous results) up instead of flashing "no results".
  bool get isDebouncing => _debounceTimer?.isActive ?? false;

  /// True when more results may exist beyond the emitted page.
  bool get hasMore => _hasMore;

  /// Wake-up callbacks for [retryAfterCooldown]'s cooldown wait. Bumping the
  /// generation wakes them too, so a new query aborts the wait immediately
  /// instead of sleeping until the cooldown ends.
  final List<void Function()> _wakeCooldownWaiters = [];

  int _bumpGeneration() {
    _generation++;
    for (final wake in List<void Function()>.of(_wakeCooldownWaiters)) {
      wake();
    }
    return _generation;
  }

  void _resetPaging() {
    _hasMore = false;
    _nextLimit = _searchPageSize;
  }

  final ValueNotifier<List<String>> historyNotifier =
      ValueNotifier<List<String>>(const []);
  bool _historyDisposed = false;

  void _updateHistoryNotifier(List<String> list) {
    if (_historyDisposed || isClosed) return;
    historyNotifier.value = List.unmodifiable(list.take(10));
  }

  YtmSearchCubit({required YtmService service, YtmSearchCache? cache})
      : _service = service,
        _cache = cache ?? YtmSearchCache(),
        super(const YtmSearchState()) {
    _loadHistory();
  }

  static const _historyKey = 'ytm_search_history';
  static const _maxHistory = 20;

  /// Leading search results whose stream URLs are warmed speculatively.
  static const int _warmTopN = 3;

  /// Gap between successive speculative warms, so a cold query never stacks
  /// several full multi-engine chains on the native thread pool at once.
  static const Duration _warmStagger = Duration(milliseconds: 400);

  void _loadHistory() {
    unawaited(getSearchHistory().then((list) {
      _updateHistoryNotifier(list);
    }).catchError((_) {}));
  }

  Future<List<String>> getSearchHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_historyKey) ?? [];
    } catch (e, st) {
      // FIX-A05: Log failure to read history
      ErrorLogger.log('Failed to read search history',
          error: e, stackTrace: st, category: 'YtmSearchCubit');
      return [];
    }
  }

  Future<void> _historyQueue = Future<void>.value();

  Future<void> _enqueueHistoryWrite(Future<void> Function() op) {
    final next = _historyQueue.then((_) => op(), onError: (_) => op());
    _historyQueue = next.catchError((_) {});
    return next;
  }

  /// Persists [query] (or [state.query]) to search history.
  /// BUG FIX: history used to be written on every debounced keystroke,
  /// polluting recent searches with typing fragments. Now saved explicitly
  /// on submission or result selection.
  Future<void> commitQuery([String? query]) async {
    final q = (query ?? state.query).trim();
    if (q.length < 2) return;
    await _saveToHistory(q);
  }

  Future<void> _saveToHistory(String query) {
    final q = query.trim();
    if (q.isEmpty || q.length < 2) return Future<void>.value();
    return _enqueueHistoryWrite(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final list = prefs.getStringList(_historyKey) ?? [];
        list.removeWhere((item) => item.toLowerCase() == q.toLowerCase());
        list.insert(0, q);
        if (list.length > _maxHistory) {
          list.removeRange(_maxHistory, list.length);
        }
        await prefs.setStringList(_historyKey, list);
        _updateHistoryNotifier(list);
      } catch (e, st) {
        // FIX-A05: Log failure to save history
        ErrorLogger.log('Failed to save query to search history',
            error: e, stackTrace: st, category: 'YtmSearchCubit');
      }
    });
  }

  Future<void> removeHistoryQuery(String query) {
    final q = query.trim().toLowerCase();
    return _enqueueHistoryWrite(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final list = prefs.getStringList(_historyKey) ?? [];
        list.removeWhere((e) => e.toLowerCase() == q);
        await prefs.setStringList(_historyKey, list);
        _updateHistoryNotifier(list);
      } catch (e, st) {
        ErrorLogger.log('Failed to remove query from search history',
            error: e, stackTrace: st, category: 'YtmSearchCubit');
      }
    });
  }

  Future<void> clearHistory() {
    return _enqueueHistoryWrite(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_historyKey);
        _updateHistoryNotifier(const []);
      } catch (e, st) {
        // FIX-A05: Log failure to clear history
        ErrorLogger.log('Failed to clear search history',
            error: e, stackTrace: st, category: 'YtmSearchCubit');
      }
    });
  }

  /// Persistent YTM health strip for the search screen: bot cooldown, offline
  /// (last error was connectivity), or null when healthy. The cooldown half is
  /// pushed to the UI via [botCooldown] so the screen never polls.
  String? get statusMessage => statusMessageFor(_service.isBotCoolingDown);

  /// Cooldown transitions from [YtmService], so the health strip can react
  /// without a periodic setState.
  ValueListenable<bool> get botCooldown => _service.botCooldownNotifier;

  String? statusMessageFor(bool coolingDown) {
    if (coolingDown) {
      return 'YTM cooling down (bot protection) — retry shortly';
    }
    if (state.error?.code == 'YTM_NETWORK_OFFLINE') {
      return 'YTM offline — showing local results';
    }
    final err = state.errorMessage;
    if (err != null && err.isNotEmpty) {
      final lower = err.toLowerCase();
      if (lower.contains('offline') ||
          lower.contains('network') ||
          lower.contains('connection') ||
          lower.contains('timeout')) {
        return 'YTM offline — showing local results';
      }
    }
    return null;
  }

  void onQueryChanged(String query) {
    // Bump synchronously so an in-flight search for the previous text can
    // never emit after the user typed (or cleared) it.
    _bumpGeneration();
    _debounceTimer?.cancel();
    _resetPaging();
    _showingCachedResults = false;
    if (query.trim().isEmpty) {
      safeEmit(const YtmSearchState());
      return;
    }
    safeEmit(state.copyWith(query: query));
    _debounceTimer = autoTimer(Timer(const Duration(milliseconds: 300), () {
      _executeSearch(query);
    }));
  }

  void clearQuery() {
    _debounceTimer?.cancel();
    _bumpGeneration();
    _resetPaging();
    _showingCachedResults = false;
    safeEmit(const YtmSearchState());
  }

  void clearError() {
    safeEmit(state.copyWith(error: null));
  }

  Future<void> retry() {
    _debounceTimer?.cancel();
    return _executeSearch(state.query);
  }

  /// Fetches the next page of the current query by raising the search limit,
  /// appending only tracks whose videoId is not already shown.
  Future<void> loadMore() async {
    if (isClosed ||
        state.isLoading ||
        state.isLoadingMore ||
        isDebouncing ||
        !_hasMore) {
      return;
    }
    final query = state.query;
    if (query.trim().isEmpty ||
        FileIntentHandler.extractYouTubeVideoId(query) != null) {
      return;
    }
    final nextLimit = math.min(_nextLimit + _searchPageSize, _maxSearchLimit);
    if (nextLimit <= _nextLimit) {
      _hasMore = false;
      return;
    }
    final gen = _generation;
    safeEmit(state.copyWith(
      isLoading: true,
      isLoadingMore: true,
      loadMoreFailed: false,
    ));
    try {
      final more = await _service.searchWithFallback(query, limit: nextLimit);
      if (gen != _generation || isClosed) return;
      final seen = {for (final t in state.results) t.videoId};
      final appended = <YtmTrack>[...state.results];
      var added = 0;
      for (final track in more) {
        if (track.videoId.isEmpty || !seen.add(track.videoId)) continue;
        appended.add(track);
        added++;
      }
      _nextLimit = nextLimit;
      _hasMore =
          added > 0 && more.length >= nextLimit && nextLimit < _maxSearchLimit;
      safeEmit(state.copyWith(
          results: List<YtmTrack>.unmodifiable(appended),
          isLoading: false,
          isLoadingMore: false,
          error: null));
    } catch (e, st) {
      if (gen != _generation || isClosed) return;
      ErrorLogger.log('Failed to load more YTM search results',
          error: e, stackTrace: st, category: 'YtmSearchCubit');
      safeEmit(state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        loadMoreFailed: true,
      ));
    }
  }

  Future<void> retryAfterCooldown() async {
    final gen = _generation;
    final query = state.query;
    final notifier = _service.botCooldownNotifier;
    if (_service.isBotCoolingDown) {
      safeEmit(state.copyWith(
        error: const GenericAppError(
          code: 'YTM_RATE_LIMITED',
          userMessage:
              'YouTube is rate-limiting requests. Please wait a few minutes.',
        ),
      ));
      // Await the service's cooldown signal instead of busy-polling every
      // 500 ms. A generation bump (new query/clear/close) also wakes this.
      while (!isClosed && gen == _generation && notifier.value) {
        await _awaitCooldownSignal(notifier);
      }
      if (isClosed || gen != _generation) return;
    }
    if (query != state.query) return;
    await retry();
  }

  Future<void> _awaitCooldownSignal(ValueListenable<bool> notifier) {
    final completer = Completer<void>();
    late final VoidCallback listener;
    void wake() {
      notifier.removeListener(listener);
      _wakeCooldownWaiters.remove(wake);
      if (!completer.isCompleted) completer.complete();
    }

    listener = wake;
    notifier.addListener(listener);
    _wakeCooldownWaiters.add(wake);
    return completer.future;
  }

  Future<void> _executeSearch(
    String query, {
    bool isRetryAfterBotBlock = false,
    int retryDepth = 0,
    int? generation,
  }) async {
    // FIX-C7: Parameterize generation and do not increment on recursive retry
    final effectiveGeneration = generation ?? ++_generation;

    if (query.trim().isEmpty) {
      _resetPaging();
      safeEmit(state.copyWith(
          results: [], isLoading: false, hasSearched: false, error: null));
      return;
    }

    _resetPaging();
    _showingCachedResults = false;
    safeEmit(state.copyWith(isLoading: true, error: null));
    try {
      final videoId = FileIntentHandler.extractYouTubeVideoId(query);
      if (videoId != null) {
        try {
          final stream = await _service.resolveStream(videoId);
          if (effectiveGeneration != _generation || isClosed) return;
          final track = YtmTrack(
            videoId: videoId,
            title: stream.title.isNotEmpty
                ? stream.title
                : (L10nHolder.current?.ytmFallbackTrackTitle ??
                    'YouTube Track'),
            artist: stream.artist.isNotEmpty
                ? stream.artist
                : (L10nHolder.current?.browseYouTubeMusic ?? 'YouTube Music'),
            duration: stream.duration,
            artworkUrl: stream.artworkUrl,
          );
          _hasMore = false;
          safeEmit(state.copyWith(
              results: List<YtmTrack>.unmodifiable([track]),
              isLoading: false,
              hasSearched: true,
              error: null));
          return;
        } catch (e, st) {
          // FIX-A05: Log failure before falling back to regular search
          ErrorLogger.log(
              'Failed to resolve stream by video ID, falling back to text search',
              error: e,
              stackTrace: st,
              category: 'YtmSearchCubit');
        }
      }

      final results =
          await _service.searchWithFallback(query, limit: _searchPageSize);
      if (effectiveGeneration != _generation || isClosed) return;
      _showingCachedResults = false;

      if (results.isEmpty) {
        // Emit the live "no results" answer immediately: the cache lookup is
        // best-effort and must never hold the UI on a spinner. If a saved
        // answer exists, it replaces the empty state a beat later.
        _nextLimit = _searchPageSize;
        _hasMore = false;
        safeEmit(state.copyWith(
          results: const [],
          isLoading: false,
          // Without this the phase stays "not searched yet" and the screen
          // shows the history list instead of the no-results state.
          hasSearched: true,
          loadMoreFailed: false,
          error: null,
        ));
        unawaited(_maybeShowCached(query, effectiveGeneration));
        return;
      }

      _nextLimit = _searchPageSize;
      _hasMore =
          results.length >= _searchPageSize && _nextLimit < _maxSearchLimit;
      safeEmit(state.copyWith(
          results: List<YtmTrack>.unmodifiable(results),
          isLoading: false,
          hasSearched: true,
          loadMoreFailed: false,
          error: null));
      if (results.isNotEmpty) {
        unawaited(_cache.write(query, results));
      }
      // Speculative warm: the first [_warmTopN] hits are the taps users make
      // most often. Resolving each stream URL now (one background player
      // request) turns that tap into a cache hit (~62ms) instead of a full
      // multi-engine resolve (seconds). The warm for hit N is deferred by
      // N * [_warmStagger] so a cold query never stacks three full chains on
      // the native thread pool at once. Skipped while bot-cooling so a flagged
      // IP isn't hammered further. Fully defensive: warming must never disturb
      // search results.
      if (results.isNotEmpty) {
        try {
          final warmGeneration = effectiveGeneration;
          if (!_service.isBotCoolingDown &&
              !YtmRateLimiter.shared.isCoolingDown) {
            for (var i = 0; i < results.length && i < _warmTopN; i++) {
              final warmId = results[i].videoId;
              if (warmId.isEmpty) continue;
              unawaited(Future<void>.delayed(_warmStagger * i)
                  .then((_) async {
                    // A newer query superseded this result set while the stagger
                    // was pending; don't spend a resolve on a stale hit.
                    if (isClosed || warmGeneration != _generation) return;
                    await _service.resolveStream(warmId);
                  })
                  .timeout(const Duration(seconds: 25))
                  .catchError((Object _) {}));
            }
          }
        } catch (_) {
          // FIX-A05: Speculative warming failure is intentionally non-fatal
        }
      }
    } on YtmException catch (e) {
      if (effectiveGeneration != _generation || isClosed) return;

      if (e.isBotBlocked && !isRetryAfterBotBlock && retryDepth < 2) {
        final refreshed = await _refreshPoTokenSingleFlight();
        if (effectiveGeneration != _generation || isClosed) return;
        if (refreshed) {
          try {
            await _executeSearch(
              query,
              isRetryAfterBotBlock: true,
              retryDepth: retryDepth + 1,
              generation: effectiveGeneration,
            );
            return;
          } catch (retryErr, retrySt) {
            ErrorLogger.log('Bot block retry search failed',
                error: retryErr,
                stackTrace: retrySt,
                category: 'YtmSearchCubit');
          }
        }
      }

      // FIX-C04: Ensure generation guard precedes every emit in catch blocks
      if (effectiveGeneration != _generation || isClosed) return;
      final errorInfo = YtmErrorClassifier.classify(e);
      final isOffline =
          e.isNetwork || errorInfo.signal == YtmBlockSignal.networkUnavailable;
      final msg = e.isBotBlocked
          ? 'YouTube is rate-limiting requests. Please wait a few minutes.'
          : errorInfo.message;
      safeEmit(state.copyWith(
        isLoading: false,
        hasSearched: true,
        results: [],
        error: e.isBotBlocked
            ? const GenericAppError(
                code: 'YTM_BOT_BLOCK',
                userMessage:
                    'YouTube is rate-limiting requests. Please wait a few minutes.',
              )
            : GenericAppError(
                code: isOffline ? 'YTM_NETWORK_OFFLINE' : 'YTM_SEARCH_FAILED',
                userMessage: msg,
              ),
      ));
      // Only a transport failure is answered from the cache. A bot/geo/rate
      // verdict must stay visible: cached cards would play, then fail again.
      if (isOffline) {
        unawaited(_maybeShowCached(query, effectiveGeneration));
      }
    } catch (e) {
      // FIX-C04: Ensure generation guard precedes emit
      if (effectiveGeneration != _generation || isClosed) return;
      final errorInfo = YtmErrorClassifier.classify(e);
      final isOffline = errorInfo.signal == YtmBlockSignal.networkUnavailable;
      safeEmit(state.copyWith(
        isLoading: false,
        hasSearched: true,
        results: [],
        error: GenericAppError(
          code: isOffline ? 'YTM_NETWORK_OFFLINE' : 'YTM_SEARCH_FAILED',
          userMessage: errorInfo.message,
        ),
      ));
      if (isOffline) {
        unawaited(_maybeShowCached(query, effectiveGeneration));
      }
    }
  }

  Future<bool> _refreshPoTokenSingleFlight() {
    final active = _poTokenRefreshFuture;
    if (active != null) return active;
    late final Future<bool> future;
    future = () async {
      try {
        await _service.invalidatePoToken();
        return await _service.ensurePoTokenReady();
      } catch (e, st) {
        ErrorLogger.log('Failed poToken refresh in recovery',
            error: e, stackTrace: st, category: 'YtmSearchCubit');
        return false;
      } finally {
        if (identical(_poTokenRefreshFuture, future)) {
          _poTokenRefreshFuture = null;
        }
      }
    }();
    _poTokenRefreshFuture = future;
    return future;
  }

  /// Replaces an empty live answer with the last saved one, when available.
  /// Runs after the empty state is already on screen, so a slow preferences
  /// read can never delay it.
  Future<void> _maybeShowCached(String query, int generation) async {
    final cached = await _cache.read(query);
    if (isClosed || generation != _generation) return;
    if (cached.isEmpty) return;
    _showingCachedResults = true;
    safeEmit(state.copyWith(
      results: List<YtmTrack>.unmodifiable(cached),
      isLoading: false,
      hasSearched: true,
      loadMoreFailed: false,
      error: null,
    ));
  }

  @override
  Future<void> close() {
    _debounceTimer?.cancel();
    // H-04: Invalidate any in-flight search so its late network completion
    // cannot still be doing work for a dead cubit.
    _bumpGeneration();
    _historyDisposed = true;
    historyNotifier.dispose();
    return super.close();
  }
}
