// lib/features/tag_editor/artwork_picker.dart
import 'dart:io';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:on_audio_query/on_audio_query.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/aura_theme.dart';
import '../../core/utils/l10n_extensions.dart';
import '../../core/widgets/cached_artwork.dart';
import 'package:pulsr/core/constants/app_spacing.dart';
import 'package:pulsr/core/constants/app_radii.dart';

class ArtworkPicker extends StatelessWidget {
  final int songId;
  final String? newArtworkPath;
  final Uint8List? artworkBytes;
  final bool removeArtwork;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  const ArtworkPicker({
    super.key,
    required this.songId,
    this.newArtworkPath,
    this.artworkBytes,
    this.removeArtwork = false,
    required this.onPick,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bool hasCustomNewImage =
        newArtworkPath != null && newArtworkPath!.isNotEmpty;
    final bool hasBytesImage =
        artworkBytes != null && artworkBytes!.isNotEmpty && !removeArtwork;

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cacheDim = (150 * dpr).clamp(150, 800).round();

    return Center(
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  borderRadius: AppRadii.r20All,
                  color: p.surfaceContainer,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.scrimAt(50 / 255),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: removeArtwork
                    ? Center(
                        child: Icon(Icons.music_note_rounded,
                            size: 64, color: p.textSecondary),
                      )
                    : hasCustomNewImage
                        ? Image.file(
                            File(newArtworkPath!),
                            fit: BoxFit.cover,
                            width: 150,
                            height: 150,
                            cacheWidth: cacheDim,
                            cacheHeight: cacheDim,
                            errorBuilder: (_, __, ___) => Center(
                              child: Icon(Icons.music_note_rounded,
                                  size: 64, color: p.textSecondary),
                            ),
                          )
                        : hasBytesImage
                            ? Image.memory(
                                artworkBytes!,
                                fit: BoxFit.cover,
                                width: 150,
                                height: 150,
                                cacheWidth: cacheDim,
                                cacheHeight: cacheDim,
                                errorBuilder: (_, __, ___) => Center(
                                  child: Icon(Icons.music_note_rounded,
                                      size: 64, color: p.textSecondary),
                                ),
                              )
                            : CachedArtwork(
                                id: songId,
                                type: ArtworkType.AUDIO,
                                size: 150,
                                borderRadius: 20,
                              ),
              ),
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: AppRadii.r20All,
                    color: AppColors.scrimAt(70 / 255),
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: context.l10n.changeCover,
                child: InkWell(
                  onTap: onPick,
                  borderRadius: AppRadii.full,
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: p.accent.withAlpha(200),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.camera_alt_rounded,
                        color: p.onAccent, size: 28),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(
                onPressed: onPick,
                icon: const Icon(Icons.image_outlined, size: 18),
                label: Text(context.l10n.changeCover),
                style: TextButton.styleFrom(
                  foregroundColor: p.accent,
                ),
              ),
              if ((hasCustomNewImage || hasBytesImage) && !removeArtwork) ...[
                const SizedBox(width: AppSpacing.xs),
                TextButton.icon(
                  onPressed: onRemove,
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: Text(context.l10n.removeCover),
                  style: TextButton.styleFrom(
                    foregroundColor: p.error,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
