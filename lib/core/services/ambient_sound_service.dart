// lib/core/services/ambient_sound_service.dart
import 'dart:async';
import 'dart:convert';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/db/app_database.dart';
import '../../l10n/generated/app_localizations.dart';
import '../config/app_config.dart';
import '../constants/prefs_keys.dart';
import '../utils/error_logger.dart';

/// All available ambient sound effects.
enum AmbientSoundEffect {
  rain(
    label: 'Rain',
    emoji: '🌧',
    assetPath: 'assets/sounds/rain.ogg',
    remoteUrl:
        'https://upload.wikimedia.org/wikipedia/commons/8/8a/Sound_of_rain.ogg',
  ),
  fire(
    label: 'Fire',
    emoji: '🔥',
    assetPath: 'assets/sounds/fire.ogg',
    remoteUrl:
        'https://upload.wikimedia.org/wikipedia/commons/b/b1/Campfire_sound_ambience.ogg',
  ),
  forest(
    label: 'Forest',
    emoji: '🌲',
    assetPath: 'assets/sounds/forest.ogg',
    remoteUrl:
        'https://upload.wikimedia.org/wikipedia/commons/5/56/Forest_Birds_Ambient_Sound.ogg',
  ),
  ocean(
    label: 'Ocean',
    emoji: '🌊',
    assetPath: 'assets/sounds/ocean.ogg',
    remoteUrl:
        'https://upload.wikimedia.org/wikipedia/commons/6/60/Ocean_waves_-_Lihou.ogg',
  ),
  wind(
    label: 'Wind',
    emoji: '💨',
    assetPath: 'assets/sounds/wind.ogg',
    remoteUrl:
        'https://upload.wikimedia.org/wikipedia/commons/a/a4/Howling_wind.ogg',
  ),
  thunder(
    label: 'Thunder',
    emoji: '⛈',
    assetPath: 'assets/sounds/thunder.ogg',
    remoteUrl:
        'https://upload.wikimedia.org/wikipedia/commons/e/e9/Thunder_close_call.ogg',
  ),
  birds(
    label: 'Birds',
    emoji: '🐦',
    assetPath: 'assets/sounds/birds.ogg',
    remoteUrl:
        'https://upload.wikimedia.org/wikipedia/commons/b/b4/Songbird_at_Prospect_Hill.ogg',
  ),
  cafe(
    label: 'Café',
    emoji: '☕',
    assetPath: 'assets/sounds/cafe.ogg',
    remoteUrl:
        'https://upload.wikimedia.org/wikipedia/commons/2/27/Cafe_sounds.ogg',
  ),
  whiteNoise(
    label: 'White Noise',
    emoji: '〰',
    assetPath: 'assets/sounds/white_noise.ogg',
    remoteUrl:
        'https://upload.wikimedia.org/wikipedia/commons/2/21/White-noise-sound-20sec-mono-44100Hz.ogg',
  );

  const AmbientSoundEffect({
    required this.label,
    required this.emoji,
    required this.assetPath,
    required this.remoteUrl,
  });

  final String label;
  final String emoji;
  final String assetPath;
  final String remoteUrl;

  String get displayName => '$emoji $label';

  /// Station-independent UI name. The const [label] stays English because the
  /// enum is built before any locale exists; widgets resolve it here instead.
  String localizedLabel(AppLocalizations l) {
    switch (this) {
      case AmbientSoundEffect.rain:
        return l.ambientEffectRain;
      case AmbientSoundEffect.fire:
        return l.ambientEffectFire;
      case AmbientSoundEffect.forest:
        return l.ambientEffectForest;
      case AmbientSoundEffect.ocean:
        return l.ambientEffectOcean;
      case AmbientSoundEffect.wind:
        return l.ambientEffectWind;
      case AmbientSoundEffect.thunder:
        return l.ambientEffectThunder;
      case AmbientSoundEffect.birds:
        return l.ambientEffectBirds;
      case AmbientSoundEffect.cafe:
        return l.ambientEffectCafe;
      case AmbientSoundEffect.whiteNoise:
        return l.ambientEffectWhiteNoise;
    }
  }

  String localizedDisplayName(AppLocalizations l) =>
      '$emoji ${localizedLabel(l)}';
}

/// Singleton manager for looping ambient background sounds.
///
/// Supports **multiple simultaneous effects** (e.g. Rain + Fire together),
/// each with individual volume control. Synchronised with the main player:
/// pauses all active sounds when the player pauses, resumes them when
/// the player plays again.
///
/// Persistence via [SharedPreferences] stores which effects are active and
/// each effect's volume.
class AmbientSoundService extends ChangeNotifier {
  static final AmbientSoundService _instance = AmbientSoundService._();
  static AmbientSoundService? _testInstance;
  factory AmbientSoundService() => _testInstance ?? _instance;
  AmbientSoundService._();

  @visibleForTesting
  static set testInstance(AmbientSoundService? instance) =>
      _testInstance = instance;

  // ─── Prefs keys ────────────────────────────────────────────────────────────
  static const _keyActiveEffects = 'ambient_active_effects';
  static const _keyVolumePrefix = 'ambient_volume_';
  static const _keyMaster = 'ambient_master_volume';
  static const _keyAllowQuran = 'ambient_allow_during_quran';
  static const _keyAlwaysOnRadio = 'ambient_always_on_radio';
  static const _keySavedEffects = 'ambient_saved_user_effects';
  static const _keyMixes = 'ambient_saved_mixes_v1';

  // ─── State ─────────────────────────────────────────────────────────────────
  final Set<AmbientSoundEffect> _activeEffects = {};
  Set<AmbientSoundEffect> _lastActiveEffects = {AmbientSoundEffect.rain};
  final Set<AmbientSoundEffect> _savedUserEffects = {AmbientSoundEffect.rain};
  final Map<AmbientSoundEffect, double> _volumes = {
    for (final e in AmbientSoundEffect.values) e: 0.5,
  };
  final Map<AmbientSoundEffect, bool> _loadingEffects = {};
  String? _errorMessage;
  bool _isPlayerPlaying = false;
  bool _quranModeActive = false;
  bool _allowDuringQuran = false;
  bool _alwaysOnRadio = false;
  bool _isRadioPlaying = false;
  bool _activatedOnRadio = false;

  /// True when the sounds should currently be audible: at least one effect is active
  /// and the main player is playing. Ambient sounds always work during Quran Mode.
  bool get _shouldPlay => isEnabled && _isPlayerPlaying;

  /// Whether ambient sounds automatically enable and play during Quran Mode.
  bool get allowDuringQuran => _allowDuringQuran;

  /// Whether ambient sounds are automatically enabled during radio and disabled for local/online tracks.
  bool get alwaysOnRadio => _alwaysOnRadio;

  /// The user's saved/chosen ambient effects, persisted across enable/disable.
  Set<AmbientSoundEffect> get savedUserEffects =>
      Set.unmodifiable(_savedUserEffects);

  /// Ambient sounds are never suppressed by Quran Mode.
  bool get isSuppressedByQuran => false;

  /// Called when the player track changes. Handles auto-enable / auto-disable
  /// when [alwaysOnRadio] is active, and ensures ambient mode activated during
  /// radio playback never carries over onto local tracks.
  void onCurrentSongChanged(SongsTableData? song) {
    if (song == null) return;
    final isRadio = song.source == SongSource.radio;
    final isLocal = song.source == SongSource.local;
    _isRadioPlaying = isRadio;
    if (!isRadio && _activatedOnRadio) {
      _activatedOnRadio = false;
      if (isEnabled) {
        unawaited(setEnabled(false));
      }
      return;
    }
    if (_alwaysOnRadio) {
      if (isRadio && !isEnabled) {
        _activatedOnRadio = true;
        unawaited(setEnabled(true));
      } else if (!isRadio &&
          (isLocal || !(_allowDuringQuran && _quranModeActive)) &&
          isEnabled) {
        _activatedOnRadio = false;
        unawaited(setEnabled(false));
      }
    }
  }

  /// Sets whether ambient sounds should always play during radio and be disabled on local/online.
  Future<void> setAlwaysOnRadio(bool value) async {
    if (_alwaysOnRadio == value) return;
    _alwaysOnRadio = value;
    notifyListeners();
    _persist();
    if (value) {
      if (_isRadioPlaying && !isEnabled) {
        await setEnabled(true);
      } else if (!_isRadioPlaying &&
          !(_allowDuringQuran && _quranModeActive) &&
          isEnabled) {
        await setEnabled(false);
      }
    }
  }

  /// Called by the player when Quran Mode turns on or off.
  /// When [allowDuringQuran] is enabled, auto-plays ambient sounds with Quran Mode
  /// and disables them when Quran Mode turns off (unless kept on by [alwaysOnRadio]).
  void setQuranModeActive(bool active) {
    if (_quranModeActive == active) return;
    _quranModeActive = active;
    notifyListeners();
    if (_allowDuringQuran) {
      if (active && !isEnabled) {
        unawaited(setEnabled(true));
      } else if (!active && !(_alwaysOnRadio && _isRadioPlaying) && isEnabled) {
        unawaited(setEnabled(false));
      }
    }
  }

  /// Sets whether ambient sounds should automatically enable and play with Quran Mode.
  Future<void> setAllowDuringQuran(bool allow) async {
    if (_allowDuringQuran == allow) return;
    _allowDuringQuran = allow;
    notifyListeners();
    _persist();
    if (allow && _quranModeActive && !isEnabled) {
      await setEnabled(true);
    }
  }

  double _masterVolume = 1.0;
  final Map<String, Map<String, double>> _mixes = {};
  Timer? _sleepTimer;
  Timer? _sleepTicker;
  DateTime? _sleepEndsAt;
  int _fadeEpoch = 0;

  static const Duration _fadeDuration = Duration(milliseconds: 400);

  // --- Master volume, mixes, sleep timer ---

  /// Master volume (0.0 to 1.0) applied on top of each effect's own volume.
  double get masterVolume => _masterVolume;

  /// Saved mixes: name to (effect name to volume).
  Map<String, Map<String, double>> get savedMixes => Map.unmodifiable(_mixes);

  /// Time left on the sleep timer, or null when no timer is running.
  Duration? get sleepTimeRemaining {
    final end = _sleepEndsAt;
    if (end == null) return null;
    final left = end.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  double _effectiveVolume(AmbientSoundEffect e) =>
      ((_volumes[e] ?? 0.5) * _masterVolume * _duckFactor).clamp(0.0, 1.0);

  double _duckFactor = 1.0;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;

  /// Lowers the ambient sounds while a transient interruption (navigation
  /// prompt, assistant) ducks the main player, and restores them afterwards.
  Future<void> _listenForDucking() async {
    try {
      final session = await AudioSession.instance;
      if (_disposed) return;
      _interruptionSub?.cancel();
      _interruptionSub = session.interruptionEventStream.listen((event) {
        if (_disposed) return;
        if (event.type != AudioInterruptionType.duck) return;
        _duckFactor = event.begin ? 0.3 : 1.0;
        for (final entry in _players.entries.toList()) {
          if (!identical(_players[entry.key], entry.value)) continue;
          unawaited(entry.value
              .setVolume(_effectiveVolume(entry.key))
              .catchError((Object e, StackTrace st) {
            ErrorLogger.log(
              'Ambient duck volume update failed for ${entry.key.name}',
              error: e,
              stackTrace: st,
              category: 'AmbientSound',
            );
          }));
        }
      });
    } catch (e, st) {
      // No audio session available (e.g. unit tests): ducking is optional.
      ErrorLogger.log('Ambient audio session ducking unavailable',
          error: e, stackTrace: st, category: 'AmbientSoundService');
    }
  }

  Future<void> setMasterVolume(double volume) async {
    _masterVolume = volume.clamp(0.0, 1.0);
    for (final entry in _players.entries.toList()) {
      unawaited(entry.value
          .setVolume(_effectiveVolume(entry.key))
          .catchError((Object e, StackTrace st) {
        ErrorLogger.log(
          'Ambient master volume update failed for ${entry.key.name}',
          error: e,
          stackTrace: st,
          category: 'AmbientSound',
        );
      }));
    }
    notifyListeners();
    _persist();
  }

  /// Starts (or with null cancels) a timer that fades out and stops all
  /// ambient effects.
  void setSleepTimer(Duration? duration) {
    ++_fadeEpoch;
    _sleepTimer?.cancel();
    _sleepTicker?.cancel();
    _sleepTimer = null;
    _sleepTicker = null;
    _sleepEndsAt = null;
    if (duration != null && duration > Duration.zero) {
      _sleepEndsAt = DateTime.now().add(duration);
      _sleepTimer = Timer(duration, () => unawaited(_onSleepTimerFired()));
      _sleepTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!_disposed) notifyListeners();
      });
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> _onSleepTimerFired() async {
    _sleepTimer = null;
    _sleepTicker?.cancel();
    _sleepTicker = null;
    _sleepEndsAt = null;
    final epoch = ++_fadeEpoch;
    await _fadeAll(0, epoch);
    if (_disposed || epoch != _fadeEpoch) return;
    if (_activeEffects.isNotEmpty) {
      _lastActiveEffects = Set.from(_activeEffects);
    }
    for (final e in List.of(_activeEffects)) {
      _activeEffects.remove(e);
      await _stopEffectPlayer(e);
    }
    if (!_disposed) notifyListeners();
    _persist();
  }

  /// Saves the current active effects and their volumes as [name].
  void saveMix(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || _activeEffects.isEmpty) return;
    _mixes[trimmed] = {
      for (final e in _activeEffects) e.name: _volumes[e] ?? 0.5,
    };
    notifyListeners();
    _persist();
  }

  void deleteMix(String name) {
    if (_mixes.remove(name) != null) {
      notifyListeners();
      _persist();
    }
  }

  /// Replaces the active effects with those of the saved mix [name].
  Future<void> applyMix(String name) async {
    final mix = _mixes[name];
    if (mix == null) return;
    final wanted = <AmbientSoundEffect>{};
    for (final entry in mix.entries) {
      for (final e in AmbientSoundEffect.values) {
        if (e.name == entry.key) {
          wanted.add(e);
          _volumes[e] = entry.value.clamp(0.0, 1.0);
        }
      }
    }
    for (final e in List.of(_activeEffects)) {
      if (!wanted.contains(e)) await toggleEffect(e);
    }
    for (final e in wanted) {
      if (_activeEffects.contains(e)) {
        await _players[e]?.setVolume(_effectiveVolume(e));
      } else {
        await toggleEffect(e);
      }
    }
    notifyListeners();
    _persist();
  }

  Future<void> _fadeAll(double target, int epoch) async {
    const steps = 8;
    final stepDelay =
        Duration(milliseconds: _fadeDuration.inMilliseconds ~/ steps);
    final players = _players.entries.toList();
    final starts = {
      for (final e in players) e.key: e.value.volume,
    };
    for (var i = 1; i <= steps; i++) {
      if (epoch != _fadeEpoch || _disposed) return;
      final t = i / steps;
      for (final e in players) {
        if (!identical(_players[e.key], e.value)) continue;
        final goal = target == 0 ? 0.0 : _effectiveVolume(e.key);
        final v = starts[e.key]! + (goal - starts[e.key]!) * t;
        unawaited(e.value.setVolume(v.clamp(0.0, 1.0)).catchError(
          (Object err, StackTrace st) {
            ErrorLogger.log(
              'Ambient fade step failed for ${e.key.name}',
              error: err,
              stackTrace: st,
              category: 'AmbientSound',
            );
          },
        ));
      }
      await Future<void>.delayed(stepDelay);
    }
  }

  // ─── Public read-only access ───────────────────────────────────────────────

  /// The set of currently active (toggled-on) ambient effects.
  Set<AmbientSoundEffect> get activeEffects => Set.unmodifiable(_activeEffects);

  /// Returns true if at least one effect is active.
  bool get isEnabled => _activeEffects.isNotEmpty;

  /// Returns true if [effect] is currently toggled on.
  bool isEffectActive(AmbientSoundEffect effect) =>
      _activeEffects.contains(effect);

  /// Volume (0.0–1.0) for the given [effect].
  double volumeFor(AmbientSoundEffect effect) => _volumes[effect] ?? 0.5;

  /// True if any ambient audio is loading.
  bool get isLoading => _loadingEffects.values.any((v) => v);

  /// True if a specific effect is currently loading.
  bool isEffectLoading(AmbientSoundEffect effect) =>
      _loadingEffects[effect] ?? false;

  String? get errorMessage => _errorMessage;
  bool get isPlayerPlaying => _isPlayerPlaying;

  /// True when ambient audio is actively emitting (at least one player running).
  bool get isAudioPlaying =>
      isEnabled && _shouldPlay && _players.values.any((p) => p.playing);

  // ─── Legacy single-effect API (deprecated, kept for smooth migration) ──────

  /// The most recently added active effect, or [AmbientSoundEffect.rain] as default.
  @Deprecated('Use activeEffects and toggleEffect() instead')
  AmbientSoundEffect get effect =>
      _activeEffects.isEmpty ? AmbientSoundEffect.rain : _activeEffects.last;

  /// Master volume – getter reads from the last active effect for backward compat.
  @Deprecated('Use volumeFor(effect) and setEffectVolume() instead')
  double get volume => volumeFor(
      _activeEffects.isEmpty ? AmbientSoundEffect.rain : _activeEffects.last);

  // ─── Internal players ──────────────────────────────────────────────────────
  @visibleForTesting
  // Interruptions (calls, navigation prompts) are handled centrally by following
  // the main player, so ambient players never pause/resume on their own.
  static AudioPlayer Function() playerFactory =
      () => AudioPlayer(handleInterruptions: false);

  @visibleForTesting
  static Future<SharedPreferences> Function() prefsProvider =
      SharedPreferences.getInstance;

  final Map<AmbientSoundEffect, AudioPlayer> _players = {};
  final Map<AmbientSoundEffect, int> _generation = {};
  bool _disposed = false;
  bool _initialized = false;
  Future<void>? _initFuture;

  // ─── Public API ────────────────────────────────────────────────────────────

  /// Maximum number of simultaneously active ambient audio effects to protect
  /// mobile audio hardware decoders. When exceeded, the oldest active effect is
  /// gracefully replaced.
  static const int maxConcurrentEffects = 4;

  /// Toggle an effect on or off. When turning on, starts the player.
  /// When turning off, stops and disposes the player.
  Future<void> toggleEffect(AmbientSoundEffect effect) async {
    if (_activeEffects.contains(effect)) {
      _activeEffects.remove(effect);
      _savedUserEffects.remove(effect);
      if (_activeEffects.isEmpty) {
        _lastActiveEffects = {effect};
        _activatedOnRadio = false;
      } else {
        _lastActiveEffects = Set.from(_activeEffects);
      }
      notifyListeners();
      await _stopEffectPlayer(effect);
    } else {
      if (_activeEffects.length >= maxConcurrentEffects) {
        final oldest = _activeEffects.first;
        _activeEffects.remove(oldest);
        _savedUserEffects.remove(oldest);
        unawaited(_stopEffectPlayer(oldest));
      }
      _activeEffects.add(effect);
      _savedUserEffects.add(effect);
      _lastActiveEffects = Set.from(_activeEffects);
      _activatedOnRadio = _isRadioPlaying;
      notifyListeners();
      await _startEffectPlayer(effect);
    }
    _persist();
  }

  /// Set the volume for a specific effect (0.0–1.0).
  Future<void> setEffectVolume(AmbientSoundEffect effect, double volume) async {
    _volumes[effect] = volume.clamp(0.0, 1.0);
    await _players[effect]?.setVolume(_effectiveVolume(effect));
    notifyListeners();
    _persist();
  }

  /// Legacy: set volume on the current active effect.
  @Deprecated('Use setEffectVolume() instead')
  Future<void> setVolume(double volume) async {
    if (_activeEffects.isEmpty) {
      // Just set all volumes
      for (final e in AmbientSoundEffect.values) {
        _volumes[e] = volume.clamp(0.0, 1.0);
      }
      notifyListeners();
      return;
    }
    await setEffectVolume(_activeEffects.last, volume);
  }

  /// Enables or disables ambient sounds.
  ///
  /// When [enabled] is false, remembers the current active effects, clears
  /// [_activeEffects], and stops all active ambient players.
  /// When [enabled] is true, restores previously active effects (or defaults to [AmbientSoundEffect.rain]).
  Future<void> setEnabled(bool enabled) async {
    if (enabled == isEnabled) return;
    if (!enabled) {
      if (_activeEffects.isNotEmpty) {
        _lastActiveEffects = Set.from(_activeEffects);
        _savedUserEffects.clear();
        _savedUserEffects.addAll(_activeEffects);
      }
      final toStop = List.of(_activeEffects);
      _activeEffects.clear();
      _activatedOnRadio = false;
      notifyListeners();
      for (final e in toStop) {
        await _stopEffectPlayer(e);
      }
      _persist();
    } else {
      final toRestore = Set<AmbientSoundEffect>.from(
        _savedUserEffects.isNotEmpty
            ? _savedUserEffects
            : (_lastActiveEffects.isNotEmpty
                ? _lastActiveEffects
                : {AmbientSoundEffect.rain}),
      );
      for (final e in toRestore) {
        _activeEffects.add(e);
        unawaited(_startEffectPlayer(e));
      }
      _savedUserEffects.clear();
      _savedUserEffects.addAll(_activeEffects);
      _activatedOnRadio = _isRadioPlaying;
      notifyListeners();
      _persist();
    }
  }

  /// Legacy: switch active effect (stops old one, starts new one).
  @Deprecated('Use toggleEffect() instead')
  Future<void> setEffect(AmbientSoundEffect effect) async {
    // Stop all currently active
    final toStop = Set<AmbientSoundEffect>.from(_activeEffects);
    for (final e in toStop) {
      _activeEffects.remove(e);
      await _stopEffectPlayer(e);
    }
    // Start the new one
    await toggleEffect(effect);
  }

  /// Notifies the ambient sound service of the main player's playback state.
  /// When the player pauses, all active ambient sounds pause.
  /// When the player resumes, ambient sounds resume (if active).
  void onPlayerPlaybackStateChanged(bool isPlaying) {
    if (_isPlayerPlaying == isPlaying) return;
    _isPlayerPlaying = isPlaying;
    notifyListeners();

    unawaited(_applyPlayerState());
  }

  Future<void> _applyPlayerState() async {
    final epoch = ++_fadeEpoch;
    final players = _players.values.toList();
    if (_shouldPlay) {
      for (final p in players) {
        try {
          await p.setVolume(0);
          if (!p.playing) unawaited(p.play().catchError((Object _) {}));
        } catch (e, st) {
          ErrorLogger.log('Failed to resume ambient sound player',
              error: e, stackTrace: st, category: 'AmbientSoundService');
        }
      }
      await _fadeAll(1, epoch);
    } else {
      await _fadeAll(0, epoch);
      if (epoch != _fadeEpoch) return;
      // Always pause (no `playing` guard): the flag can be stale while a
      // play() call is still in flight, which left sounds running.
      for (final p in players) {
        try {
          unawaited(p.pause().catchError((Object _) {}));
        } catch (e, st) {
          ErrorLogger.log('Failed to pause ambient sound player',
              error: e, stackTrace: st, category: 'AmbientSoundService');
        }
      }
    }
  }

  /// Restores persisted state from disk. Safe to call multiple times.
  Future<void> init() {
    if (_initialized || _disposed) return Future.value();
    return _initFuture ??= _runInit();
  }

  Future<void> _runInit() async {
    if (_interruptionSub == null) {
      unawaited(_listenForDucking());
    }
    try {
      final prefs = await prefsProvider();
      if (_disposed) return;

      _masterVolume = (prefs.getDouble(_keyMaster) ?? 1.0).clamp(0.0, 1.0);
      _allowDuringQuran = prefs.getBool(_keyAllowQuran) ?? false;
      _alwaysOnRadio = prefs.getBool(_keyAlwaysOnRadio) ?? false;
      final rawMixes = prefs.getString(_keyMixes);
      if (rawMixes != null && rawMixes.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawMixes);
          if (decoded is Map) {
            decoded.forEach((k, v) {
              if (v is Map) {
                _mixes['$k'] = {
                  for (final e in v.entries)
                    '${e.key}': (e.value as num).toDouble(),
                };
              }
            });
          }
        } catch (e, st) {
          ErrorLogger.log('Failed to restore ambient sound preset state',
              error: e, stackTrace: st, category: 'AmbientSoundService');
        }
      }

      // Load volumes
      for (final effect in AmbientSoundEffect.values) {
        final v = prefs.getDouble('$_keyVolumePrefix${effect.name}');
        if (v != null) _volumes[effect] = v.clamp(0.0, 1.0);
      }

      // Load saved user effects
      final savedNames = prefs.getStringList(_keySavedEffects) ?? [];
      if (savedNames.isNotEmpty) {
        _savedUserEffects.clear();
        for (final name in savedNames) {
          final effect =
              AmbientSoundEffect.values.cast<AmbientSoundEffect?>().firstWhere(
                    (e) => e?.name == name,
                    orElse: () => null,
                  );
          if (effect != null) {
            _savedUserEffects.add(effect);
          }
        }
      }

      // Load active effects
      final activeNames = prefs.getStringList(_keyActiveEffects) ?? [];
      for (final name in activeNames) {
        final effect =
            AmbientSoundEffect.values.cast<AmbientSoundEffect?>().firstWhere(
                  (e) => e?.name == name,
                  orElse: () => null,
                );
        if (effect != null) {
          _activeEffects.add(effect);
        }
      }
      if (_activeEffects.isNotEmpty) {
        _lastActiveEffects = Set.from(_activeEffects);
      }

      _initialized = true;

      // Start players for all persisted active effects
      for (final effect in List.of(_activeEffects)) {
        unawaited(_startEffectPlayer(effect));
      }
    } catch (e, st) {
      _initFuture = null;
      ErrorLogger.log('Failed to initialize ambient sound service',
          error: e, stackTrace: st, category: 'AmbientSoundService');
    }
    if (!_disposed) notifyListeners();
  }

  /// No-op: ambient sounds are decoupled from Quran Mode.
  Future<void> onQuranModeDisabled() async {}

  @override
  void dispose() {
    _disposed = true;
    ++_fadeEpoch;
    if (_persistTimer?.isActive == true) {
      unawaited(_executePersist());
    }
    _persistTimer?.cancel();
    unawaited(_interruptionSub?.cancel());
    _sleepTimer?.cancel();
    _sleepTicker?.cancel();
    for (final player in _players.values) {
      player.dispose();
    }
    _players.clear();
    super.dispose();
  }

  // ─── Internal ──────────────────────────────────────────────────────────────

  Future<void> _startEffectPlayer(AmbientSoundEffect effect) async {
    if (_disposed) return;
    _loadingEffects[effect] = true;
    _errorMessage = null;
    notifyListeners();

    final token = _generation[effect] = (_generation[effect] ?? 0) + 1;
    bool stale() =>
        _disposed ||
        _generation[effect] != token ||
        !_activeEffects.contains(effect);

    AudioPlayer? player;
    try {
      // Dispose any existing player for this effect
      final existing = _players.remove(effect);
      await existing?.stop();
      await existing?.dispose();
      if (stale()) return;

      player = playerFactory();
      _players[effect] = player;

      await player.setVolume(_effectiveVolume(effect));
      await player.setLoopMode(LoopMode.all);

      // Attempt to load from offline bundled asset first; fallback to remote URL.
      // Uses duplicated sources with LoopMode.all so ExoPlayer pre-buffers
      // the next repetition in advance, eliminating seek lag and gaps at loop points.
      try {
        await player.setAudioSources([
          AudioSource.asset(effect.assetPath),
          AudioSource.asset(effect.assetPath),
        ]);
      } catch (assetError) {
        bool offline = true;
        try {
          final prefs = await prefsProvider();
          offline = prefs.getBool(PrefsKeys.offlineOnlyMode) == true;
        } catch (e, st) {
          ErrorLogger.log(
            'Ambient offline mode check failed; refusing remote sound load',
            error: e,
            stackTrace: st,
            category: 'AmbientSoundService',
          );
          offline = true;
        }
        if (!AppConfig.isCloudSyncAllowed ||
            offline ||
            effect.remoteUrl.isEmpty) {
          rethrow;
        }
        await player.setAudioSources([
          AudioSource.uri(Uri.parse(effect.remoteUrl)),
          AudioSource.uri(Uri.parse(effect.remoteUrl)),
        ]);
      }

      if (stale()) {
        if (identical(_players[effect], player)) _players.remove(effect);
        await player.dispose();
        player = null;
        return;
      }

      // Respect the main player's playback state. Never await play(): its
      // future only completes when playback stops, which left the effect
      // "loading" and blocked toggleEffect()/_persist() while it played.
      if (_shouldPlay) {
        unawaited(player.play().catchError((Object _) {}));
      } else {
        await player.pause();
      }

      if (stale()) {
        if (identical(_players[effect], player)) _players.remove(effect);
        await player.dispose();
        player = null;
        return;
      }

      _loadingEffects[effect] = false;
      if (!_disposed) notifyListeners();
    } catch (e) {
      if (player != null) {
        if (identical(_players[effect], player)) _players.remove(effect);
        unawaited(player.dispose().catchError((Object _) {}));
      }
      if (!_disposed && _generation[effect] == token) {
        _loadingEffects[effect] = false;
        _activeEffects.remove(effect);
        _errorMessage = 'Could not load ${effect.label} sound.';
        notifyListeners();
      }
    }
  }

  Future<void> _stopEffectPlayer(AmbientSoundEffect effect) async {
    _generation[effect] = (_generation[effect] ?? 0) + 1;
    final player = _players.remove(effect);
    await player?.stop();
    await player?.dispose();
    _loadingEffects.remove(effect);
  }

  Timer? _persistTimer;

  @visibleForTesting
  void cancelPersistTimerForTesting() {
    _persistTimer?.cancel();
    _persistTimer = null;
  }

  void _persist() {
    _persistTimer?.cancel();
    _persistTimer = Timer(const Duration(milliseconds: 400), _executePersist);
  }

  @visibleForTesting
  Future<void> executePersistForTesting() => _executePersist();

  Future<void> _executePersist() async {
    // Hardening pass: await every prefs.set* in a single Future.wait so no
    // SharedPreferences write failure escapes as an unhandled async error.
    try {
      final prefs = await prefsProvider();
      await Future.wait<bool>([
        prefs.setDouble(_keyMaster, _masterVolume),
        prefs.setBool(_keyAllowQuran, _allowDuringQuran),
        prefs.setBool(_keyAlwaysOnRadio, _alwaysOnRadio),
        prefs.setStringList(
          _keySavedEffects,
          _savedUserEffects.map((e) => e.name).toList(),
        ),
        prefs.setString(_keyMixes, jsonEncode(_mixes)),
        prefs.setStringList(
          _keyActiveEffects,
          _activeEffects.map((e) => e.name).toList(),
        ),
        for (final effect in AmbientSoundEffect.values)
          prefs.setDouble(
            '$_keyVolumePrefix${effect.name}',
            _volumes[effect] ?? 0.5,
          ),
      ]);
    } catch (e, st) {
      ErrorLogger.log('Ambient persistence failed',
          error: e, stackTrace: st, category: 'AmbientSoundService');
    }
  }
}
