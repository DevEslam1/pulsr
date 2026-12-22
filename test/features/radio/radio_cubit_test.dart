import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulsr/core/services/radio_station_store.dart';
import 'package:pulsr/domain/models/radio_station.dart';
import 'package:pulsr/features/radio/cubit/radio_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final alpha = RadioStation.create(
    name: 'Alpha Jazz',
    url: 'https://alpha.example.com/stream.mp3',
    genre: 'Jazz',
    lastPlayed: 100,
  );
  final cairo = RadioStation.create(
    name: 'Quran Cairo',
    url: 'https://cairo.example.com/live',
    genre: 'Quran',
    lastPlayed: 300,
  );
  final beta = RadioStation.create(
    name: 'Beta Ambient',
    url: 'https://beta.example.com/live',
    genre: 'Ambient',
    lastPlayed: 200,
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    RadioStationStore.resetForTesting();
  });

  group('RadioCubit initial load and error state', () {
    test('loads stations from RadioStationStore', () async {
      SharedPreferences.setMockInitialValues({
        RadioStationStore.prefsKey: jsonEncode([
          alpha.toJson(),
          cairo.toJson(),
          beta.toJson(),
        ]),
      });

      final cubit = RadioCubit();
      addTearDown(cubit.close);

      expect(cubit.state.isLoading, isTrue);
      await cubit.loadStations();

      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.loadFailed, isFalse);
      expect(cubit.state.errorMessage, isNull);
      expect(cubit.state.stations.length, 3);
      expect(
        cubit.state.availableGenres,
        ['All', 'Quran', 'Ambient', 'Jazz'],
      );
    });

    test('captures load failure state when store reports loadFailed', () {
      final cubit = RadioCubit();
      addTearDown(cubit.close);

      cubit.setStations(const [], loadFailed: true);

      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.loadFailed, isTrue);
      expect(cubit.state.errorMessage, isNotNull);
    });
  });

  group('RadioCubit filtering and sorting', () {
    test('filters by genre, country/tag, and search query', () {
      final cubit = RadioCubit();
      addTearDown(cubit.close);

      cubit.setStations([alpha, cairo, beta]);

      cubit.setGenre('Quran');
      expect(
        cubit.state.filteredStations().map((s) => s.id).toList(),
        [cairo.id],
      );

      cubit.clearFilters();
      cubit.setCountry('Cairo');
      expect(
        cubit.state.filteredStations().map((s) => s.id).toList(),
        [cairo.id],
      );

      cubit.clearFilters();
      cubit.setSearchQuery('alpha.example.com');
      expect(
        cubit.state.filteredStations().map((s) => s.id).toList(),
        [alpha.id],
      );
    });

    test('sorts by name and recent in both directions', () async {
      final cubit = RadioCubit(
        persistSort: (_, __) async {},
      );
      addTearDown(cubit.close);

      cubit.setStations([alpha, cairo, beta]);

      await cubit.setSort(sortBy: 'name', ascending: true);
      expect(
        cubit.state.filteredStations().map((s) => s.name).toList(),
        ['Alpha Jazz', 'Beta Ambient', 'Quran Cairo'],
      );

      await cubit.setSort(sortBy: 'name', ascending: false);
      expect(
        cubit.state.filteredStations().map((s) => s.name).toList(),
        ['Quran Cairo', 'Beta Ambient', 'Alpha Jazz'],
      );

      await cubit.setSort(sortBy: 'recent', ascending: false);
      expect(
        cubit.state.filteredStations().map((s) => s.id).toList(),
        [cairo.id, beta.id, alpha.id],
      );

      await cubit.setSort(sortBy: 'recent', ascending: true);
      expect(
        cubit.state.filteredStations().map((s) => s.id).toList(),
        [alpha.id, beta.id, cairo.id],
      );
    });
  });

  group('RadioCubit favorites', () {
    test('toggles favorites and filters favoritesOnly', () {
      final cubit = RadioCubit();
      addTearDown(cubit.close);

      cubit.setStations([alpha, cairo, beta]);
      expect(cubit.state.isFavorite(alpha.id), isFalse);

      cubit.toggleFavorite(alpha.id);
      expect(cubit.state.isFavorite(alpha.id), isTrue);

      cubit.setFavoritesOnly(true);
      expect(
        cubit.state.filteredStations().map((s) => s.id).toList(),
        [alpha.id],
      );

      cubit.toggleFavorite(alpha.id);
      expect(cubit.state.isFavorite(alpha.id), isFalse);
      expect(cubit.state.filteredStations(), isEmpty);

      cubit.clearFilters();
      expect(cubit.state.favoritesOnly, isFalse);
      expect(cubit.state.filteredStations().length, 3);
    });
  });
}
