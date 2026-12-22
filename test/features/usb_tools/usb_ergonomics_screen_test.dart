// test/features/usb_tools/usb_ergonomics_screen_test.dart
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulsr/core/theme/aura_theme.dart';
import 'package:pulsr/data/services/usb_exclusive_service.dart';
import 'package:pulsr/features/usb_tools/usb_ergonomics_screen.dart';
import 'package:pulsr/features/usb_tools/usb_ergonomics_service.dart';
import 'package:pulsr/features/usb_tools/usb_ergonomics_strings.dart';
import 'package:pulsr/features/usb_tools/usb_quirk_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeChannel {
  final List<MethodCall> calls = <MethodCall>[];
  Map<String, Object?> replies = <String, Object?>{
    UsbErgonomicsService.applyMethod: <String, Object?>{'ok': true},
    UsbErgonomicsService.probeMethod: <String, Object?>{'mbps': 480.0},
    UsbErgonomicsService.hidMethod: <String, Object?>{
      'claimed': true,
      'consumerControl': true,
    },
    UsbErgonomicsService.resetAltMethod: <String, Object?>{'ok': true},
  };

  Future<Object?> invoke(MethodCall call) async {
    calls.add(call);
    return replies[call.method];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late StreamController<UsbExclusiveStatus> controller;
  late _FakeChannel fake;
  late UsbQuirkStore store;

  const attachedStatus = UsbExclusiveStatus(
    attached: true,
    permitted: true,
    deviceId: 7,
    vendorId: 0x1d6b,
    productId: 0x0104,
    deviceName: 'Test DAC',
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    store = UsbQuirkStore(prefs: prefs);
    controller = StreamController<UsbExclusiveStatus>.broadcast();
    fake = _FakeChannel();
  });

  tearDown(() async {
    await controller.close();
  });

  Future<void> pumpScreen(
    WidgetTester tester, {
    required UsbErgonomicsService service,
    Future<void> Function(String json)? onExportJson,
  }) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AuraTheme.darkTheme,
        home: UsbErgonomicsScreen(
          service: service,
          onExportJson: onExportJson,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('renders empty state when no DAC is attached and refreshes',
      (tester) async {
    var reads = 0;
    final service = UsbErgonomicsService(
      store: store,
      statusStream: controller.stream,
      statusReader: () async {
        reads++;
        return const UsbExclusiveStatus(attached: false, permitted: false);
      },
      invoker: fake.invoke,
    );
    addTearDown(service.dispose);

    await pumpScreen(tester, service: service);

    expect(find.text(UsbErgonomicsStrings.noDeviceTitle), findsOneWidget);
    expect(find.text(UsbErgonomicsStrings.refreshAction), findsOneWidget);

    await tester.tap(find.text(UsbErgonomicsStrings.refreshAction));
    await tester.pump();

    expect(reads, 2);
  });

  testWidgets(
      'renders attached device summary, probes bus speed, saves and deletes',
      (tester) async {
    final service = UsbErgonomicsService(
      store: store,
      statusStream: controller.stream,
      statusReader: () async => attachedStatus,
      invoker: fake.invoke,
    );
    addTearDown(service.dispose);

    String? exportedJson;
    await pumpScreen(
      tester,
      service: service,
      onExportJson: (json) async => exportedJson = json,
    );

    expect(find.text('Test DAC'), findsOneWidget);
    expect(
      find.text(UsbErgonomicsStrings.ids(0x1d6b, 0x0104)),
      findsOneWidget,
    );
    expect(find.text(UsbErgonomicsStrings.noProfileStored), findsOneWidget);

    await tester.tap(find.text(UsbErgonomicsStrings.saveAction));
    await tester.pumpAndSettle();
    expect(find.text(UsbErgonomicsStrings.saved), findsOneWidget);
    expect(store.profileForDevice(0x1d6b, 0x0104), isNotNull);

    await tester.tap(find.text(UsbErgonomicsStrings.probeAction));
    await tester.pumpAndSettle();
    expect(find.text(UsbErgonomicsStrings.busSpeed(480.0)), findsOneWidget);

    await tester.tap(find.byTooltip(UsbErgonomicsStrings.exportTooltip));
    await tester.pump();
    expect(exportedJson, contains('"vid": 7531'));

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text(UsbErgonomicsStrings.deleteAction));
    await tester.pumpAndSettle();
    expect(find.text(UsbErgonomicsStrings.deleted), findsOneWidget);
    expect(store.profileForDevice(0x1d6b, 0x0104), isNull);
  });

  testWidgets('hides export icon when onExportJson is null', (tester) async {
    final service = UsbErgonomicsService(
      store: store,
      statusStream: controller.stream,
      statusReader: () async =>
          const UsbExclusiveStatus(attached: false, permitted: false),
      invoker: fake.invoke,
    );
    addTearDown(service.dispose);

    await pumpScreen(tester, service: service);

    expect(find.byTooltip(UsbErgonomicsStrings.copyTooltip), findsOneWidget);
    expect(find.byTooltip(UsbErgonomicsStrings.exportTooltip), findsNothing);
  });

  testWidgets('shows snackbar error when bus speed probe returns null',
      (tester) async {
    fake.replies[UsbErgonomicsService.probeMethod] = null;
    final service = UsbErgonomicsService(
      store: store,
      statusStream: controller.stream,
      statusReader: () async => attachedStatus,
      invoker: fake.invoke,
    );
    addTearDown(service.dispose);

    await pumpScreen(tester, service: service);

    await tester.tap(find.text(UsbErgonomicsStrings.probeAction));
    await tester.pumpAndSettle();

    expect(
      find.text(UsbErgonomicsStrings.busSpeedUnavailable),
      findsWidgets,
    );
  });
}
