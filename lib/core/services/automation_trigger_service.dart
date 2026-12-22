// lib/core/services/automation_trigger_service.dart
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:injectable/injectable.dart';
import 'package:mutex/mutex.dart';

import '../../domain/models/audio_output_info.dart';
import '../../data/services/device_profile_service.dart';
import '../../data/services/hires_audio_service.dart';
import '../../data/services/settings_profiles_service.dart';
import '../../features/player/cubit/player_cubit.dart';
import '../di/injection.dart';
import '../utils/error_logger.dart';
import 'automation_rules_service.dart';

/// Runtime trigger source for [AutomationRulesService].
///
/// Reliability note: Bluetooth and wired-headphone connects are observed from
/// the existing hi-res output-device stream, so they need no new native code.
/// Charging ([AutomationTrigger.deviceCharging]) is **not** wired here because
/// the app has no reliable charging-state observer in Dart; it is reported as
/// unsupported by [supportsTrigger] so the UI can gate it instead of faking it.
@lazySingleton
class AutomationTriggerService with WidgetsBindingObserver {
  AutomationTriggerService({
    AutomationRulesService? rulesService,
    SettingsProfilesService? profilesService,
    HiResAudioService? hiResAudioService,
  })  : _rulesService =
            rulesService ?? _resolve(() => AutomationRulesService()),
        _profilesService =
            profilesService ?? _resolve(() => SettingsProfilesService()),
        _hiResAudioService =
            hiResAudioService ?? _resolve(() => HiResAudioService());

  final AutomationRulesService _rulesService;
  final SettingsProfilesService _profilesService;
  final HiResAudioService _hiResAudioService;
  final Mutex _fireMutex = Mutex();

  StreamSubscription<AudioOutputInfo>? _outputSub;
  String? _lastDeviceKey;
  bool _initialized = false;
  bool _started = false;
  bool _streamReceivedFirstEvent = false;

  static T _resolve<T extends Object>(T Function() fallback) {
    try {
      if (getIt.isRegistered<T>()) return getIt<T>();
    } catch (e, st) {
      ErrorLogger.log('DI resolution failed for $T in AutomationTriggerService',
          error: e, stackTrace: st, category: 'AutomationTriggerService');
    }
    return fallback();
  }

  /// Triggers that can be reliably detected from Dart today.
  static bool supportsTrigger(AutomationTrigger trigger) =>
      trigger != AutomationTrigger.deviceCharging;

  void start() {
    if (_started) return;
    _started = true;
    _streamReceivedFirstEvent = false;
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (e, st) {
      ErrorLogger.log('Failed to add WidgetsBinding observer',
          error: e, stackTrace: st, category: 'AutomationTriggerService');
    }
    try {
      _outputSub = _hiResAudioService.outputDeviceStream.listen(
        _onStreamOutputChanged,
        onError: (Object e, StackTrace st) {
          ErrorLogger.log('Automation output stream error',
              error: e, stackTrace: st, category: 'AutomationTriggerService');
        },
      );
      final current = _hiResAudioService.currentOutputInfo;
      if (current != null) _onOutputChanged(current);
    } catch (e, st) {
      ErrorLogger.log('Failed to observe output devices for automation',
          error: e, stackTrace: st, category: 'AutomationTriggerService');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final current = _hiResAudioService.currentOutputInfo;
    if (current != null) _onOutputChanged(current);
  }

  void _onStreamOutputChanged(AudioOutputInfo info) {
    if (!_streamReceivedFirstEvent) {
      _streamReceivedFirstEvent = true;
      final key = DeviceProfileService.deviceKeyFromInfo(info);
      _lastDeviceKey = key;
      _initialized = true;
      return;
    }
    _onOutputChanged(info);
  }

  void _onOutputChanged(AudioOutputInfo info) {
    final key = DeviceProfileService.deviceKeyFromInfo(info);
    if (key == _lastDeviceKey) return;
    _lastDeviceKey = key;
    // The first observation is the already-active route at startup; only
    // transitions that happen while the app is running are "connects".
    if (!_initialized) {
      _initialized = true;
      return;
    }
    if (info.isBluetooth) {
      unawaited(_fire(AutomationTrigger.bluetoothConnected));
    } else if (info.isUsbDac) {
      unawaited(_handleUsbDacOrHeadphones());
    } else if (_isWiredHeadphones(info)) {
      unawaited(_fire(AutomationTrigger.headphonesPlugged));
    }
  }

  Future<void> _handleUsbDacOrHeadphones() async {
    try {
      final rules = await _rulesService.getRules();
      final hasUsbRule = rules.any(
        (r) => r.enabled && r.trigger == AutomationTrigger.usbDacConnected,
      );
      if (hasUsbRule) {
        await _fire(AutomationTrigger.usbDacConnected);
      } else {
        await _fire(AutomationTrigger.headphonesPlugged);
      }
    } catch (_) {
      await _fire(AutomationTrigger.usbDacConnected);
    }
  }

  /// Wired-like routes that should count as "headphones plugged".
  /// Covers wired headsets, USB DACs/dongles, AUX/line-out and HDMI sinks —
  /// the old check only matched `wired`/`hearing_aid` and missed USB/HDMI.
  static bool _isWiredHeadphones(AudioOutputInfo info) {
    if (info.isBluetooth) return false;
    if (info.isUsbDac) return true;
    final type = info.activeDeviceType.trim().toLowerCase();
    return type == 'wired' ||
        type == 'wired_headset' ||
        type == 'headset' ||
        type == 'usb' ||
        type == 'aux' ||
        type == 'line_out' ||
        type == 'hdmi' ||
        type == 'hearing_aid';
  }

  Future<void> _fire(AutomationTrigger trigger) async {
    if (!supportsTrigger(trigger)) return;
    await _fireMutex.protect(() async {
      try {
        final rules = await _rulesService.getRules();
        final matching = rules
            .where((r) => r.enabled && r.trigger == trigger)
            .toList(growable: false);
        if (matching.isEmpty) return;
        if (!getIt.isRegistered<PlayerCubit>()) return;
        final PlayerCubit player;
        if (getIt.isReadySync<PlayerCubit>()) {
          player = getIt<PlayerCubit>();
        } else {
          player = await getIt.getAsync<PlayerCubit>();
        }
        final profiles = await _profilesService.getProfiles();
        for (final rule in matching) {
          SettingsProfile? profile;
          for (final p in profiles) {
            if (p.id == rule.targetProfileId) {
              profile = p;
              break;
            }
          }
          if (profile == null) continue;
          await player.applyProfile(profile, manual: true);
        }
      } catch (e, st) {
        ErrorLogger.log('Failed to apply automation rule for ${trigger.name}',
            error: e, stackTrace: st, category: 'AutomationTriggerService');
      }
    });
  }

  @disposeMethod
  void dispose() {
    _outputSub?.cancel();
    _outputSub = null;
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (e, st) {
      ErrorLogger.log('Failed to remove WidgetsBinding observer',
          error: e, stackTrace: st, category: 'AutomationTriggerService');
    }
    _started = false;
    _initialized = false;
    _streamReceivedFirstEvent = false;
    _lastDeviceKey = null;
  }
}
