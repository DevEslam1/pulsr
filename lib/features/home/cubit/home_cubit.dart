// lib/features/home/cubit/home_cubit.dart
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/bloc/base_cubit.dart';
import '../../../core/errors/app_error.dart';
import '../../../core/network/connectivity_guard.dart';
import '../../../core/services/ytm_account_service.dart';
import '../../../core/services/ytm_service.dart';
import '../../../core/utils/error_logger.dart';
import '../../../domain/models/ytm_track.dart';

enum HomeCategoryStatus { initial, loading, loaded, empty, offline, error }

class HomeCategoryState {
  const HomeCategoryState({
    this.status = HomeCategoryStatus.initial,
    this.tracks = const [],
    this.error,
    this.isFallback = false,
  });

  final HomeCategoryStatus status;
  final List<YtmTrack> tracks;
  final AppError? error;
  final bool isFallback;

  HomeCategoryState copyWith({
    HomeCategoryStatus? status,
    List<YtmTrack>? tracks,
    AppError? error,
    bool? isFallback,
  }) =>
      HomeCategoryState(
        status: status ?? this.status,
        tracks: tracks ?? this.tracks,
        error: error ?? this.error,
        isFallback: isFallback ?? this.isFallback,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HomeCategoryState &&
          runtimeType == other.runtimeType &&
          status == other.status &&
          listEquals(tracks, other.tracks) &&
          error == other.error &&
          isFallback == other.isFallback;

  @override
  int get hashCode =>
      Object.hash(status, Object.hashAll(tracks), error, isFallback);
}

/// Minimal state: [loginEpoch] bumps whenever the account login state flips so
/// the screen can reset its selected category, [refreshEpoch] bumps when a
/// category cache is refreshed or retried, [isLoggedIn] mirrors the account
/// service, and [categories] tracks typed async state per category.
class HomeState {
  const HomeState({
    this.loginEpoch = 0,
    this.refreshEpoch = 0,
    this.isLoggedIn = false,
    this.categories = const {},
  });

  final int loginEpoch;
  final int refreshEpoch;
  final bool isLoggedIn;
  final Map<String, HomeCategoryState> categories;

  HomeCategoryState categoryState(String category) =>
      categories[category] ?? const HomeCategoryState();

  HomeState copyWith({
    int? loginEpoch,
    int? refreshEpoch,
    bool? isLoggedIn,
    Map<String, HomeCategoryState>? categories,
  }) =>
      HomeState(
        loginEpoch: loginEpoch ?? this.loginEpoch,
        refreshEpoch: refreshEpoch ?? this.refreshEpoch,
        isLoggedIn: isLoggedIn ?? this.isLoggedIn,
        categories: categories ?? this.categories,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HomeState &&
          runtimeType == other.runtimeType &&
          loginEpoch == other.loginEpoch &&
          refreshEpoch == other.refreshEpoch &&
          isLoggedIn == other.isLoggedIn &&
          mapEquals(categories, other.categories);

  @override
  int get hashCode => Object.hash(
        loginEpoch,
        refreshEpoch,
        isLoggedIn,
        Object.hashAllUnordered(
          categories.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );
}

/// Owns the Home online-category data fetching and its TTL cache so the UI no
/// longer calls YTM services directly or manages future maps (I2).
class HomeCubit extends PulsrCubit<HomeState> {
  HomeCubit({
    required YtmService ytmService,
    required YtmAccountService accountService,
    Stopwatch? clock,
  })  : _ytm = ytmService,
        _account = accountService,
        _monotonicClock = (clock ?? Stopwatch())..start(),
        super(HomeState(isLoggedIn: accountService.isLoggedIn)) {
    _account.loginState.addListener(_onLoginChanged);
  }

  final YtmService _ytm;
  final YtmAccountService _account;
  final Stopwatch _monotonicClock;

  /// Resolved once and reused across rebuilds with a 10-minute TTL.
  static const Duration categoryTtl = Duration(minutes: 10);

  // FIX-L03: Single source of truth for categories, queries, and login requirements
  static const List<(String name, String query, bool requiresLogin)>
      _allCategories = [
    ('Recommended For You', 'recommended music', true),
    ('Trending Egypt', 'أغاني مصرية جديدة تريند', false),
    ('Mahraganat', 'مهرجانات مصرية جديدة', false),
    ('Arabic Pop', 'أغاني عربي عمرو دياب تامر حسني حماقي', false),
    ('Global Top Hits', 'global top hits songs', false),
    ('New Releases', 'new music releases', false),
    ('Chill & Lo-Fi', 'chill lofi beats', false),
    ('Pop Mix', 'pop hits playlist', false),
    ('Hip-Hop', 'arabic hip hop rap ويجز', false),
    ('Workout Energy', 'workout gym motivation music', false),
    ('Rock & Metal', 'rock metal playlist', false),
    ('Acoustic', 'acoustic guitar relax', false),
  ];

  static final Map<String, String> categoryQueries = {
    for (final c in _allCategories) c.$1: c.$2,
  };

  static final List<String> _loggedInCategories =
      _allCategories.map((c) => c.$1).toList();

  static final List<String> _anonymousCategories =
      _allCategories.where((c) => !c.$3).map((c) => c.$1).toList();

  final Map<String, Future<List<YtmTrack>>> _categoryFutures = {};
  final Map<String, int> _categoryFetchTimestamps = {};
  // FIX-H6: Track in-flight categories to prevent TTL eviction while request is pending
  final Set<String> _inFlightCategories = {};
  // Monotonic per-category fetch generation. A retry or cache clear bumps it so
  // the still-running previous fetch cannot clear the in-flight flag belonging
  // to the newer request when its `finally` eventually runs.
  final Map<String, int> _categoryTokens = {};

  bool get isLoggedIn => _account.isLoggedIn;

  /// Number of category futures currently held in the TTL cache. Exposed so the
  /// cache-cap test can assert the cache never overshoots
  /// [_maxCachedCategories].
  @visibleForTesting
  int get cachedCategoryCount => _categoryFutures.length;

  List<String> get onlineCategories =>
      isLoggedIn ? _loggedInCategories : _anonymousCategories;

  void _onLoginChanged() {
    clearCache();
    if (isClosed) return;
    safeEmit(state.copyWith(
      loginEpoch: state.loginEpoch + 1,
      isLoggedIn: isLoggedIn,
      categories: const {},
    ));
  }

  void _setCategoryState(String category, HomeCategoryState categoryState) {
    if (isClosed) return;
    final current = state.categories[category];
    if (current == categoryState) return;
    final next = Map<String, HomeCategoryState>.of(state.categories);
    next[category] = categoryState;
    safeEmit(state.copyWith(categories: Map.unmodifiable(next)));
  }

  HomeCategoryState categoryState(String category) =>
      state.categoryState(category);

  /// Starts loading [category] if not already loaded or cached within TTL.
  Future<List<YtmTrack>> loadCategory(String category) =>
      categoryFuture(category);

  static const int _maxCachedCategories = 20;

  /// Returns the cached future for [category], refetching once its TTL lapses.
  Future<List<YtmTrack>> categoryFuture(String category) {
    final existingFuture = _categoryFutures[category];
    if (existingFuture != null) {
      if (_inFlightCategories.contains(category)) {
        return existingFuture;
      }
      final nowMs = _monotonicClock.elapsedMilliseconds;
      final lastFetchMs = _categoryFetchTimestamps[category];
      if (lastFetchMs != null &&
          (nowMs - lastFetchMs <= categoryTtl.inMilliseconds)) {
        return existingFuture;
      }
      // TTL expired and not in-flight: evict stale entry
      _categoryFutures.remove(category);
      _categoryFetchTimestamps.remove(category);
    }

    _inFlightCategories.add(category);
    _categoryFetchTimestamps[category] = _monotonicClock.elapsedMilliseconds;
    final fetchToken = (_categoryTokens[category] ?? 0) + 1;
    _categoryTokens[category] = fetchToken;
    _setCategoryState(
      category,
      const HomeCategoryState(status: HomeCategoryStatus.loading),
    );

    late final Future<List<YtmTrack>> future;
    future = () async {
      try {
        if (!await ConnectivityGuard.hasConnection()) {
          ErrorLogger.log(
              'Skipping category $category fetch: no network connectivity',
              category: 'HomeCubit');
          if (identical(_categoryFutures[category], future)) {
            _categoryFutures.remove(category);
            _categoryFetchTimestamps.remove(category);
          }
          if ((_categoryTokens[category] ?? 0) == fetchToken) {
            _setCategoryState(
              category,
              const HomeCategoryState(status: HomeCategoryStatus.offline),
            );
          }
          return <YtmTrack>[];
        }
        final List<YtmTrack> result;
        var isFallback = false;
        if (category == 'Recommended For You') {
          List<YtmTrack>? recsResult;
          if (_account.isLoggedIn) {
            try {
              final recs =
                  await _account.fetchHomeRecommendations(maxTracks: 50);
              if (recs.isNotEmpty) recsResult = recs;
            } catch (e, st) {
              ErrorLogger.log(
                'Home recommendations fetch failed; falling back to trending',
                error: e,
                stackTrace: st,
                category: 'HomeCubit',
              );
            }
          }
          if (recsResult != null) {
            result = recsResult;
          } else {
            isFallback = true;
            List<YtmTrack>? trendingResult;
            try {
              final trending = await _ytm.trending(limit: 25);
              if (trending.isNotEmpty) trendingResult = trending;
            } catch (e, st) {
              ErrorLogger.log(
                'Home trending fetch failed; falling back to search',
                error: e,
                stackTrace: st,
                category: 'HomeCubit',
              );
            }
            if (trendingResult != null) {
              result = trendingResult;
            } else {
              result = await _ytm.searchWithFallback(
                  categoryQueries['Recommended For You'] ?? 'top hits music',
                  limit: 25);
            }
          }
        } else if (category == 'Trending Egypt') {
          // Deliberately does NOT reuse `_ytm.trending()`. The global trending
          // feed already backs 'Recommended For You', so sharing it produced
          // two identical carousels for anonymous users.
          result = await _ytm.searchWithFallback(
              categoryQueries['Trending Egypt'] ?? 'أغاني مصرية جديدة تريند',
              limit: 25);
        } else {
          final query = categoryQueries[category] ?? '$category songs';
          result = await _ytm.searchWithFallback(query, limit: 25);
        }

        if (result.isEmpty && identical(_categoryFutures[category], future)) {
          _categoryFutures.remove(category);
          _categoryFetchTimestamps.remove(category);
        } else if (identical(_categoryFutures[category], future)) {
          _categoryFetchTimestamps[category] =
              _monotonicClock.elapsedMilliseconds;
        }
        if ((_categoryTokens[category] ?? 0) == fetchToken) {
          _setCategoryState(
            category,
            result.isEmpty
                ? const HomeCategoryState(status: HomeCategoryStatus.empty)
                : HomeCategoryState(
                    status: HomeCategoryStatus.loaded,
                    tracks: List<YtmTrack>.unmodifiable(result),
                    isFallback: isFallback,
                  ),
          );
        }
        return result;
      } catch (e, st) {
        // C-05: Only remove if the cached future is still this in-flight instance
        if (identical(_categoryFutures[category], future)) {
          _categoryFutures.remove(category);
          _categoryFetchTimestamps.remove(category);
        }
        if ((_categoryTokens[category] ?? 0) == fetchToken) {
          _setCategoryState(
            category,
            HomeCategoryState(
              status: HomeCategoryStatus.error,
              error: uiError(e.toString()),
            ),
          );
        }
        // FIX-H05: Return empty list and log error instead of unhandled rethrow in widget FutureBuilder
        ErrorLogger.log('Failed to fetch home category $category',
            error: e, stackTrace: st, category: 'HomeCubit');
        return <YtmTrack>[];
      } finally {
        // Only retire the in-flight flag when this fetch is still the latest
        // generation; a retry/clear that superseded us owns the flag now.
        if (_categoryTokens[category] == fetchToken) {
          _inFlightCategories.remove(category);
        }
      }
    }();

    _categoryFutures[category] = future;

    _pruneCategoryCache();
    return future;
  }

  /// Drops cached category futures until the cache is back within
  /// [_maxCachedCategories]. Called *after* the incoming entry is inserted so
  /// the entry being fetched can never be the one evicted by an off-by-one
  /// prune. Oldest non-in-flight entries go first; when every remaining entry
  /// is in-flight the oldest is still evicted (its future keeps resolving for
  /// any existing awaiter) so the cap can never overshoot.
  void _pruneCategoryCache() {
    void evict(String key) {
      _categoryFutures.remove(key);
      _categoryFetchTimestamps.remove(key);
      _inFlightCategories.remove(key);
    }

    final evictable = _categoryFetchTimestamps.keys
        .where((k) => !_inFlightCategories.contains(k))
        .toList()
      ..sort((a, b) =>
          _categoryFetchTimestamps[a]!.compareTo(_categoryFetchTimestamps[b]!));
    for (final key in evictable) {
      if (_categoryFutures.length <= _maxCachedCategories) break;
      evict(key);
    }

    while (_categoryFutures.length > _maxCachedCategories) {
      String? oldest;
      int? oldestMs;
      for (final entry in _categoryFetchTimestamps.entries) {
        if (oldestMs == null || entry.value < oldestMs) {
          oldestMs = entry.value;
          oldest = entry.key;
        }
      }
      if (oldest == null) break;
      evict(oldest);
    }
  }

  /// Evicts the cached future for [category], forces a refetch, and bumps
  /// [HomeState.refreshEpoch] so listeners rebind to the new future.
  Future<List<YtmTrack>> refreshCategory(String category) {
    _categoryTokens[category] = (_categoryTokens[category] ?? 0) + 1;
    _inFlightCategories.remove(category);
    _categoryFutures.remove(category);
    _categoryFetchTimestamps.remove(category);
    final future = categoryFuture(category);
    if (!isClosed) {
      safeEmit(state.copyWith(refreshEpoch: state.refreshEpoch + 1));
    }
    return future;
  }

  void retryCategory(String category) {
    unawaited(refreshCategory(category));
  }

  void clearCache() {
    // Invalidate every in-flight generation before dropping the caches, so an
    // outstanding fetch cannot clear a flag added by a post-clear request.
    for (final key in _categoryTokens.keys.toList()) {
      _categoryTokens[key] = _categoryTokens[key]! + 1;
    }
    _inFlightCategories.clear();
    _categoryFutures.clear();
    _categoryFetchTimestamps.clear();
  }

  @override
  Future<void> close() {
    _account.loginState.removeListener(_onLoginChanged);
    _monotonicClock.stop();
    clearCache();
    return super.close();
  }
}
