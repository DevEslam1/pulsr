import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulsr/data/db/app_database.dart';
import 'package:pulsr/services/discord/discord_rpc_service.dart';

SongsTableData _testSong({
  String title = 'Track One',
  String artist = 'Artist A',
  String album = 'Album A',
  int durationMs = 180000,
  String path = '/music/track.flac',
  String? codec = 'flac',
  int? sampleRate = 48000,
  int? bitDepth = 24,
  int? bitrateKbps = 1411,
  String? remoteId,
  String source = 'local',
}) {
  return SongsTableData(
    id: 1,
    title: title,
    artist: artist,
    album: album,
    durationMs: durationMs,
    path: path,
    isFavorite: false,
    isMissing: false,
    playCount: 0,
    lastPositionMs: 0,
    source: source,
    isDownloaded: false,
    codec: codec,
    sampleRate: sampleRate,
    bitDepth: bitDepth,
    bitrateKbps: bitrateKbps,
    remoteId: remoteId,
  );
}

void main() {
  group('Discord ToS warning', () {
    test('exposes clear user-token Terms of Service caution', () {
      expect(discordUserTokenTosWarning, contains('Terms of Service'));
      expect(DiscordRpcProtocol.tosWarning, discordUserTokenTosWarning);
      expect(DiscordRpcService.tosWarning, discordUserTokenTosWarning);
    });
  });

  group('DiscordRpcProtocol frame codec', () {
    test('encodes and decodes a HELLO frame with heartbeat interval', () {
      final raw = DiscordRpcProtocol.encodeFrame(
        DiscordOpcode.hello,
        {'heartbeat_interval': 45000},
      );
      final frame = DiscordRpcProtocol.decodeFrame(raw);
      expect(frame.op, DiscordOpcode.hello);
      expect(frame.heartbeatIntervalMs, 45000);
      expect(frame.sequence, isNull);
      expect(frame.eventName, isNull);
    });

    test('decodes dispatch frame sequence and event name', () {
      final raw = jsonEncode({
        'op': DiscordOpcode.dispatch,
        's': 42,
        't': 'READY',
        'd': {'session_id': 'sess-1'},
      });
      final frame = DiscordRpcProtocol.decodeFrame(raw);
      expect(frame.op, DiscordOpcode.dispatch);
      expect(frame.sequence, 42);
      expect(frame.eventName, 'READY');
      expect((frame.data as Map)['session_id'], 'sess-1');
    });

    test('falls back to default heartbeat interval when missing', () {
      const frame = DiscordGatewayFrame(op: DiscordOpcode.hello, data: {});
      expect(frame.heartbeatIntervalMs, 41250);
    });
  });

  group('DiscordRpcProtocol payload builders', () {
    test('buildIdentifyPayload contains expected client fields', () {
      final payload = DiscordRpcProtocol.buildIdentifyPayload(
        token: 'dummy-token',
        properties: {'os': 'Android'},
      );
      expect(payload['token'], 'dummy-token');
      expect(payload['compress'], isFalse);
      expect(payload['capabilities'], 16381);
      expect((payload['properties'] as Map)['os'], 'Android');
    });

    test('buildResumePayload includes token, session_id, and seq', () {
      final payload = DiscordRpcProtocol.buildResumePayload(
        token: 'dummy-token',
        sessionId: 'abc',
        sequence: 7,
      );
      expect(payload, {'token': 'dummy-token', 'session_id': 'abc', 'seq': 7});
    });

    test('buildClearPresencePayload clears activities', () {
      final payload = DiscordRpcProtocol.buildClearPresencePayload();
      expect(payload['activities'], isEmpty);
      expect(payload['status'], 'online');
      expect(payload['afk'], isTrue);
    });

    test('buildListeningPresencePayload computes speed-adjusted timestamps',
        () {
      final song = _testSong(
        title: 'Midnight',
        artist: 'Pulsr Artist',
        remoteId: 'abc123',
      );
      final payload = DiscordRpcProtocol.buildListeningPresencePayload(
        song: song,
        position: const Duration(seconds: 20),
        duration: const Duration(seconds: 100),
        nowMs: 1000000,
        applicationId: '12345',
        largeImage: 'mp:external/art',
        fallbackArtUrl: 'https://example.com/icon.png',
        githubRepoUrl: 'https://github.com/DevEslam1/pulsr',
        playbackSpeed: 2.0,
        isPlaying: true,
      );

      final activities = payload['activities'] as List<dynamic>;
      expect(activities.length, 1);
      final activity = activities.first as Map<String, dynamic>;
      expect(activity['type'], 2);
      expect(activity['details'], 'Midnight [2.00x]');
      expect(activity['state'], 'Pulsr Artist');
      final timestamps = activity['timestamps'] as Map<String, dynamic>;
      expect(timestamps['start'], 1000000 - 10000);
      expect(timestamps['end'], 1000000 + 40000);
      final metadata = activity['metadata'] as Map<String, dynamic>;
      expect(
        (metadata['button_urls'] as List).first,
        'https://music.youtube.com/watch?v=abc123',
      );
    });
  });

  group('DiscordRpcProtocol utilities', () {
    test('computeBackoffSeconds caps at 60 seconds', () {
      expect(DiscordRpcProtocol.computeBackoffSeconds(0), 5);
      expect(DiscordRpcProtocol.computeBackoffSeconds(1), 5);
      expect(DiscordRpcProtocol.computeBackoffSeconds(2), 10);
      expect(DiscordRpcProtocol.computeBackoffSeconds(3), 20);
      expect(DiscordRpcProtocol.computeBackoffSeconds(4), 40);
      expect(DiscordRpcProtocol.computeBackoffSeconds(5), 60);
      expect(DiscordRpcProtocol.computeBackoffSeconds(10), 60);
    });

    test('isFatalCloseCode identifies fatal Gateway close codes', () {
      expect(DiscordRpcProtocol.isFatalCloseCode(4004), isTrue);
      expect(DiscordRpcProtocol.isFatalCloseCode(4014), isTrue);
      expect(DiscordRpcProtocol.isFatalCloseCode(1006), isFalse);
      expect(DiscordRpcProtocol.isFatalCloseCode(null), isFalse);
    });

    test('isSafeRemoteArtworkUrl rejects local schemes and accepts mp:', () {
      expect(DiscordRpcProtocol.isSafeRemoteArtworkUrl(null), isFalse);
      expect(
        DiscordRpcProtocol.isSafeRemoteArtworkUrl('file:///tmp/a.png'),
        isFalse,
      );
      expect(
        DiscordRpcProtocol.isSafeRemoteArtworkUrl('content://media/1'),
        isFalse,
      );
      expect(
        DiscordRpcProtocol.isSafeRemoteArtworkUrl('mp:external/xyz'),
        isTrue,
      );
    });

    test('getWatchUrl prefers remoteId, then youtube path, then search', () {
      expect(
        DiscordRpcProtocol.getWatchUrl(_testSong(remoteId: 'vid99')),
        'https://music.youtube.com/watch?v=vid99',
      );
      expect(
        DiscordRpcProtocol.getWatchUrl(
          _testSong(
            source: 'youtube',
            path: 'https://music.youtube.com/watch?v=pathVid',
          ),
        ),
        'https://music.youtube.com/watch?v=pathVid',
      );
      expect(
        DiscordRpcProtocol.getWatchUrl(_testSong(title: 'A B', artist: 'C')),
        'https://music.youtube.com/search?q=A%20B%20C',
      );
    });
  });
}
