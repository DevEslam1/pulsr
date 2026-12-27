// lib/features/ytm_entity/presentation/ytm_artist_detail_screen.dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:on_audio_query/on_audio_query.dart';

import '../../../core/constants/app_radii.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/di/injection.dart';
import '../../../core/errors/ytm_error_classifier.dart';
import '../../../core/services/ytm_entity_browse_service.dart';
import '../../../core/services/ytm_write_sync_service.dart';
import '../../../core/theme/aura_theme.dart';
import '../../../core/widgets/cached_artwork.dart';
import '../../../core/widgets/pulsr_back_button.dart';
import '../../../core/widgets/shimmer_skeleton.dart';
import '../../../data/db/app_database.dart';
import '../../auth/presentation/ytm_online_recovery_banner.dart';
import '../../player/cubit/player_cubit.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../../ytm_search/presentation/widgets/ytm_download_button.dart';
import 'ytm_album_detail_screen.dart';

/// Online YouTube Music Artist detail page showing Top Songs, Albums, Singles,
/// and Related Artists with subscribe sync and 1-tap playback.
class YtmArtistDetailScreen extends StatefulWidget {
  const YtmArtistDetailScreen({
    super.key,
    required this.channelId,
    this.initialName,
    this.initialArtworkUrl,
  });

  final String channelId;
  final String? initialName;
  final String? initialArtworkUrl;

  @override
  State<YtmArtistDetailScreen> createState() => _YtmArtistDetailScreenState();
}

class _YtmArtistDetailScreenState extends State<YtmArtistDetailScreen> {
  YtmArtistDetails? _artist;
  List<SongsTableData> _topSongData = const [];
  bool _isLoading = true;
  bool _isSubscribed = false;
  bool _isSubscribing = false;
  Object? _error;
  int _fetchGen = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant YtmArtistDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.channelId != widget.channelId) {
      _artist = null;
      _topSongData = const [];
      _isSubscribed = false;
      _isSubscribing = false;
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
      final details = await service.fetchArtist(widget.channelId);
      if (!mounted || gen != _fetchGen) return;
      if (details == null) {
        setState(() {
          _isLoading = false;
          _error = const YtmException('YTM_NETWORK', 'Could not load artist');
        });
        return;
      }
      final memoized =
          details.topSongs.map((t) => t.toSongData()).toList(growable: false);
      setState(() {
        _artist = details;
        _topSongData = memoized;
        _isSubscribed = details.isSubscribed;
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

  Future<void> _toggleSubscribe() async {
    if (_isSubscribing || !getIt.isRegistered<YtmWriteSyncService>()) return;
    final sync = getIt<YtmWriteSyncService>();
    if (!sync.canMutate) {
      await YtmLoginMethodPickerSheet.show(context);
      return;
    }
    final next = !_isSubscribed;
    final channelId = widget.channelId;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    setState(() {
      _isSubscribing = true;
      _isSubscribed = next;
    });
    var ok = false;
    try {
      ok = await sync.setArtistSubscription(
        channelId,
        subscribe: next,
      );
    } catch (_) {
      ok = false;
    } finally {
      if (mounted) {
        setState(() {
          _isSubscribing = false;
          if (!ok) _isSubscribed = !next;
        });
        if (!ok) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isAr
                    ? 'تعذّر تحديث الاشتراك. حاول مرة أخرى.'
                    : 'Could not update subscription. Please try again.',
              ),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final title = _artist?.name ?? widget.initialName ?? 'Artist';
    final art = _artist?.artworkUrl ?? widget.initialArtworkUrl;

    return Scaffold(
      backgroundColor: p.bg,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 260,
            pinned: true,
            backgroundColor: p.surface,
            leading: const PulsrBackButton(),
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              background: Stack(
                fit: StackFit.expand,
                children: [
                  if (art != null && art.isNotEmpty)
                    CachedArtwork(
                      id: widget.channelId.hashCode,
                      type: ArtworkType.ARTIST,
                      size: 260,
                      borderRadius: 0,
                      remoteUrl: art,
                    )
                  else
                    Container(color: p.surfaceContainerHigh),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          p.surface.withValues(alpha: 0.7),
                          p.surface,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_isLoading)
            const SliverToBoxAdapter(
              child: SkeletonList(padding: EdgeInsets.all(AppSpacing.md)),
            )
          else if (_error != null)
            SliverPadding(
              padding: const EdgeInsets.all(AppSpacing.md),
              sliver: SliverToBoxAdapter(
                child: YtmOnlineRecoveryBanner(
                  signal: YtmErrorClassifier.classify(_error!).signal,
                  errorCode: _error is YtmException
                      ? (_error as YtmException).code
                      : null,
                  onRetry: _load,
                ),
              ),
            )
          else if (_artist != null) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_artist!.subscribersText != null)
                      Text(
                        _artist!.subscribersText!,
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: AppFontSize.bodySmall,
                        ),
                      ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        if (_topSongData.isNotEmpty)
                          FilledButton.icon(
                            onPressed: () {
                              context.read<PlayerCubit>().playSong(
                                    _topSongData.first,
                                    queue: _topSongData,
                                    queueIndex: 0,
                                  );
                            },
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(isAr ? 'تشغيل' : 'Play'),
                          ),
                        if (_topSongData.isNotEmpty)
                          OutlinedButton.icon(
                            onPressed: () {
                              final songs = _topSongData.toList()..shuffle();
                              context.read<PlayerCubit>().playSong(
                                    songs.first,
                                    queue: songs,
                                    queueIndex: 0,
                                  );
                            },
                            icon: const Icon(Icons.shuffle_rounded, size: 18),
                            label: Text(isAr ? 'عشوائي' : 'Shuffle'),
                          ),
                        OutlinedButton.icon(
                          onPressed: _toggleSubscribe,
                          icon: Icon(
                            _isSubscribed
                                ? Icons.check_rounded
                                : Icons.person_add_alt_1_rounded,
                            size: 18,
                          ),
                          label: Text(
                            _isSubscribed
                                ? (isAr ? 'مشترك' : 'Subscribed')
                                : (isAr ? 'اشتراك' : 'Subscribe'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_artist!.topSongs.isNotEmpty) ...[
              _sectionHeader(isAr ? 'أشهر الأغاني' : 'Top Songs', p),
              SliverList.builder(
                itemCount: _artist!.topSongs.length,
                itemBuilder: (context, index) {
                  final track = _artist!.topSongs[index];
                  final song = _topSongData[index];
                  return ListTile(
                    leading: ClipRRect(
                      borderRadius: AppRadii.r8All,
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: CachedArtwork(
                          id: song.id,
                          type: ArtworkType.AUDIO,
                          size: 48,
                          remoteUrl: track.artworkUrl,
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
                            _topSongData[index],
                            queue: _topSongData,
                            queueIndex: index,
                          );
                    },
                  );
                },
              ),
            ],
            if (_artist!.albums.isNotEmpty) ...[
              _sectionHeader(isAr ? 'الألبومات' : 'Albums', p),
              _albumShelf(context, _artist!.albums, p),
            ],
            if (_artist!.singles.isNotEmpty) ...[
              _sectionHeader(isAr ? 'الأغاني المنفردة' : 'Singles & EPs', p),
              _albumShelf(context, _artist!.singles, p),
            ],
            if (_artist!.relatedArtists.isNotEmpty) ...[
              _sectionHeader(
                  isAr ? 'فنانون مشابهون' : 'Fans might also like', p),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 156,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    itemCount: _artist!.relatedArtists.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final rel = _artist!.relatedArtists[index];
                      return InkWell(
                        borderRadius: AppRadii.r12All,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => YtmArtistDetailScreen(
                              channelId: rel.channelId,
                              initialName: rel.name,
                              initialArtworkUrl: rel.artworkUrl,
                            ),
                          ),
                        ),
                        child: SizedBox(
                          width: 112,
                          child: Column(
                            children: [
                              ClipOval(
                                child: SizedBox(
                                  width: 100,
                                  height: 100,
                                  child: CachedArtwork(
                                    id: rel.channelId.hashCode,
                                    type: ArtworkType.ARTIST,
                                    size: 100,
                                    remoteUrl: rel.artworkUrl,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                rel.name,
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: AppFontSize.label,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 96)),
          ],
        ],
      ),
    );
  }

  SliverToBoxAdapter _sectionHeader(String title, dynamic p) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.xs,
        ),
        child: Text(
          title,
          style: TextStyle(
            color: p.textPrimary,
            fontSize: AppFontSize.title,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  SliverToBoxAdapter _albumShelf(
    BuildContext context,
    List<YtmAlbumSummary> albums,
    dynamic p,
  ) {
    return SliverToBoxAdapter(
      child: SizedBox(
        height: 196,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          itemCount: albums.length,
          separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
          itemBuilder: (context, index) {
            final album = albums[index];
            return InkWell(
              borderRadius: AppRadii.r12All,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => YtmAlbumDetailScreen(
                    browseId: album.browseId,
                    initialTitle: album.title,
                    initialArtworkUrl: album.artworkUrl,
                  ),
                ),
              ),
              child: SizedBox(
                width: 138,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: AppRadii.r12All,
                      child: SizedBox(
                        width: 138,
                        height: 138,
                        child: CachedArtwork(
                          id: album.browseId.hashCode,
                          type: ArtworkType.ALBUM,
                          size: 138,
                          remoteUrl: album.artworkUrl,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      album.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: AppFontSize.bodySmall,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      album.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.textSecondary,
                        fontSize: AppFontSize.caption,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
