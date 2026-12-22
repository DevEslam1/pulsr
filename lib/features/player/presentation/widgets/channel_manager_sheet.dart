// lib/features/player/presentation/widgets/channel_manager_sheet.dart
import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_typography.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/prefs_keys.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/utils/error_logger.dart';
import '../../../../data/audio/audio_effects_channel.dart';

/// Modal sheet for the native multichannel ChannelManager DSP stage (2–8 ch).
///
/// Native bounds mirror `DspParamRanges.h` (`kChannelManagerTrimDb`,
/// `kChannelManagerDelayMs`) and `AudioEffectsPlugin.kt`:
/// - channelCount: 2..8
/// - trimDb: -30.0..+12.0 dB
/// - delayMs: 0.0..50.0 ms
class ChannelManagerSheet extends StatefulWidget {
  final AudioEffectsChannel? channel;

  const ChannelManagerSheet({super.key, this.channel});

  static const int minChannels = 2;
  static const int maxChannels = 8;
  static const double minTrimDb = -30.0;
  static const double maxTrimDb = 12.0;
  static const double minDelayMs = 0.0;
  static const double maxDelayMs = 50.0;

  @override
  State<ChannelManagerSheet> createState() => _ChannelManagerSheetState();
}

class _ChannelManagerSheetState extends State<ChannelManagerSheet> {
  static const List<String> _labels = [
    'FL',
    'FR',
    'FC',
    'LFE',
    'BL',
    'BR',
    'SL',
    'SR',
  ];

  late final AudioEffectsChannel _channel =
      widget.channel ?? AudioEffectsChannel();
  bool _enabled = false;
  int _channelCount = ChannelManagerSheet.minChannels;
  List<double> _trims = List<double>.filled(ChannelManagerSheet.maxChannels, 0);
  List<double> _delays =
      List<double>.filled(ChannelManagerSheet.maxChannels, 0);
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  List<double> _decodeList(String? raw, double min, double max) {
    final out = List<double>.filled(ChannelManagerSheet.maxChannels, 0.0);
    if (raw == null || raw.isEmpty) return out;
    try {
      final decoded = json.decode(raw);
      if (decoded is List) {
        for (var i = 0; i < decoded.length && i < out.length; i++) {
          final v = decoded[i];
          if (v is num && v.isFinite) {
            out[i] = v.toDouble().clamp(min, max);
          }
        }
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to decode channel manager array',
          error: e, stackTrace: st, category: 'ChannelManagerSheet');
    }
    return out;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getBool(PrefsKeys.channelManagerEnabled) ?? false;
      final count = (prefs.getInt(PrefsKeys.channelManagerChannelCount) ??
              ChannelManagerSheet.minChannels)
          .clamp(ChannelManagerSheet.minChannels,
              ChannelManagerSheet.maxChannels);
      final trims = _decodeList(
        prefs.getString(PrefsKeys.channelManagerTrims),
        ChannelManagerSheet.minTrimDb,
        ChannelManagerSheet.maxTrimDb,
      );
      final delays = _decodeList(
        prefs.getString(PrefsKeys.channelManagerDelays),
        ChannelManagerSheet.minDelayMs,
        ChannelManagerSheet.maxDelayMs,
      );
      if (!mounted) return;
      setState(() {
        _enabled = enabled;
        _channelCount = count;
        _trims = trims;
        _delays = delays;
        _loaded = true;
      });
    } catch (e, st) {
      ErrorLogger.log('Failed to load channel manager settings',
          error: e, stackTrace: st, category: 'ChannelManagerSheet');
      if (mounted) setState(() => _loaded = true);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: context.palette.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _persistAndPushMaster() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(PrefsKeys.channelManagerEnabled, _enabled);
      await prefs.setInt(PrefsKeys.channelManagerChannelCount, _channelCount);
      await _channel.setChannelManagerEnabled(
        _enabled,
        channelCount: _channelCount,
      );
    } catch (e, st) {
      ErrorLogger.log('Failed to apply channel manager toggle/count',
          error: e, stackTrace: st, category: 'ChannelManagerSheet');
      _showError('Failed to apply channel manager settings: $e');
    }
  }

  Future<void> _persistAndPushChannel(int ch) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          PrefsKeys.channelManagerTrims, json.encode(_trims));
      await prefs.setString(
          PrefsKeys.channelManagerDelays, json.encode(_delays));
      await _channel.setChannelManagerChannel(
        ch,
        trimDb: _trims[ch],
        delayMs: _delays[ch],
      );
    } catch (e, st) {
      ErrorLogger.log('Failed to apply channel manager channel $ch',
          error: e, stackTrace: st, category: 'ChannelManagerSheet');
      _showError('Failed to update channel ${ch + 1} (${_labels[ch]}): $e');
    }
  }

  Future<void> _resetDefaults() async {
    setState(() {
      _enabled = false;
      _channelCount = ChannelManagerSheet.minChannels;
      _trims = List<double>.filled(ChannelManagerSheet.maxChannels, 0.0);
      _delays = List<double>.filled(ChannelManagerSheet.maxChannels, 0.0);
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(PrefsKeys.channelManagerEnabled, false);
      await prefs.setInt(PrefsKeys.channelManagerChannelCount, _channelCount);
      await prefs.setString(
          PrefsKeys.channelManagerTrims, json.encode(_trims));
      await prefs.setString(
          PrefsKeys.channelManagerDelays, json.encode(_delays));
      await _channel.setChannelManagerEnabled(false,
          channelCount: _channelCount);
      for (var ch = 0; ch < ChannelManagerSheet.maxChannels; ch++) {
        await _channel.setChannelManagerChannel(ch, trimDb: 0.0, delayMs: 0.0);
      }
    } catch (e, st) {
      ErrorLogger.log('Failed to reset channel manager defaults',
          error: e, stackTrace: st, category: 'ChannelManagerSheet');
      _showError('Failed to reset channel manager defaults: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.surfaceContainer,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: p.hairline),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Channel Manager',
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: AppFontSize.titleMedium,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Reset channel manager to defaults',
                    child: TextButton(
                      onPressed: _resetDefaults,
                      child: const Text('Reset'),
                    ),
                  ),
                  Semantics(
                    toggled: _enabled,
                    label: 'Enable channel manager',
                    child: Switch(
                      value: _enabled,
                      onChanged: (v) {
                        setState(() => _enabled = v);
                        unawaited(_persistAndPushMaster());
                      },
                    ),
                  ),
                ],
              ),
            ),
            if (!_loaded)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: CircularProgressIndicator(),
              )
            else
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Channels: $_channelCount',
                          style: TextStyle(
                              color: p.textSecondary,
                              fontSize: AppFontSize.label)),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        children: List.generate(
                          ChannelManagerSheet.maxChannels -
                              ChannelManagerSheet.minChannels +
                              1,
                          (i) {
                            final count = ChannelManagerSheet.minChannels + i;
                            return Semantics(
                              button: true,
                              selected: _channelCount == count,
                              label: '$count channels',
                              child: ChoiceChip(
                                label: Text('$count'),
                                selected: _channelCount == count,
                                onSelected: (_) {
                                  setState(() => _channelCount = count);
                                  unawaited(_persistAndPushMaster());
                                },
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      for (var ch = 0; ch < _channelCount; ch++)
                        Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: p.surfaceContainerHigh,
                            borderRadius: AppRadii.r10All,
                            border: Border.all(color: p.hairline),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'CH ${ch + 1} (${_labels[ch]})  ·  '
                                '${_trims[ch].toStringAsFixed(1)} dB  ·  '
                                '${_delays[ch].toStringAsFixed(1)} ms',
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: AppFontSize.label,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Row(
                                children: [
                                  SizedBox(
                                    width: 44,
                                    child: Text(
                                      'Trim',
                                      style: TextStyle(
                                        color: p.textSecondary,
                                        fontSize: AppFontSize.caption,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Semantics(
                                      label: '${_labels[ch]} trim in decibels',
                                      child: Slider(
                                        min: ChannelManagerSheet.minTrimDb,
                                        max: ChannelManagerSheet.maxTrimDb,
                                        value: _trims[ch],
                                        onChanged: _enabled
                                            ? (v) =>
                                                setState(() => _trims[ch] = v)
                                            : null,
                                        onChangeEnd: _enabled
                                            ? (_) => unawaited(
                                                _persistAndPushChannel(ch))
                                            : null,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                children: [
                                  SizedBox(
                                    width: 44,
                                    child: Text(
                                      'Delay',
                                      style: TextStyle(
                                        color: p.textSecondary,
                                        fontSize: AppFontSize.caption,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Semantics(
                                      label:
                                          '${_labels[ch]} delay in milliseconds',
                                      child: Slider(
                                        min: ChannelManagerSheet.minDelayMs,
                                        max: ChannelManagerSheet.maxDelayMs,
                                        value: _delays[ch],
                                        onChanged: _enabled
                                            ? (v) =>
                                                setState(() => _delays[ch] = v)
                                            : null,
                                        onChangeEnd: _enabled
                                            ? (_) => unawaited(
                                                _persistAndPushChannel(ch))
                                            : null,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
