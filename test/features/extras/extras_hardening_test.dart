// Focused unit tests for Extras remote-playback runtime and credential helpers.
import 'package:flutter_test/flutter_test.dart';
import 'package:pulsr/features/extras/remote_playback_runtime.dart';
import 'package:pulsr/features/remote_sources/remote_credentials_store.dart';

class _InMemoryCredentialStorage implements RemoteCredentialStorage {
  final Map<String, String> values = <String, String>{};
  bool failRead = false;
  bool failWrite = false;
  bool failDelete = false;

  @override
  Future<String?> read(String key) async {
    if (failRead) throw StateError('keystore read failed');
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    if (failWrite) throw StateError('keystore write failed');
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    if (failDelete) throw StateError('keystore delete failed');
    values.remove(key);
  }
}

void main() {
  group('RemoteCredentials', () {
    test('isEmpty reflects empty username and password', () {
      expect(
        const RemoteCredentials(username: '', password: '').isEmpty,
        isTrue,
      );
      expect(
        const RemoteCredentials(username: 'alice', password: '').isEmpty,
        isFalse,
      );
      expect(
        const RemoteCredentials(username: '', password: 'secret').isEmpty,
        isFalse,
      );
    });

    test('round-trips JSON and redacts password in toString', () {
      const creds =
          RemoteCredentials(username: 'alice', password: 'super-secret');
      final decoded = RemoteCredentials.fromJson(creds.toJson());
      expect(decoded.username, 'alice');
      expect(decoded.password, 'super-secret');
      expect(creds.toString(), isNot(contains('super-secret')));
      expect(creds.toString(), contains('***'));
    });

    test('fromJson defaults missing fields to empty strings', () {
      final decoded = RemoteCredentials.fromJson(const <String, dynamic>{});
      expect(decoded.isEmpty, isTrue);
    });
  });

  group('RemoteCredentialsStore', () {
    late _InMemoryCredentialStorage storage;
    late RemoteCredentialsStore store;

    setUp(() {
      storage = _InMemoryCredentialStorage();
      store = RemoteCredentialsStore(storage);
    });

    test('keyFor prefixes sourceId deterministically', () {
      expect(
        RemoteCredentialsStore.keyFor('nas-1'),
        '${RemoteCredentialsStore.keyPrefix}nas-1',
      );
    });

    test('save, read, and delete manage secret slots per sourceId', () async {
      await store.save(
        'nas-1',
        const RemoteCredentials(username: 'bob', password: 'pw1'),
      );
      final readBack = await store.read('nas-1');
      expect(readBack, isNotNull);
      expect(readBack!.username, 'bob');
      expect(readBack.password, 'pw1');

      await store.delete('nas-1');
      expect(await store.read('nas-1'), isNull);
    });

    test('read returns null for malformed JSON, non-Map JSON, or storage error',
        () async {
      storage.values[RemoteCredentialsStore.keyFor('bad-json')] = '{broken';
      expect(await store.read('bad-json'), isNull);

      storage.values[RemoteCredentialsStore.keyFor('non-map')] = '[1, 2, 3]';
      expect(await store.read('non-map'), isNull);

      storage.failRead = true;
      expect(await store.read('nas-1'), isNull);
    });

    test('save wraps storage failures in StateError', () async {
      storage.failWrite = true;
      await expectLater(
        store.save(
          'nas-1',
          const RemoteCredentials(username: 'bob', password: 'pw1'),
        ),
        throwsA(isA<StateError>()),
      );
    });

    test(
        'mergeAndSave preserves stored password when incoming password is blank',
        () async {
      await store.save(
        'nas-1',
        const RemoteCredentials(username: 'alice', password: 'old-pw'),
      );
      final merged = await store.mergeAndSave(
        'nas-1',
        const RemoteCredentials(username: 'alice-new', password: ''),
      );
      expect(merged.username, 'alice-new');
      expect(merged.password, 'old-pw');

      final stored = await store.read('nas-1');
      expect(stored?.username, 'alice-new');
      expect(stored?.password, 'old-pw');
    });

    test('mergeAndSave with clearPassword deletes slot when merged is empty',
        () async {
      await store.save(
        'nas-1',
        const RemoteCredentials(username: 'alice', password: 'old-pw'),
      );
      final merged = await store.mergeAndSave(
        'nas-1',
        const RemoteCredentials(username: '', password: ''),
        clearPassword: true,
      );
      expect(merged.isEmpty, isTrue);
      expect(await store.read('nas-1'), isNull);
    });
  });

  group('RemotePlaybackRuntime', () {
    test(
        'starts stopped, invalidates missing source safely, and disposes cleanly',
        () async {
      final storage = _InMemoryCredentialStorage();
      final runtime = RemotePlaybackRuntime(
        credentials: RemoteCredentialsStore(storage),
      );
      expect(runtime.isRunning, isFalse);

      // Should be safe no-ops before start.
      await runtime.invalidateSource('missing-source');
      await runtime.dispose();
      expect(runtime.isRunning, isFalse);
    });
  });
}
