import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../core/constants/prefs_keys.dart';
import '../../core/utils/error_logger.dart';
import '../../data/db/app_database.dart';
import '../../features/player/cubit/player_cubit.dart';
import '../../features/player/cubit/player_state.dart';
import 'discord_rpc_protocol.dart';

export 'discord_rpc_protocol.dart';

/// Manages Discord Rich Presence (RPC) over the Discord Gateway WebSocket.
///
/// **ToS caution:** See [discordUserTokenTosWarning]. Authenticating to the
/// Discord Gateway with a personal user token violates Discord's Terms of
/// Service. Keep this integration strictly opt-in and never log tokens.
class DiscordRpcService {
  static final DiscordRpcService instance = DiscordRpcService._internal();

  DiscordRpcService._internal({
    http.Client? httpClient,
    FlutterSecureStorage? secureStorage,
  })  : _httpClient = httpClient ?? http.Client(),
        _ownsClient = httpClient == null,
        _secureStorage = secureStorage ?? const FlutterSecureStorage();

  factory DiscordRpcService({
    http.Client? httpClient,
    FlutterSecureStorage? secureStorage,
  }) {
    if (httpClient != null || secureStorage != null) {
      return DiscordRpcService._internal(
        httpClient: httpClient,
        secureStorage: secureStorage,
      );
    }
    return instance;
  }

  static const String tosWarning = discordUserTokenTosWarning;
  static const String defaultApplicationId = '1411019391843172514';
  static const String defaultGatewayUrl =
      'wss://gateway.discord.gg/?v=9&encoding=json';
  static const String fallbackArtUrl =
      'https://raw.githubusercontent.com/DevEslam1/pulsr/master/assets/app_icon/app_icon_plus.png';
  static const String githubRepoUrl = 'https://github.com/DevEslam1/pulsr';
  static const int maxAssetCacheEntries = 256;
  static const Duration httpTimeout = Duration(seconds: 10);
  static const int maxReconnectAttempts = 8;

  final http.Client _httpClient;
  final bool _ownsClient;
  final FlutterSecureStorage _secureStorage;
  final Map<String, String> _externalAssetCache = {};

  SharedPreferences? _prefs;
  WebSocket? _webSocket;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  StreamSubscription<PlayerState>? _playerSub;

  bool _enabled = false;
  String _token = '';
  String _applicationId = defaultApplicationId;
  DiscordUser? _currentUser;

  bool _isConnecting = false;
  bool _isConnected = false;
  bool _sessionReady = false;
  bool _awaitingAck = false;
  int _sequence = 0;
  int _connectGeneration = 0;
  int _presenceEpoch = 0;
  int _reconnectAttempts = 0;
  String? _sessionId;
  String? _resumeGatewayUrl;
  int _heartbeatInterval = 41250;
  int get heartbeatInterval => _heartbeatInterval;
  bool _disposed = false;

  /// Human-readable gateway connection status for UI display.
  final ValueNotifier<String?> statusMessage = ValueNotifier<String?>(null);

  bool get _isNetworkBlocked =>
      !AppConfig.isCloudSyncAllowed ||
      (_prefs?.getBool(PrefsKeys.offlineOnlyMode) == true);

  @visibleForTesting
  int get externalAssetCacheSize => _externalAssetCache.length;

  @visibleForTesting
  void insertExternalAssetCacheForTesting(String key, String value) {
    _putExternalAssetCache(key, value);
  }

  void _putExternalAssetCache(String key, String value) {
    _externalAssetCache.remove(key);
    if (_externalAssetCache.length >= maxAssetCacheEntries) {
      _externalAssetCache.remove(_externalAssetCache.keys.first);
    }
    _externalAssetCache[key] = value;
  }

  static bool isFatalCloseCode(int? code) =>
      DiscordRpcProtocol.isFatalCloseCode(code);

  static bool isSafeRemoteArtworkUrl(String? rawUrl) =>
      DiscordRpcProtocol.isSafeRemoteArtworkUrl(rawUrl);

  Map<String, dynamic>? _lastPresencePayload;
  SongsTableData? _lastSong;
  bool? _lastIsPlaying;
  double? _lastSpeed;
  DateTime? _lastTimestamp;
  Duration? _lastPosition;

  bool get isEnabled => _enabled;
  String get token => _token;
  String get applicationId => _applicationId;
  DiscordUser? get currentUser => _currentUser;
  bool get isConnected => _isConnected && _sessionReady;

  /// Initializes configuration from [SharedPreferences] and [FlutterSecureStorage].
  Future<void> init(SharedPreferences prefs) async {
    _disposed = false;
    _prefs = prefs;
    _enabled = prefs.getBool(PrefsKeys.discordRpcEnabled) ?? false;
    String? secureToken;
    try {
      secureToken = await _secureStorage.read(key: PrefsKeys.discordRpcToken);
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to read Discord token from secure storage',
        error: e,
        stackTrace: st,
        category: 'DiscordRPC',
      );
    }
    final legacyToken = prefs.getString(PrefsKeys.discordRpcToken);
    if (legacyToken != null) {
      if (legacyToken.isNotEmpty &&
          (secureToken == null || secureToken.isEmpty)) {
        secureToken = legacyToken;
        try {
          await _secureStorage.write(
            key: PrefsKeys.discordRpcToken,
            value: legacyToken,
          );
        } catch (e, st) {
          ErrorLogger.log(
            'Failed to migrate Discord token to secure storage',
            error: e,
            stackTrace: st,
            category: 'DiscordRPC',
          );
        }
      }
      await prefs.remove(PrefsKeys.discordRpcToken);
    }
    _token = secureToken ?? '';
    _applicationId =
        prefs.getString(PrefsKeys.discordApplicationId) ?? defaultApplicationId;
    var vendorId = prefs.getString('discord_device_vendor_id');
    if (vendorId == null || vendorId.isEmpty) {
      vendorId = DiscordSuperProperties.generateUuidV4();
      await prefs.setString('discord_device_vendor_id', vendorId);
    }
    var clientUuid = prefs.getString('discord_client_uuid');
    if (clientUuid == null || clientUuid.isEmpty) {
      clientUuid = DiscordSuperProperties.generateUuidV4();
      await prefs.setString('discord_client_uuid', clientUuid);
    }
    DiscordSuperProperties.configure(
      vendorId: vendorId,
      clientUuid: clientUuid,
      launchId: DiscordSuperProperties.generateUuidV4(),
    );

    if (!_isNetworkBlocked && _token.isNotEmpty) {
      unawaited(fetchUserInfo());
    }

    if (!_isNetworkBlocked && _enabled && _token.isNotEmpty) {
      connect();
    }
  }

  /// Sets Discord RPC enabled/disabled flag.
  Future<void> setEnabled(bool enabled) async {
    _enabled = enabled;
    await _prefs?.setBool(PrefsKeys.discordRpcEnabled, enabled);
    if (enabled && !_isNetworkBlocked) {
      _reconnectAttempts = 0;
      if (_token.isNotEmpty) {
        connect();
      }
    } else {
      await clearPresence();
      disconnect();
    }
  }

  /// Updates Discord user token.
  Future<void> setToken(String token) async {
    final clean = token.trim();
    _token = clean;
    _reconnectAttempts = 0;
    await _prefs?.remove(PrefsKeys.discordRpcToken);
    try {
      if (clean.isEmpty) {
        await _secureStorage.delete(key: PrefsKeys.discordRpcToken);
      } else {
        await _secureStorage.write(
          key: PrefsKeys.discordRpcToken,
          value: clean,
        );
      }
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to persist Discord token in secure storage',
        error: e,
        stackTrace: st,
        category: 'DiscordRPC',
      );
    }
    _currentUser = null;

    if (clean.isNotEmpty && !_isNetworkBlocked) {
      await fetchUserInfo();
      if (_enabled) {
        reconnect();
      }
    } else {
      disconnect();
    }
  }

  /// Updates Discord Application ID used for assets & buttons.
  Future<void> setApplicationId(String id) async {
    final clean = id.trim().isEmpty ? defaultApplicationId : id.trim();
    _applicationId = clean;
    await _prefs?.setString(PrefsKeys.discordApplicationId, clean);
    _externalAssetCache.clear();
  }

  /// Clears stored Discord account credentials and disconnects.
  Future<void> clearAccount() async {
    _token = '';
    _currentUser = null;
    await _prefs?.remove(PrefsKeys.discordRpcToken);
    try {
      await _secureStorage.delete(key: PrefsKeys.discordRpcToken);
    } catch (e, st) {
      ErrorLogger.log(
        'Failed to delete Discord token from secure storage',
        error: e,
        stackTrace: st,
        category: 'DiscordRPC',
      );
    }
    await clearPresence();
    disconnect();
  }

  /// Validates the token and fetches user identity from Discord REST API.
  Future<DiscordUser?> fetchUserInfo() async {
    if (_token.isEmpty || _isNetworkBlocked) return null;
    final user = await getUserInfo(_token, client: _httpClient);
    if (user != null) {
      _currentUser = user;
    }
    return user;
  }

  /// Static helper to check token credentials against Discord API.
  static Future<DiscordUser?> getUserInfo(
    String token, {
    http.Client? client,
  }) async {
    if (!AppConfig.isCloudSyncAllowed) return null;
    final c = client ?? http.Client();
    try {
      final res = await c.get(
        Uri.parse('https://discord.com/api/v9/users/@me'),
        headers: {
          'Authorization': token,
          'User-Agent': DiscordSuperProperties.userAgent,
          'X-Super-Properties': DiscordSuperProperties.getBase64(),
        },
      ).timeout(httpTimeout);
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        return DiscordUser.fromJson(json);
      }
    } catch (e, st) {
      ErrorLogger.log(
        'Discord getUserInfo failed',
        error: e,
        stackTrace: st,
        category: 'DiscordRPC',
      );
    } finally {
      if (client == null) c.close();
    }
    return null;
  }

  /// Establishes the Gateway WebSocket connection.
  Future<void> connect() async {
    if (_disposed ||
        !_enabled ||
        _isNetworkBlocked ||
        _isConnecting ||
        _isConnected) {
      return;
    }
    if (_token.isEmpty) return;

    _isConnecting = true;
    _reconnectTimer?.cancel();
    final generation = ++_connectGeneration;

    final url = _resumeGatewayUrl ?? defaultGatewayUrl;
    try {
      debugPrint('[DiscordRPC] Connecting to Discord Gateway at $url');
      final socket = await WebSocket.connect(
        url,
        headers: {
          'User-Agent': DiscordSuperProperties.userAgent,
          'Accept-Language': 'en-US',
        },
      ).timeout(const Duration(seconds: 15));

      if (_disposed ||
          !_enabled ||
          _token.isEmpty ||
          generation != _connectGeneration) {
        _isConnecting = false;
        try {
          await socket.close();
        } catch (e) {
          ErrorLogger.logSwallowed('DiscordRpcService.closeStaleSocket', e);
        }
        return;
      }

      _webSocket = socket;
      _isConnected = true;
      _isConnecting = false;

      socket.listen(
        _onMessage,
        onError: (e) {
          if (generation != _connectGeneration) return;
          debugPrint('[DiscordRPC] WebSocket error: $e');
          _onDisconnect(closeCode: socket.closeCode);
        },
        onDone: () {
          if (generation != _connectGeneration) return;
          debugPrint(
              '[DiscordRPC] WebSocket closed (code=${socket.closeCode}).');
          _onDisconnect(closeCode: socket.closeCode);
        },
        cancelOnError: true,
      );
    } catch (e) {
      if (generation != _connectGeneration) return;
      debugPrint('[DiscordRPC] Connection failed: $e');
      _isConnecting = false;
      _onDisconnect();
    }
  }

  void _closeSocketSafely(String where) {
    final socket = _webSocket;
    _webSocket = null;
    if (socket == null) return;
    unawaited(socket.close().catchError((Object e, StackTrace st) {
      ErrorLogger.logSwallowed(where, e, st);
    }));
  }

  void _onDisconnect({int? closeCode}) {
    _isConnected = false;
    _sessionReady = false;
    _awaitingAck = false;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _closeSocketSafely('DiscordRpcService._onDisconnect.closeSocket');

    if (isFatalCloseCode(closeCode)) {
      debugPrint(
          '[DiscordRPC] Fatal close code $closeCode; halting auto-reconnect.');
      statusMessage.value = closeCode == 4004
          ? 'Disconnected: Invalid token (code 4004)'
          : 'Disconnected: Fatal error (code $closeCode)';
      return;
    }

    if (_enabled && !_disposed && !_isNetworkBlocked && _token.isNotEmpty) {
      _reconnectAttempts++;
      if (_reconnectAttempts > maxReconnectAttempts) {
        debugPrint(
            '[DiscordRPC] Max reconnect attempts ($maxReconnectAttempts) reached.');
        statusMessage.value =
            'Disconnected: Max reconnect attempts ($maxReconnectAttempts) reached';
        return;
      }
      _reconnectTimer?.cancel();
      final delaySeconds =
          DiscordRpcProtocol.computeBackoffSeconds(_reconnectAttempts);
      statusMessage.value =
          'Reconnecting (attempt $_reconnectAttempts/$maxReconnectAttempts)...';
      _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
        if (_enabled && !_disposed && !_isNetworkBlocked && !_isConnected) {
          connect();
        }
      });
    }
  }

  /// Force a reconnect.
  void reconnect() {
    disconnect();
    _reconnectAttempts = 0;
    if (_enabled && !_isNetworkBlocked && _token.isNotEmpty) {
      connect();
    }
  }

  /// Disconnects the socket without erasing credentials.
  void disconnect() {
    _connectGeneration++;
    _isConnecting = false;
    _reconnectTimer?.cancel();
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _isConnected = false;
    _sessionReady = false;
    statusMessage.value = null;
    _closeSocketSafely('DiscordRpcService.disconnect.closeSocket');
  }

  void _onMessage(dynamic raw) {
    try {
      final frame = DiscordRpcProtocol.decodeFrame(raw as String);
      if (frame.sequence != null) _sequence = frame.sequence!;

      switch (frame.op) {
        case DiscordOpcode.hello:
          _handleHello(frame.heartbeatIntervalMs);
          break;

        case DiscordOpcode.heartbeat:
          _sendHeartbeat();
          break;

        case DiscordOpcode.heartbeatAck:
          _awaitingAck = false;
          break;

        case DiscordOpcode.reconnect:
          reconnect();
          break;

        case DiscordOpcode.invalidSession:
          _sequence = 0;
          _sessionId = null;
          _resumeGatewayUrl = null;
          final gen = _connectGeneration;
          final delayMs = 1000 + Random().nextInt(4000);
          Future.delayed(Duration(milliseconds: delayMs), () {
            if (!_disposed &&
                _isConnected &&
                gen == _connectGeneration &&
                !_isNetworkBlocked) {
              _sendIdentify();
            }
          });
          break;

        case DiscordOpcode.dispatch:
          if (frame.eventName == 'READY') {
            final d = frame.data;
            if (d is Map) {
              _sessionId = d['session_id'] as String?;
              final resumeUrl = d['resume_gateway_url'] as String?;
              if (resumeUrl != null && resumeUrl.isNotEmpty) {
                _resumeGatewayUrl = '$resumeUrl/?v=9&encoding=json';
              }
            }
            _reconnectAttempts = 0;
            _sessionReady = true;
            statusMessage.value = 'Connected';
            _replayLastPresence();
          } else if (frame.eventName == 'RESUMED') {
            _reconnectAttempts = 0;
            _sessionReady = true;
            statusMessage.value = 'Connected';
            _replayLastPresence();
          }
          break;
      }
    } catch (e) {
      debugPrint('[DiscordRPC] Error decoding frame: $e');
    }
  }

  void _handleHello(int interval) {
    _heartbeatInterval = interval;
    if (_sequence > 0 && _sessionId != null && _sessionId!.isNotEmpty) {
      _sendResume();
    } else {
      _sendIdentify();
    }
    _startHeartbeat(interval);
  }

  void _startHeartbeat(int intervalMs) {
    _heartbeatTimer?.cancel();
    _awaitingAck = false;
    _heartbeatTimer = Timer.periodic(Duration(milliseconds: intervalMs), (_) {
      if (_awaitingAck) {
        debugPrint(
            '[DiscordRPC] Heartbeat ACK missing; reconnecting zombie socket.');
        reconnect();
        return;
      }
      _awaitingAck = true;
      _sendHeartbeat();
    });
  }

  void _sendHeartbeat() {
    _send(DiscordOpcode.heartbeat, _sequence == 0 ? null : _sequence);
  }

  void _sendIdentify() {
    final payload = DiscordRpcProtocol.buildIdentifyPayload(token: _token);
    _send(DiscordOpcode.identify, payload);
  }

  void _sendResume() {
    final payload = DiscordRpcProtocol.buildResumePayload(
      token: _token,
      sessionId: _sessionId,
      sequence: _sequence,
    );
    _send(DiscordOpcode.resume, payload);
  }

  void _send(int op, dynamic d) {
    if (_webSocket == null || !_isConnected) return;
    try {
      _webSocket!.add(DiscordRpcProtocol.encodeFrame(op, d));
    } catch (e) {
      debugPrint('[DiscordRPC] Error sending frame op=$op: $e');
    }
  }

  void _replayLastPresence() {
    final payload = _lastPresencePayload;
    if (payload != null && _sessionReady) {
      _send(DiscordOpcode.presenceUpdate, payload);
    }
  }

  /// Proxies external image URLs onto Discord CDN via external-assets API.
  Future<String?> fetchExternalAsset(String imageUrl) async {
    if (_isNetworkBlocked) return null;
    if (imageUrl.startsWith('mp:')) return imageUrl;
    if (!isSafeRemoteArtworkUrl(imageUrl)) {
      return null;
    }
    final cached = _externalAssetCache.remove(imageUrl);
    if (cached != null) {
      _externalAssetCache[imageUrl] = cached;
      return cached;
    }

    try {
      final res = await _httpClient
          .post(
            Uri.parse(
                'https://discord.com/api/v9/applications/$_applicationId/external-assets'),
            headers: {
              'Authorization': _token,
              'User-Agent': DiscordSuperProperties.userAgent,
              'X-Super-Properties': DiscordSuperProperties.getBase64(),
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'urls': [imageUrl],
            }),
          )
          .timeout(httpTimeout);

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is List && decoded.isNotEmpty) {
          final first = decoded.first as Map<String, dynamic>;
          final path = first['external_asset_path'] as String?;
          if (path != null && path.isNotEmpty) {
            final asset = 'mp:$path';
            _putExternalAssetCache(imageUrl, asset);
            return asset;
          }
        }
      }
    } catch (e) {
      debugPrint('[DiscordRPC] fetchExternalAsset failed for $imageUrl: $e');
    }
    return null;
  }

  /// Pushes updated playback info to Discord presence.
  Future<void> updateSong({
    required SongsTableData song,
    required Duration position,
    required Duration duration,
    double playbackSpeed = 1.0,
    bool isPlaying = true,
  }) async {
    if (_disposed || !_enabled || _token.isEmpty || _isNetworkBlocked) return;

    final epoch = ++_presenceEpoch;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    String largeImage = fallbackArtUrl;
    final artUrl = song.remoteArtworkUrl ?? song.artworkUri;
    if (artUrl != null && artUrl.isNotEmpty && isSafeRemoteArtworkUrl(artUrl)) {
      final proxied = await fetchExternalAsset(artUrl);
      if (_disposed || epoch != _presenceEpoch || _isNetworkBlocked) return;
      largeImage = proxied ?? artUrl;
    }

    final presencePayload = DiscordRpcProtocol.buildListeningPresencePayload(
      song: song,
      position: position,
      duration: duration,
      nowMs: nowMs,
      applicationId: _applicationId,
      largeImage: largeImage,
      fallbackArtUrl: fallbackArtUrl,
      githubRepoUrl: githubRepoUrl,
      playbackSpeed: playbackSpeed,
      isPlaying: isPlaying,
    );

    if (_disposed ||
        epoch != _presenceEpoch ||
        !_enabled ||
        _isNetworkBlocked) {
      return;
    }

    _lastPresencePayload = presencePayload;

    if (!_isConnected) {
      connect();
      return;
    }

    if (_sessionReady) {
      _send(DiscordOpcode.presenceUpdate, presencePayload);
    }
  }

  /// Clears user activity from Discord presence.
  Future<void> clearPresence() async {
    ++_presenceEpoch;
    final clearPayload = DiscordRpcProtocol.buildClearPresencePayload();
    _lastPresencePayload = clearPayload;
    if (_isConnected && _sessionReady) {
      _send(DiscordOpcode.presenceUpdate, clearPayload);
    }
  }

  /// Formats the audio quality line from track metadata.
  static String? formatAudioQuality(SongsTableData? song) =>
      DiscordRpcProtocol.formatAudioQuality(song);

  /// Returns YouTube Music watch URL or search URL for the song.
  static String getWatchUrl(SongsTableData song) =>
      DiscordRpcProtocol.getWatchUrl(song);

  /// Attaches presence listener to [PlayerCubit].
  void bindToPlayerCubit(PlayerCubit playerCubit) {
    _playerSub?.cancel();
    _playerSub = playerCubit.stream.listen((state) {
      if (!_enabled || _token.isEmpty) return;
      _handlePlayerState(state);
    });

    if (_enabled && _token.isNotEmpty) {
      _handlePlayerState(playerCubit.state);
    }
  }

  void _handlePlayerState(PlayerState state) {
    final song = state.currentSong;
    final isPlaying = state.isPlaying;
    final speed = state.playbackSpeed;
    final position = state.position;
    final duration = state.duration;

    // Privacy/Pure/offline gate: never broadcast Quran recitation or offline/Pure playback.
    if (!isPlaying ||
        song == null ||
        state.isQuranModeEnabled ||
        _isNetworkBlocked) {
      if (_lastIsPlaying == true) {
        unawaited(clearPresence());
      }
      _lastSong = song;
      _lastIsPlaying = false;
      return;
    }

    final trackChanged =
        _lastSong?.id != song.id || _lastSong?.path != song.path;
    final playStateChanged = _lastIsPlaying != isPlaying;
    final speedChanged = _lastSpeed != speed;

    bool seeked = false;
    if (_lastTimestamp != null && _lastPosition != null && !trackChanged) {
      final elapsedMs =
          DateTime.now().difference(_lastTimestamp!).inMilliseconds;
      final expectedPosMs =
          _lastPosition!.inMilliseconds + (elapsedMs * speed).round();
      if ((position.inMilliseconds - expectedPosMs).abs() > 3000) {
        seeked = true;
      }
    }

    if (trackChanged ||
        playStateChanged ||
        speedChanged ||
        seeked ||
        _lastPresencePayload == null) {
      _lastSong = song;
      _lastIsPlaying = isPlaying;
      _lastSpeed = speed;
      _lastTimestamp = DateTime.now();
      _lastPosition = position;

      unawaited(updateSong(
        song: song,
        position: position,
        duration: duration,
        playbackSpeed: speed,
        isPlaying: isPlaying,
      ));
    }
  }

  void dispose() {
    _disposed = true;
    ++_presenceEpoch;
    _playerSub?.cancel();
    _playerSub = null;
    disconnect();
    if (!identical(this, instance)) {
      statusMessage.dispose();
    }
    if (_ownsClient && !identical(this, instance)) {
      _httpClient.close();
    }
  }
}
