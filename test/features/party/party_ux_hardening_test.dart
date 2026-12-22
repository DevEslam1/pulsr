// test/features/party/party_ux_hardening_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:pulsr/data/party/listen_together_service.dart';
import 'package:pulsr/data/party/party_sync_controller.dart';

void main() {
  group('ListenTogetherService.terminalSessionFailureMessage', () {
    test('maps 4001 close code and 401 error to session expired message', () {
      const expected = 'Your party session expired. Please rejoin the party.';

      expect(
        ListenTogetherService.terminalSessionFailureMessage(null, 4001),
        expected,
      );
      expect(
        ListenTogetherService.terminalSessionFailureMessage(
          Exception('HTTP status code: 401'),
        ),
        expected,
      );
      expect(
        ListenTogetherService.terminalSessionFailureMessage(
          Exception('Unauthorized token'),
        ),
        expected,
      );
    });

    test('maps 4003, 1008 close codes and 403 error to removed/forbidden message',
        () {
      const expected =
          'You were removed from the party or do not have access.';

      expect(
        ListenTogetherService.terminalSessionFailureMessage(null, 4003),
        expected,
      );
      expect(
        ListenTogetherService.terminalSessionFailureMessage(null, 1008),
        expected,
      );
      expect(
        ListenTogetherService.terminalSessionFailureMessage(
          Exception('HTTP status code: 403'),
        ),
        expected,
      );
      expect(
        ListenTogetherService.terminalSessionFailureMessage(
          Exception('Forbidden'),
        ),
        expected,
      );
    });

    test('maps 4004 close code and 404 error to room ended message', () {
      const expected = 'This party no longer exists.';

      expect(
        ListenTogetherService.terminalSessionFailureMessage(null, 4004),
        expected,
      );
      expect(
        ListenTogetherService.terminalSessionFailureMessage(
          Exception('HTTP status code: 404'),
        ),
        expected,
      );
      expect(
        ListenTogetherService.terminalSessionFailureMessage(
          Exception('Party not found'),
        ),
        expected,
      );
    });

    test('falls back to generic ended message for network or unknown errors',
        () {
      const expected =
          'Your party session ended. Please rejoin or create a new party.';

      expect(
        ListenTogetherService.terminalSessionFailureMessage(
          Exception('SocketException: Connection reset by peer'),
        ),
        expected,
      );
      expect(
        ListenTogetherService.terminalSessionFailureMessage(null, null),
        expected,
      );
    });
  });

  group('PartySyncController deadbandMs configuration', () {
    test('defaults to audibleDeadbandMs (15ms)', () {
      final controller = PartySyncController();
      expect(PartySyncController.audibleDeadbandMs, 15);
      expect(controller.deadbandMs, 15);

      final insideDefault = controller.evaluatePosition(
        localRenderMs: 1015,
        roomPositionMs: 1000,
        outputLatencyMs: 0,
      );
      expect(insideDefault.action, SyncAction.none);
      expect(insideDefault.strikes, 0);

      final outsideDefault = controller.evaluatePosition(
        localRenderMs: 1020,
        roomPositionMs: 1000,
        outputLatencyMs: 0,
      );
      expect(outsideDefault.action, SyncAction.watch);
      expect(outsideDefault.strikes, 1);
    });

    test('respects custom deadbandMs (35ms)', () {
      final controller = PartySyncController(deadbandMs: 35);
      expect(controller.deadbandMs, 35);

      final insideCustom = controller.evaluatePosition(
        localRenderMs: 1030,
        roomPositionMs: 1000,
        outputLatencyMs: 0,
      );
      expect(insideCustom.action, SyncAction.none);
      expect(insideCustom.strikes, 0);

      final atCustomBoundary = controller.evaluatePosition(
        localRenderMs: 1035,
        roomPositionMs: 1000,
        outputLatencyMs: 0,
      );
      expect(atCustomBoundary.action, SyncAction.none);
      expect(atCustomBoundary.strikes, 0);

      final outsideCustom = controller.evaluatePosition(
        localRenderMs: 1036,
        roomPositionMs: 1000,
        outputLatencyMs: 0,
      );
      expect(outsideCustom.action, SyncAction.watch);
      expect(outsideCustom.strikes, 1);
    });
  });
}
