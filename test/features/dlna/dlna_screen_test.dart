// Screen smoke tests: discovery wiring, 48 dp targets, semantics labels, the
// error banner retry, casting actions, and the now-playing transport controls.
// A stub service keeps the widget layer free of sockets and timers.
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulsr/core/errors/app_error.dart';
import 'package:pulsr/features/dlna/dlna_renderer_service.dart';
import 'package:pulsr/features/dlna/dlna_screen.dart';
import 'package:pulsr/features/dlna/dlna_strings.dart';
import 'package:pulsr/features/dlna/upnp_device.dart';

import '../../data/visualizer/fake_file_picker.dart';

final UpnpDeviceDescription _device = UpnpDeviceDescription(
  friendlyName: 'Mock Renderer',
  modelName: 'Pulsr Test',
  udn: 'uuid:mock-renderer',
  deviceType: 'urn:schemas-upnp-org:device:MediaRenderer:1',
  location: Uri.parse('http://192.168.1.5:5555/description.xml'),
  avTransportControlUrl: Uri.parse('http://192.168.1.5:5555/control/avt'),
);

class _StubRendererService extends DlnaRendererService {
  _StubRendererService({this.error}) : super();

  AppError? error;
  final List<String> castPaths = <String>[];
  bool disposed = false;

  DlnaState _current = DlnaState.idle;
  List<UpnpDeviceDescription> _deviceList = const <UpnpDeviceDescription>[];
  UpnpDeviceDescription? _selected;
  String? _title;
  Duration _position = Duration.zero;

  @override
  DlnaState get state => _current;

  @override
  List<UpnpDeviceDescription> get devices => _deviceList;

  @override
  UpnpDeviceDescription? get selectedDevice => _selected;

  @override
  String? get nowPlayingTitle => _title;

  @override
  Duration get position => _position;

  @override
  Duration get duration => const Duration(minutes: 3);

  @override
  AppError? get lastError => error;

  @override
  Future<void> discover() async {
    error = null;
    _deviceList = <UpnpDeviceDescription>[_device];
    _current = DlnaState.idle;
    notifyListeners();
  }

  @override
  Future<void> select(UpnpDeviceDescription device) async {
    _selected = device;
    _current = DlnaState.stopped;
    notifyListeners();
  }

  @override
  Future<void> playFile(
    String path, {
    String? title,
    String? artist,
    String? album,
    Duration? duration,
  }) async {
    castPaths.add(path);
    _title = title ?? 'Stub Song';
    _current = DlnaState.playing;
    notifyListeners();
  }

  @override
  Future<void> pause() async {
    _current = DlnaState.paused;
    notifyListeners();
  }

  @override
  Future<void> resume() async {
    _current = DlnaState.playing;
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    _current = DlnaState.stopped;
    _title = null;
    notifyListeners();
  }

  @override
  Future<void> seek(Duration target) async {
    _position = target;
    notifyListeners();
  }

  @override
  Future<void> retry() async {
    final path = castPaths.isEmpty ? null : castPaths.last;
    if (path != null) {
      await playFile(path);
      return;
    }
    await discover();
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}

void main() {
  testWidgets('scans, lists a device, and connects with a 48dp scan target',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final service = _StubRendererService();
    addTearDown(service.dispose);

    await tester.pumpWidget(MaterialApp(home: DlnaScreen(service: service)));

    expect(find.bySemanticsLabel(DlnaStrings.scanSemantics), findsOneWidget);
    expect(
      tester.getSize(find.byType(FilledButton)).height,
      greaterThanOrEqualTo(48.0),
    );

    await tester.tap(find.text(DlnaStrings.scan));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Mock Renderer'), findsOneWidget);
    expect(find.text('Pulsr Test'), findsOneWidget);

    await tester.tap(find.text(DlnaStrings.connect));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(DlnaStrings.connected), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('shows the error banner and retries discovery', (tester) async {
    final service = _StubRendererService(
      error: GenericAppError(
        code: 'DLNA_NO_DEVICE',
        userMessage: 'Select a DLNA renderer first.',
      ),
    );
    addTearDown(service.dispose);

    await tester.pumpWidget(MaterialApp(home: DlnaScreen(service: service)));

    expect(find.text(DlnaStrings.errorTitle), findsOneWidget);
    expect(find.text('Select a DLNA renderer first.'), findsOneWidget);

    await tester.tap(find.text(DlnaStrings.retry));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Mock Renderer'), findsOneWidget);
  });

  testWidgets('now-playing card exposes 48dp pause and stop controls',
      (tester) async {
    final service = _StubRendererService();
    addTearDown(service.dispose);
    await service.discover();
    await service.select(_device);
    await service.playFile('/tmp/song.mp3', title: 'Widget Song');

    await tester.pumpWidget(MaterialApp(home: DlnaScreen(service: service)));

    expect(find.text('Widget Song'), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);

    final pause = find.byTooltip(DlnaStrings.pause);
    final stop = find.byTooltip(DlnaStrings.stop);
    expect(pause, findsOneWidget);
    expect(stop, findsOneWidget);
    expect(tester.getSize(pause).height, greaterThanOrEqualTo(48.0));
    expect(tester.getSize(stop).height, greaterThanOrEqualTo(48.0));

    await tester.tap(pause);
    await tester.pump();
    expect(find.byTooltip(DlnaStrings.resume), findsOneWidget);
    expect(
      find.text(DlnaStrings.stateLabel(DlnaState.paused)),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip(DlnaStrings.resume));
    await tester.pump();
    expect(find.byTooltip(DlnaStrings.pause), findsOneWidget);
  });

  testWidgets(
      'casts a picked local file and hides the current-track action '
      'without a local handler path', (tester) async {
    // Real file IO must run outside the widget test's fake-async zone.
    final pickedPath = (await tester.runAsync(() async {
      final tempDir =
          await Directory.systemTemp.createTemp('pulsr_dlna_screen_');
      final file = File(
        '${tempDir.path}${Platform.pathSeparator}picked.mp3',
      )..writeAsBytesSync(<int>[1, 2, 3]);
      addTearDown(() => tempDir.deleteSync(recursive: true));
      return file.path;
    }))!;
    FilePickerPlatform.instance =
        FakeFilePickerPlatform(result: () => FakePlatformFile(pickedPath));

    final service = _StubRendererService();
    addTearDown(service.dispose);
    await service.discover();
    await service.select(_device);

    await tester.pumpWidget(MaterialApp(home: DlnaScreen(service: service)));
    expect(find.text(DlnaStrings.castFile), findsOneWidget);
    expect(find.text(DlnaStrings.castCurrentTrack), findsNothing);
    expect(
      tester
          .getSize(
            find.widgetWithText(OutlinedButton, DlnaStrings.castFile),
          )
          .height,
      greaterThanOrEqualTo(48.0),
    );

    await tester.tap(find.text(DlnaStrings.castFile));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(service.castPaths, <String>[pickedPath]);
    expect(find.text('picked'), findsOneWidget);
  });

  testWidgets('does not dispose an injected app-scoped service',
      (tester) async {
    final service = _StubRendererService();

    await tester.pumpWidget(MaterialApp(home: DlnaScreen(service: service)));
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump();

    expect(service.disposed, isFalse);

    // The app still owns the service; it can keep notifying after the screen
    // is gone.
    service.addListener(() {});
    service.dispose();
  });

  testWidgets(
      'screen back navigation keeps shared singleton alive and shows controls during buffering or missing title',
      (tester) async {
    DlnaRendererService.resetSharedForTest();
    addTearDown(DlnaRendererService.resetSharedForTest);

    final shared = DlnaRendererService.shared;
    var popped = false;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => ElevatedButton(
            onPressed: () async {
              await context.push<void>('/dlna');
              popped = true;
            },
            child: const Text('Open'),
          ),
        ),
        GoRoute(
          path: '/dlna',
          builder: (context, state) => const DlnaScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(identical(DlnaRendererService.shared, shared), isTrue);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(popped, isTrue);
    // Shared singleton remains alive for active casts across back navigation.
    expect(() => shared.addListener(() {}), returnsNormally);

    // Controls remain rendered when playing without a local title.
    final namelessPlaying = _NamelessPlayingStub();
    addTearDown(namelessPlaying.dispose);
    await tester
        .pumpWidget(MaterialApp(home: DlnaScreen(service: namelessPlaying)));
    expect(find.byTooltip(DlnaStrings.stop), findsOneWidget);
  });
}

class _NamelessPlayingStub extends _StubRendererService {
  @override
  UpnpDeviceDescription? get selectedDevice => _device;

  @override
  DlnaState get state => DlnaState.buffering;

  @override
  String? get nowPlayingTitle => null;
}
