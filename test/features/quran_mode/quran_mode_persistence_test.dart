import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulsr/core/constants/prefs_keys.dart';
import 'package:pulsr/data/db/app_database.dart';
import 'package:pulsr/core/services/earbud_optimization_service.dart';
import 'package:pulsr/core/services/hires_audio_service.dart';
import 'package:pulsr/core/services/quran_mode_service.dart';
import 'package:pulsr/domain/models/audio_output_info.dart';
import 'package:pulsr/domain/models/eq_preset.dart';
import 'package:pulsr/domain/models/quran_mode_profile.dart';
import 'package:pulsr/domain/models/quran_style_tuning.dart';
import 'package:pulsr/features/player/cubit/controllers/player_controllers.dart';
import 'package:pulsr/features/player/cubit/managers/player_quran_manager.dart';
import 'package:pulsr/features/player/cubit/player_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/test_pulsr_audio_handler.dart';

class _FakeHiResAudioService extends HiResAudioService {
  final AudioOutputInfo _info;
  _FakeHiResAudioService(this._info);

  @override
  AudioOutputInfo? get currentOutputInfo => _info;

  @override
  Future<AudioOutputInfo> getAudioOutputInfo(
          {bool allowCached = false}) async =>
      _info;
}

/// Forces [detectEarbudCapabilities] onto its async path and lets a test hold
/// it open, so a state change can land while a Quran profile apply is awaiting.
class _GatedHiResAudioService extends HiResAudioService {
  final AudioOutputInfo _info;
  _GatedHiResAudioService(this._info);

  final List<Completer<void>> gates = [];

  @override
  AudioOutputInfo? get currentOutputInfo => null;

  @override
  Future<AudioOutputInfo> getAudioOutputInfo({bool allowCached = false}) async {
    final gate = Completer<void>();
    gates.add(gate);
    await gate.future;
    return _info;
  }
}

class _DelayedRestoreQuranModeService extends QuranModeService {
  final Completer<void> gate = Completer<void>();
  final QuranModeProfile profile;

  _DelayedRestoreQuranModeService(this.profile);

  @override
  Future<QuranModeProfile?> loadActiveProfile() async {
    await gate.future;
    return profile;
  }
}

class _RejectingQuranModeService extends QuranModeService {
  @override
  Future<void> setStyle(QuranReciterStyle style) async {
    throw StateError('Preference write rejected');
  }
}

/// Records the preamp/reverb values the Quran profile actually pushes down to
/// the engine, and mirrors [preampDb] back so the cubit's reconciliation reads
/// the same value it just applied.
class _QuranAudioHandler extends TestPulsrAudioHandler {
  double _preampDb = 0.0;
  final List<double> preampValues = [];

  @override
  double get preampDb => _preampDb;

  @override
  Future<void> setPreamp(double value) async {
    _preampDb = value;
    preampValues.add(value);
  }

  double? lastReverbWetDry;
  bool? lastReverbEnabled;
  bool? lastSaturationEnabled;
  double? lastSaturationMix;
  bool rejectSaturation = false;
  bool rejectReverb = false;
  AudioServiceShuffleMode? lastShuffleMode;

  @override
  Future<void> setSaturation(bool enabled,
      {double? drive,
      double? mix,
      double? tilt,
      int? mode,
      bool? multiband}) async {
    if (rejectSaturation) throw StateError('Native saturation rejected');
    lastSaturationEnabled = enabled;
    lastSaturationMix = mix;
  }

  @override
  Future<void> setReverb(bool enabled,
      {int? preset,
      double? wetDry,
      double? predelayMs,
      double? damping}) async {
    if (rejectReverb) throw StateError('Native reverb rejected');
    lastReverbEnabled = enabled;
    lastReverbWetDry = wetDry;
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    lastShuffleMode = shuffleMode;
  }
}

class _OutOfOrderSaturationHandler extends _QuranAudioHandler {
  final firstCallGate = Completer<void>();
  bool delayNextCall = false;

  @override
  Future<void> setSaturation(bool enabled,
      {double? drive,
      double? mix,
      double? tilt,
      int? mode,
      bool? multiband}) async {
    if (delayNextCall) {
      delayNextCall = false;
      await firstCallGate.future;
      throw StateError('First request failed late');
    }
    await super.setSaturation(enabled,
        drive: drive, mix: mix, tilt: tilt, mode: mode, multiband: multiband);
  }
}

class _OutOfOrderSpeedHandler extends _QuranAudioHandler {
  final firstCallGate = Completer<void>();
  bool delayNextCall = false;

  @override
  Future<void> setSpeedWithoutPersisting(double speed) async {
    if (delayNextCall) {
      delayNextCall = false;
      await firstCallGate.future;
      throw StateError('Speed request failed late');
    }
  }
}

PlayerPlaybackOptionsController _controller({
  required _QuranAudioHandler handler,
  required PlayerState Function() getState,
  required void Function(PlayerState) emit,
  QuranModeService? service,
  EarbudOptimizationService? earbudOptimizationService,
  HiResAudioService? hiResAudioService,
}) {
  return PlayerPlaybackOptionsController(
    audioHandler: handler,
    earbudOptimizationService: earbudOptimizationService,
    hiResAudioService: hiResAudioService,
    getState: getState,
    emit: emit,
    isClosed: () => false,
    quranManager: PlayerQuranManager(service: service),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Quran Mode persistence', () {
    test('stores personal tuning separately for each reciter style', () async {
      final service = QuranModeService();
      await service.setStyleTuning(
        QuranReciterStyle.murattal,
        const QuranStyleTuning(
          ambience: 0.2,
          warmth: 0.35,
          playbackSpeed: 0.75,
        ),
      );

      final murattal = await service.getStyleTuning(QuranReciterStyle.murattal);
      final tarawih = await service.getStyleTuning(QuranReciterStyle.tarawih);

      expect(murattal.ambience, 0.2);
      expect(murattal.warmth, 0.35);
      expect(murattal.playbackSpeed, 0.75);
      expect(tarawih.isEmpty, isTrue);
    });

    test('startup restore honors a style selected while restore is pending',
        () async {
      final service = _DelayedRestoreQuranModeService(
        QuranModeProfile.forStyle(QuranReciterStyle.sleepMode),
      );
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: service,
      );

      final restore = controller.restoreQuranMode();
      await pumpEventQueue();
      await controller.setQuranReciterStyle(QuranReciterStyle.studyMode);
      service.gate.complete();
      await restore;

      expect(state.isQuranModeEnabled, isTrue);
      expect(state.quranReciterStyle, QuranReciterStyle.studyMode);
      expect(state.eqPreset.name, contains('Study'));
    });

    test('does not keep an unpersisted reciter style in state', () async {
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: _RejectingQuranModeService(),
      );

      await controller.setQuranReciterStyle(QuranReciterStyle.tarawih);

      expect(state.quranReciterStyle, QuranReciterStyle.mujawwad);
      expect(
          state.errorMessage, contains('Failed to save Quran reciter style'));
    });

    test('enabling persists enabled + style and a fresh controller restores it',
        () async {
      final service = QuranModeService();
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: service,
      );

      await controller.setQuranModeEnabled(true);
      expect(await service.isEnabled(), isTrue);
      expect(state.isQuranModeEnabled, isTrue);

      controller.setQuranReciterStyle(QuranReciterStyle.sleepMode);
      await pumpEventQueue();
      expect(await service.getStyle(), QuranReciterStyle.sleepMode);
      expect(state.quranReciterStyle, QuranReciterStyle.sleepMode);

      // A fresh controller/manager models the next launch: it must load the
      // persisted selection and re-apply the saved profile.
      final restoredHandler = _QuranAudioHandler();
      var restoredState = const PlayerState();
      final restored = _controller(
        handler: restoredHandler,
        getState: () => restoredState,
        emit: (s) => restoredState = s,
        service: QuranModeService(),
      );
      await restored.restoreQuranMode();

      expect(restoredState.isQuranModeEnabled, isTrue);
      expect(restoredState.quranReciterStyle, QuranReciterStyle.sleepMode);
      expect(
        restoredHandler.preampDb,
        QuranModeProfile.forStyle(QuranReciterStyle.sleepMode).preampDb,
      );
    });

    test('disabled mode restores nothing on next launch', () async {
      SharedPreferences.setMockInitialValues({
        'quran_mode_enabled': false,
        'quran_reciter_style': 'tarawih',
      });

      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: QuranModeService(),
      );

      await controller.restoreQuranMode();

      expect(state.isQuranModeEnabled, isFalse);
      expect(handler.preampValues, isEmpty);
    });

    test('enabling Quran Mode defaults to Mujawwad (Tajweed) preset', () async {
      SharedPreferences.setMockInitialValues({});
      final service = QuranModeService();
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: service,
      );

      await controller.setQuranModeEnabled(true);
      expect(state.isQuranModeEnabled, isTrue);
      expect(state.quranReciterStyle, QuranReciterStyle.mujawwad);
      expect(await service.getStyle(), QuranReciterStyle.mujawwad);
    });

    test(
        'track change automatically activates Quran Mode for Quran recitations and deactivates for music',
        () async {
      SharedPreferences.setMockInitialValues({});
      final service = QuranModeService();
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: service,
      );

      final quranSong = SongsTableData(
        id: -1,
        title: 'إذاعة الشيخ محمود خليل الحصري',
        artist: 'Quran',
        album: '',
        durationMs: 0,
        path: 'https://stream.radiojar.com/hussary',
        source: SongSource.radio,
        isFavorite: false,
        isMissing: false,
        playCount: 0,
        lastPositionMs: 0,
        isDownloaded: false,
      );

      // Track change to Quran recitation:
      await controller.onCurrentSongChanged(quranSong);
      expect(state.isQuranModeEnabled, isTrue);
      expect(state.quranReciterStyle, QuranReciterStyle.mujawwad);

      // User changes style to tarawih:
      await controller.setQuranReciterStyle(QuranReciterStyle.tarawih);
      expect(state.quranReciterStyle, QuranReciterStyle.tarawih);
      expect(await service.getStyle(), QuranReciterStyle.tarawih);

      // Track change to pop music:
      final popSong = SongsTableData(
        id: 99,
        title: 'Pop Song',
        artist: 'Artist',
        album: 'Album',
        durationMs: 200000,
        path: '/music/song.mp3',
        source: SongSource.local,
        isFavorite: false,
        isMissing: false,
        playCount: 0,
        lastPositionMs: 0,
        isDownloaded: false,
      );
      await controller.onCurrentSongChanged(popSong);
      expect(state.isQuranModeEnabled, isFalse);

      // Track change back to Quran:
      await controller.onCurrentSongChanged(quranSong);
      expect(state.isQuranModeEnabled, isTrue);
      // Persisted user choice (tarawih) is kept!
      expect(state.quranReciterStyle, QuranReciterStyle.tarawih);
    });

    test(
        'manually enabling Quran Mode on radio disables on exit to local and restores local EQ',
        () async {
      final rockPreset =
          EqPreset.defaultPresets.firstWhere((p) => p.name == 'Rock');
      SharedPreferences.setMockInitialValues({
        PrefsKeys.eqPresetName: 'Rock',
        PrefsKeys.eqEnabled: true,
      });
      final service = QuranModeService();
      final handler = _QuranAudioHandler();

      final radioStation = SongsTableData(
        id: -2,
        title: 'Live Radio Stream',
        artist: 'Radio',
        album: '',
        durationMs: 0,
        path: 'https://stream.radiojar.com/station',
        source: SongSource.radio,
        isFavorite: false,
        isMissing: false,
        playCount: 0,
        lastPositionMs: 0,
        isDownloaded: false,
      );

      var state = PlayerState(
        playback: PlaybackSlice(currentSong: radioStation),
        dsp: DspSlice(
          eqPreset: rockPreset,
          isEqEnabled: true,
        ),
      );
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: service,
      );

      // User manually enables Quran Mode while on Radio.
      await controller.setQuranModeEnabled(true);
      expect(state.isQuranModeEnabled, isTrue);

      // User leaves Radio and plays a local song.
      final localSong = SongsTableData(
        id: 101,
        title: 'Local Track',
        artist: 'Local Artist',
        album: 'Local Album',
        durationMs: 180000,
        path: '/music/local.mp3',
        source: SongSource.local,
        isFavorite: false,
        isMissing: false,
        playCount: 0,
        lastPositionMs: 0,
        isDownloaded: false,
      );
      state = state.copyWith(
        playback: state.playback.copyWith(currentSong: localSong),
      );
      await controller.onCurrentSongChanged(localSong);

      expect(state.isQuranModeEnabled, isFalse);
      expect(state.isEqEnabled, isTrue);
      expect(state.eqPreset.name, 'Rock');
    });

    test(
        'switching from Quran radio to local/online music restores user music EQ preset and DSP settings',
        () async {
      final rockPreset =
          EqPreset.defaultPresets.firstWhere((p) => p.name == 'Rock');
      SharedPreferences.setMockInitialValues({
        PrefsKeys.eqPresetName: 'Rock',
        PrefsKeys.eqEnabled: true,
      });
      final service = QuranModeService();
      final handler = _QuranAudioHandler();
      var state = PlayerState(
        dsp: DspSlice(
          eqPreset: rockPreset,
          isEqEnabled: true,
        ),
      );
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: service,
      );

      final quranSong = SongsTableData(
        id: -1,
        title: 'إذاعة القرآن الكريم من القاهرة',
        artist: 'Islamic',
        album: '',
        durationMs: 0,
        path: 'https://stream.radiojar.com/8s5u5tpdtwzuv',
        source: SongSource.radio,
        isFavorite: false,
        isMissing: false,
        playCount: 0,
        lastPositionMs: 0,
        isDownloaded: false,
      );

      // Play Quran radio:
      await controller.onCurrentSongChanged(quranSong);
      expect(state.isQuranModeEnabled, isTrue);
      expect(state.eqPreset.name, contains('Quran'));

      // Play local / online music:
      final normalMusicSong = SongsTableData(
        id: 101,
        title: 'Normal Music Song',
        artist: 'Singer',
        album: 'Album',
        durationMs: 180000,
        path: '/storage/music/song.mp3',
        source: SongSource.local,
        isFavorite: false,
        isMissing: false,
        playCount: 0,
        lastPositionMs: 0,
        isDownloaded: false,
      );
      await controller.onCurrentSongChanged(normalMusicSong);

      // Must be deactivated and exact user EQ preset restored!
      expect(state.isQuranModeEnabled, isFalse);
      expect(state.isEqEnabled, isTrue);
      expect(state.eqPreset.name, 'Rock');
    });
  });

  group('Quran Mode regular profile actions', () {
    test('Quran learning speed does not overwrite normal playback preferences',
        () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(PrefsKeys.playbackSpeed, 1.25);
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: QuranModeService(),
      );
      await controller.setQuranModeEnabled(true);

      await controller.setQuranPlaybackSpeed(0.5);

      expect(state.playbackSpeed, 0.5);
      expect(prefs.getDouble(PrefsKeys.playbackSpeed), 1.25);
      expect(
          (await QuranModeService().getStyleTuning(state.quranReciterStyle))
              .playbackSpeed,
          0.5);
    });

    test('reset clears only the selected style personal adjustments', () async {
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final service = QuranModeService();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: service,
      );
      await controller.setQuranModeEnabled(true);
      await controller.setQuranAmbience(0.5);

      await controller.resetQuranProfile();

      expect((await service.getStyleTuning(state.quranReciterStyle)).isEmpty,
          isTrue);
      expect(state.reverbWetDry,
          QuranModeProfile.forStyle(state.quranReciterStyle).reverbWetDry);
    });

    test('successful profile retry clears the Quran audio error', () async {
      final handler = _QuranAudioHandler()..rejectReverb = true;
      var state = const PlayerState();
      final controller = _controller(
          handler: handler, getState: () => state, emit: (s) => state = s);
      await controller.setQuranModeEnabled(true);
      expect(state.errorMessage, contains('Failed to apply Quran'));
      handler.rejectReverb = false;
      await controller.reapplyQuranProfile();
      expect(state.errorMessage, isNull);
    });

    test('a late failed warmth request cannot roll back a newer value',
        () async {
      final handler = _OutOfOrderSaturationHandler();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
      );
      await controller.setQuranModeEnabled(true);

      handler.delayNextCall = true;
      final first = controller.setQuranWarmth(0.2);
      await pumpEventQueue();
      final second = controller.setQuranWarmth(0.5);
      await second;
      handler.firstCallGate.complete();
      await first;

      expect(state.saturationMix, 0.5);
      expect(state.isSaturationEnabled, isTrue);
    });

    test('late warmth failure cannot overwrite a newly selected style',
        () async {
      final handler = _OutOfOrderSaturationHandler();
      var state = const PlayerState();
      final controller = _controller(
          handler: handler, getState: () => state, emit: (s) => state = s);
      await controller.setQuranModeEnabled(true);
      handler.delayNextCall = true;
      final request = controller.setQuranWarmth(0.2);
      await pumpEventQueue();
      await controller.setQuranReciterStyle(QuranReciterStyle.murattal);
      final selectedDsp = state.dsp;
      handler.firstCallGate.complete();
      await request;
      expect(state.dsp, selectedDsp);
      expect(state.errorMessage, isNull);
    });

    test('late speed failure cannot roll back a newer learning speed',
        () async {
      final handler = _OutOfOrderSpeedHandler();
      var state = const PlayerState();
      final controller = _controller(
          handler: handler, getState: () => state, emit: (s) => state = s);
      await controller.setQuranModeEnabled(true);
      handler.delayNextCall = true;
      final request = controller.setQuranPlaybackSpeed(0.5);
      await pumpEventQueue();
      await controller.setQuranPlaybackSpeed(0.75);
      handler.firstCallGate.complete();
      await request;
      expect(state.playbackSpeed, 0.75);
      expect(state.errorMessage, isNull);
    });

    test('warmth activates a dry style, clamps, and zero disables processing',
        () async {
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
          handler: handler, getState: () => state, emit: (s) => state = s);
      await controller.setQuranModeEnabled(true);
      await controller.setQuranReciterStyle(QuranReciterStyle.murattal);
      expect(state.isSaturationEnabled, isFalse);
      await controller.setQuranWarmth(1.0);
      expect(state.isSaturationEnabled, isTrue);
      expect(state.saturationMix, 0.6);
      expect(handler.lastSaturationEnabled, isTrue);
      expect(handler.lastSaturationMix, 0.6);
      await controller.setQuranWarmth(0.0);
      expect(state.isSaturationEnabled, isFalse);
      expect(state.saturationMix, 0.0);
      expect(handler.lastSaturationEnabled, isFalse);
    });

    test('rejected warmth preserves the last accepted UI value', () async {
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
          handler: handler, getState: () => state, emit: (s) => state = s);
      await controller.setQuranModeEnabled(true);
      await controller.setQuranWarmth(0.2);
      handler.rejectSaturation = true;
      await controller.setQuranWarmth(0.6);
      expect(state.saturationMix, 0.2);
      expect(state.isSaturationEnabled, isTrue);
      expect(state.errorMessage, contains('Failed to set Quran vocal warmth'));
    });

    test('warmth ignores edits when Quran mode is off and non-finite values',
        () async {
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
          handler: handler, getState: () => state, emit: (s) => state = s);
      await controller.setQuranWarmth(0.4);
      expect(handler.lastSaturationMix, isNull);
      await controller.setQuranModeEnabled(true);
      final mix = state.saturationMix;
      await controller.setQuranWarmth(double.nan);
      expect(state.saturationMix, mix);
    });

    test('reset reapplies the Quran profile, not the pre-Quran snapshot',
        () async {
      final rock = EqPreset.defaultPresets.firstWhere((p) => p.name == 'Rock');
      final handler = _QuranAudioHandler();
      var state = PlayerState(dsp: DspSlice(eqPreset: rock));
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: QuranModeService(),
      );

      await controller.setQuranModeEnabled(true);
      final quranPresetName = state.eqPreset.name;
      expect(quranPresetName, contains('Quran'));

      await controller.reapplyQuranProfile();

      // Pre-fix this restored the captured "Rock" snapshot while still enabled.
      expect(state.isQuranModeEnabled, isTrue);
      expect(state.eqPreset.name, quranPresetName);
      expect(state.eqPreset.name, isNot(rock.name));
    });

    test('a style change during an in-flight apply is not reverted', () async {
      final output = AudioOutputInfo(
        deviceName: 'Wired',
        isUsbDac: false,
        sampleRate: 44100,
        bitDepth: 16,
        isBitPerfectActive: false,
      );
      final hiRes = _GatedHiResAudioService(output);
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: QuranModeService(),
        earbudOptimizationService: EarbudOptimizationService(),
        hiResAudioService: hiRes,
      );

      // The profile apply blocks while probing output capabilities.
      final enable = controller.setQuranModeEnabled(true);
      await pumpEventQueue();
      expect(hiRes.gates, isNotEmpty);

      // A style change lands while that apply is still awaiting.
      controller.setQuranReciterStyle(QuranReciterStyle.studyMode);
      await pumpEventQueue();
      expect(state.quranReciterStyle, QuranReciterStyle.studyMode);

      // Release every blocked probe so all applies complete.
      for (final gate in hiRes.gates) {
        if (!gate.isCompleted) gate.complete();
      }
      await enable;
      await pumpEventQueue();

      // The earlier apply must not have clobbered the style back to Murattal.
      expect(state.quranReciterStyle, QuranReciterStyle.studyMode);
      expect(state.isQuranModeEnabled, isTrue);
    });

    test('setQuranAmbience clamps reverb to 0..0.6', () async {
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: QuranModeService(),
      );

      await controller.setQuranModeEnabled(true);
      await controller.setQuranAmbience(1.5);

      expect(state.reverbWetDry, 0.6);
      expect(handler.lastReverbWetDry, 0.6);
      expect(state.isReverbEnabled, isTrue);
    });

    test(
        'setQuranAmbience zero disables reverb and ignores non-finite/off edits',
        () async {
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: QuranModeService(),
      );

      // Ignored when Quran mode is off
      await controller.setQuranAmbience(0.4);
      expect(handler.lastReverbWetDry, isNull);

      await controller.setQuranModeEnabled(true);
      await controller.setQuranAmbience(0.3);
      expect(state.isReverbEnabled, isTrue);
      expect(state.reverbWetDry, 0.3);

      // Non-finite ignored
      await controller.setQuranAmbience(double.nan);
      expect(state.reverbWetDry, 0.3);

      // Zero disables reverb
      await controller.setQuranAmbience(0.0);
      expect(state.isReverbEnabled, isFalse);
      expect(state.reverbWetDry, 0.0);
      expect(handler.lastReverbEnabled, isFalse);
    });

    test('rejected ambience preserves last accepted value and emits error',
        () async {
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: QuranModeService(),
      );

      await controller.setQuranModeEnabled(true);
      await controller.setQuranAmbience(0.2);
      expect(state.reverbWetDry, 0.2);

      handler.rejectReverb = true;
      await controller.setQuranAmbience(0.5);
      expect(state.reverbWetDry, 0.2);
      expect(state.errorMessage, contains('Failed to set Quran ambience'));
    });

    test('enabling Quran Mode disables shuffle and disabling restores it',
        () async {
      final handler = _QuranAudioHandler();
      var state = const PlayerState(
        playback: PlaybackSlice(isShuffle: true, playbackSpeed: 1.0),
      );
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: QuranModeService(),
      );

      // Turn on Quran mode: shuffle should be disabled to keep recitation order
      await controller.setQuranModeEnabled(true);
      expect(state.isQuranModeEnabled, isTrue);
      expect(state.isShuffle, isFalse);
      expect(handler.lastShuffleMode, AudioServiceShuffleMode.none);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(PrefsKeys.playbackShuffle), isFalse);

      // Turn off Quran mode: pre-Quran shuffle should be restored
      await controller.setQuranModeEnabled(false);
      expect(state.isQuranModeEnabled, isFalse);
      expect(state.isShuffle, isTrue);
      expect(handler.lastShuffleMode, AudioServiceShuffleMode.all);
      expect(prefs.getBool(PrefsKeys.playbackShuffle), isTrue);
    });

    test('disabling Quran Mode restores playbackSpeed to SharedPreferences',
        () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(PrefsKeys.playbackSpeed, 1.0);

      final handler = _QuranAudioHandler();
      var state = const PlayerState(
        playback: PlaybackSlice(playbackSpeed: 1.0),
      );
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: QuranModeService(),
      );

      // Enable Quran Mode and switch to memorization (0.75x)
      await controller.setQuranModeEnabled(true);
      controller.setQuranReciterStyle(QuranReciterStyle.memorization);
      await pumpEventQueue();
      expect(state.playbackSpeed, 0.75);

      // User disables Quran Mode: speed must be restored in memory AND prefs
      await controller.setQuranModeEnabled(false);
      expect(state.playbackSpeed, 1.0);
      expect(prefs.getDouble(PrefsKeys.playbackSpeed), 1.0);
    });

    test('lossy Bluetooth applies HF presence compensation and scales reverb',
        () async {
      final fakeOutput = AudioOutputInfo(
        deviceName: 'realme Buds',
        isUsbDac: false,
        sampleRate: 44100,
        bitDepth: 16,
        isBitPerfectActive: false,
        isBluetooth: true,
        btCodecName: 'sbc',
      );
      final hiRes = _FakeHiResAudioService(fakeOutput);
      final earbudService = EarbudOptimizationService();
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: QuranModeService(),
        earbudOptimizationService: earbudService,
        hiResAudioService: hiRes,
      );

      await controller.setQuranModeEnabled(true);
      await controller.setQuranReciterStyle(QuranReciterStyle.murattal);

      // Base Murattal gains:
      // [-2.0, -1.5, -1.0, 0.5, 1.5, 2.5, 3.5, 2.5, 0.5, -1.5]
      // SBC compensation: gains[7] += 0.5 (4 kHz -> 3.0), gains[8] += 0.5 (8 kHz -> 1.0)
      expect(state.eqPreset.gains[7], 3.0);
      expect(state.eqPreset.gains[8], 1.0);
      // SBC estimated latency >= 200 ms scales reverb by 0.65: base 0.12 * 0.65 = 0.078
      expect(state.reverbWetDry, closeTo(0.078, 0.001));
    });

    test(
        'rapid toggling on and off does not drop state and respects latest intent',
        () async {
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: QuranModeService(),
      );

      // Start enabling
      final enableFuture = controller.setQuranModeEnabled(true);
      // Immediately toggle off before first completes
      final disableFuture = controller.setQuranModeEnabled(false);

      await Future.wait([enableFuture, disableFuture]);
      await pumpEventQueue();

      expect(state.isQuranModeEnabled, isFalse);
      final service = QuranModeService();
      expect(await service.isEnabled(), isFalse);
    });

    test('toggling off during an in-flight gated probe leaves mode disabled',
        () async {
      final output = AudioOutputInfo(
        deviceName: 'Wired',
        isUsbDac: false,
        sampleRate: 44100,
        bitDepth: 16,
        isBitPerfectActive: false,
      );
      final hiRes = _GatedHiResAudioService(output);
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: QuranModeService(),
        earbudOptimizationService: EarbudOptimizationService(),
        hiResAudioService: hiRes,
      );

      // Turn on (gates the capability check)
      final enable = controller.setQuranModeEnabled(true);
      await pumpEventQueue();
      expect(hiRes.gates, isNotEmpty);

      // User turns off while enable is awaiting capability probe
      final disable = controller.setQuranModeEnabled(false);
      await pumpEventQueue();
      expect(state.isQuranModeEnabled, isFalse);

      // Release probe gates
      for (final gate in hiRes.gates) {
        if (!gate.isCompleted) gate.complete();
      }
      await enable;
      await disable;
      await pumpEventQueue();

      // State must remain disabled and not be overwritten by delayed enable
      expect(state.isQuranModeEnabled, isFalse);
    });

    test(
        'warmth and ambience update state immediately without muting transition',
        () async {
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: QuranModeService(),
      );

      await controller.setQuranModeEnabled(true);

      // Immediate synchronous emit for ambience
      final ambienceFuture = controller.setQuranAmbience(0.35);
      expect(state.reverbWetDry, 0.35);
      expect(state.isReverbEnabled, isTrue);
      await ambienceFuture;
      expect(handler.lastReverbWetDry, 0.35);

      // Immediate synchronous emit for warmth
      final warmthFuture = controller.setQuranWarmth(0.45);
      expect(state.saturationMix, 0.45);
      expect(state.isSaturationEnabled, isTrue);
      await warmthFuture;
      expect(handler.lastSaturationMix, 0.45);
    });

    test('waits for handler effectsReady before applying the profile',
        () async {
      // The handler restores persisted music DSP during its async init and only
      // signals effectsReady once done. Applying Quran before that let the
      // restore overwrite it, so the toggle was on but the engine never changed.
      final handler = _QuranAudioHandler();
      handler.readyGate = Completer<void>();
      var state = const PlayerState();
      final controller = _controller(
        handler: handler,
        getState: () => state,
        emit: (s) => state = s,
        service: QuranModeService(),
      );

      final enable = controller.setQuranModeEnabled(true);
      await pumpEventQueue();

      // Toggle intent is reflected, but the engine must not be touched while
      // the handler is still restoring its persisted music DSP.
      expect(state.isQuranModeEnabled, isTrue);
      expect(handler.preampValues, isEmpty);
      expect(handler.currentEqPreset.name, isNot(contains('Quran')));

      handler.readyGate!.complete();
      await enable;
      await pumpEventQueue();

      expect(handler.preampValues, isNotEmpty);
      expect(handler.currentEqPreset.name, contains('Quran'));
      expect(state.isQuranModeEnabled, isTrue);
    });
  });

  group('Quran Mode hardening', () {
    PlayerPlaybackOptionsController build(
      _QuranAudioHandler handler,
      PlayerState Function() getState,
      void Function(PlayerState) emit, {
      QuranModeService? service,
      EarbudOptimizationService? earbud,
      HiResAudioService? hiRes,
    }) =>
        _controller(
          handler: handler,
          getState: getState,
          emit: emit,
          service: service ?? QuranModeService(),
          earbudOptimizationService: earbud,
          hiResAudioService: hiRes,
        );

    test('only the mode\'s own presets are recognised as Quran presets', () {
      expect(QuranModeProfile.isQuranPresetName('Quran night'), isFalse);
      expect(QuranModeProfile.isQuranPresetName('Quran • Unknown'), isFalse);
      expect(QuranModeProfile.isQuranPresetName(null), isFalse);
      for (final style in QuranReciterStyle.values) {
        expect(
          QuranModeProfile.isQuranPresetName(
              QuranModeProfile.forStyle(style).eqPresetName),
          isTrue,
        );
      }
    });

    test('adjusting one slider persists only that adjustment', () async {
      final service = QuranModeService();
      var state = const PlayerState();
      final controller = build(
        _QuranAudioHandler(),
        () => state,
        (s) => state = s,
        service: service,
      );

      await controller.setQuranModeEnabled(true);
      await controller.setQuranAmbience(0.3);

      final tuning = await service.getStyleTuning(state.quranReciterStyle);
      expect(tuning.ambience, closeTo(0.3, 1e-9));
      expect(tuning.warmth, isNull);
      expect(tuning.playbackSpeed, isNull);
    });

    test('earbud reverb compensation is not baked into saved ambience',
        () async {
      final service = QuranModeService();
      await service.setStyle(QuranReciterStyle.murattal);
      await service.setStyleTuning(
        QuranReciterStyle.murattal,
        const QuranStyleTuning(ambience: 0.2),
      );
      final hiRes = _FakeHiResAudioService(AudioOutputInfo(
        deviceName: 'realme Buds',
        isUsbDac: false,
        sampleRate: 44100,
        bitDepth: 16,
        isBitPerfectActive: false,
        isBluetooth: true,
        btCodecName: 'sbc',
      ));
      var state = const PlayerState();
      final controller = build(
        _QuranAudioHandler(),
        () => state,
        (s) => state = s,
        service: service,
        earbud: EarbudOptimizationService(),
        hiRes: hiRes,
      );

      await controller.setQuranModeEnabled(true);
      expect(state.reverbWetDry, closeTo(0.2 * 0.65, 0.001));

      await controller.setQuranWarmth(0.1);
      await controller.setQuranPlaybackSpeed(0.9);

      final tuning = await service.getStyleTuning(QuranReciterStyle.murattal);
      expect(tuning.ambience, closeTo(0.2, 1e-9));
    });

    test('a failed profile apply rolls the mode back and reports it', () async {
      final service = QuranModeService();
      final handler = _QuranAudioHandler()..rejectReverb = true;
      var state = const PlayerState();
      final controller = build(
        handler,
        () => state,
        (s) => state = s,
        service: service,
      );

      await controller.setQuranModeEnabled(true);
      await pumpEventQueue();

      expect(state.isQuranModeEnabled, isFalse);
      expect(await service.isEnabled(), isFalse);
      expect(state.errorMessage, 'Failed to apply Quran audio profile');
    });

    test('resetting to auto clears the manual decision', () async {
      final service = QuranModeService();
      var state = const PlayerState();
      final controller = build(
        _QuranAudioHandler(),
        () => state,
        (s) => state = s,
        service: service,
      );

      await controller.setQuranModeEnabled(true);
      await controller.setQuranModeEnabled(false);
      expect(await service.getUserOverride(), isFalse);

      await controller.resetQuranAutoMode();
      expect(await service.getUserOverride(), isNull);
    });

    test('an interrupted disable is finished on the next launch', () async {
      final service = QuranModeService();
      final handler = _QuranAudioHandler();
      var state = const PlayerState();
      final controller = build(
        handler,
        () => state,
        (s) => state = s,
        service: service,
      );
      await controller.setQuranModeEnabled(true);
      // Simulate a crash after the flag was cleared but before the restore.
      await service.setEnabled(false);

      var relaunched = const PlayerState();
      final fresh = build(
        _QuranAudioHandler(),
        () => relaunched,
        (s) => relaunched = s,
        service: QuranModeService(),
      );
      await fresh.restoreQuranMode();

      expect(relaunched.isQuranModeEnabled, isFalse);
      expect(relaunched.eqPreset.name, isNot(contains('Quran')));
      expect(await fresh.loadQuranSnapshot(), isNull);
    });
  });
}
