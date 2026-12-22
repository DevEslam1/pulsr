// test/features/ytm_entity/ytm_entity_screens_test.dart
import 'package:bloc_test/bloc_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pulsr/core/di/injection.dart';
import 'package:pulsr/core/services/ytm_entity_browse_service.dart';
import 'package:pulsr/core/theme/aura_theme.dart';
import 'package:pulsr/domain/models/ytm_track.dart';
import 'package:pulsr/features/auth/presentation/ytm_online_recovery_banner.dart';
import 'package:pulsr/features/player/cubit/player_cubit.dart';
import 'package:pulsr/features/settings/cubit/settings_cubit.dart';
import 'package:pulsr/features/settings/cubit/settings_state.dart';
import 'package:pulsr/features/ytm_entity/presentation/ytm_album_detail_screen.dart';
import 'package:pulsr/features/ytm_entity/presentation/ytm_artist_detail_screen.dart';
import 'package:pulsr/l10n/app_localizations_delegates.dart';
import 'package:pulsr/l10n/generated/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/screen_harness.dart';

class MockYtmEntityBrowseService extends Mock
    implements YtmEntityBrowseService {}

class MockSettingsCubit extends MockCubit<SettingsState>
    implements SettingsCubit {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockYtmEntityBrowseService mockService;
  late MockSettingsCubit mockSettings;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockService = MockYtmEntityBrowseService();
    mockSettings = MockSettingsCubit();
    when(() => mockSettings.state).thenReturn(const SettingsState());
    when(() => mockSettings.stream)
        .thenAnswer((_) => const Stream<SettingsState>.empty());
    getIt.registerSingleton<YtmEntityBrowseService>(mockService);
  });

  tearDown(() async {
    await getIt.reset();
  });

  Widget host(Widget child, {bool offlineOnly = false}) {
    if (offlineOnly) {
      when(() => mockSettings.state)
          .thenReturn(const SettingsState(offlineOnlyMode: true));
    }
    return MultiBlocProvider(
      providers: [
        BlocProvider<PlayerCubit>.value(value: stubPlayerCubit()),
        BlocProvider<SettingsCubit>.value(value: mockSettings),
      ],
      child: MaterialApp(
        theme: AuraTheme.darkTheme,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      ),
    );
  }

  group('YtmAlbumDetailScreen', () {
    testWidgets('shows offline recovery banner when offline-only mode is on',
        (tester) async {
      await tester.pumpWidget(
        host(
          const YtmAlbumDetailScreen(
            browseId: 'MPREb_test',
            initialTitle: 'Test Album',
          ),
          offlineOnly: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(YtmOnlineRecoveryBanner), findsOneWidget);
      verifyNever(() => mockService.fetchAlbum(any()));
    });

    testWidgets('renders error banner on failure and retries on tap',
        (tester) async {
      var calls = 0;
      when(() => mockService.fetchAlbum('MPREb_retry')).thenAnswer((_) async {
        calls++;
        if (calls == 1) {
          throw Exception('network down');
        }
        return const YtmAlbumDetails(
          browseId: 'MPREb_retry',
          title: 'Recovered Album',
          artist: 'Recovered Artist',
          year: '2025',
          tracks: [
            YtmTrack(
              videoId: 'vid1',
              title: 'First Song',
              artist: 'Recovered Artist',
              duration: Duration(minutes: 3),
            ),
          ],
        );
      });

      await tester.pumpWidget(
        host(const YtmAlbumDetailScreen(browseId: 'MPREb_retry')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(YtmOnlineRecoveryBanner), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(calls, 2);
      expect(find.text('Recovered Album'), findsWidgets);
      expect(find.text('First Song'), findsOneWidget);
      expect(find.text('Play All'), findsOneWidget);
      expect(find.text('Shuffle'), findsOneWidget);
    });
  });

  group('YtmArtistDetailScreen', () {
    testWidgets('shows offline recovery banner when offline-only mode is on',
        (tester) async {
      await tester.pumpWidget(
        host(
          const YtmArtistDetailScreen(
            channelId: 'UC_test_artist',
            initialName: 'Test Artist',
          ),
          offlineOnly: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(YtmOnlineRecoveryBanner), findsOneWidget);
      verifyNever(() => mockService.fetchArtist(any()));
    });

    testWidgets('renders error banner on failure and retries into content',
        (tester) async {
      var calls = 0;
      when(() => mockService.fetchArtist('UC_retry')).thenAnswer((_) async {
        calls++;
        if (calls == 1) {
          return null;
        }
        return const YtmArtistDetails(
          channelId: 'UC_retry',
          name: 'Loaded Artist',
          subscribersText: '1.2M subscribers',
          topSongs: [
            YtmTrack(
              videoId: 'vid2',
              title: 'Top Hit',
              artist: 'Loaded Artist',
              duration: Duration(minutes: 4),
            ),
          ],
          albums: [
            YtmAlbumSummary(
              browseId: 'MPREb_a1',
              title: 'Debut LP',
              subtitle: '2024',
            ),
          ],
        );
      });

      await tester.pumpWidget(
        host(const YtmArtistDetailScreen(channelId: 'UC_retry')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(YtmOnlineRecoveryBanner), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(calls, 2);
      expect(find.text('Loaded Artist'), findsWidgets);
      expect(find.text('Top Songs'), findsOneWidget);
      expect(find.text('Top Hit'), findsOneWidget);
      expect(find.text('Albums'), findsOneWidget);
      expect(find.text('Debut LP'), findsOneWidget);
    });
  });
}
