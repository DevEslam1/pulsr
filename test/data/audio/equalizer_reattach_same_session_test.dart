import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulsr/core/constants/channels.dart';
import 'package:pulsr/data/audio/equalizer_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const effectsChannel = MethodChannel(PulsrChannels.audioEffects);
  final log = <MethodCall>[];

  setUp(() {
    log.clear();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(effectsChannel, (call) async {
      log.add(call);
      return true;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(effectsChannel, null);
  });

  test('reapplyToSession skips destructive releaseEffects on same session ID',
      () async {
    final manager = EqualizerManager();
    await manager.init();
    log.clear();

    // First attach to session 42 -> must release any prior session and attach.
    await manager.reapplyToSession(42);
    expect(log.where((c) => c.method == 'releaseEffects').length, 1);
    expect(
      log.any((c) =>
          c.method == 'setAudioSessionId' &&
          c.arguments.toString().contains('42')),
      isTrue,
    );

    // Second attach to the SAME session 42 -> must NOT call releaseEffects().
    log.clear();
    await manager.reapplyToSession(42);
    expect(log.where((c) => c.method == 'releaseEffects').length, 0);
    expect(
      log.any((c) =>
          c.method == 'setAudioSessionId' &&
          c.arguments.toString().contains('42')),
      isTrue,
    );

    // Switching to a NEW session 99 -> must call releaseEffects() again.
    log.clear();
    await manager.reapplyToSession(99);
    expect(log.where((c) => c.method == 'releaseEffects').length, 1);
    expect(
      log.any((c) =>
          c.method == 'setAudioSessionId' &&
          c.arguments.toString().contains('99')),
      isTrue,
    );
  });
}
