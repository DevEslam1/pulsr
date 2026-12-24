import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/services/radio_station_store.dart';
import '../../../core/utils/error_logger.dart';
import '../../../core/utils/search_algorithm_utils.dart';
import '../../../domain/models/radio_station.dart';

/// Immutable state for the Radio screen managed by [RadioCubit].
///
/// Plain Dart class (no `@freezed` codegen) so it stays compile-safe without
/// running `build_runner`.
class RadioState {
  final List<RadioStation> stations;
  final bool isLoading;
  final bool loadFailed;
  final String? errorMessage;
  final String searchQuery;
  final String selectedGenre;
  final String selectedCountry;
  final String sortBy;
  final bool sortAscending;
  final Set<String> favoriteIds;
  final bool favoritesOnly;

  const RadioState({
    this.stations = const [],
    this.isLoading = true,
    this.loadFailed = false,
    this.errorMessage,
    this.searchQuery = '',
    this.selectedGenre = 'All',
    this.selectedCountry = 'All',
    this.sortBy = 'default',
    this.sortAscending = true,
    this.favoriteIds = const {},
    this.favoritesOnly = false,
  });

  static const Object _unset = Object();

  RadioState copyWith({
    List<RadioStation>? stations,
    bool? isLoading,
    bool? loadFailed,
    Object? errorMessage = _unset,
    String? searchQuery,
    String? selectedGenre,
    String? selectedCountry,
    String? sortBy,
    bool? sortAscending,
    Set<String>? favoriteIds,
    bool? favoritesOnly,
  }) {
    return RadioState(
      stations: stations ?? this.stations,
      isLoading: isLoading ?? this.isLoading,
      loadFailed: loadFailed ?? this.loadFailed,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedGenre: selectedGenre ?? this.selectedGenre,
      selectedCountry: selectedCountry ?? this.selectedCountry,
      sortBy: sortBy ?? this.sortBy,
      sortAscending: sortAscending ?? this.sortAscending,
      favoriteIds: favoriteIds ?? this.favoriteIds,
      favoritesOnly: favoritesOnly ?? this.favoritesOnly,
    );
  }

  /// Sorted unique genre chips derived from [stations], pinning `Quran` after `All`.
  List<String> get availableGenres {
    final set = <String>{};
    for (final s in stations) {
      final g = s.genre?.trim();
      if (g != null && g.isNotEmpty) {
        set.add(g);
      }
    }
    final list = set.toList()..sort();
    if (list.remove('Quran')) {
      return ['All', 'Quran', ...list];
    }
    return ['All', ...list];
  }

  /// Returns whether [station] is marked as a favorite in this session.
  bool isFavorite(String stationId) => favoriteIds.contains(stationId);

  /// Filters and sorts [stations] using the current genre, country/tag,
  /// favorites, search query, and sort settings.
  List<RadioStation> filteredStations({String langCode = 'en'}) {
    final normalizedQuery = searchQuery.isNotEmpty
        ? SearchAlgorithmUtils.normalize(searchQuery)
        : '';
    final lowerSearch = searchQuery.toLowerCase();
    final lowerCountry = selectedCountry.toLowerCase();

    final filtered = stations.where((s) {
      if (favoritesOnly && !favoriteIds.contains(s.id)) {
        return false;
      }
      if (selectedGenre != 'All') {
        if (s.genre?.toLowerCase() != selectedGenre.toLowerCase()) {
          return false;
        }
      }
      if (selectedCountry != 'All') {
        final nameLower = s.name.toLowerCase();
        final genreLower = s.genre?.toLowerCase() ?? '';
        final idLower = s.id.toLowerCase();
        if (!nameLower.contains(lowerCountry) &&
            !genreLower.contains(lowerCountry) &&
            !idLower.contains(lowerCountry)) {
          return false;
        }
      }
      if (normalizedQuery.isNotEmpty) {
        final matchesName =
            SearchAlgorithmUtils.normalize(s.name).contains(normalizedQuery);
        final matchesGenre = s.genre != null &&
            SearchAlgorithmUtils.normalize(s.genre!).contains(normalizedQuery);
        final matchesUrl = s.url.toLowerCase().contains(lowerSearch);
        if (!matchesName && !matchesGenre && !matchesUrl) return false;
      }
      return true;
    }).toList();

    switch (sortBy) {
      case 'name':
        filtered.sort((a, b) {
          final nameA = RadioStationStore.localizedStationName(a, langCode);
          final nameB = RadioStationStore.localizedStationName(b, langCode);
          final cmp = nameA.toLowerCase().compareTo(nameB.toLowerCase());
          return sortAscending ? cmp : -cmp;
        });
        break;
      case 'recent':
      case 'lastPlayed':
        filtered.sort((a, b) {
          final timeA = a.lastPlayed;
          final timeB = b.lastPlayed;
          if (timeA == null && timeB == null) return 0;
          if (timeA == null) return 1;
          if (timeB == null) return -1;
          if (timeA != timeB) {
            final cmp = timeB.compareTo(timeA);
            return sortAscending ? -cmp : cmp;
          }
          return 0;
        });
        break;
      case 'default':
      default:
        if (!sortAscending) {
          final reversed = filtered.reversed.toList();
          filtered
            ..clear()
            ..addAll(reversed);
        }
        break;
    }

    return filtered;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RadioState &&
        _listEquals(other.stations, stations) &&
        other.isLoading == isLoading &&
        other.loadFailed == loadFailed &&
        other.errorMessage == errorMessage &&
        other.searchQuery == searchQuery &&
        other.selectedGenre == selectedGenre &&
        other.selectedCountry == selectedCountry &&
        other.sortBy == sortBy &&
        other.sortAscending == sortAscending &&
        _setEquals(other.favoriteIds, favoriteIds) &&
        other.favoritesOnly == favoritesOnly;
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAll(stations),
        isLoading,
        loadFailed,
        errorMessage,
        searchQuery,
        selectedGenre,
        selectedCountry,
        sortBy,
        sortAscending,
        Object.hashAll(favoriteIds),
        favoritesOnly,
      );

  static bool _listEquals<T>(List<T> a, List<T> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool _setEquals<T>(Set<T> a, Set<T> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    return a.containsAll(b);
  }
}

/// Manages Radio station loading, filtering, favorites, sorting, and error state.
///
/// Intentionally avoids `@injectable` so no `build_runner` regeneration is required.
class RadioCubit extends Cubit<RadioState> {
  final RadioStationStore _store;
  final Future<void> Function(String sortBy, bool ascending)? _persistSort;

  RadioCubit({
    RadioStationStore? store,
    Future<void> Function(String sortBy, bool ascending)? persistSort,
  })  : _store = store ?? RadioStationStore(),
        _persistSort = persistSort,
        super(RadioState(
          sortBy: RadioStationStore.radioSortBy.value,
          sortAscending: RadioStationStore.radioSortAsc.value,
        ));

  int _loadGen = 0;

  /// Loads stations from the underlying [RadioStationStore] and updates error state.
  Future<void> loadStations() async {
    final gen = ++_loadGen;
    emit(state.copyWith(
      isLoading: true,
      loadFailed: false,
      errorMessage: null,
    ));
    try {
      await _store.ready;
      if (isClosed || gen != _loadGen) return;
      final failed = _store.loadFailed;
      emit(state.copyWith(
        stations: List<RadioStation>.unmodifiable(_store.list),
        isLoading: false,
        loadFailed: failed,
        errorMessage: failed ? 'Failed to load radio stations' : null,
        sortBy: RadioStationStore.radioSortBy.value,
        sortAscending: RadioStationStore.radioSortAsc.value,
      ));
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to load radio stations in RadioCubit',
        error: e,
        stackTrace: st,
        category: 'RadioCubit',
      );
      if (isClosed || gen != _loadGen) return;
      emit(state.copyWith(
        isLoading: false,
        loadFailed: true,
        errorMessage: e.toString(),
      ));
    }
  }

  /// Syncs the station list and sort order from the store without toggling loading.
  void refresh() {
    if (isClosed) return;
    emit(state.copyWith(
      stations: List<RadioStation>.unmodifiable(_store.list),
      loadFailed: _store.loadFailed,
      sortBy: RadioStationStore.radioSortBy.value,
      sortAscending: RadioStationStore.radioSortAsc.value,
    ));
  }

  /// Replaces stations directly (useful for testing or in-memory updates).
  void setStations(List<RadioStation> stations, {bool loadFailed = false}) {
    if (isClosed) return;
    emit(state.copyWith(
      stations: List<RadioStation>.unmodifiable(stations),
      isLoading: false,
      loadFailed: loadFailed,
      errorMessage: loadFailed ? 'Failed to load radio stations' : null,
    ));
  }

  void setSearchQuery(String query) {
    final trimmed = query.trim();
    if (trimmed == state.searchQuery) return;
    emit(state.copyWith(searchQuery: trimmed));
  }

  void setGenre(String genre) {
    if (genre == state.selectedGenre) return;
    emit(state.copyWith(selectedGenre: genre));
  }

  void setCountry(String country) {
    if (country == state.selectedCountry) return;
    emit(state.copyWith(selectedCountry: country));
  }

  void toggleFavorite(String stationId) {
    final next = Set<String>.from(state.favoriteIds);
    if (!next.remove(stationId)) {
      next.add(stationId);
    }
    emit(state.copyWith(favoriteIds: Set<String>.unmodifiable(next)));
  }

  void setFavoritesOnly(bool enabled) {
    if (enabled == state.favoritesOnly) return;
    emit(state.copyWith(favoritesOnly: enabled));
  }

  Future<void> setSort({
    required String sortBy,
    required bool ascending,
  }) async {
    emit(state.copyWith(sortBy: sortBy, sortAscending: ascending));
    final persist = _persistSort;
    if (persist != null) {
      await persist(sortBy, ascending);
    } else {
      await RadioStationStore.setRadioSort(
        sortBy: sortBy,
        ascending: ascending,
      );
    }
  }

  void syncSortFromStore() {
    if (isClosed) return;
    final sortBy = RadioStationStore.radioSortBy.value;
    final asc = RadioStationStore.radioSortAsc.value;
    if (sortBy == state.sortBy && asc == state.sortAscending) return;
    emit(state.copyWith(sortBy: sortBy, sortAscending: asc));
  }

  void clearFilters() {
    emit(state.copyWith(
      searchQuery: '',
      selectedGenre: 'All',
      selectedCountry: 'All',
      favoritesOnly: false,
    ));
  }
}
