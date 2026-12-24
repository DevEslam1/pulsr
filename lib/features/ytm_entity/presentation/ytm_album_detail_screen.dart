// lib/features/ytm_entity/presentation/ytm_album_detail_screen.dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:on_audio_query/on_audio_query.dart';

import '../../../core/constants/app_radii.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/di/injection.dart';
import '../../../core/errors/ytm_error_classifier.dart';
import '../../../core/services/ytm_entity_browse_service.dart';
import '../../../core/theme/aura_theme.dart';
import '../../../core/widgets/cached_artwork.dart';
import '../../../core/widgets/pulsr_back_button.dart';
import '../../../core/widgets/shimmer_skeleton.dart';
import '../../../data/db/app_database.dart';
import '../../auth/presentation/ytm_online_recovery_banner.dart';
import '../../player/cubit/player_cubit.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../ytm_search/cubit/ytm_download_cubit.dart';
import '../../ytm_search/presentation/widgets/ytm_download_button.dart';
import 'ytm_artist_detail_screen.dart';

/// Online YouTube Music Album detail page with full tracklist, 1-tap Play All,
/// Shuffle, Download Full Album, and navigation to the Artist page.
class YtmAlbumDetailScreen extends StatefulWidget {
  const YtmAlbumDetailScreen({
    super.key,
    required this.browseId,
    this.initialTitle,
    this.initialArtworkUrl,
  });

  final String browseId;
  final String? initialTitle;
  final String? initialArtworkUrl;

  @override
  State<YtmAlbumDetailScreen> createState() => _YtmAlbumDetailScreenState();
}

class _YtmAlbumDetailScreenState extends State<YtmAlbumDetailScreen> {
  YtmAlbumDetails? _album;
  List<SongsTableData> _trackSongData = const [];
  bool _isLoading = true;
  bool _isDownloadingAll = false;
  Object? _error;
  int _fetchGen = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant YtmAlbumDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.browseId != widget.browseId) {
      _album = null;
      _trackSongData = const [];
      _isDownloadingAll = false;
      _load();
    }
  }

  Future<void> _load() async {
    final gen = ++_fetchGen;
    final isOffline =
        context.read<SettingsCubit?>()?.state.offlineOnlyMode ?? false;
    if (isOffline) {
      setState(() {
        _isLoading = false;
        _error = const YtmException('OFFLINE_ONLY');
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final service = getIt<YtmEntityBrowseService>();
      final album = await service.fetchAlbum(widget.browseId);
      if (!mounted || gen != _fetchGen) return;
      if (album == null) {
        setState(() {
          _isLoading = false;
          _error = const YtmException('YTM_NETWORK', 'Could not load album');
        });
        return;
      }
      final memoized =
          album.tracks.map((t) => t.toSongData()).toList(growable: false);
      setState(() {
        _album = album;
        _trackSongData = memoized;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || gen != _fetchGen) return;
      setState(() {
        _isLoading = false;
        _error = e;
      });
    }
  }

  Future<void> _downloadAll() async {
    final album = _album;
    if (album == null ||
        album.tracks.isEmpty ||
        _isDownloadingAll ||
        !getIt.isRegistered<YtmDownloadCubit>()) {
      return;
    }
    setState(() => _isDownloadingAll = true);
    try {
      final songs = _trackSongData.isNotEmpty
          ? _trackSongData
          : album.tracks.map((t) => t.toSongData()).toList(growable: false);
      final report =
          await getIt<YtmDownloadCubit>().downloadAllDetailed(songs);
      if (!mounted) return;
      final isAr = Localizations.localeOf(context).languageCode == 'ar';
      final String message;
      if (report.queued > 0) {
        message = isAr
            ? 'تمت إضافة ${report.queued} أغاني لقائمة التحميل'
            : 'Queued ${report.queued} tracks for download';
      } else if (report.failed > 0) {
        message = report.firstError ??
            (isAr ? 'تعذّر تحميل الألبوم' : 'Could not download album');
      } else if (report.skippedLocal > 0 && report.alreadyActive == 0) {
        message =
            isAr ? 'الألبوم محمّل بالفعل' : 'Album is already downloaded';
      } else if (report.alreadyActive > 0) {
        message = isAr
            ? 'الألبوم قيد التحميل بالفعل'
            : 'Album is already downloading';
      } else {
        message = isAr
            ? 'لا توجد أغاني جديدة للتحميل'
            : 'No new tracks to download';
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) setState(() => _isDownloadingAll = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final title = _album?.title ?? widget.initialTitle ?? 'Album';
    final art = _album?.artworkUrl ?? widget.initialArtworkUrl;

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        leading: const PulsrBackButton(),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w800),
        ),
      ),
      body: _isLoading
          ? const SkeletonList(padding: EdgeInsets.all(AppSpacing.md))
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: YtmOnlineRecoveryBanner(
                    signal: YtmErrorClassifier.classify(_error!).signal,
                    errorCode: _error is YtmException
                        ? (_error as YtmException).code
                        : null,
                    onRetry: _load,
                  ),
                )
              : CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          children: [
                            ClipRRect(
                              borderRadius: AppRadii.r16All,
                              child: SizedBox(
                                width: 210,
                                height: 210,
                                child: CachedArtwork(
                                  id: widget.browseId.hashCode,
                                  type: ArtworkType.ALBUM,
                                  size: 210,
                                  remoteUrl: art,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: AppFontSize.titleLarge,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            if (_album != null)
                              InkWell(
                                borderRadius: AppRadii.r8All,
                                onTap: _album!.artistChannelId == null
                                    ? null
                                    : () => Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                YtmArtistDetailScreen(
                                              channelId:
                                                  _album!.artistChannelId!,
                                              initialName: _album!.artist,
                                            ),
                                          ),
                                        ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  child: Text(
                                    [
                                      _album!.artist,
                                      if (_album!.year != null) _album!.year!,
                                      '${_album!.tracks.length} ${isAr ? 'أغاني' : 'tracks'}',
                                    ].join(' • '),
                                    style: TextStyle(
                                      color: _album!.artistChannelId != null
                                          ? p.accent
                                          : p.textSecondary,
                                      fontSize: AppFontSize.bodySmall,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(height: AppSpacing.md),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              alignment: WrapAlignment.center,
                              children: [
                                FilledButton.icon(
                                  onPressed: _trackSongData.isEmpty
                                      ? null
                                      : () {
                                          context.read<PlayerCubit>().playSong(
                                                _trackSongData.first,
                                                queue: _trackSongData,
                                                queueIndex: 0,
                                              );
                                        },
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: Text(isAr ? 'تشغيل الكل' : 'Play All'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _trackSongData.isEmpty
                                      ? null
                                      : () {
                                          final songs = _trackSongData.toList()
                                            ..shuffle();
                                          context.read<PlayerCubit>().playSong(
                                                songs.first,
                                                queue: songs,
                                                queueIndex: 0,
                                              );
                                        },
                                  icon: const Icon(Icons.shuffle_rounded,
                                      size: 18),
                                  label: Text(isAr ? 'عشوائي' : 'Shuffle'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _isDownloadingAll ||
                                          _album == null ||
                                          _album!.tracks.isEmpty
                                      ? null
                                      : _downloadAll,
                                  icon: Icon(
                                    _isDownloadingAll
                                        ? Icons.hourglass_top_rounded
                                        : Icons.download_rounded,
                                    size: 18,
                                  ),
                                  label: Text(
                                    isAr ? 'تحميل الألبوم' : 'Download',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverList.builder(
                      itemCount: _album?.tracks.length ?? 0,
                      itemBuilder: (context, index) {
                        final track = _album!.tracks[index];
                        final song = _trackSongData[index];
                        return ListTile(
                          leading: SizedBox(
                            width: 28,
                            child: Center(
                              child: Text(
                                '${index + 1}',
                                style: TextStyle(
                                  color: p.textTertiary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          title: Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: p.textSecondary),
                          ),
                          trailing: YtmDownloadButton(song: song, iconSize: 20),
                          onTap: () {
                            context.read<PlayerCubit>().playSong(
                                  _trackSongData[index],
                                  queue: _trackSongData,
                                  queueIndex: index,
                                );
                          },
                        );
                      },
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 96)),
                  ],
                ),
    );
  }
}
