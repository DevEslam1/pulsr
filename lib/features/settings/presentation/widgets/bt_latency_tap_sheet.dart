// lib/features/settings/presentation/widgets/bt_latency_tap_sheet.dart
// ignore_for_file: experimental_member_use
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart';
import '../../../../data/services/room_correction_service.dart';
import '../../../../core/services/bluetooth_latency_calibrator.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/utils/l10n_extensions.dart';
import '../../../../core/widgets/pulsr_bottom_sheet.dart';
import '../../cubit/settings_cubit.dart';
import '../../../../core/utils/error_logger.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_typography.dart';

import '../../../../core/utils/pulsr_haptics.dart';

class _BeepSource extends StreamAudioSource {
  final Uint8List bytes;
  _BeepSource(this.bytes);

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final from = start ?? 0;
    final to = end ?? bytes.length;
    return StreamAudioResponse(
      rangeRequestsSupported: false,
      sourceLength: bytes.length,
      contentLength: to - from,
      offset: from,
      contentType: 'audio/wav',
      stream: Stream.value(bytes.sublist(from, to)),
    );
  }
}

/// Interactive BT latency tap test: plays 6 beeps 2s apart, user taps the pad
/// the moment each beep is HEARD. Mean(tap-beep) minus reaction baseline
/// becomes the lyrics/visual sync offset. Uses only existing l10n keys.
class BtLatencyTapSheet extends StatefulWidget {
  const BtLatencyTapSheet({super.key});

  static Future<void> show(BuildContext context) {
    return PulsrSheetHelper.showPulsrSheet<void>(
      context: context,
      builder: (_) => const BtLatencyTapSheet(),
    );
  }

  @override
  State<BtLatencyTapSheet> createState() => BtLatencyTapSheetState();
}

class BtLatencyTapSheetState extends State<BtLatencyTapSheet> {
  static const int kTrials = 6;
  Timer? _timer;
  DateTime? _lastBeepAt;
  int _beepsEmitted = 0;
  final List<int> _deltas = [];
  bool _running = false;
  int? _resultMs;
  AudioPlayer? _player;
  bool _initError = false;
  late final Uint8List _beepWav;

  @visibleForTesting
  bool get initError => _initError;

  @visibleForTesting
  bool get isRunning => _running;

  @visibleForTesting
  void start() => _start();

  @visibleForTesting
  void setInitErrorForTesting(bool value) {
    setState(() => _initError = value);
  }

  @override
  void initState() {
    super.initState();
    _beepWav = RoomCorrectionService.synthSweepWav([880.0],
        toneMs: 60, fadeMs: 4, amp: 0.5);
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    final player = AudioPlayer();
    _player = player;
    try {
      await player.setAudioSource(_BeepSource(_beepWav));
    } catch (e, st) {
      ErrorLogger.log('Failed to initialize AudioPlayer in BT latency test',
          error: e, stackTrace: st, category: 'BtLatency');
      try {
        await player.dispose();
      } catch (_) {}
      if (identical(_player, player)) {
        _player = null;
      }
      if (mounted) setState(() => _initError = true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    try {
      _player?.stop();
      _player?.dispose();
    } catch (e, st) {
      ErrorLogger.log('Failed to dispose player in BT latency test',
          error: e, stackTrace: st, category: 'BtLatency');
    }
    _player = null;
    super.dispose();
  }

  void _start() {
    if (_player == null || _initError) return;
    _timer?.cancel();
    setState(() {
      _beepsEmitted = 0;
      _deltas.clear();
      _resultMs = null;
      _running = true;
    });
    _emitBeep();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted) {
        _timer?.cancel();
        return;
      }
      if (_beepsEmitted >= kTrials) {
        _finish();
        return;
      }
      _emitBeep();
    });
  }

  Future<void> _emitBeep() async {
    final player = _player;
    if (player == null || !_running) return;
    try {
      await player.seek(Duration.zero);
      await player.play();
      if (!mounted || !_running) return;
      _lastBeepAt = DateTime.now();
      _beepsEmitted++;
      setState(() {});
    } catch (e, st) {
      ErrorLogger.log('Failed to play beep in BT latency test',
          error: e, stackTrace: st, category: 'BtLatency');
      _timer?.cancel();
      _timer = null;
      if (mounted) {
        setState(() {
          _running = false;
          _initError = true;
        });
      }
    }
  }

  void _tap() {
    if (!_running || _lastBeepAt == null) return;
    final delta = DateTime.now().difference(_lastBeepAt!).inMilliseconds;
    if (delta < 0 || delta > 1500) return;
    _deltas.add(delta);
    PulsrHaptics.selectionClick();
    if (_deltas.length >= kTrials) {
      _finish();
    } else {
      if (mounted) setState(() {});
    }
  }

  void _finish() {
    _timer?.cancel();
    if (!mounted) return;
    final offset =
        BluetoothLatencyCalibrator().offsetFromTapDeltas(List.of(_deltas));
    setState(() {
      _running = false;
      _resultMs = offset;
    });
  }

  Future<void> _apply() async {
    if (_resultMs == null) return;
    await context.read<SettingsCubit>().setBluetoothLatencyOffsetMs(_resultMs!);
    if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final current = context.select<SettingsCubit, int>(
      (c) => c.state.bluetoothLatencyOffsetMs,
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.s20, AppSpacing.sm, AppSpacing.s20, AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.bluetoothLatencyTitle,
              style: TextStyle(
                fontSize: AppFontSize.bodyLarge,
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              context.l10n.bluetoothLatencySubtitle(current),
              style: TextStyle(
                  fontSize: AppFontSize.label, color: p.textSecondary),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Text(
                  context.l10n.settingsSyncOffset,
                  style: TextStyle(
                      fontSize: AppFontSize.label, color: p.textSecondary),
                ),
                const Spacer(),
                Text(
                  _resultMs != null ? '${_resultMs!} ms' : '$current ms',
                  style: TextStyle(
                    fontSize: AppFontSize.body,
                    fontWeight: FontWeight.w800,
                    color: p.accent,
                  ),
                ),
              ],
            ),
            Text(
              '${_deltas.length} / $kTrials',
              style: TextStyle(
                  fontSize: AppFontSize.caption, color: p.textTertiary),
            ),
            const SizedBox(height: AppSpacing.sm),
            GestureDetector(
              onTap: _tap,
              child: Container(
                width: double.infinity,
                height: 120,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.12),
                  borderRadius: AppRadii.r16All,
                  border: Border.all(color: p.accent.withValues(alpha: 0.4)),
                ),
                child: Icon(
                  Icons.fingerprint_rounded,
                  size: 44,
                  color: p.accent,
                ),
              ),
            ),
            if (_initError) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Text(
                  context.l10n.statusFailed,
                  style: TextStyle(
                    fontSize: AppFontSize.caption,
                    color: p.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(context.l10n.cancel),
                ),
                const Spacer(),
                if (_resultMs == null)
                  FilledButton.icon(
                    onPressed: (_running || _initError || _player == null)
                        ? null
                        : _start,
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(context.l10n.rcStart),
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton.icon(
                        onPressed: (_running || _initError || _player == null)
                            ? null
                            : _start,
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: Text(context.l10n.retry),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      FilledButton(
                        onPressed: _apply,
                        child: Text(context.l10n.done),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
