import 'package:pulsr/data/audio/headphone_profiles_repository.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:http/http.dart' as http;
import 'package:injectable/injectable.dart';

import 'package:pulsr/core/config/app_config.dart';
import 'package:pulsr/core/services/file_intent_handler.dart';
import 'package:pulsr/core/utils/error_logger.dart';
import 'package:pulsr/data/audio/audio_handler.dart';
import 'package:pulsr/data/audio/per_song_eq_store.dart';
import 'package:pulsr/data/audio/per_song_volume_store.dart';
import 'package:pulsr/data/audio/song_rating_store.dart';
import 'package:pulsr/data/db/app_database.dart';
import 'package:pulsr/data/db/database_encryption.dart';
import 'package:pulsr/features/downloads/cubit/downloads_cubit.dart';
import 'package:pulsr/features/player/cubit/player_cubit.dart';
import 'package:pulsr/features/ytm_search/cubit/ytm_download_cubit.dart';
import 'package:pulsr/domain/repositories/quran_repository.dart';
import 'package:pulsr/data/repositories/quran_repository_impl.dart';
import 'package:pulsr/services/discord/discord_rpc_service.dart';
import 'package:pulsr/services/updater/app_update_service.dart';
import 'injection.config.dart';

final GetIt getIt = GetIt.instance;

Completer<void> _initializationReady = Completer<void>();
Future<void>? _initFuture;

/// Marker registered once [configureDependencies] succeeds; using a GetIt
/// binding lets `getIt.reset()` in tests reset idempotency cleanly.
class _DiConfiguredMarker {
  const _DiConfiguredMarker();
}

class _DiAttemptedMarker {
  const _DiAttemptedMarker();
}

Future<void>? _configureInFlight;

/// Test hook allowing bootstrap retry tests to drive [configureDependencies]
/// without platform channels. Must remain `null` in production.
@visibleForTesting
Future<void> Function(bool warmUpAsync)? debugConfigureDependenciesOverride;

/// Completes when [configureDependencies] has finished successfully. The splash
/// gates its routing on this real signal instead of an arbitrary delay (I25).
Future<void> get initializationReady =>
    _initFuture ?? _initializationReady.future;

@InjectableInit()
Future<void> configureDependencies({bool warmUpAsync = true}) {
  // Hardening pass: make DI initialization idempotent across repeated or
  // overlapping calls and ensure _initializationReady completes on success.
  if (getIt.isRegistered<_DiConfiguredMarker>()) {
    if (!_initializationReady.isCompleted) _initializationReady.complete();
    _initFuture ??= _initializationReady.future;
    return Future<void>.value();
  }
  final inFlight = _configureInFlight;
  if (inFlight != null) return inFlight;

  if (_initializationReady.isCompleted) {
    _initializationReady = Completer<void>();
  }
  final targetCompleter = _initializationReady;
  _initFuture = targetCompleter.future;
  if (!getIt.isRegistered<_DiAttemptedMarker>()) {
    getIt.registerSingleton<_DiAttemptedMarker>(const _DiAttemptedMarker());
  }

  final override = debugConfigureDependenciesOverride;
  final future = override != null
      ? () async {
          try {
            await override(warmUpAsync);
            if (!getIt.isRegistered<_DiConfiguredMarker>()) {
              getIt.registerSingleton<_DiConfiguredMarker>(
                  const _DiConfiguredMarker());
            }
          } finally {
            if (!targetCompleter.isCompleted) targetCompleter.complete();
          }
        }()
      : _configureDependenciesImpl(
          warmUpAsync: warmUpAsync,
          readyCompleter: targetCompleter,
        );
  _configureInFlight = future;
  return future.whenComplete(() {
    if (identical(_configureInFlight, future)) {
      _configureInFlight = null;
    }
  });
}

Future<void> _configureDependenciesImpl({
  required bool warmUpAsync,
  required Completer<void> readyCompleter,
}) async {
  try {
    // Resolve/install the database key and migrate a legacy plaintext database
    // before the first AppDatabase query. Never throws; degrades to plaintext.
    await DatabaseEncryptionBootstrap.prepare();
    // If a retry superseded this run while prepare() was blocked, abort quietly.
    if (!identical(_initializationReady, readyCompleter)) return;

    getIt.init();
    if (!getIt.isRegistered<DiscordRpcService>()) {
      // Process-wide singleton outlives DI resets; never brick it on reset.
      getIt.registerLazySingleton<DiscordRpcService>(
        () => DiscordRpcService.instance,
      );
    }
    if (!getIt.isRegistered<AppUpdateService>()) {
      // Process-wide singleton outlives DI resets; cancel active transfer only.
      getIt.registerLazySingleton<AppUpdateService>(
        () => AppUpdateService.instance,
        dispose: (service) => service.cancelDownload(),
      );
    }
    if (!getIt.isRegistered<QuranRepository>()) {
      getIt.registerLazySingleton<QuranRepository>(() => QuranRepositoryImpl());
    }
    if (!getIt.isRegistered<HeadphoneProfilesRepository>()) {
      getIt.registerLazySingleton<HeadphoneProfilesRepository>(
          () => HeadphoneProfilesRepository());
    }
    if (!warmUpAsync) {
      // The root widget is already on screen and its bootstrap gate awaits
      // ensureAppDependenciesReady(). Skipping the eager 12 s audio-handler
      // warm-up here is what moves the first frame ahead of the audio graph.
      validateDependencies(getIt);
      if (!getIt.isRegistered<_DiConfiguredMarker>()) {
        getIt.registerSingleton<_DiConfiguredMarker>(
            const _DiConfiguredMarker());
      }
      return;
    }
    // Pre-warm async singletons so sync getIt<T>() in main.dart never throws
    // StateError (audio handler -> player cubit -> download cubit -> intents).
    var audioHandlerReady = false;
    try {
      await getIt
          .getAsync<PulsrAudioHandler>()
          .timeout(const Duration(seconds: 12));
      audioHandlerReady = true;
    } catch (e, st) {
      ErrorLogger.log('PulsrAudioHandler DI warm-up timed out or failed',
          error: e, stackTrace: st, category: 'DI');
    }
    if (!identical(_initializationReady, readyCompleter)) return;

    if (audioHandlerReady) {
      try {
        await getIt.getAsync<PlayerCubit>().timeout(const Duration(seconds: 5));
      } catch (e, st) {
        ErrorLogger.log('PlayerCubit DI warm-up timed out or failed',
            error: e, stackTrace: st, category: 'DI');
      }
      if (!identical(_initializationReady, readyCompleter)) return;

      // Run post-player warm-up concurrently to reduce cold-start latency.
      await Future.wait<void>([
        if (AppConfig.ytmEnabled)
          _warmUpAsync<YtmDownloadCubit>('YtmDownloadCubit'),
        _warmUpAsync<FileIntentHandler>('FileIntentHandler'),
        _warmUpOverrideStores(),
      ]);
      if (!identical(_initializationReady, readyCompleter)) return;

      try {
        await getIt.allReady().timeout(const Duration(seconds: 5));
      } catch (e, st) {
        ErrorLogger.log('getIt.allReady() warm-up timed out or failed',
            error: e, stackTrace: st, category: 'DI');
      }
      if (!identical(_initializationReady, readyCompleter)) return;
    } else {
      // Audio handler failed; skip dependent warm-ups to prevent a 27s stall.
      await _warmUpOverrideStores();
      if (!identical(_initializationReady, readyCompleter)) return;
    }
    if (!identical(_initializationReady, readyCompleter)) return;
    validateDependencies(getIt);
    if (!getIt.isRegistered<_DiConfiguredMarker>()) {
      getIt.registerSingleton<_DiConfiguredMarker>(const _DiConfiguredMarker());
    }
  } finally {
    if (!readyCompleter.isCompleted) readyCompleter.complete();
  }
}

Future<void> _warmUpAsync<T extends Object>(
  String name, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  try {
    if (getIt.isRegistered<T>()) {
      await getIt.getAsync<T>().timeout(timeout);
    }
  } catch (e, st) {
    ErrorLogger.log('$name DI warm-up timed out or failed',
        error: e, stackTrace: st, category: 'DI');
  }
}

Future<void> _warmUpOverrideStores() async {
  try {
    await Future.wait<void>([
      if (getIt.isRegistered<SongRatingStore>()) getIt<SongRatingStore>().ready,
      if (getIt.isRegistered<PerSongEqStore>()) getIt<PerSongEqStore>().ready,
      if (getIt.isRegistered<PerSongVolumeStore>())
        getIt<PerSongVolumeStore>().ready,
    ]).timeout(const Duration(seconds: 5));
  } catch (e, st) {
    ErrorLogger.log('Per-song override store warm-up timed out or failed',
        error: e, stackTrace: st, category: 'DI');
  }
}

void validateDependencies(GetIt getIt) {
  // `assert` is stripped in release builds, so a missing eager singleton only
  // surfaced as a mysterious launch crash (or a null lookup deep in the UI).
  // Throw an explicit [StateError] that survives `--release`.
  void require<T extends Object>() {
    if (!getIt.isRegistered<T>()) {
      throw StateError('${T.toString()} must be registered in DI');
    }
  }

  require<AppDatabase>();
  require<PulsrAudioHandler>();
  require<PlayerCubit>();
  require<DownloadsCubit>();
  if (AppConfig.ytmEnabled) {
    require<YtmDownloadCubit>();
  }
}

bool _isSingletonReady<T extends Object>() {
  if (!getIt.isRegistered<T>()) return false;
  try {
    return getIt.isReadySync<T>();
  } on ArgumentError {
    // Sync singletons and factories are ready by definition.
    return true;
  } catch (_) {
    return false;
  }
}

Future<void> _awaitDependency<T extends Object>() async {
  // Sync-registered types (and factories) must not go through getAsync: it
  // rejects non-async registrations with a StateError.
  if (_isSingletonReady<T>()) return;
  if (!getIt.isRegistered<T>()) {
    throw StateError('${T.toString()} is not registered in DI');
  }
  await getIt.getAsync<T>();
}

/// Whether every async singleton the root widget resolves synchronously during
/// its first build is ready. A pending/failed warm-up returns false so the UI
/// can show a recoverable boot screen instead of throwing a StateError.
bool get appDependenciesReady =>
    _isSingletonReady<PulsrAudioHandler>() &&
    _isSingletonReady<PlayerCubit>() &&
    _isSingletonReady<DownloadsCubit>() &&
    (!AppConfig.ytmEnabled || _isSingletonReady<YtmDownloadCubit>());

/// Awaits the app-shell singletons that [PulsrApp] looks up synchronously.
/// Warm-up failures in [configureDependencies] are swallowed, so this gives a
/// slow or partially failed cold start a second, awaitable chance. When
/// [reconfigureIfNeeded] is `true` and configuration did not finish (or an
/// async singleton failed), partial registrations are reset and
/// [configureDependencies] is re-invoked cleanly. Never throws; returns whether
/// the app can render.
Future<bool> ensureAppDependenciesReady({
  Duration timeout = const Duration(seconds: 30),
  bool reconfigureIfNeeded = false,
}) async {
  try {
    if (reconfigureIfNeeded) {
      final inFlight = _configureInFlight;
      final canReconfigure = debugConfigureDependenciesOverride != null ||
          inFlight != null ||
          getIt.isRegistered<_DiAttemptedMarker>() ||
          getIt.isRegistered<_DiConfiguredMarker>();
      if (inFlight != null) {
        try {
          await inFlight.timeout(const Duration(seconds: 2));
        } catch (e, st) {
          ErrorLogger.log('In-flight DI configuration failed before retry',
              error: e, stackTrace: st, category: 'DI');
        }
      }
      if (canReconfigure &&
          (!getIt.isRegistered<_DiConfiguredMarker>() ||
              !appDependenciesReady)) {
        if (!appDependenciesReady ||
            !getIt.isRegistered<_DiConfiguredMarker>()) {
          _configureInFlight = null;
          _initializationReady = Completer<void>();
          _initFuture = _initializationReady.future;
          try {
            await getIt.reset();
          } catch (e, st) {
            ErrorLogger.log('DI reset failed during bootstrap retry',
                error: e, stackTrace: st, category: 'DI');
          }
        }
        await configureDependencies(warmUpAsync: false).timeout(timeout);
      }
    }
    await Future.wait<void>([
      _awaitDependency<PulsrAudioHandler>(),
      _awaitDependency<PlayerCubit>(),
      if (AppConfig.ytmEnabled) _awaitDependency<YtmDownloadCubit>(),
      if (getIt.isRegistered<FileIntentHandler>())
        _awaitDependency<FileIntentHandler>(),
      _warmUpOverrideStores(),
    ]).timeout(timeout);
    return true;
  } catch (e, st) {
    ErrorLogger.log('App-shell DI warm-up incomplete',
        error: e, stackTrace: st, category: 'DI');
    return false;
  }
}

FutureOr<void> disposeHttpClient(HttpClient client) {
  client.close(force: false);
}

FutureOr<void> disposePkgHttpClient(http.Client client) {
  client.close();
}

@module
abstract class NetworkModule {
  @Singleton(dispose: disposeHttpClient)
  HttpClient get httpClient => HttpClient()
    // Downloads split one body across up to 8 ranged connections and run up to
    // 5 tracks at once; the old cap of 5 serialized most chunk requests behind
    // each other, so the "parallel" transfer was effectively single-stream.
    ..maxConnectionsPerHost = 16
    ..connectionTimeout = const Duration(seconds: 15)
    ..idleTimeout = const Duration(seconds: 90);

  @Singleton(dispose: disposePkgHttpClient)
  http.Client get pkgHttpClient => http.Client();
}

@module
abstract class StorageModule {
  @lazySingleton
  FlutterSecureStorage get secureStorage => const FlutterSecureStorage(
        aOptions: AndroidOptions(
          resetOnError: true,
        ),
        iOptions: IOSOptions(
          accessibility: KeychainAccessibility.first_unlock,
        ),
      );
}
