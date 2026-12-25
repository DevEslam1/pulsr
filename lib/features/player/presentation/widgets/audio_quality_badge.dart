import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/presentation/audio_quality_presentation.dart';
import '../../../../data/audio/dsd_decoder_helper.dart';
import '../../../../data/db/app_database.dart';
import '../../../../domain/models/audio_output_info.dart';
import '../../../../domain/models/audio_quality_info.dart';
import '../../../../domain/models/ytm_audio_quality.dart';
import '../../../settings/cubit/settings_cubit.dart';
import '../../../../data/services/usb_exclusive_service.dart';
import '../../../../core/utils/l10n_extensions.dart';
import '../../../../core/theme/aura_theme.dart';
import 'audio_quality_sheet.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_typography.dart';

class AudioQualityBadge extends StatelessWidget {
  final SongsTableData? song;
  final Color activeColor;
  final bool compact;
  final bool showDevice;

  const AudioQualityBadge({
    super.key,
    required this.song,
    required this.activeColor,
    this.compact = false,
    this.showDevice = true,
  });

  @override
  Widget build(BuildContext context) {
    if (song == null) return const SizedBox.shrink();

    // F-14: select only the two settings fields this badge consumes instead
    // of watching the whole SettingsCubit state (any settings mutation used
    // to rebuild every badge in every player theme).
    final streamingQuality = context.select<SettingsCubit, YtmAudioQuality>(
        (c) => c.state.streamingQuality);
    final output = context.select<SettingsCubit, AudioOutputInfo?>(
        (c) => c.state.currentOutputDevice);
    final info = AudioQualityInfo.fromSong(
      song,
      streamingQuality: streamingQuality,
      dsdDopActive: DsdDecoderHelper.dsdDopActive,
      dsdNativeActive: DsdDecoderHelper.dsdNativeActive,
    );
    final isUsb = output?.isUsbDac == true;
    final isBitPerfect = output?.isBitPerfectActive == true;
    final isUsbStreaming =
        isUsb && UsbExclusiveService().lastStatus.streamingActive;

    final outputRate = (output != null && output.targetSampleRate > 0)
        ? output.targetSampleRate ~/ 1000
        : (output != null && output.sampleRate > 0
            ? output.sampleRate ~/ 1000
            : 44);

    final palette = context.palette;
    final gold = palette.goldAccent;

    final outputBitDepth = (output != null && output.targetBitDepth > 0)
        ? output.targetBitDepth
        : (output != null && output.bitDepth > 0 ? output.bitDepth : 16);
    // Android AudioFormat.ENCODING_PCM_FLOAT == 4
    final isFloatOutput = output != null &&
        (output.sinkPcmEncoding == 4 || output.pcmEncoding == 4);
    final is16BitFallback = output != null &&
        !isBitPerfect &&
        !isFloatOutput &&
        outputBitDepth == 16 &&
        (song!.bitDepth ?? 0) > 16;

    final deviceShortName = output == null
        ? 'DAC'
        : (output.isUsb
            ? 'USB DAC'
            : (output.isBt
                ? 'Bluetooth'
                : (output.isSpeaker ? 'Speaker' : 'DAC')));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => AudioQualitySheet.show(context, song!, activeColor),
        borderRadius: AppRadii.r20All,
        child: Ink(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 7.5 : 12,
            vertical: compact ? 3.0 : 6,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                (isUsb ? gold : info.badgeColor).withValues(alpha: 0.20),
                (isUsb ? gold : info.badgeColor).withValues(alpha: 0.06),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: AppRadii.r20All,
            border: Border.all(
              color: (isUsb ? gold : info.badgeColor).withValues(alpha: 0.45),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: (isUsb ? gold : info.badgeColor).withValues(alpha: 0.14),
                blurRadius: 8,
                spreadRadius: -1,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isUsb ? Icons.usb_rounded : info.icon,
                  size: compact ? 12 : 14,
                  color: isUsb ? gold : info.badgeColor,
                ),
                SizedBox(width: compact ? 5.0 : AppSpacing.s6),
                Text(
                  info.shortBadgeLabel,
                  style: TextStyle(
                    color: isUsb ? gold : palette.textPrimary,
                    fontSize: compact ? AppFontSize.caption : AppFontSize.label,
                    fontWeight: FontWeight.w800,
                    letterSpacing: AppTracking.overline,
                  ),
                ),
                if (showDevice) ...[
                  const SizedBox(width: AppSpacing.s6),
                  Container(
                    width: 3,
                    height: 3,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.textTertiary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s6),
                  Text(
                    isUsbStreaming
                        ? context.l10n.exclusiveUsbActive
                        : (isBitPerfect
                            ? '$deviceShortName • Direct'
                            : (isFloatOutput
                                ? '$deviceShortName • F32/${outputRate}kHz'
                                : (is16BitFallback
                                    ? '$deviceShortName • ${outputRate}kHz/16b (FB)'
                                    : '$deviceShortName • ${outputRate}kHz/${outputBitDepth}b'))),
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: AppFontSize.caption,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                SizedBox(width: compact ? 3.5 : AppSpacing.xxs),
                Icon(
                  Icons.tune_rounded,
                  size: compact ? 10.5 : 13,
                  color:
                      (isUsb ? gold : info.badgeColor).withValues(alpha: 0.8),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
