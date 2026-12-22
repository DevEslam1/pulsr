// lib/features/sheets/song_info_sheet.dart
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:share_plus/share_plus.dart';

import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/di/injection.dart';
import 'ringtone_retry_controller.dart';
import '../../core/theme/aura_theme.dart';
import '../../core/utils/error_logger.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/l10n_extensions.dart';
import '../../core/utils/platform_capabilities.dart';
import '../../core/widgets/cached_artwork.dart';
import '../../core/widgets/pulsr_dialog.dart';
import '../../core/widgets/pulsr_slider.dart';
import '../../data/audio/bpm_override_store.dart';
import '../../data/audio/headphone_profiles_repository.dart';
import '../../domain/models/headphone_profile.dart';
import '../../data/audio/per_song_eq_store.dart';
import '../../data/audio/per_song_volume_store.dart';
import '../../data/audio/song_rating_store.dart';
import '../../data/db/app_database.dart';
import '../../data/scanner/media_scanner_service.dart';
import '../../domain/repositories/music_repository_interface.dart';
import '../../domain/models/audio_quality_info.dart';
import '../../domain/models/eq_preset.dart';
import '../player/cubit/player_cubit.dart';
import '../player/presentation/widgets/audio_quality_badge.dart';
import '../../data/party/listen_together_service.dart';
import '../party/presentation/party_sheet.dart';
import '../../core/widgets/pulsr_bottom_sheet.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_typography.dart';

part 'song_info_sheet_widgets.dart';

class SongInfoSheet extends StatefulWidget {
  final SongsTableData song;
  final BuildContext? parentContext;

  const SongInfoSheet({super.key, required this.song, this.parentContext});

  static Future<void> show(BuildContext context,
      {required SongsTableData song}) {
    return PulsrSheetHelper.showPulsrSheet<void>(
      context: context,
      wrapWithContainer: true,
      builder: (_) => SongInfoSheet(song: song, parentContext: context),
    );
  }

  @override
  State<SongInfoSheet> createState() => _SongInfoSheetState();
}

class _SongInfoSheetState extends State<SongInfoSheet> {
  late SongsTableData _song;
  SongsTableData get song => _song;

  @override
  void initState() {
    super.initState();
    _song = widget.song;
    _enrichIfMissingQuality();
  }

  @override
  void didUpdateWidget(SongInfoSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.song.id != oldWidget.song.id || widget.song != oldWidget.song) {
      _song = widget.song;
      _enrichIfMissingQuality();
    }
  }

  Future<void> _enrichIfMissingQuality() async {
    if (_song.sampleRate == null || _song.sampleRate! <= 0) {
      if (_song.path.isNotEmpty &&
          !_song.path.startsWith('http') &&
          !_song.path.startsWith('ytmusic://')) {
        try {
          if (getIt.isRegistered<MediaScannerService>()) {
            await getIt<MediaScannerService>()
                .enrichAudioQuality(_song.id, _song.path);
          }
          if (getIt.isRegistered<IMusicRepository>()) {
            final res = await getIt<IMusicRepository>().getSongById(_song.id);
            final updated = res.fold((_) => null, (s) => s);
            if (mounted && updated != null && updated.sampleRate != null) {
              setState(() {
                _song = updated;
              });
            }
          }
        } catch (e, st) {
          ErrorLogger.log('enrichAudioQuality failed in SongInfoSheet',
              error: e, stackTrace: st, category: 'SongInfoSheet');
        }
      }
    }
  }

  Future<void> _shareSong(BuildContext context) async {
    final text =
        '${context.l10n.browseCheckOut} "${song.title}" ${context.l10n.browseBy} ${song.artist} ${context.l10n.browseOnPulsr}';
    try {
      if (song.path.isNotEmpty && !song.path.startsWith('ytmusic://')) {
        final exists = await File(song.path).exists();
        if (exists) {
          await SharePlus.instance.share(
            ShareParams(files: [XFile(song.path)], text: text),
          );
          return;
        }
      }
      await SharePlus.instance.share(ShareParams(text: text));
    } catch (e, st) {
      ErrorLogger.log('Failed to share song',
          error: e, stackTrace: st, category: 'SongInfoSheet');
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.somethingWentWrong)),
        );
      }
    }
  }

  void _showRingtoneOptions(BuildContext context) {
    RingtoneRetryController.showOptionsSheet(
      hostContext: context,
      songPath: song.path,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final quality = AudioQualityInfo.fromSong(song);

    return PulsrBottomSheetContainer(
      child: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.s20, AppSpacing.xs, AppSpacing.s20, AppSpacing.lg),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hero Track Identity Card
              Container(
                padding: const EdgeInsets.all(AppSpacing.s14),
                decoration: BoxDecoration(
                  color: p.surfaceContainer,
                  borderRadius: AppRadii.r18All,
                  border: Border.all(color: p.hairline),
                ),
                child: Row(
                  children: [
                    CachedArtwork(
                      id: song.id,
                      remoteUrl: song.remoteArtworkUrl,
                      type: ArtworkType.AUDIO,
                      size: 68,
                      borderRadius: 16,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: AppFontSize.bodySmall,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              // Quality & Codec Bento Card
              Container(
                padding: const EdgeInsets.all(AppSpacing.s14),
                decoration: BoxDecoration(
                  color: p.surfaceContainer.withValues(alpha: 0.72),
                  borderRadius: AppRadii.r16All,
                  border: Border.all(color: p.hairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            context.l10n.qualityAndCodec,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppFontSize.caption,
                              fontWeight: FontWeight.w800,
                              letterSpacing: AppTracking.wide,
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        AudioQualityBadge(
                            song: song, activeColor: p.accent, compact: true),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Divider(color: p.hairline, height: 1),
                    const SizedBox(height: AppSpacing.xs),
                    _buildInfoRow(context.l10n.audioFormat, quality.format, p),
                    if (quality.bitrateKbps != null)
                      _buildInfoRow(
                          context.l10n.bitrate,
                          '${quality.bitrateKbps} kbps (${quality.tierLabel})',
                          p),
                    _buildInfoRow(
                      context.l10n.sampleRate,
                      quality.sampleRate != 'Unknown'
                          ? ((quality.bitDepth.isNotEmpty &&
                                  quality.bitDepth != 'Unknown')
                              ? '${quality.sampleRate} / ${quality.bitDepth}'
                              : quality.sampleRate)
                          : (quality.bitDepth.isNotEmpty &&
                                  quality.bitDepth != 'Unknown'
                              ? quality.bitDepth
                              : context.l10n.dspUnknown),
                      p,
                    ),
                    _buildInfoRow(context.l10n.channels, quality.channels, p),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              // Metadata & File Info Card
              Container(
                padding: const EdgeInsets.all(AppSpacing.s14),
                decoration: BoxDecoration(
                  color: p.surfaceContainer.withValues(alpha: 0.72),
                  borderRadius: AppRadii.r16All,
                  border: Border.all(color: p.hairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInfoRow(context.l10n.album, song.album, p),
                    _buildInfoRow(
                        context.l10n.duration,
                        Formatters.formatDuration(
                            Duration(milliseconds: song.durationMs)),
                        p),
                    _buildInfoRow(context.l10n.playCount,
                        context.l10n.playCountTimes(song.playCount), p),
                    if (song.fileSize != null)
                      _buildInfoRow(
                          context.l10n.fileSize,
                          '${(song.fileSize! / (1024 * 1024)).toStringAsFixed(2)} MB',
                          p),
                    _buildInfoRow(context.l10n.filePath, song.path, p),
                  ],
                ),
              ),

              // FIX-M6: Use _AudioOverridesSection with cached stores
              _AudioOverridesSection(song: song),
              _buildPlaybackToolsSection(context, p),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        backgroundColor:
                            p.surfaceContainer.withValues(alpha: 0.65),
                        padding:
                            const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.r14All,
                        ),
                        side: BorderSide(color: p.hairline),
                      ),
                      onPressed: () => _shareSong(context),
                      icon:
                          Icon(Icons.share_rounded, size: 19, color: p.accent),
                      label: Text(
                        context.l10n.share,
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: p.textPrimary),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        backgroundColor:
                            p.surfaceContainer.withValues(alpha: 0.65),
                        padding:
                            const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.r14All,
                        ),
                        side: BorderSide(color: p.hairline),
                      ),
                      onPressed: PlatformCapabilities.hasRingtoneManager
                          ? () => _showRingtoneOptions(context)
                          : () {
                              ScaffoldMessenger.of(context).clearSnackBars();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content:
                                      Text(context.l10n.ringtoneAndroidOnly),
                                ),
                              );
                            },
                      icon: Icon(Icons.ring_volume_rounded,
                          size: 19,
                          color: PlatformCapabilities.hasRingtoneManager
                              ? p.accent
                              : p.textTertiary),
                      label: Text(
                        context.l10n.ringtone,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: PlatformCapabilities.hasRingtoneManager
                                ? p.textPrimary
                                : p.textTertiary),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                width: double.infinity,
                child: Builder(
                  builder: (context) {
                    final inParty = getIt.isRegistered<ListenTogetherService>() &&
                        getIt<ListenTogetherService>().inParty;
                    return OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        backgroundColor: inParty
                            ? p.accent.withValues(alpha: 0.12)
                            : p.surfaceContainer.withValues(alpha: 0.65),
                        padding:
                            const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.r14All,
                        ),
                        side: BorderSide(
                          color: inParty
                              ? p.accent.withValues(alpha: 0.5)
                              : p.hairline,
                        ),
                      ),
                      onPressed: () {
                        final env = CapturedSheetContext.capture(
                          context,
                          parentContext: widget.parentContext,
                        );
                        env.popSheet();
                        final host = env.liveHostContext;
                        if (host != null) {
                          PartySheet.show(host);
                        }
                      },
                      icon: Icon(Icons.group_rounded, size: 20, color: p.accent),
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              context.l10n.listenTogetherPartyMode,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          if (inParty) ...[
                            const SizedBox(width: AppSpacing.xs),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: p.accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              if (PlatformCapabilities.hasTagEditor)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      backgroundColor: p.accent,
                      foregroundColor: p.onAccent,
                      padding:
                          const EdgeInsets.symmetric(vertical: AppSpacing.s14),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.r14All,
                      ),
                    ),
                    onPressed: () {
                      final env = CapturedSheetContext.capture(
                        context,
                        parentContext: widget.parentContext,
                      );
                      env.popSheet();
                      env.pushRoute('/tag-editor', extra: song);
                    },
                    icon: const Icon(Icons.edit_note_rounded, size: 20),
                    label: Text(
                      context.l10n.editTags,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: AppFontSize.callout),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
  }

  /// F-28 (save DSP snapshot) + F-57 (per-track bookmark controls).
  Widget _buildPlaybackToolsSection(BuildContext context, PulsrPalette p) {
    PlayerCubit? playerCubit;
    try {
      playerCubit = context.read<PlayerCubit>();
    } catch (e, st) {
      ErrorLogger.log('SongInfoSheet reading PlayerCubit failed',
          error: e, stackTrace: st, category: 'SongInfoSheet');
    }
    if (playerCubit == null) return const SizedBox.shrink();
    final cubit = playerCubit;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.s14),
      decoration: BoxDecoration(
        color: p.surfaceContainer,
        borderRadius: AppRadii.r16All,
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.playbackTools,
            style: TextStyle(
              fontSize: AppFontSize.label,
              fontWeight: FontWeight.w700,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          // F-28: manual DSP snapshot save for the current album.
          InkWell(
            onTap: () async {
              await cubit.saveDspSnapshot();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).clearSnackBars();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(context.l10n.dspSavedAlbum)),
              );
            },
            borderRadius: AppRadii.r8All,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.l10n.saveDspAlbum,
                    style: TextStyle(
                        fontSize: AppFontSize.label,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary),
                  ),
                  Icon(Icons.save_outlined, size: 18, color: p.accent),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s6),
          Divider(color: p.hairline, height: 1),
          const SizedBox(height: AppSpacing.s6),
          // F-57: bookmark controls for the currently playing track.
          _buildBookmarkRow(context, p, cubit),
        ],
      ),
    );
  }

  Widget _buildBookmarkRow(
      BuildContext context, PulsrPalette p, PlayerCubit cubit) {
    final current = cubit.state.currentSong;
    if (current == null || current.id != song.id) {
      return Text(
        context.l10n.bookmarkHint,
        style: TextStyle(color: p.textSecondary, fontSize: AppFontSize.label),
      );
    }

    return StatefulBuilder(
      builder: (context, setLocalState) {
        final stored = cubit.storedBookmarkFor(song);
        final storedLabel = stored == null
            ? context.l10n.notSetLabel
            : Formatters.formatDuration(
                Duration(milliseconds: stored.positionMs));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  context.l10n.bookmarkLabel,
                  style: TextStyle(
                      fontSize: AppFontSize.label,
                      fontWeight: FontWeight.w700,
                      color: p.textSecondary),
                ),
                Text(
                  stored == null
                      ? storedLabel
                      : context.l10n.resumeAtTpl(storedLabel),
                  style: TextStyle(
                      fontSize: AppFontSize.label,
                      fontWeight: FontWeight.w700,
                      color: stored == null ? p.textSecondary : p.accent),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                if (stored != null)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: p.accent,
                      side: BorderSide(color: p.accent.withValues(alpha: 0.4)),
                    ),
                    onPressed: () async {
                      await cubit
                          .seek(Duration(milliseconds: stored.positionMs));
                    },
                    icon: const Icon(Icons.play_arrow_rounded, size: 16),
                    label: Text(context.l10n.resumeAction),
                  ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.textPrimary,
                    side: BorderSide(color: p.hairline),
                  ),
                  onPressed: () async {
                    final saved = await cubit.saveBookmark();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).clearSnackBars();
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(saved
                          ? context.l10n.bookmarkSaved
                          : context.l10n.bookmarkEarly),
                    ));
                    setLocalState(() {});
                  },
                  icon: const Icon(Icons.bookmark_add_outlined, size: 16),
                  label: Text(context.l10n.save),
                ),
                if (stored != null)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: p.textPrimary,
                      side: BorderSide(color: p.hairline),
                    ),
                    onPressed: () async {
                      await cubit.clearBookmark();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).clearSnackBars();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(context.l10n.bookmarkCleared)),
                      );
                      setLocalState(() {});
                    },
                    icon: const Icon(Icons.bookmark_remove_outlined, size: 16),
                    label: Text(context.l10n.clear),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildInfoRow(String label, String value, PulsrPalette p) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: TextStyle(
                  color: p.textSecondary,
                  fontSize: AppFontSize.bodySmall,
                  fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                  color: p.textPrimary,
                  fontSize: AppFontSize.bodySmall,
                  fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _BpmOverrideDialog extends StatefulWidget {
  final double? currentBpm;

  const _BpmOverrideDialog({this.currentBpm});

  @override
  State<_BpmOverrideDialog> createState() => _BpmOverrideDialogState();
}

class _BpmOverrideDialogState extends State<_BpmOverrideDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.currentBpm?.toStringAsFixed(0) ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final raw = _controller.text.trim();
    if (raw.isEmpty) {
      Navigator.of(context, rootNavigator: true).pop('');
      return;
    }
    final bpm = double.tryParse(raw);
    if (bpm == null ||
        !bpm.isFinite ||
        bpm < BpmOverrideStore.minBpm ||
        bpm > BpmOverrideStore.maxBpm) {
      setState(() {
        _error = context.l10n.browseEnterBpmRange;
      });
      return;
    }
    Navigator.of(context, rootNavigator: true).pop(raw);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PulsrDialog(
      icon: Icon(Icons.speed_rounded, color: p.accent, size: 28),
      title: Text(context.l10n.trackBpm),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.bpmXfadeDesc,
              style: TextStyle(
                  color: p.textSecondary, fontSize: AppFontSize.bodySmall),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _controller,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(color: p.textPrimary),
              decoration: InputDecoration(
                hintText: 'e.g. 128',
                hintStyle: TextStyle(color: p.textTertiary),
                errorText: _error,
                filled: true,
                fillColor: p.surfaceContainerHigh.withValues(alpha: 0.5),
                border: OutlineInputBorder(
                  borderRadius: AppRadii.r12All,
                  borderSide: BorderSide(color: p.hairline),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: AppRadii.r12All,
                  borderSide: BorderSide(color: p.hairline),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: AppRadii.r12All,
                  borderSide: BorderSide(color: p.accent, width: 1.5),
                ),
              ),
              onChanged: (_) {
                if (_error != null) {
                  setState(() => _error = null);
                }
              },
              onSubmitted: (_) => _save(),
            ),
          ],
        ),
      ),
      actions: [
        if (widget.currentBpm != null)
          TextButton(
            onPressed: () => Navigator.of(context, rootNavigator: true).pop(''),
            child: Text(context.l10n.clear),
          ),
        TextButton(
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(null),
          style: TextButton.styleFrom(
            foregroundColor: p.textSecondary,
          ),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(
            backgroundColor: p.accent,
            foregroundColor: p.onAccent,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.r12All,
            ),
          ),
          child: Text(context.l10n.save),
        ),
      ],
    );
  }
}
