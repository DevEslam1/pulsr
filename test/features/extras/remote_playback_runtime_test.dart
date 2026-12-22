// test/features/extras/remote_playback_runtime_test.dart
//
// Focused lifecycle tests for RemotePlaybackRuntime: idempotent/concurrent
// start, provider registration reuse vs invalidation on edit/credential change,
// path pinning, and clean disposal.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulsr/domain/interfaces/remote_fs_provider.dart';
import 'package:pulsr/domain/models/remote_source.dart';
import 'package:pulsr/features/extras/remote_playback_runtime.dart';
import 'package:pulsr/features/remote_sources/remote_cache_store.dart';
import 'package:pulsr/features/remote_sources/remote_credentials_store.dart';
import 'package:pulsr/features/remote_sources/remote_stream_server.dart';

class _InMemoryCredentialStorage implements RemoteCredentialStorage {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

class _RecordingCacheStore extends RemoteCacheStore {
  _RecordingCacheStore({required super.directoryProvider});

  int initCalls = 0;
  final List<(String sourceId, String path, bool pinned)> pinCalls =
      <(String, String, bool)>[];

  @override
  Future<void> ensureInitialized() async {
    initCalls++;
    await super.ensureInitialized();
  }

  @override
  Future<void> pin(String sourceId, String path, {bool pinned = true}) async {
    pinCalls.add((sourceId, path, pinned));
    await super.pin(sourceId, path, pinned: pinned);
  }
}

class _RecordingStreamServer extends RemoteStreamServer {
  _RecordingStreamServer({super.cache});

  int startCalls = 0;
  int stopCalls = 0;
  int registerCalls = 0;
  final List<String> unregisteredIds = <String>[];

  @override
  Future<void> start() async {
    startCalls++;
    await super.start();
  }

  @override
  Future<void> stop({bool closeProviders = true}) async {
    stopCalls++;
    await super.stop(closeProviders: closeProviders);
  }

  @override
  Future<void> registerProvider(RemoteFsProvider provider) async {
    registerCalls++;
    await super.registerProvider(provider);
  }

  @override
  Future<void> unregisterSource(
    String sourceId, {
    bool closeProvider = true,
  }) async {
    unregisteredIds.add(sourceId);
    await super.unregisterSource(sourceId, closeProvider: closeProvider);
  }
}

RemoteSource _webDavSource({
  String id = 'dav-1',
  String rootPath = '/music',
  int port = 443,
  bool useTls = true,
  String? username = 'alice',
}) {
  return RemoteSource(
    id: id,
    kind: RemoteSourceKind.webdav,
    displayName: 'Home NAS',
    host: 'nas.local',
    port: port,
    rootPath: rootPath,
    useTls: useTls,
    username: username,
    createdAt: DateTime.utc(2026, 1, 1),
  );
}

void main() {
  late Directory tempDir;
  late _RecordingCacheStore cache;
  late _RecordingStreamServer server;
  late RemoteCredentialsStore credentials;
  late RemotePlaybackRuntime runtime;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pulsr_rpr_test_');
    cache = _RecordingCacheStore(
      directoryProvider: () async => tempDir,
    );
    server = _RecordingStreamServer(cache: cache);
    credentials = RemoteCredentialsStore(_InMemoryCredentialStorage());
    runtime = RemotePlaybackRuntime(
      cache: cache,
      server: server,
      credentials: credentials,
    );
  });

  tearDown(() async {
    await runtime.dispose();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('ensureStarted starts cache and server once under concurrency',
      () async {
    expect(runtime.isRunning, isFalse);

    await Future.wait<void>(<Future<void>>[
      runtime.ensureStarted(),
      runtime.ensureStarted(),
      runtime.ensureStarted(),
    ]);

    expect(runtime.isRunning, isTrue);
    expect(server.startCalls, 1);
    expect(cache.initCalls, 1);

    await runtime.ensureStarted();
    expect(server.startCalls, 1);
  });

  test('prepareUri starts server, pins path, and returns loopback stream URI',
      () async {
    final source = _webDavSource();
    final uri = await runtime.prepareUri(source, '/album/track.flac');

    expect(runtime.isRunning, isTrue);
    expect(uri.scheme, 'http');
    expect(uri.host, '127.0.0.1');
    expect(uri.port, server.port);
    expect(uri.pathSegments.first, 'stream');
    expect(uri.pathSegments[1], source.id);
    expect(server.registerCalls, 1);
    expect(cache.pinCalls.last, (source.id, '/album/track.flac', true));
  });

  test('prepareUri reuses unchanged provider and re-registers on edits',
      () async {
    final source = _webDavSource();
    final uri1 = await runtime.prepareUri(source, '/a.flac');
    final uri2 = await runtime.prepareUri(source, '/b.flac');

    expect(server.registerCalls, 1);
    expect(uri1.pathSegments[2], equals(uri2.pathSegments[2]));

    // Changing source metadata triggers re-registration.
    final edited = _webDavSource(rootPath: '/flac');
    await runtime.prepareUri(edited, '/b.flac');
    expect(server.registerCalls, 2);

    // Changing stored credentials triggers re-registration.
    await credentials.save(
      edited.id,
      const RemoteCredentials(username: 'alice', password: 'new-password'),
    );
    await runtime.prepareUri(edited, '/c.flac');
    expect(server.registerCalls, 3);
  });

  test('concurrent prepareUri calls coalesce provider registration', () async {
    final source = _webDavSource();
    await Future.wait<Uri>(<Future<Uri>>[
      runtime.prepareUri(source, '/1.flac'),
      runtime.prepareUri(source, '/2.flac'),
    ]);

    expect(server.registerCalls, 1);
    expect(cache.pinCalls.length, 2);
  });

  test('invalidateSource unregisters provider and forces re-registration',
      () async {
    final source = _webDavSource();
    await runtime.prepareUri(source, '/1.flac');
    expect(server.registerCalls, 1);

    await runtime.invalidateSource(source.id);
    expect(server.unregisteredIds, <String>[source.id]);
    expect(server.hasProvider(source.id), isFalse);

    await runtime.prepareUri(source, '/1.flac');
    expect(server.registerCalls, 2);
  });

  test('dispose stops server and is safe to call more than once', () async {
    await runtime.ensureStarted();
    expect(runtime.isRunning, isTrue);

    await runtime.dispose();
    expect(runtime.isRunning, isFalse);
    expect(server.stopCalls, 1);

    await runtime.dispose();
    expect(server.stopCalls, 1);
  });
}
