// test/features/party/party_edge_states_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pulsr/core/di/injection.dart';
import 'package:pulsr/core/theme/aura_theme.dart';
import 'package:pulsr/core/widgets/pulsr_button.dart';
import 'package:pulsr/data/party/listen_together_service.dart';
import 'package:pulsr/data/party/party_models.dart';
import 'package:pulsr/data/party/party_sync_controller.dart';
import 'package:pulsr/data/party/server_clock.dart';
import 'package:pulsr/features/party/presentation/party_sheet.dart';
import 'package:pulsr/l10n/app_localizations_delegates.dart';
import 'package:pulsr/l10n/generated/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockListenTogetherService extends Mock
    implements ListenTogetherService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ListenTogetherService edge states', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test(
        'joinParty rejects empty and short invite codes and surfaces lastError',
        () async {
      final service = ListenTogetherService();

      for (final badCode in ['', '   ', 'AB-12', '12345', 'AB-12-345']) {
        await expectLater(
          service.joinParty(badCode),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'message',
              contains('6 alphanumeric characters'),
            ),
          ),
        );
        expect(
          service.lastError.value,
          'Party code must be 6 alphanumeric characters',
        );
      }

      service.leaveParty(notifyServer: false);
    });

    test(
        'normalizeServerUrl and isValidServerUrl handle schemes and trailing slashes',
        () {
      expect(
        ListenTogetherService.normalizeServerUrl('wss://party.pulsr.app///'),
        'https://party.pulsr.app',
      );
      expect(
        ListenTogetherService.normalizeServerUrl('ws://127.0.0.1:8080/'),
        'http://127.0.0.1:8080',
      );
      expect(
        ListenTogetherService.normalizeServerUrl('party.pulsr.app/'),
        'https://party.pulsr.app',
      );
      expect(ListenTogetherService.normalizeServerUrl('   '), '');

      expect(ListenTogetherService.isValidServerUrl(''), isFalse);
      expect(
        ListenTogetherService.isValidServerUrl('ftp://party.pulsr.app'),
        isFalse,
      );
      expect(
        ListenTogetherService.isValidServerUrl('https://party.pulsr.app'),
        isTrue,
      );
    });

    test(
        'isTerminalSessionFailure distinguishes terminal close codes from transient errors',
        () {
      expect(
          ListenTogetherService.isTerminalSessionFailure(null, 4001), isTrue);
      expect(
          ListenTogetherService.isTerminalSessionFailure(null, 4003), isTrue);
      expect(
          ListenTogetherService.isTerminalSessionFailure(null, 4004), isTrue);
      expect(
          ListenTogetherService.isTerminalSessionFailure(null, 1008), isTrue);
      expect(
        ListenTogetherService.isTerminalSessionFailure(
          Exception('HTTP status code: 401'),
        ),
        isTrue,
      );
      expect(
        ListenTogetherService.isTerminalSessionFailure(
          Exception('HTTP status code: 403'),
        ),
        isTrue,
      );
      expect(
        ListenTogetherService.isTerminalSessionFailure(
          Exception('HTTP status code: 404'),
        ),
        isTrue,
      );

      expect(
        ListenTogetherService.isTerminalSessionFailure(
          Exception('SocketException: Connection reset by peer'),
        ),
        isFalse,
      );
      expect(
          ListenTogetherService.isTerminalSessionFailure(null, 1006), isFalse);
      expect(
          ListenTogetherService.isTerminalSessionFailure(null, null), isFalse);
    });
  });

  group('ServerClock edge states', () {
    test(
        'ignores unsolicited, inverted, and >5000ms RTT samples and resets cleanly',
        () {
      var now = 1000;
      final clock = ServerClock(localNowMs: () => now);

      expect(clock.synced, isFalse);
      expect(clock.serverNowMs(), isNull);

      clock.record(1000, 5000, 1020);
      expect(clock.synced, isFalse);

      clock.registerPing(1000);
      expect(clock.hasPendingPing(1000), isTrue);
      clock.record(1000, 5000, 999);
      expect(clock.synced, isFalse);

      clock.record(1000, 5000, 6001);
      expect(clock.synced, isFalse);

      clock.record(1000, 5020, 1040);
      expect(clock.synced, isTrue);
      expect(clock.roundTripMs, 40);
      expect(clock.offsetMs, 4000);
      expect(clock.hasPendingPing(1000), isFalse);

      now = 2000;
      expect(clock.serverNowMs(), 6000);

      clock.reset();
      expect(clock.synced, isFalse);
      expect(clock.offsetMs, isNull);
      expect(clock.roundTripMs, 0);
      expect(clock.serverNowMs(), isNull);
    });
  });

  group('PartySyncController edge states', () {
    test(
        'requires two consecutive grey-band strikes, jumps immediately over seekThresholdMs, and clamps to durationMs',
        () {
      final controller = PartySyncController();

      final first = controller.evaluatePosition(
        localRenderMs: 1050,
        roomPositionMs: 1000,
        outputLatencyMs: 0,
      );
      expect(first.action, SyncAction.watch);
      expect(first.acts, isFalse);
      expect(first.strikes, 1);

      final second = controller.evaluatePosition(
        localRenderMs: 1050,
        roomPositionMs: 1000,
        outputLatencyMs: 0,
      );
      expect(second.action, SyncAction.seek);
      expect(second.acts, isTrue);
      expect(second.seekToMs, 1000);
      expect(controller.strikes, 0);

      final overshoot = controller.evaluatePosition(
        localRenderMs: 1500,
        roomPositionMs: 2950,
        outputLatencyMs: 200,
        durationMs: 3000,
      );
      expect(overshoot.action, SyncAction.seek);
      expect(overshoot.seekToMs, 3000);
    });

    test(
        'planStart starts immediately for past, tiny (<12ms), and stale (>2000ms) anchors',
        () {
      expect(
        PartySyncController.planStart(anchorServerMs: 900, nowServerMs: 1000)
            .startImmediately,
        isTrue,
      );
      expect(
        PartySyncController.planStart(anchorServerMs: 1005, nowServerMs: 1000)
            .startImmediately,
        isTrue,
      );
      expect(
        PartySyncController.planStart(anchorServerMs: 3500, nowServerMs: 1000)
            .startImmediately,
        isTrue,
      );

      final scheduled = PartySyncController.planStart(
        anchorServerMs: 1250,
        nowServerMs: 1000,
      );
      expect(scheduled.startImmediately, isFalse);
      expect(scheduled.wait, const Duration(milliseconds: 250));
      expect(scheduled.applied, const Duration(milliseconds: 250));
    });
  });

  group('PartySheet edge states', () {
    late _MockListenTogetherService partyService;
    late ValueNotifier<PartySnapshot?> snapshotNotifier;
    late ValueNotifier<PartyConnectionState> connectionNotifier;
    late ValueNotifier<PartyMember?> memberNotifier;
    late ValueNotifier<String?> errorNotifier;
    late ValueNotifier<bool> syncedNotifier;
    late ValueNotifier<int> rttNotifier;

    Widget buildSheet() {
      return MaterialApp(
        theme: AuraTheme.darkTheme,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: PartySheet()),
      );
    }

    setUp(() {
      partyService = _MockListenTogetherService();
      snapshotNotifier = ValueNotifier<PartySnapshot?>(null);
      connectionNotifier =
          ValueNotifier<PartyConnectionState>(PartyConnectionState.offline);
      memberNotifier = ValueNotifier<PartyMember?>(null);
      errorNotifier = ValueNotifier<String?>(null);
      syncedNotifier = ValueNotifier<bool>(false);
      rttNotifier = ValueNotifier<int>(0);

      when(() => partyService.partySnapshot).thenReturn(snapshotNotifier);
      when(() => partyService.connectionState).thenReturn(connectionNotifier);
      when(() => partyService.currentMember).thenReturn(memberNotifier);
      when(() => partyService.lastError).thenReturn(errorNotifier);
      when(() => partyService.clockSynced).thenReturn(syncedNotifier);
      when(() => partyService.roundTripMs).thenReturn(rttNotifier);
      when(() => partyService.inParty).thenReturn(false);
      when(() => partyService.isHost).thenReturn(false);
      when(() => partyService.getServerUrl())
          .thenAnswer((_) async => ListenTogetherService.defaultServerUrl);
      when(() => partyService.setCustomServerUrl(any()))
          .thenAnswer((_) async {});
      when(() => partyService.leaveParty()).thenAnswer((_) async {});
      when(() => partyService.retryReconnect()).thenReturn(null);
      when(() => partyService.joinParty(
            any(),
            nickname: any(named: 'nickname'),
          )).thenAnswer((_) async => 'ABC123');
      when(() => partyService.sendQueueRemove(
            any(),
            index: any(named: 'index'),
          )).thenReturn(null);

      getIt.registerSingleton<ListenTogetherService>(partyService);
    });

    tearDown(() async {
      snapshotNotifier.dispose();
      connectionNotifier.dispose();
      memberNotifier.dispose();
      errorNotifier.dispose();
      syncedNotifier.dispose();
      rttNotifier.dispose();
      await getIt.reset();
    });

    testWidgets('empty invite code does not call joinParty', (tester) async {
      await tester.pumpWidget(buildSheet());
      await tester.pumpAndSettle();

      await tester.tap(find.byType(PulsrButton));
      await tester.pump();

      verifyNever(() => partyService.joinParty(
            any(),
            nickname: any(named: 'nickname'),
          ));
    });

    testWidgets(
        'shows progress bar while connecting and wires retry button on offline error in party',
        (tester) async {
      const host = PartyMember(
        memberId: 'm_host',
        displayName: 'Host',
        isHost: true,
        connected: true,
      );
      const snap = PartySnapshot(
        code: 'ROOM42',
        maxMembers: 5,
        members: [host],
        playback: PartyPlayback(isPlaying: false),
      );

      when(() => partyService.inParty).thenReturn(true);
      when(() => partyService.isHost).thenReturn(true);
      snapshotNotifier.value = snap;
      memberNotifier.value = host;
      connectionNotifier.value = PartyConnectionState.connecting;

      await tester.pumpWidget(buildSheet());
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);

      connectionNotifier.value = PartyConnectionState.offline;
      errorNotifier.value = 'Connection lost';
      await tester.pump();

      expect(find.byType(LinearProgressIndicator), findsNothing);
      final retryBtn =
          find.byKey(const ValueKey<String>('party_retry_reconnect'));
      expect(retryBtn, findsOneWidget);

      await tester.tap(retryBtn);
      await tester.pump();
      verify(() => partyService.retryReconnect()).called(1);
    });

    testWidgets(
        'guest can remove queue item when hostOnlyControl is false but cannot toggle host lock or kick',
        (tester) async {
      const host = PartyMember(
        memberId: 'm_host',
        displayName: 'Host',
        isHost: true,
        connected: true,
      );
      const guest = PartyMember(
        memberId: 'm_guest',
        displayName: 'Guest',
        isHost: false,
        connected: true,
      );
      const upcoming = PartyTrack(
        videoId: 'vid_up',
        title: 'Shared Track',
        artist: 'Artist',
      );
      const snap = PartySnapshot(
        code: 'OPEN99',
        maxMembers: 5,
        hostOnlyControl: false,
        members: [host, guest],
        queue: PartyQueue(index: -1, items: [upcoming]),
      );

      when(() => partyService.inParty).thenReturn(true);
      when(() => partyService.isHost).thenReturn(false);
      snapshotNotifier.value = snap;
      memberNotifier.value = guest;
      connectionNotifier.value = PartyConnectionState.live;

      await tester.pumpWidget(buildSheet());
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey<String>('party_host_only_switch')),
          findsNothing);
      expect(find.byKey(const ValueKey<String>('party_kick_m_host')),
          findsNothing);
      expect(find.byKey(const ValueKey<String>('party_kick_m_guest')),
          findsNothing);

      final removeBtn =
          find.byKey(const ValueKey<String>('party_queue_remove_vid_up'));
      expect(removeBtn, findsOneWidget);
      await tester.tap(removeBtn);
      await tester.pump();

      verify(() => partyService.sendQueueRemove('vid_up', index: 0)).called(1);
    });
  });
}
