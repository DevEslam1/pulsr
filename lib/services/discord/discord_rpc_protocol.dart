import 'dart:convert';
import 'dart:math' as math;

import '../../core/network/remote_target_policy.dart';
import '../../core/utils/error_logger.dart';
import '../../data/db/app_database.dart';
import '../../domain/models/audio_quality_info.dart';

/// Explicit Terms-of-Service caution for user-token Discord Gateway usage.
///
/// Automating a personal user account token ("self-bot" / user-token Gateway
/// connection) is against Discord's Terms of Service and can result in account
/// warnings or termination. Keep Discord Rich Presence strictly opt-in and
/// never expose or log user tokens.
const String discordUserTokenTosWarning =
    'Using a personal Discord user token with the Discord Gateway violates '
    'Discord Terms of Service and carries account suspension risk. '
    'This feature is opt-in; tokens are stored securely and never logged.';

/// Discord Gateway opcodes as defined by the Discord Real-time Gateway v9.
abstract class DiscordOpcode {
  static const int dispatch = 0;
  static const int heartbeat = 1;
  static const int identify = 2;
  static const int presenceUpdate = 3;
  static const int resume = 6;
  static const int reconnect = 7;
  static const int invalidSession = 9;
  static const int hello = 10;
  static const int heartbeatAck = 11;
}

/// Decoded Discord Gateway JSON frame.
class DiscordGatewayFrame {
  final int? op;
  final int? sequence;
  final String? eventName;
  final dynamic data;

  const DiscordGatewayFrame({
    this.op,
    this.sequence,
    this.eventName,
    this.data,
  });

  /// Extracts the heartbeat interval in milliseconds from a HELLO payload.
  int get heartbeatIntervalMs {
    final map = data;
    if (map is Map) {
      return (map['heartbeat_interval'] as num?)?.toInt() ?? 41250;
    }
    return 41250;
  }
}

/// Discord Android client super properties mimicking the official Discord Android client.
/// This prevents external asset 401s and gateway rejections.
class DiscordSuperProperties {
  static const String clientVersion = '314.13 - Stable';
  static const int clientBuildNumber = 314013;
  static const String releaseChannel = 'googleRelease';
  static const String userAgent = 'Discord-Android/314013;RNA';

  static String? _deviceVendorId;
  static String? _clientUuid;
  static String? _clientLaunchId;

  static String generateUuidV4([math.Random? random]) {
    final rng = random ?? _safeSecureRandom();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20, 32)}';
  }

  static math.Random _safeSecureRandom() {
    try {
      return math.Random.secure();
    } catch (e, st) {
      ErrorLogger.log(
        'Random.secure unavailable for Discord UUID generation',
        error: e,
        stackTrace: st,
        category: 'DiscordRPC',
      );
      return math.Random();
    }
  }

  static void configure({
    String? vendorId,
    String? clientUuid,
    String? launchId,
  }) {
    if (vendorId != null && vendorId.isNotEmpty) _deviceVendorId = vendorId;
    if (clientUuid != null && clientUuid.isNotEmpty) _clientUuid = clientUuid;
    if (launchId != null && launchId.isNotEmpty) _clientLaunchId = launchId;
  }

  static Map<String, dynamic> createProperties({
    String? vendorId,
    String? clientUuid,
    String? launchId,
  }) {
    final resolvedVendorId =
        vendorId ?? (_deviceVendorId ??= generateUuidV4());
    final resolvedClientUuid =
        clientUuid ?? (_clientUuid ??= generateUuidV4());
    final resolvedLaunchId =
        launchId ?? (_clientLaunchId ??= generateUuidV4());
    return {
      'os': 'Android',
      'browser': 'Discord Android',
      'device': 'Generic Android Device',
      'system_locale': 'en-US',
      'client_version': clientVersion,
      'release_channel': releaseChannel,
      'device_vendor_id': resolvedVendorId,
      'client_uuid': resolvedClientUuid,
      'client_launch_id': resolvedLaunchId,
      'os_version': '14',
      'os_sdk_version': '34',
      'client_build_number': clientBuildNumber,
      'client_event_source': null,
      'design_id': 0,
    };
  }

  static String getBase64() {
    final jsonStr = jsonEncode(createProperties());
    return base64.encode(utf8.encode(jsonStr));
  }
}

/// Represents the authenticated Discord user.
class DiscordUser {
  final String id;
  final String username;
  final String globalName;
  final String? avatarUrl;

  const DiscordUser({
    required this.id,
    required this.username,
    required this.globalName,
    this.avatarUrl,
  });

  factory DiscordUser.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String? ?? '';
    final username = json['username'] as String? ?? '';
    final globalName = (json['global_name'] as String?) ?? username;
    final avatarHash = json['avatar'] as String?;
    final avatarUrl = (avatarHash != null && avatarHash.isNotEmpty)
        ? 'https://cdn.discordapp.com/avatars/$id/$avatarHash.png'
        : null;
    return DiscordUser(
      id: id,
      username: username,
      globalName: globalName,
      avatarUrl: avatarUrl,
    );
  }
}

/// Pure Discord Gateway v9 frame encoding/decoding and presence payload builders.
///
/// NOTE: [discordUserTokenTosWarning] applies whenever authenticating with a
/// personal Discord user token.
abstract class DiscordRpcProtocol {
  static const String tosWarning = discordUserTokenTosWarning;

  /// Encodes a Gateway opcode and payload map/value into a JSON frame string.
  static String encodeFrame(int op, dynamic d) =>
      jsonEncode({'op': op, 'd': d});

  /// Decodes a raw Gateway JSON frame string into a [DiscordGatewayFrame].
  static DiscordGatewayFrame decodeFrame(String raw) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return DiscordGatewayFrame(
      op: decoded['op'] as int?,
      sequence: decoded['s'] as int?,
      eventName: decoded['t'] as String?,
      data: decoded['d'],
    );
  }

  /// Builds the Gateway IDENTIFY (op 2) payload.
  ///
  /// Uses a user token which is subject to [discordUserTokenTosWarning].
  static Map<String, dynamic> buildIdentifyPayload({
    required String token,
    Map<String, dynamic>? properties,
  }) {
    return {
      'token': token,
      'capabilities': 16381,
      'properties': properties ?? DiscordSuperProperties.createProperties(),
      'presence': {
        'status': 'online',
        'since': 0,
        'activities': [],
        'afk': false,
      },
      'compress': false,
      'client_state': {
        'guild_versions': {},
        'highest_last_message_id': '0',
        'read_state_version': 0,
        'user_guild_settings_version': -1,
        'user_settings_version': -1,
        'private_channels_version': '0',
        'api_code_version': 0,
      },
    };
  }

  /// Builds the Gateway RESUME (op 6) payload.
  static Map<String, dynamic> buildResumePayload({
    required String token,
    required String? sessionId,
    required int sequence,
  }) {
    return {
      'token': token,
      'session_id': sessionId,
      'seq': sequence,
    };
  }

  /// Builds an empty presence update payload to clear current activity.
  static Map<String, dynamic> buildClearPresencePayload() {
    return {
      'since': 0,
      'activities': [],
      'status': 'online',
      'afk': true,
    };
  }

  /// Builds a Discord Rich Presence LISTENING activity payload for [song].
  static Map<String, dynamic> buildListeningPresencePayload({
    required SongsTableData song,
    required Duration position,
    required Duration duration,
    required int nowMs,
    required String applicationId,
    required String largeImage,
    required String fallbackArtUrl,
    required String githubRepoUrl,
    double playbackSpeed = 1.0,
    bool isPlaying = true,
  }) {
    final speed =
        (playbackSpeed.isFinite && playbackSpeed > 0) ? playbackSpeed : 1.0;

    final adjustedPosMs = (position.inMilliseconds / speed).round();
    final startTime = nowMs - adjustedPosMs;

    final durationMs = duration.inMilliseconds;
    final remainingMs =
        (durationMs - position.inMilliseconds).clamp(0, durationMs);
    final adjustedRemainingMs = (remainingMs / speed).round();
    final endTime = durationMs > 0 ? nowMs + adjustedRemainingMs : null;

    final speedSuffix = (speed != 1.0) ? ' [${speed.toStringAsFixed(2)}x]' : '';
    final details = '${song.title}$speedSuffix';
    final state = song.artist.isNotEmpty ? song.artist : 'Unknown Artist';
    final audioQuality = formatAudioQuality(song);
    final watchUrl = getWatchUrl(song);

    final activity = {
      'name': 'Pulsr',
      'type': 2, // LISTENING
      'details': details,
      'state': state,
      'timestamps': {
        'start': startTime,
        if (endTime != null) 'end': endTime,
      },
      'assets': {
        'large_image': largeImage,
        if (audioQuality != null && audioQuality.isNotEmpty)
          'large_text': audioQuality,
        'small_image': fallbackArtUrl,
        'small_text': isPlaying ? 'Playing' : 'Paused',
      },
      'buttons': [
        'Listen on YouTube Music',
        'Download Pulsr',
      ],
      'metadata': {
        'button_urls': [
          watchUrl,
          githubRepoUrl,
        ],
      },
      'application_id': applicationId,
      'status_display_type': 1,
    };

    return {
      'since': nowMs,
      'activities': [activity],
      'status': 'online',
      'afk': true,
    };
  }

  /// Computes bounded exponential backoff delay in seconds for reconnect [attempt] (1-based).
  static int computeBackoffSeconds(int attempt) {
    final safeAttempt = attempt < 1 ? 1 : attempt;
    final exponent = safeAttempt - 1;
    if (exponent >= 4) return 60;
    return math.min(60, 5 * (1 << exponent));
  }

  /// Returns true for non-recoverable Discord Gateway close codes.
  static bool isFatalCloseCode(int? code) =>
      code == 4004 ||
      code == 4010 ||
      code == 4011 ||
      code == 4012 ||
      code == 4013 ||
      code == 4014;

  /// Validates that [rawUrl] is a safe remote artwork URL or Discord `mp:` proxy asset.
  static bool isSafeRemoteArtworkUrl(String? rawUrl) {
    if (rawUrl == null) return false;
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return false;
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('file:') ||
        lower.startsWith('content:') ||
        lower.startsWith('/')) {
      return false;
    }
    if (lower.startsWith('mp:')) return true;
    return RemoteTargetPolicy.isAllowed(trimmed);
  }

  /// Formats the audio quality line from track metadata (capped at 128 chars).
  static String? formatAudioQuality(SongsTableData? song) {
    if (song == null) return null;
    final info = AudioQualityInfo.fromSong(song);

    final isAtmos = (song.codec?.toLowerCase().contains('atmos') ?? false) ||
        song.title.toLowerCase().contains('dolby atmos') ||
        song.album.toLowerCase().contains('dolby atmos');

    final isHiRes = info.tier == AudioQualityTier.hiResLossless;
    final isLossless = info.tier == AudioQualityTier.lossless;

    if (!isAtmos && !isHiRes && !isLossless) return null;

    final parts = <String>[];
    if (isAtmos) {
      parts.add('◗◖ Dolby Atmos');
    } else if (isHiRes) {
      parts.add('Hi-Res Lossless');
    } else if (isLossless) {
      parts.add('Lossless');
    }

    if (info.format.isNotEmpty && info.format != 'AUDIO') {
      parts.add(info.format.toUpperCase());
    }
    if (info.bitrateKbps != null && info.bitrateKbps! > 0) {
      parts.add('${info.bitrateKbps} kbps');
    }
    if (info.bitDepth.isNotEmpty && info.bitDepth != 'Unknown') {
      parts.add(info.bitDepth);
    }
    if (info.sampleRate.isNotEmpty && info.sampleRate != 'Unknown') {
      parts.add(info.sampleRate);
    }

    if (parts.isEmpty) return null;
    final line = parts.join(' · ');
    return line.length > 128 ? line.substring(0, 128).trim() : line;
  }

  /// Returns YouTube Music watch URL or search URL for the song.
  static String getWatchUrl(SongsTableData song) {
    if (song.remoteId != null && song.remoteId!.isNotEmpty) {
      return 'https://music.youtube.com/watch?v=${song.remoteId}';
    }
    if (song.source == SongSource.youtube) {
      final uri = Uri.tryParse(song.path);
      final v = uri?.queryParameters['v'];
      if (v != null && v.isNotEmpty) {
        return 'https://music.youtube.com/watch?v=$v';
      }
    }
    final query = Uri.encodeComponent('${song.title} ${song.artist}');
    return 'https://music.youtube.com/search?q=$query';
  }
}
