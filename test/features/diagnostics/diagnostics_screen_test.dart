// test/features/diagnostics/diagnostics_screen_test.dart
//
// Widget tests for DiagnosticsScreen: error/retry flow, bundle card rendering
// (device, counters, DSP stages, log tail truncation), safe-mode enter/exit,
// self-test pass/failure, and export/dispose cleanup guarantees.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulsr/core/theme/aura_theme.dart';
import 'package:pulsr/features/diagnostics/diagnostics_bundle_service.dart';
import 'package:pulsr/features/diagnostics/diagnostics_screen.dart';
import 'package:pulsr/features/diagnostics/diagnostics_strings.dart';
import 'package:pulsr/features/diagnostics/safe_mode_controller.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeDiagnosticsBundleService extends DiagnosticsBundleService {
  _FakeDiagnosticsBundleService({
    required super.prefs,
    required this.bundle,
  });

  DiagnosticsBundle bundle;
  Object? buildError;
  int buildCalls = 0;
  int exportCalls = 0;
  int cleanupCalls = 0;

  @override
  Future<DiagnosticsBundle> build() async {
    buildCalls++;
    final error = buildError;
    if (error != null) throw error;
    return bundle;
  }

  @override
  Future<List<XFile>> export({DiagnosticsBundle? bundle}) async {
    exportCalls++;
    throw const DiagnosticsBundleError(
      code: 'export-boom',
      userMessage: 'disk full',
    );
  }

  @override
  Future<void> cleanupExport() async {
    cleanupCalls++;
  }
}

DiagnosticsBundle _makeBundle({
  Map<String, Object?> usb = const <String, Object?>{'status': 'unavailable'},
  List<Map<String, Object?>> dspStages = const <Map<String, Object?>>[],
  Map<String, Object?> outputPathCounters = const <String, Object?>{
    'reported': false,
    'paths': <String, Object?>{},
  },
  List<String> logLines = const <String>[],
}) {
  return DiagnosticsBundle(
    generatedAt: DateTime.utc(2026, 3, 1, 12, 30, 45),
    app: const <String, Object?>{
      'appVersion': '2.0.0',
      'platform': 'android',
      'buildMode': 'debug',
    },
    outputDevice: const <String, Object?>{'name': 'Test DAC'},
    usb: usb,
    dspStages: dspStages,
    outputPathCounters: outputPathCounters,
    logLines: logLines,
    preferences: const <String, Object?>{'eq_enabled': true},
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late SafeModeController safeMode;

  setUp(() async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
    safeMode = SafeModeController(prefs: prefs);
  });

  Future<void> pumpScreen(
    WidgetTester tester, {
    required _FakeDiagnosticsBundleService bundleService,
    String? Function()? deviceLabel,
    String Function()? deviceKey,
    Future<String> Function()? selfTest,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AuraTheme.darkTheme,
        home: DiagnosticsScreen(
          bundleService: bundleService,
          safeMode: safeMode,
          deviceLabel: deviceLabel,
          deviceKey: deviceKey,
          selfTest: selfTest,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('error state displays message and retry recovers',
      (tester) async {
    final service = _FakeDiagnosticsBundleService(
      prefs: prefs,
      bundle: _makeBundle(),
    )..buildError = DiagnosticsBundleError(
        code: 'build-fail',
        userMessage: DiagnosticsStrings.errorSubtitle,
      );

    await pumpScreen(tester, bundleService: service);
    expect(find.text(DiagnosticsStrings.errorTitle), findsOneWidget);
    expect(find.text(DiagnosticsStrings.errorSubtitle), findsOneWidget);

    service.buildError = null;
    await tester.tap(find.text(DiagnosticsStrings.retry));
    await tester.pumpAndSettle();

    expect(service.buildCalls, 2);
    expect(find.text(DiagnosticsStrings.deviceTitle), findsOneWidget);
    expect(find.text(DiagnosticsStrings.deviceUnknown), findsOneWidget);
    expect(
      find.text(DiagnosticsStrings.appSummary('2.0.0', 'android', 'debug')),
      findsOneWidget,
    );
    expect(find.text(DiagnosticsStrings.usbUnavailable), findsOneWidget);
  });

  testWidgets('renders counters, DSP stages, and last 6 log lines',
      (tester) async {
    final service = _FakeDiagnosticsBundleService(
      prefs: prefs,
      bundle: _makeBundle(
        usb: const <String, Object?>{'vid': 1, 'pid': 2},
        dspStages: const <Map<String, Object?>>[
          <String, Object?>{'stage': 'equalizer', 'enabled': true},
          <String, Object?>{'stage': 'crossfeed', 'enabled': false},
        ],
        outputPathCounters: const <String, Object?>{
          'reported': true,
          'paths': <String, Object?>{
            'aaudio': <String, Object?>{'xruns': 2, 'underruns': 1},
          },
        },
        logLines: List<String>.generate(8, (i) => 'log-line-$i'),
      ),
    );

    await pumpScreen(
      tester,
      bundleService: service,
      deviceLabel: () => 'FiiO KA17',
    );

    expect(find.text('FiiO KA17'), findsOneWidget);
    expect(find.text('2 USB fields reported'), findsOneWidget);
    expect(find.text(DiagnosticsStrings.counterSummary(2, 1)), findsOneWidget);
    expect(find.text(DiagnosticsStrings.dspSummary(1, 2)), findsOneWidget);
    expect(find.text('equalizer'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('log-line-7'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('log-line-0'), findsNothing);
    expect(find.text('log-line-1'), findsNothing);
    expect(find.text('log-line-2'), findsOneWidget);
    expect(find.text('log-line-7'), findsOneWidget);
  });

  testWidgets('safe mode card enters and exits safe mode for active device',
      (tester) async {
    const key = 'usb_test_dac';
    await safeMode.recordFailure(key, 'stream died');

    final service = _FakeDiagnosticsBundleService(
      prefs: prefs,
      bundle: _makeBundle(),
    );

    await pumpScreen(
      tester,
      bundleService: service,
      deviceKey: () => key,
    );

    await tester.scrollUntilVisible(
      find.text(DiagnosticsStrings.safeModeEnter),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text(DiagnosticsStrings.safeModeEnter));
    await tester.pumpAndSettle();
    expect(find.text(DiagnosticsStrings.safeModeOff), findsOneWidget);
    expect(find.text(DiagnosticsStrings.safeModeFailures(1)), findsOneWidget);
    expect(find.text('stream died'), findsOneWidget);

    await tester.tap(find.text(DiagnosticsStrings.safeModeEnter));
    await tester.pumpAndSettle();
    expect(safeMode.isFallbackActive(key), isTrue);
    expect(find.text(DiagnosticsStrings.safeModeOn), findsOneWidget);
    expect(find.text(DiagnosticsStrings.safeModeEntered), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text(DiagnosticsStrings.safeModeExit));
    await tester.pumpAndSettle();
    expect(safeMode.isFallbackActive(key), isFalse);
    expect(find.text(DiagnosticsStrings.safeModeOff), findsOneWidget);
    expect(find.text(DiagnosticsStrings.safeModeExited), findsOneWidget);
  });

  testWidgets('self-test displays pass result and formats thrown AppError',
      (tester) async {
    final service = _FakeDiagnosticsBundleService(
      prefs: prefs,
      bundle: _makeBundle(),
    );
    var shouldThrow = false;

    await pumpScreen(
      tester,
      bundleService: service,
      selfTest: () async {
        if (shouldThrow) {
          throw const DiagnosticsBundleError(
            code: 'self-test-fail',
            userMessage: 'probe timeout',
          );
        }
        return 'all checks green';
      },
    );

    await tester.scrollUntilVisible(
      find.text(DiagnosticsStrings.selfTestAction),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.text(DiagnosticsStrings.selfTestAction));
    await tester.pumpAndSettle();
    expect(find.text('all checks green'), findsOneWidget);

    shouldThrow = true;
    await tester.tap(find.text(DiagnosticsStrings.selfTestAction));
    await tester.pumpAndSettle();
    expect(
      find.text(DiagnosticsStrings.selfTestFailed('probe timeout')),
      findsOneWidget,
    );
  });

  testWidgets('export failure cleans up and dispose triggers cleanupExport',
      (tester) async {
    final service = _FakeDiagnosticsBundleService(
      prefs: prefs,
      bundle: _makeBundle(),
    );

    await pumpScreen(tester, bundleService: service);

    await tester.scrollUntilVisible(
      find.text(DiagnosticsStrings.exportAction),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text(DiagnosticsStrings.exportAction));
    await tester.pumpAndSettle();

    expect(service.exportCalls, 1);
    expect(service.cleanupCalls, greaterThanOrEqualTo(1));
    expect(find.text(DiagnosticsStrings.exportFailed), findsOneWidget);

    final cleanupBeforeDispose = service.cleanupCalls;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(service.cleanupCalls, greaterThan(cleanupBeforeDispose));
  });
}
