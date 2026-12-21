// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:io' as _i497;

import 'package:flutter_secure_storage/flutter_secure_storage.dart' as _i558;
import 'package:get_it/get_it.dart' as _i174;
import 'package:http/http.dart' as _i519;
import 'package:injectable/injectable.dart' as _i526;
import 'package:pulsr/core/di/injection.dart' as _i953;
import 'package:pulsr/core/services/artist_bio_service.dart' as _i968;
import 'package:pulsr/core/services/artwork_cache_manager.dart' as _i305;
import 'package:pulsr/core/services/auth_service.dart' as _i535;
import 'package:pulsr/core/services/automation_rules_service.dart' as _i281;
import 'package:pulsr/core/services/automation_trigger_service.dart' as _i6;
import 'package:pulsr/core/services/cloud_sync_service.dart' as _i225;
import 'package:pulsr/core/services/duplicate_finder_service.dart' as _i1027;
import 'package:pulsr/core/services/earbud_optimization_service.dart' as _i260;
import 'package:pulsr/core/services/file_intent_handler.dart' as _i134;
import 'package:pulsr/core/services/library_cache_manager.dart' as _i485;
import 'package:pulsr/core/services/lrclib_service.dart' as _i621;
import 'package:pulsr/core/services/metadata_search_service.dart' as _i452;
import 'package:pulsr/core/services/missing_artwork_service.dart' as _i417;
import 'package:pulsr/core/services/playlist_share_service.dart' as _i118;
import 'package:pulsr/core/services/playlist_suggestions_service.dart' as _i179;
import 'package:pulsr/core/services/quran_mode_service.dart' as _i322;
import 'package:pulsr/core/services/scrobbler_service.dart' as _i629;
import 'package:pulsr/core/services/settings_cache.dart' as _i284;
import 'package:pulsr/core/services/smart_audio_service.dart' as _i197;
import 'package:pulsr/core/services/sponsorblock_service.dart' as _i912;
import 'package:pulsr/core/services/theme_scheduler_service.dart' as _i991;
import 'package:pulsr/core/services/yt_download_service.dart' as _i742;
import 'package:pulsr/core/services/ytm_account_service.dart' as _i631;
import 'package:pulsr/core/services/ytm_browse_disk_cache.dart' as _i1101;
import 'package:pulsr/core/services/ytm_browse_service.dart' as _i222;
import 'package:pulsr/core/services/ytm_cache_manager.dart' as _i498;
import 'package:pulsr/core/services/ytm_client_version_resolver.dart' as _i169;
import 'package:pulsr/core/services/ytm_entity_browse_service.dart' as _i1102;
import 'package:pulsr/core/services/ytm_search_cache.dart' as _i1004;
import 'package:pulsr/core/services/ytm_search_suggestions_service.dart'
    as _i1103;
import 'package:pulsr/core/services/ytm_service.dart' as _i391;
import 'package:pulsr/core/services/ytm_url_cache.dart' as _i492;
import 'package:pulsr/core/services/ytm_write_sync_service.dart' as _i1104;
import 'package:pulsr/core/telemetry/clock.dart' as _i622;
import 'package:pulsr/core/telemetry/playback_latency_tracker.dart' as _i626;
import 'package:pulsr/core/theme/dynamic_theme_cubit.dart' as _i401;
import 'package:pulsr/data/audio/audio_handler.dart' as _i366;
import 'package:pulsr/data/audio/headphone_profiles_repository.dart' as _i780;
import 'package:pulsr/data/audio/per_song_eq_store.dart' as _i1054;
import 'package:pulsr/data/audio/per_song_volume_store.dart' as _i866;
import 'package:pulsr/data/audio/song_rating_store.dart' as _i227;
import 'package:pulsr/data/db/app_database.dart' as _i682;
import 'package:pulsr/data/party/listen_together_service.dart' as _i58;
import 'package:pulsr/data/repositories/download_repository_impl.dart' as _i877;
import 'package:pulsr/data/repositories/lyrics_repository.dart' as _i133;
import 'package:pulsr/data/repositories/music_repository.dart' as _i627;
import 'package:pulsr/data/repositories/quran_repository_impl.dart' as _i992;
import 'package:pulsr/data/repositories/smart_playlist_engine.dart' as _i399;
import 'package:pulsr/data/scanner/media_scanner_service.dart' as _i483;
import 'package:pulsr/data/services/device_profile_service.dart' as _i818;
import 'package:pulsr/data/services/download_service.dart' as _i593;
import 'package:pulsr/data/services/hires_audio_service.dart' as _i451;
import 'package:pulsr/data/services/room_correction_service.dart' as _i855;
import 'package:pulsr/data/services/settings_profiles_service.dart' as _i775;
import 'package:pulsr/data/services/spotify_importer_service.dart' as _i636;
import 'package:pulsr/data/usecases/backup_usecases.dart' as _i1066;
import 'package:pulsr/data/usecases/playlist_io_usecases.dart' as _i872;
import 'package:pulsr/domain/repositories/download_repository_interface.dart'
    as _i783;
import 'package:pulsr/domain/repositories/music_repository_interface.dart'
    as _i320;
import 'package:pulsr/domain/repositories/quran_repository.dart' as _i880;
import 'package:pulsr/domain/repositories/smart_playlist_engine_interface.dart'
    as _i632;
import 'package:pulsr/domain/usecases/delete_download.dart' as _i839;
import 'package:pulsr/domain/usecases/folder_usecases.dart' as _i1017;
import 'package:pulsr/domain/usecases/get_albums_usecase.dart' as _i496;
import 'package:pulsr/domain/usecases/get_artists_usecase.dart' as _i602;
import 'package:pulsr/domain/usecases/get_download_storage_stats.dart' as _i59;
import 'package:pulsr/domain/usecases/get_favorites_usecase.dart' as _i117;
import 'package:pulsr/domain/usecases/get_genres_usecase.dart' as _i486;
import 'package:pulsr/domain/usecases/get_songs_usecase.dart' as _i168;
import 'package:pulsr/domain/usecases/get_years_usecase.dart' as _i651;
import 'package:pulsr/domain/usecases/observe_downloads.dart' as _i47;
import 'package:pulsr/domain/usecases/pause_download.dart' as _i308;
import 'package:pulsr/domain/usecases/playlist_usecases.dart' as _i792;
import 'package:pulsr/domain/usecases/queue_download.dart' as _i634;
import 'package:pulsr/domain/usecases/resume_download.dart' as _i902;
import 'package:pulsr/domain/usecases/retry_download.dart' as _i19;
import 'package:pulsr/domain/usecases/search_music_usecase.dart' as _i644;
import 'package:pulsr/domain/usecases/toggle_favorite_usecase.dart' as _i800;
import 'package:pulsr/features/auth/cubit/auth_cubit.dart' as _i918;
import 'package:pulsr/features/downloads/cubit/downloads_cubit.dart' as _i752;
import 'package:pulsr/features/library/cubit/library_cubit.dart' as _i633;
import 'package:pulsr/features/player/cubit/player_cubit.dart' as _i147;
import 'package:pulsr/features/player/cubit/player_dependencies.dart' as _i1046;
import 'package:pulsr/features/playlists/cubit/playlist_cubit.dart' as _i431;
import 'package:pulsr/features/search/cubit/search_cubit.dart' as _i984;
import 'package:pulsr/features/settings/cubit/settings_cubit.dart' as _i41;
import 'package:pulsr/features/smart_playlist_builder/smart_playlist_builder_cubit.dart'
    as _i790;
import 'package:pulsr/features/widgets/widget_service.dart' as _i42;
import 'package:pulsr/features/ytm_search/cubit/ytm_download_cubit.dart'
    as _i873;
import 'package:pulsr/features/ytm_search/cubit/ytm_search_cubit.dart' as _i171;

extension GetItInjectableX on _i174.GetIt {
// initializes the registration of main-scope dependencies inside of GetIt
  _i174.GetIt init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) {
    final gh = _i526.GetItHelper(
      this,
      environment,
      environmentFilter,
    );
    final networkModule = _$NetworkModule();
    final storageModule = _$StorageModule();
    gh.singleton<_i497.HttpClient>(
      () => networkModule.httpClient,
      dispose: _i953.disposeHttpClient,
    );
    gh.singleton<_i519.Client>(
      () => networkModule.pkgHttpClient,
      dispose: _i953.disposePkgHttpClient,
    );
    gh.singleton<_i305.ArtworkCacheManager>(() => _i305.ArtworkCacheManager());
    gh.singleton<_i281.AutomationRulesService>(
        () => _i281.AutomationRulesService());
    gh.singleton<_i260.EarbudOptimizationService>(
        () => _i260.EarbudOptimizationService());
    gh.singleton<_i485.LibraryCacheManager>(
      () => _i485.LibraryCacheManager(),
      dispose: (i) => i.dispose(),
    );
    gh.singleton<_i322.QuranModeService>(() => _i322.QuranModeService());
    gh.singleton<_i284.SettingsCache>(() => _i284.SettingsCache());
    gh.singleton<_i991.ThemeSchedulerService>(
      () => _i991.ThemeSchedulerService(),
      dispose: (i) => i.dispose(),
    );
    gh.singleton<_i401.DynamicThemeCubit>(() => _i401.DynamicThemeCubit());
    gh.singleton<_i1054.PerSongEqStore>(() => _i1054.PerSongEqStore());
    gh.singleton<_i866.PerSongVolumeStore>(() => _i866.PerSongVolumeStore());
    gh.singleton<_i227.SongRatingStore>(() => _i227.SongRatingStore());
    gh.singleton<_i682.AppDatabase>(() => _i682.AppDatabase());
    gh.singleton<_i775.SettingsProfilesService>(
        () => _i775.SettingsProfilesService());
    gh.singleton<_i872.PlaylistExportUseCase>(
        () => _i872.PlaylistExportUseCase());
    gh.lazySingleton<_i558.FlutterSecureStorage>(
        () => storageModule.secureStorage);
    gh.lazySingleton<_i535.AuthService>(() => _i535.AuthService());
    gh.lazySingleton<_i1027.DuplicateFinderService>(
        () => _i1027.DuplicateFinderService());
    gh.lazySingleton<_i118.PlaylistShareService>(
        () => _i118.PlaylistShareService());
    gh.lazySingleton<_i179.PlaylistSuggestionsService>(
        () => _i179.PlaylistSuggestionsService());
    gh.lazySingleton<_i197.SmartAudioService>(() => _i197.SmartAudioService());
    gh.lazySingleton<_i498.YtmCacheManager>(() => _i498.YtmCacheManager());
    gh.lazySingleton<_i1004.YtmSearchCache>(() => _i1004.YtmSearchCache());
    gh.lazySingleton<_i391.YtmService>(
      () => _i391.YtmService(),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i492.YtmUrlCache>(
      () => _i492.YtmUrlCache(),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i626.PlaybackLatencyTracker>(
      () => _i626.PlaybackLatencyTracker(),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i780.HeadphoneProfilesRepository>(
        () => _i780.HeadphoneProfilesRepository());
    gh.lazySingleton<_i58.ListenTogetherService>(
      () => _i58.ListenTogetherService(),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i818.DeviceProfileService>(
        () => _i818.DeviceProfileService());
    gh.lazySingleton<_i451.HiResAudioService>(() => _i451.HiResAudioService());
    gh.lazySingleton<_i855.RoomCorrectionService>(
        () => _i855.RoomCorrectionService());
    gh.lazySingleton<_i42.WidgetService>(() => _i42.WidgetService());
    gh.singleton<_i632.ISmartPlaylistEngine>(
        () => _i399.SmartPlaylistEngine(gh<_i682.AppDatabase>()));
    gh.factory<_i171.YtmSearchCubit>(() => _i171.YtmSearchCubit(
          service: gh<_i391.YtmService>(),
          cache: gh<_i1004.YtmSearchCache>(),
        ));
    gh.lazySingleton<_i133.LyricsRepository>(() => _i133.LyricsRepository(
          lrclibService: gh<_i621.LrclibService>(),
          ytmAccountService: gh<_i631.YtmAccountService>(),
        ));
    gh.lazySingleton<_i452.MetadataSearchService>(
      () => _i452.MetadataSearchService(gh<_i519.Client>()),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i629.ScrobblerService>(
      () => _i629.ScrobblerService(
        gh<_i519.Client>(),
        gh<_i558.FlutterSecureStorage>(),
      ),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i6.AutomationTriggerService>(
      () => _i6.AutomationTriggerService(
        rulesService: gh<_i281.AutomationRulesService>(),
        profilesService: gh<_i775.SettingsProfilesService>(),
        hiResAudioService: gh<_i451.HiResAudioService>(),
      ),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i622.Clock>(() => const _i622.SystemClock());
    gh.lazySingleton<_i222.YtmBrowseService>(
        () => _i222.YtmBrowseService.create(gh<_i391.YtmService>()));
    gh.singleton<_i320.IMusicRepository>(
        () => _i627.MusicRepository(gh<_i682.AppDatabase>()));
    gh.lazySingleton<_i880.QuranRepository>(() => _i992.QuranRepositoryImpl());
    gh.lazySingleton<_i621.LrclibService>(
      () => _i621.LrclibService(client: gh<_i497.HttpClient>()),
      dispose: (i) => i.dispose(),
    );
    gh.singleton<_i483.MediaScannerService>(
        () => _i483.MediaScannerService(gh<_i320.IMusicRepository>()));
    gh.singleton<_i1066.ExportBackupUseCase>(
        () => _i1066.ExportBackupUseCase(gh<_i320.IMusicRepository>()));
    gh.singleton<_i872.PlaylistImportUseCase>(
        () => _i872.PlaylistImportUseCase(gh<_i320.IMusicRepository>()));
    gh.singleton<_i1017.FolderUseCases>(
        () => _i1017.FolderUseCases(gh<_i320.IMusicRepository>()));
    gh.singleton<_i496.GetAlbumsUseCase>(
        () => _i496.GetAlbumsUseCase(gh<_i320.IMusicRepository>()));
    gh.singleton<_i602.GetArtistsUseCase>(
        () => _i602.GetArtistsUseCase(gh<_i320.IMusicRepository>()));
    gh.singleton<_i117.GetFavoritesUseCase>(
        () => _i117.GetFavoritesUseCase(gh<_i320.IMusicRepository>()));
    gh.singleton<_i486.GetGenresUseCase>(
        () => _i486.GetGenresUseCase(gh<_i320.IMusicRepository>()));
    gh.singleton<_i168.GetSongsUseCase>(
        () => _i168.GetSongsUseCase(gh<_i320.IMusicRepository>()));
    gh.singleton<_i651.GetYearsUseCase>(
        () => _i651.GetYearsUseCase(gh<_i320.IMusicRepository>()));
    gh.singleton<_i644.SearchMusicUseCase>(
        () => _i644.SearchMusicUseCase(gh<_i320.IMusicRepository>()));
    gh.singleton<_i800.ToggleFavoriteUseCase>(
        () => _i800.ToggleFavoriteUseCase(gh<_i320.IMusicRepository>()));
    gh.singleton<_i792.PlaylistUseCases>(() => _i792.PlaylistUseCases(
          gh<_i320.IMusicRepository>(),
          gh<_i632.ISmartPlaylistEngine>(),
        ));
    gh.factory<_i431.PlaylistCubit>(() =>
        _i431.PlaylistCubit(playlistUseCases: gh<_i792.PlaylistUseCases>()));
    gh.lazySingleton<_i225.CloudSyncService>(() => _i225.CloudSyncService(
          gh<_i535.AuthService>(),
          gh<_i320.IMusicRepository>(),
          gh<_i682.AppDatabase>(),
        ));
    gh.lazySingleton<_i636.SpotifyImporterService>(
        () => _i636.SpotifyImporterService(
              httpClient: gh<_i519.Client>(),
              ytmService: gh<_i391.YtmService>(),
              playlistUseCases: gh<_i792.PlaylistUseCases>(),
              db: gh<_i682.AppDatabase>(),
            ));
    gh.lazySingleton<_i968.ArtistBioService>(
      () => _i968.ArtistBioService(gh<_i519.Client>()),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i417.MissingArtworkService>(
      () => _i417.MissingArtworkService(gh<_i519.Client>()),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i912.SponsorBlockService>(
      () => _i912.SponsorBlockService(gh<_i519.Client>()),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i593.DownloadService>(() =>
        _i593.DownloadService(lyricsRepository: gh<_i133.LyricsRepository>()));
    gh.factory<_i1046.PlayerDependencies>(() => _i1046.PlayerDependencies(
          settingsCubit: gh<_i41.SettingsCubit>(),
          widgetService: gh<_i42.WidgetService>(),
          scrobblerService: gh<_i629.ScrobblerService>(),
          settingsProfilesService: gh<_i775.SettingsProfilesService>(),
          deviceProfileService: gh<_i818.DeviceProfileService>(),
          hiResAudioService: gh<_i451.HiResAudioService>(),
          smartAudioService: gh<_i197.SmartAudioService>(),
          latencyTracker: gh<_i626.PlaybackLatencyTracker>(),
          perSongEqStore: gh<_i1054.PerSongEqStore>(),
          perSongVolumeStore: gh<_i866.PerSongVolumeStore>(),
          songRatingStore: gh<_i227.SongRatingStore>(),
          sponsorBlockService: gh<_i912.SponsorBlockService>(),
          quranModeService: gh<_i322.QuranModeService>(),
          earbudOptimizationService: gh<_i260.EarbudOptimizationService>(),
          lrclibService: gh<_i621.LrclibService>(),
          ytmAccountService: gh<_i631.YtmAccountService>(),
          mediaScannerService: gh<_i483.MediaScannerService>(),
          ytmService: gh<_i391.YtmService>(),
        ));
    gh.lazySingleton<_i169.YtmClientVersionResolver>(
        () => _i169.YtmClientVersionResolver(gh<_i519.Client>()));
    gh.factory<_i633.LibraryCubit>(() => _i633.LibraryCubit(
          getSongsUseCase: gh<_i168.GetSongsUseCase>(),
          getAlbumsUseCase: gh<_i496.GetAlbumsUseCase>(),
          getArtistsUseCase: gh<_i602.GetArtistsUseCase>(),
          getGenresUseCase: gh<_i486.GetGenresUseCase>(),
          getYearsUseCase: gh<_i651.GetYearsUseCase>(),
          getFavoritesUseCase: gh<_i117.GetFavoritesUseCase>(),
          toggleFavoriteUseCase: gh<_i800.ToggleFavoriteUseCase>(),
          folderUseCases: gh<_i1017.FolderUseCases>(),
          musicRepository: gh<_i320.IMusicRepository>(),
          ytmService: gh<_i391.YtmService>(),
          ytmAccountService: gh<_i631.YtmAccountService>(),
        ));
    gh.factory<_i984.SearchCubit>(() => _i984.SearchCubit(
          searchUseCase: gh<_i644.SearchMusicUseCase>(),
          folderUseCases: gh<_i1017.FolderUseCases>(),
          musicRepository: gh<_i320.IMusicRepository>(),
        ));
    gh.lazySingleton<_i742.YtDownloadService>(
      () => _i742.YtDownloadService(
        gh<_i497.HttpClient>(),
        gh<_i391.YtmService>(),
        gh<_i483.MediaScannerService>(),
        gh<_i320.IMusicRepository>(),
      ),
      dispose: (i) => i.dispose(),
    );
    gh.factory<_i918.AuthCubit>(() => _i918.AuthCubit(
          gh<_i535.AuthService>(),
          gh<_i225.CloudSyncService>(),
        ));
    gh.singleton<_i1066.ImportBackupUseCase>(() => _i1066.ImportBackupUseCase(
          gh<_i320.IMusicRepository>(),
          gh<_i682.AppDatabase>(),
        ));
    gh.singletonAsync<_i366.PulsrAudioHandler>(
      () => _i366.PulsrAudioHandler.create(
        gh<_i320.IMusicRepository>(),
        gh<_i391.YtmService>(),
      ),
      dispose: (i) => i.dispose(),
    );
    gh.singleton<_i41.SettingsCubit>(() => _i41.SettingsCubit(
          scannerService: gh<_i483.MediaScannerService>(),
          hiResAudioService: gh<_i451.HiResAudioService>(),
          secureStorage: gh<_i558.FlutterSecureStorage>(),
        ));
    gh.factory<_i790.SmartPlaylistBuilderCubit>(
        () => _i790.SmartPlaylistBuilderCubit(
              gh<_i632.ISmartPlaylistEngine>(),
              gh<_i792.PlaylistUseCases>(),
            ));
    gh.singleton<_i783.IDownloadRepository>(() => _i877.DownloadRepositoryImpl(
          gh<_i742.YtDownloadService>(),
          gh<_i682.AppDatabase>(),
        ));
    gh.singleton<_i839.DeleteDownloadUseCase>(
        () => _i839.DeleteDownloadUseCase(gh<_i783.IDownloadRepository>()));
    gh.singleton<_i59.GetDownloadStorageStatsUseCase>(() =>
        _i59.GetDownloadStorageStatsUseCase(gh<_i783.IDownloadRepository>()));
    gh.singleton<_i47.ObserveDownloadsUseCase>(
        () => _i47.ObserveDownloadsUseCase(gh<_i783.IDownloadRepository>()));
    gh.singleton<_i308.PauseDownloadUseCase>(
        () => _i308.PauseDownloadUseCase(gh<_i783.IDownloadRepository>()));
    gh.singleton<_i634.QueueDownloadUseCase>(
        () => _i634.QueueDownloadUseCase(gh<_i783.IDownloadRepository>()));
    gh.singleton<_i902.ResumeDownloadUseCase>(
        () => _i902.ResumeDownloadUseCase(gh<_i783.IDownloadRepository>()));
    gh.singleton<_i19.RetryDownloadUseCase>(
        () => _i19.RetryDownloadUseCase(gh<_i783.IDownloadRepository>()));
    gh.lazySingleton<_i631.YtmAccountService>(
      () => _i631.YtmAccountService(gh<_i169.YtmClientVersionResolver>()),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i1101.YtmBrowseDiskCache>(
        () => _i1101.YtmBrowseDiskCache());
    gh.lazySingleton<_i1102.YtmEntityBrowseService>(
        () => _i1102.YtmEntityBrowseService(
              gh<_i169.YtmClientVersionResolver>(),
              httpClient: gh<_i519.Client>(),
            ));
    gh.lazySingleton<_i1103.YtmSearchSuggestionsService>(
        () => _i1103.YtmSearchSuggestionsService(
              gh<_i169.YtmClientVersionResolver>(),
              httpClient: gh<_i519.Client>(),
            ));
    gh.lazySingleton<_i1104.YtmWriteSyncService>(
        () => _i1104.YtmWriteSyncService(
              gh<_i631.YtmAccountService>(),
              gh<_i169.YtmClientVersionResolver>(),
              httpClient: gh<_i519.Client>(),
            ));
    gh.singleton<_i752.DownloadsCubit>(() => _i752.DownloadsCubit(
          gh<_i634.QueueDownloadUseCase>(),
          gh<_i308.PauseDownloadUseCase>(),
          gh<_i902.ResumeDownloadUseCase>(),
          gh<_i19.RetryDownloadUseCase>(),
          gh<_i839.DeleteDownloadUseCase>(),
          gh<_i47.ObserveDownloadsUseCase>(),
          gh<_i59.GetDownloadStorageStatsUseCase>(),
          gh<_i783.IDownloadRepository>(),
        ));
    gh.lazySingletonAsync<_i147.PlayerCubit>(() async => _i147.PlayerCubit(
          audioHandler: await getAsync<_i366.PulsrAudioHandler>(),
          repository: gh<_i320.IMusicRepository>(),
          toggleFavoriteUseCase: gh<_i800.ToggleFavoriteUseCase>(),
          dependencies: gh<_i147.PlayerDependencies>(),
        ));
    gh.lazySingletonAsync<_i873.YtmDownloadCubit>(
        () async => _i873.YtmDownloadCubit(
              gh<_i742.YtDownloadService>(),
              await getAsync<_i147.PlayerCubit>(),
              downloadsCubit: gh<_i752.DownloadsCubit>(),
            ));
    gh.singletonAsync<_i134.FileIntentHandler>(
      () async => _i134.FileIntentHandler(
        gh<_i320.IMusicRepository>(),
        await getAsync<_i147.PlayerCubit>(),
      ),
      dispose: (i) => i.dispose(),
    );
    return this;
  }
}

class _$NetworkModule extends _i953.NetworkModule {}

class _$StorageModule extends _i953.StorageModule {}
