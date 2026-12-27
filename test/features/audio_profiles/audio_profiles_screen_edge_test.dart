// test/features/audio_profiles/audio_profiles_screen_edge_test.dart
//
// Edge-case widget tests for AudioProfilesScreen: empty/error/retry states,
// capture validation, apply/delete confirmation & failure paths, default
// missing handling, share/export cleanup, and import failure handling.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulsr/core/theme/aura_theme.dart';
import 'package:pulsr/features/audio_profiles/audio_profile.dart';
import 'package:pulsr/features/audio_profiles/audio_profile_service.dart';
import 'package:pulsr/features/audio_profiles/audio_profile_strings.dart';
import 'package:pulsr/features/audio_profiles/audio_profiles_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAudioProfileService extends AudioProfileService {
  _FakeAudioProfileService({
    required super.prefs,
    List<AudioProfile>? profiles,
  }) : profiles = List<AudioProfile>.of(profiles ?? const <AudioProfile>[]);

  final List<AudioProfile> profiles;
  final List<String> deletedIds = <String>[];
  final List<String> appliedIds = <String>[];
  final List<File> cleanedExports = <File>[];
  String? _defaultId;
  int listCalls = 0;
  int captureCalls = 0;
  int exportCalls = 0;
  String? lastCapturedName;
  String? lastCapturedDevice;
  Object? listError;
  Object? deleteError;
  bool defaultSaveResult = true;
  AudioProfileApplyReport? nextApplyReport;
  File? nextExportFile;

  @override
  String? get defaultProfileId => _defaultId;

  @override
  Future<List<AudioProfile>> list() async {
    listCalls++;
    final error = listError;
    if (error != null) throw error;
    return List<AudioProfile>.of(profiles);
  }

  @override
  Future<bool> setGlobalDefaults(String? profileId) async {
    if (!defaultSaveResult) return false;
    _defaultId = profileId;
    return true;
  }

  @override
  Future<AudioProfile> captureCurrent(
    String name, {
    int? deviceVid,
    int? devicePid,
    String? deviceName,
  }) async {
    captureCalls++;
    lastCapturedName = name;
    lastCapturedDevice = deviceName;
    final created = AudioProfile(
      id: 'ap_captured_$captureCalls',
      name: name,
      createdAt: DateTime.utc(2026, 2, 1),
      appVersion: '1.0.0',
      deviceName: deviceName,
    );
    profiles.insert(0, created);
    return created;
  }

  @override
  Future<AudioProfileApplyReport> apply(AudioProfile profile) async {
    appliedIds.add(profile.id);
    return nextApplyReport ??
        AudioProfileApplyReport(
          results: const <String, AudioProfileApplyStatus>{
            'eq_enabled': AudioProfileApplyStatus.applied,
          },
          backupSaved: true,
        );
  }

  @override
  Future<void> delete(String id) async {
    final error = deleteError;
    if (error != null) throw error;
    deletedIds.add(id);
    profiles.removeWhere((p) => p.id == id);
    if (_defaultId == id) _defaultId = null;
  }

  @override
  Future<File> export(AudioProfile profile) async {
    exportCalls++;
    final file = nextExportFile;
    if (file != null) return file;
    throw StateError('nextExportFile not configured');
  }

  @override
  Future<bool> cleanupExport(File file) async {
    cleanedExports.add(file);
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late Directory tempDir;
  late AudioProfile sampleProfile;

  setUp(() async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
    tempDir = await Directory.systemTemp.createTemp('pulsr_ap_screen_edge_');
    sampleProfile = AudioProfile(
      id: 'ap_1',
      name: 'IEM Reference',
      createdAt: DateTime.utc(2026, 1, 15),
      appVersion: '1.2.3',
      deviceName: 'Qudelix-5K',
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> pumpScreen(
    WidgetTester tester,
    _FakeAudioProfileService service, {
    String? Function()? deviceLabel,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AuraTheme.darkTheme,
        home: AudioProfilesScreen(
          service: service,
          deviceLabel: deviceLabel,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('empty state shows fallback device label and capture CTA',
      (tester) async {
    final service = _FakeAudioProfileService(prefs: prefs);
    await pumpScreen(tester, service, deviceLabel: () => '   ');

    expect(find.text(AudioProfileStrings.deviceUnknown), findsOneWidget);
    expect(find.text(AudioProfileStrings.emptyTitle), findsOneWidget);
    expect(find.text(AudioProfileStrings.emptySubtitle), findsOneWidget);
    expect(find.text(AudioProfileStrings.captureAction), findsNWidgets(2));
  });

  testWidgets('error state renders message and retry recovers', (tester) async {
    final service = _FakeAudioProfileService(
      prefs: prefs,
      profiles: <AudioProfile>[sampleProfile],
    )..listError = AudioProfileStoreError(
        code: 'read-fail',
        userMessage: AudioProfileStrings.errorSubtitle,
      );

    await pumpScreen(tester, service);
    expect(find.text(AudioProfileStrings.errorTitle), findsOneWidget);
    expect(find.text(AudioProfileStrings.errorSubtitle), findsOneWidget);
    expect(service.listCalls, 1);

    service.listError = null;
    await tester.tap(find.text(AudioProfileStrings.retry));
    await tester.pumpAndSettle();

    expect(service.listCalls, 2);
    expect(find.text('IEM Reference'), findsOneWidget);
    expect(find.textContaining('Qudelix-5K'), findsOneWidget);
    expect(find.textContaining('v1.2.3'), findsOneWidget);
  });

  testWidgets('capture dialog validates blank name and saves valid name',
      (tester) async {
    final service = _FakeAudioProfileService(prefs: prefs);
    await pumpScreen(tester, service, deviceLabel: () => 'BTR7');

    await tester.tap(find.text(AudioProfileStrings.captureAction).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.text(AudioProfileStrings.captureConfirm));
    await tester.pumpAndSettle();

    expect(service.captureCalls, 0);
    // PulsrInputDialog stays open / blocks blank input instead of returning it.
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Night listening');
    await tester.tap(find.text(AudioProfileStrings.captureConfirm));
    await tester.pumpAndSettle();

    expect(service.captureCalls, 1);
    expect(service.lastCapturedName, 'Night listening');
    expect(service.lastCapturedDevice, 'BTR7');
    expect(find.text('Night listening'), findsOneWidget);
    expect(find.text(AudioProfileStrings.captureSaved), findsOneWidget);
  });

  testWidgets('apply dialog supports cancel and reports skipped keys',
      (tester) async {
    final service = _FakeAudioProfileService(
      prefs: prefs,
      profiles: <AudioProfile>[sampleProfile],
    )..nextApplyReport = AudioProfileApplyReport(
        results: const <String, AudioProfileApplyStatus>{
          'eq_enabled': AudioProfileApplyStatus.applied,
          'unknown_key': AudioProfileApplyStatus.skipped,
        },
        backupSaved: true,
      );

    await pumpScreen(tester, service);

    await tester.tap(find.byTooltip(AudioProfileStrings.applyTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AudioProfileStrings.cancelAction));
    await tester.pumpAndSettle();
    expect(service.appliedIds, isEmpty);

    await tester.tap(find.byTooltip(AudioProfileStrings.applyTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AudioProfileStrings.applyConfirm));
    await tester.pumpAndSettle();

    expect(service.appliedIds, <String>['ap_1']);
    expect(
      find.text(AudioProfileStrings.applyDoneWithSkipped(1, 1)),
      findsOneWidget,
    );
  });

  testWidgets('delete dialog supports cancel, confirm, and failure snackbar',
      (tester) async {
    final service = _FakeAudioProfileService(
      prefs: prefs,
      profiles: <AudioProfile>[sampleProfile],
    )..deleteError = AudioProfileStoreError(
        code: 'delete-boom',
        userMessage: AudioProfileStrings.deleteFailed,
      );

    await pumpScreen(tester, service);

    await tester.tap(find.byTooltip(AudioProfileStrings.deleteTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AudioProfileStrings.cancelAction));
    await tester.pumpAndSettle();
    expect(find.text('IEM Reference'), findsOneWidget);

    await tester.tap(find.byTooltip(AudioProfileStrings.deleteTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AudioProfileStrings.deleteConfirm));
    await tester.pumpAndSettle();
    expect(find.text(AudioProfileStrings.deleteFailed), findsOneWidget);
    expect(find.text('IEM Reference'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    service.deleteError = null;
    await tester.tap(find.byTooltip(AudioProfileStrings.deleteTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AudioProfileStrings.deleteConfirm));
    await tester.pumpAndSettle();
    expect(service.deletedIds, <String>['ap_1']);
    expect(find.text(AudioProfileStrings.deleted), findsOneWidget);
    expect(find.text(AudioProfileStrings.emptyTitle), findsOneWidget);
  });

  testWidgets('share cleans up exported file even when share sheet fails',
      (tester) async {
    const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(shareChannel, (_) async {
      throw PlatformException(code: 'share_failed', message: 'boom');
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(shareChannel, null);
    });

    final exportFile = File('${tempDir.path}/ap_1.json')
      ..writeAsStringSync(sampleProfile.toJsonString());
    final service = _FakeAudioProfileService(
      prefs: prefs,
      profiles: <AudioProfile>[sampleProfile],
    )..nextExportFile = exportFile;

    await pumpScreen(tester, service);

    await tester.tap(find.byTooltip(AudioProfileStrings.shareTooltip));
    await tester.pumpAndSettle();

    expect(service.exportCalls, 1);
    expect(
        service.cleanedExports.map((f) => f.path), <String>[exportFile.path]);
    expect(find.text(AudioProfileStrings.shareFailed), findsOneWidget);
  });

  testWidgets('import handles picker failure cleanly', (tester) async {
    final service = _FakeAudioProfileService(prefs: prefs);
    await pumpScreen(tester, service);

    await tester.tap(find.text(AudioProfileStrings.importAction));
    await tester.pumpAndSettle();

    expect(find.text(AudioProfileStrings.importFailed), findsOneWidget);
  });

  testWidgets('default picker shows error when target profile is missing',
      (tester) async {
    final service = _FakeAudioProfileService(
      prefs: prefs,
      profiles: <AudioProfile>[sampleProfile],
    )..defaultSaveResult = false;

    await pumpScreen(tester, service);

    await tester.tap(find.byTooltip(AudioProfileStrings.defaultTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text('IEM Reference').last);
    await tester.pumpAndSettle();

    expect(find.text(AudioProfileStrings.defaultMissing), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.star_border_rounded),
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            w.properties.label == AudioProfileStrings.defaultBadge,
      ),
      findsNothing,
    );
  });
}
