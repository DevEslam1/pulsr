// test/features/ytm_entity/ytm_entity_edge_states_test.dart
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pulsr/core/di/injection.dart';
import 'package:pulsr/core/services/ytm_entity_browse_service.dart';
import 'package:pulsr/core/theme/aura_theme.dart';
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

  Widget host(Widget child) {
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

  group('YtmAlbumDetailScreen edge states', () {
    testWidgets('renders error banner when service returns null',
        (tester) async {
      when(() => mockService.fetchAlbum('MPREb_null'))
          .thenAnswer((_) async => null);

      await tester.pumpWidget(
        host(const YtmAlbumDetailScreen(browseId: 'MPREb_null')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(YtmOnlineRecoveryBanner), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('empty tracklist disables Play All and Shuffle',
        (tester) async {
      when(() => mockService.fetchAlbum('MPREb_empty')).thenAnswer(
        (_) async => const YtmAlbumDetails(
          browseId: 'MPREb_empty',
          title: 'Empty LP',
          artist: 'Solo Artist',
          year: '2026',
          tracks: [],
        ),
      );

      await tester.pumpWidget(
        host(const YtmAlbumDetailScreen(browseId: 'MPREb_empty')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Solo Artist • 2026 • 0 tracks'), findsOneWidget);
      final playAll = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Play All'),
      );
      final shuffle = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Shuffle'),
      );
      expect(playAll.onPressed, isNull);
      expect(shuffle.onPressed, isNull);
    });

    testWidgets('omitting artistChannelId makes artist label non-tappable',
        (tester) async {
      when(() => mockService.fetchAlbum('MPREb_no_artist_id')).thenAnswer(
        (_) async => const YtmAlbumDetails(
          browseId: 'MPREb_no_artist_id',
          title: 'No Link Album',
          artist: 'Unlinked Artist',
          tracks: [],
        ),
      );

      await tester.pumpWidget(
        host(const YtmAlbumDetailScreen(browseId: 'MPREb_no_artist_id')),
      );
      await tester.pumpAndSettle();

      final inkWell = tester.widget<InkWell>(
        find.ancestor(
          of: find.text('Unlinked Artist • 0 tracks'),
          matching: find.byType(InkWell),
        ),
      );
      expect(inkWell.onTap, isNull);
    });
  });

  group('YtmArtistDetailScreen edge states', () {
    testWidgets('renders error banner when service throws', (tester) async {
      when(() => mockService.fetchArtist('UC_throw'))
          .thenThrow(Exception('boom'));

      await tester.pumpWidget(
        host(const YtmArtistDetailScreen(channelId: 'UC_throw')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(YtmOnlineRecoveryBanner), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('empty artist hides content sections and Play/Shuffle buttons',
        (tester) async {
      when(() => mockService.fetchArtist('UC_empty')).thenAnswer(
        (_) async => const YtmArtistDetails(
          channelId: 'UC_empty',
          name: 'Quiet Artist',
          topSongs: [],
          albums: [],
          singles: [],
          relatedArtists: [],
        ),
      );

      await tester.pumpWidget(
        host(const YtmArtistDetailScreen(channelId: 'UC_empty')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Quiet Artist'), findsWidgets);
      expect(find.text('Subscribe'), findsOneWidget);
      expect(find.text('Play'), findsNothing);
      expect(find.text('Shuffle'), findsNothing);
      expect(find.text('Top Songs'), findsNothing);
      expect(find.text('Albums'), findsNothing);
      expect(find.text('Singles & EPs'), findsNothing);
      expect(find.text('Fans might also like'), findsNothing);
    });
  });
}
