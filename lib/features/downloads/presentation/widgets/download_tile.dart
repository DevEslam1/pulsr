// lib/features/downloads/presentation/widgets/download_tile.dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:on_audio_query/on_audio_query.dart';
import '../../../../core/errors/error_message_resolver.dart';
import '../../../../core/theme/aura_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/cached_artwork.dart';
import '../../../../core/widgets/pulsr_badge.dart';
import '../../../../core/widgets/pulsr_dialog.dart';
import '../../../../core/widgets/pulsr_progress.dart';
import '../../../../core/widgets/pulsr_toast.dart';
import '../../../../domain/models/download_task.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../cubit/downloads_cubit.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_radii.dart';
import 'package:pulsr/core/constants/app_typography.dart';
import 'package:pulsr/core/motion/pulsr_motion.dart';

class DownloadTile extends StatelessWidget {
  final DownloadTask task;

  const DownloadTile({
    super.key,
    required this.task,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final cubit = context.read<DownloadsCubit>();
    final l10n = AppLocalizations.of(context)!;

    final (statusIcon, statusColor, statusLabel) = switch (task.status) {
      DownloadStatus.downloading => (
          Icons.downloading_rounded,
          p.accent,
          l10n.statusDownloading,
        ),
      DownloadStatus.tagging => (
          Icons.tune_rounded,
          p.accent,
          l10n.statusEmbedding,
        ),
      DownloadStatus.queued => (
          Icons.schedule_rounded,
          p.accent.withValues(alpha: 0.7),
          l10n.statusQueued,
        ),
      DownloadStatus.paused => (
          Icons.pause_circle_outline_rounded,
          p.textTertiary,
          l10n.statusPaused,
        ),
      DownloadStatus.complete => (
          Icons.check_circle_rounded,
          p.success,
          l10n.statusCompleted,
        ),
      DownloadStatus.failed => (
          Icons.error_outline_rounded,
          p.error,
          l10n.statusFailed,
        ),
    };

    final resolvedBytes = task.fileSize;
    final formattedSize = resolvedBytes != null && resolvedBytes > 0
        ? Formatters.formatBytes(resolvedBytes)
        : null;

    final formatLabel = (task.format != null && task.format!.isNotEmpty)
        ? task.format!.toUpperCase()
        : null;
    final bitrateLabel = (task.bitrate != null && task.bitrate! > 0)
        ? '${task.bitrate} kbps'
        : null;
    final codecLabel =
        [formatLabel, bitrateLabel].whereType<String>().join(' ');
    final subtitleParts = <String>[
      if (task.artist.isNotEmpty) task.artist,
      if (codecLabel.isNotEmpty) codecLabel,
      if (formattedSize != null) formattedSize,
    ];
    final subtitleText = subtitleParts.join(' • ');

    final hasArtwork = task.artworkUrl != null && task.artworkUrl!.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: p.surfaceContainer,
        borderRadius: AppRadii.r16All,
        border: Border.all(color: p.hairline),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.s10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (hasArtwork)
                ClipRRect(
                  borderRadius: AppRadii.r12All,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CachedArtwork(
                          id: task.localSongId ?? task.sourceSongId ?? -1,
                          remoteUrl: task.artworkUrl,
                          type: ArtworkType.AUDIO,
                          size: 44,
                          borderRadius: AppRadii.r12,
                        ),
                        if (task.status == DownloadStatus.complete)
                          PositionedDirectional(
                            end: 2,
                            bottom: 2,
                            child: Container(
                              padding: const EdgeInsets.all(1.5),
                              decoration: BoxDecoration(
                                color: p.surface,
                                shape: BoxShape.circle,
                              ),
                              child: AnimatedSwitcher(
                                duration: context.motionMs(200),
                                switchInCurve: Curves.easeOutBack,
                                switchOutCurve: Curves.easeIn,
                                child: Icon(
                                  Icons.check_circle_rounded,
                                  key: ValueKey(task.status),
                                  color: p.success,
                                  size: 14,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                )
              else
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: AppRadii.r12All,
                  ),
                  child: AnimatedSwitcher(
                    duration: context.motionMs(200),
                    switchInCurve: Curves.easeOutBack,
                    switchOutCurve: Curves.easeIn,
                    child: Icon(
                      statusIcon,
                      key: ValueKey(task.status),
                      color: statusColor,
                      size: 22,
                    ),
                  ),
                ),
              const SizedBox(width: AppSpacing.s10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title.isNotEmpty ? task.title : task.videoId,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: AppFontSize.callout,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s2),
                    Row(
                      children: [
                        if (subtitleText.isNotEmpty)
                          Flexible(
                            child: Text(
                              subtitleText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: AppFontSize.bodySmall,
                              ),
                            ),
                          ),
                        if (task.status != DownloadStatus.complete) ...[
                          const SizedBox(width: AppSpacing.xxs),
                          AnimatedSwitcher(
                            duration: context.motionMs(200),
                            child: PulsrBadge(
                              key: ValueKey(task.status),
                              label: statusLabel,
                              color: switch (task.status) {
                                DownloadStatus.complete =>
                                  PulsrBadgeColor.success,
                                DownloadStatus.failed => PulsrBadgeColor.error,
                                DownloadStatus.paused =>
                                  PulsrBadgeColor.neutral,
                                _ => PulsrBadgeColor.accent,
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              // FIX-A12: Direct cancel button during active download or queued state
              if (task.status == DownloadStatus.downloading ||
                  task.status == DownloadStatus.tagging ||
                  task.status == DownloadStatus.queued)
                IconButton(
                  icon: Icon(Icons.close_rounded,
                      color: p.textSecondary, size: 20),
                  tooltip: l10n.cancel,
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  onPressed: () async {
                    final title =
                        task.title.isNotEmpty ? task.title : task.videoId;
                    final toastContext =
                        Scaffold.maybeOf(context)?.context ?? context;
                    await cubit.cancelDownload(task.videoId);
                    if (!toastContext.mounted) return;
                    if (cubit.state.error != null ||
                        cubit.state.tasks.containsKey(task.videoId)) {
                      return;
                    }
                    PulsrToast.show(
                      toastContext,
                      message: '$title ${l10n.statusCancelled.toLowerCase()}',
                      icon: Icons.cancel_outlined,
                      actionLabel: l10n.retry,
                      onActionPressed: () => cubit.queueDownload(task),
                    );
                  },
                ),
              Semantics(
                label: '${l10n.browseDownloadActionsFor} ${task.title}',
                button: true,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  child: PopupMenuButton<String>(
                    icon: Icon(Icons.more_vert_rounded,
                        color: p.textSecondary, size: 20),
                    color: p.surfaceContainerHigh,
                    onSelected: (action) async {
                      switch (action) {
                        case 'pause':
                          await cubit.pauseDownload(task.videoId);
                          break;
                        case 'resume':
                          await cubit.resumeDownload(task.videoId);
                          break;
                        case 'retry':
                          await cubit.retryDownload(task.videoId);
                          break;
                        case 'delete':
                          final toastContext =
                              Scaffold.maybeOf(context)?.context ?? context;
                          final confirmed =
                              await PulsrDialogHelper.showConfirmDialog(
                            context,
                            title: l10n.delete,
                            message: l10n.deleteFileConfirmBody(
                                task.title.isNotEmpty
                                    ? task.title
                                    : task.videoId),
                            icon: Icons.delete_outline_rounded,
                            confirmLabel: l10n.delete,
                            isDestructive: true,
                          );
                          if (confirmed != true) return;
                          await cubit.deleteDownload(task.videoId);
                          if (!toastContext.mounted) return;
                          if (cubit.state.error != null ||
                              cubit.state.tasks.containsKey(task.videoId)) {
                            return;
                          }
                          PulsrToast.show(
                            toastContext,
                            message: l10n.songDeleted,
                            icon: Icons.delete_outline_rounded,
                            isSuccess: true,
                          );
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      if (task.status.canPause)
                        PopupMenuItem(
                          value: 'pause',
                          child: Row(
                            children: [
                              Icon(Icons.pause_rounded,
                                  size: 18, color: p.textPrimary),
                              const SizedBox(width: AppSpacing.s10),
                              Text(l10n.pause),
                            ],
                          ),
                        ),
                      if (task.status.canResume)
                        PopupMenuItem(
                          value: 'resume',
                          child: Row(
                            children: [
                              Icon(Icons.play_arrow_rounded,
                                  size: 18, color: p.textPrimary),
                              const SizedBox(width: AppSpacing.s10),
                              Text(l10n.resume),
                            ],
                          ),
                        ),
                      if (task.status.canRetry)
                        PopupMenuItem(
                          value: 'retry',
                          child: Row(
                            children: [
                              Icon(Icons.refresh_rounded,
                                  size: 18, color: p.textPrimary),
                              const SizedBox(width: AppSpacing.s10),
                              Text(l10n.retry),
                            ],
                          ),
                        ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline_rounded,
                                size: 18, color: p.error),
                            const SizedBox(width: AppSpacing.s10),
                            Text(l10n.delete, style: TextStyle(color: p.error)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: context.motionMs(200),
            curve: Curves.easeOutCubic,
            child: (task.status == DownloadStatus.downloading ||
                    task.status == DownloadStatus.tagging ||
                    task.status == DownloadStatus.paused)
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: AppSpacing.sm),
                      TweenAnimationBuilder<double>(
                        duration: context.motion(PulsrDurations.layout),
                        curve: Curves.easeOut,
                        tween: Tween<double>(
                          begin: 0.0,
                          end: task.progress.clamp(0.0, 1.0),
                        ),
                        builder: (context, animatedProgress, _) {
                          final progressValue =
                              task.status == DownloadStatus.tagging
                                  ? null
                                  : (task.status == DownloadStatus.paused ||
                                          animatedProgress > 0
                                      ? animatedProgress
                                      : null);
                          return Semantics(
                            label: statusLabel,
                            value: progressValue == null
                                ? null
                                : '${(progressValue * 100).toStringAsFixed(0)}%',
                            child: progressValue != null
                                ? PulsrProgressBar.determinate(
                                    value: progressValue,
                                    height: 6,
                                    color: p.accent,
                                    backgroundColor: p.surfaceContainerHigh,
                                    borderRadius: AppRadii.r4All,
                                  )
                                : PulsrProgressBar.indeterminate(
                                    height: 6,
                                    color: p.accent,
                                    backgroundColor: p.surfaceContainerHigh,
                                    borderRadius: AppRadii.r4All,
                                  ),
                          );
                        },
                      ),
                      if (task.status == DownloadStatus.downloading ||
                          task.status == DownloadStatus.paused) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${(task.progress * 100).toStringAsFixed(0)}%',
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: AppFontSize.label,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (task.status == DownloadStatus.downloading &&
                                task.speedKbps != null &&
                                task.speedKbps! > 0) ...[
                              const SizedBox(width: AppSpacing.xs),
                              Flexible(
                                child: Text(
                                  l10n.downloadSpeedKbps(
                                    task.speedKbps!.toStringAsFixed(0),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: p.textTertiary,
                                      fontSize: AppFontSize.label),
                                ),
                              ),
                            ],
                            if (task.status == DownloadStatus.downloading &&
                                task.etaSeconds != null &&
                                task.etaSeconds! > 0) ...[
                              const SizedBox(width: AppSpacing.xs),
                              Flexible(
                                child: Text(
                                  '${l10n.browseEta} ${Formatters.formatDuration(Duration(seconds: task.etaSeconds!))}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: p.textTertiary,
                                      fontSize: AppFontSize.label),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  )
                : const SizedBox.shrink(),
          ),
          if (task.error != null && task.error!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, size: 14, color: p.error),
                const SizedBox(width: AppSpacing.s6),
                Expanded(
                  child: Text(
                    resolveUiErrorMessage(context, task.error!),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(color: p.error, fontSize: AppFontSize.label),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
