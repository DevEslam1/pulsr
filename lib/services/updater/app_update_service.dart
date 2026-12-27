import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../core/config/app_config.dart';
import '../../core/constants/channels.dart';
import '../../core/network/network_access_guard.dart';
import '../../core/network/remote_target_policy.dart';
import '../../core/utils/error_logger.dart';
import '../../core/utils/l10n_extensions.dart';
import 'update_dialog.dart';

/// Parsed SemVer representation.
class ParsedVersion {
  final List<int> parts;
  final bool isPreRelease;
  final List<String> preReleaseTags;

  const ParsedVersion(
    this.parts,
    this.isPreRelease, [
    this.preReleaseTags = const [],
  ]);

  static ParsedVersion parse(String raw) {
    final clean =
        raw.trim().replaceFirst(RegExp(r'^v', caseSensitive: false), '');
    // Strip +build metadata first per SemVer 2.0.0 so `1.2.3+5` parses cleanly.
    final plus = clean.indexOf('+');
    final withoutBuild = plus >= 0 ? clean.substring(0, plus) : clean;
    final dash = withoutBuild.indexOf('-');
    final base = dash >= 0 ? withoutBuild.substring(0, dash) : withoutBuild;
    final isPre = dash >= 0;
    final preTags = isPre
        ? withoutBuild
            .substring(dash + 1)
            .split('.')
            .where((t) => t.isNotEmpty)
            .toList()
        : const <String>[];
    final parts = base.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    return ParsedVersion(parts, isPre, preTags);
  }

  static bool isNewer(String latest, String current) {
    final l = parse(latest);
    final c = parse(current);
    final maxLen =
        l.parts.length > c.parts.length ? l.parts.length : c.parts.length;
    for (int i = 0; i < maxLen; i++) {
      final a = i < l.parts.length ? l.parts[i] : 0;
      final b = i < c.parts.length ? c.parts[i] : 0;
      if (a != b) return a > b;
    }
    if (l.isPreRelease != c.isPreRelease) {
      // A stable release outranks a pre-release of the same numbers (1.0.0 > 1.0.0-beta).
      return c.isPreRelease && !l.isPreRelease;
    }
    if (!l.isPreRelease) return false;
    final tagMax = l.preReleaseTags.length > c.preReleaseTags.length
        ? l.preReleaseTags.length
        : c.preReleaseTags.length;
    for (int i = 0; i < tagMax; i++) {
      if (i >= c.preReleaseTags.length) return true;
      if (i >= l.preReleaseTags.length) return false;
      final aTag = l.preReleaseTags[i];
      final bTag = c.preReleaseTags[i];
      if (aTag == bTag) continue;
      final aNum = int.tryParse(aTag);
      final bNum = int.tryParse(bTag);
      if (aNum != null && bNum != null) return aNum > bNum;
      if (aNum != null || bNum != null) return bNum != null;
      return aTag.compareTo(bTag) > 0;
    }
    return false;
  }
}

/// Information about an available app release.
class UpdateInfo {
  final String version;
  final String tagName;
  final String releaseUrl;
  final String? apkUrl;
  final String? sha256;
  final String? notes;
  final DateTime? publishedAt;

  const UpdateInfo({
    required this.version,
    required this.tagName,
    required this.releaseUrl,
    this.apkUrl,
    this.sha256,
    this.notes,
    this.publishedAt,
  });

  static String? _normalizeSha256(String? raw) {
    if (raw == null) return null;
    var cleaned = raw.trim().toLowerCase();
    if (cleaned.startsWith('sha256:')) {
      cleaned = cleaned.substring(7).trim();
    }
    return RegExp(r'^[a-f0-9]{64}$').hasMatch(cleaned) ? cleaned : null;
  }

  factory UpdateInfo.fromGitHubJson(Map<String, dynamic> json) {
    final tagName = json['tag_name'] as String? ?? '';
    final version =
        tagName.replaceFirst(RegExp(r'^v', caseSensitive: false), '');
    final releaseUrl = json['html_url'] as String? ?? '';
    final notes = json['body'] as String?;

    String? apkUrl;
    String? sha256;
    final assets = json['assets'] as List<dynamic>?;
    if (assets != null) {
      final uploadedApks = <Map<String, dynamic>>[];
      for (final asset in assets) {
        if (asset is Map<String, dynamic>) {
          final name = (asset['name'] as String? ?? '').toLowerCase();
          final state = asset['state'] as String? ?? '';
          if (name.endsWith('.apk') && state == 'uploaded') {
            uploadedApks.add(asset);
          }
        }
      }
      if (uploadedApks.isNotEmpty) {
        int rankApk(Map<String, dynamic> a) {
          final n = (a['name'] as String? ?? '').toLowerCase();
          if (n.contains('arm64-v8a') || n.contains('arm64')) return 0;
          if (n.contains('universal')) return 1;
          if (n.contains('armeabi-v7a')) return 2;
          if (n.contains('x86_64')) return 3;
          return 4;
        }

        uploadedApks.sort((a, b) => rankApk(a).compareTo(rankApk(b)));
        final best = uploadedApks.first;
        apkUrl = best['browser_download_url'] as String?;
        sha256 = _normalizeSha256(
          (best['digest'] as String?) ?? (best['sha256'] as String?),
        );
      }
    }

    if (sha256 == null && notes != null && notes.isNotEmpty) {
      final match = RegExp(
        r'sha-?256[:\s]+([a-fA-F0-9]{64})',
        caseSensitive: false,
      ).firstMatch(notes);
      if (match != null) {
        sha256 = match.group(1)?.toLowerCase();
      }
    }

    DateTime? published;
    final pubStr = json['published_at'] as String?;
    if (pubStr != null) {
      published = DateTime.tryParse(pubStr);
    }

    return UpdateInfo(
      version: version,
      tagName: tagName,
      releaseUrl: releaseUrl,
      apkUrl: apkUrl,
      sha256: sha256,
      notes: notes,
      publishedAt: published,
    );
  }
}

/// Service that queries GitHub releases, downloads APK updates with progress,
/// and launches the platform package installer.
class AppUpdateService {
  static final AppUpdateService instance = AppUpdateService._internal();

  AppUpdateService._internal({http.Client? client}) : _injectedClient = client;

  factory AppUpdateService({http.Client? client}) {
    if (client != null) {
      return AppUpdateService._internal(client: client);
    }
    return instance;
  }

  static const String defaultRepo = 'pulsr-audio/pulsr';
  static const MethodChannel _updaterChannel =
      MethodChannel(PulsrChannels.updater);
  static const Set<String> allowedApkHostSuffixes = {
    'github.com',
    'githubusercontent.com',
  };
  static const Duration requestTimeout = Duration(seconds: 15);
  static const Duration streamChunkTimeout = Duration(seconds: 30);

  final http.Client? _injectedClient;
  http.Client? _ownedClient;
  http.Client get _client =>
      _injectedClient ?? (_ownedClient ??= http.Client());

  String _repo = defaultRepo;
  bool _isChecking = false;
  bool _isDownloading = false;
  bool _cancelDownload = false;
  Future<File?>? _activeDownloadFuture;
  String? _activeDownloadKey;

  String get repo => _repo;
  bool get isChecking => _isChecking;
  bool get isDownloading => _isDownloading;

  /// Enforces HTTPS and an allowlist of official GitHub release hosts.
  static bool isAllowedApkUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !uri.hasAuthority) return false;
    if (uri.scheme.toLowerCase() != 'https') return false;
    if (uri.userInfo.isNotEmpty) return false;
    final host = uri.host.toLowerCase();
    if (host.isEmpty) return false;
    return allowedApkHostSuffixes.any(
      (suffix) => host == suffix || host.endsWith('.$suffix'),
    );
  }

  /// Sanitizes a version string before interpolating it into an APK filename.
  static String sanitizeVersionForFilename(String rawVersion) {
    final sanitized = rawVersion
        .trim()
        .replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_')
        .replaceAll(RegExp(r'\.{2,}'), '_');
    final cleaned = sanitized.replaceAll(RegExp(r'^[._-]+|[._-]+$'), '');
    return cleaned.isEmpty ? 'unknown' : cleaned;
  }

  void configureRepo(String repo) {
    if (repo.trim().isNotEmpty) {
      _repo = repo.trim();
    }
  }

  String? _lastCheckError;
  String? get lastCheckError => _lastCheckError;

  /// Checks GitHub releases API for newer app version.
  Future<UpdateInfo?> check({String? currentVersionOverride}) async {
    if (_isChecking) return null;
    _lastCheckError = null;
    if (await NetworkAccessGuard.isBlocked(category: 'Updater')) {
      _lastCheckError = 'Update checks are disabled in offline mode.';
      return null;
    }
    _isChecking = true;

    try {
      final currentVersion = currentVersionOverride ?? AppConfig.appVersion;
      final uri =
          Uri.parse('https://api.github.com/repos/$_repo/releases/latest');
      final res = await _client.get(
        uri,
        headers: {
          'Accept': 'application/vnd.github.v3+json',
          'User-Agent': 'PulsrMusic/$currentVersion',
        },
      ).timeout(const Duration(seconds: 12));

      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final info = UpdateInfo.fromGitHubJson(json);
        if (ParsedVersion.isNewer(info.version, currentVersion)) {
          return info;
        }
      } else if (res.statusCode == 403) {
        _lastCheckError = 'GitHub API rate limit reached. Try again later.';
      } else {
        _lastCheckError = 'Update check failed (HTTP ${res.statusCode}).';
      }
    } on TimeoutException catch (e, st) {
      _lastCheckError = 'Update check timed out. Check your connection.';
      ErrorLogger.log(
        'AppUpdateService.check timed out',
        error: e,
        stackTrace: st,
        category: 'Updater',
      );
    } on SocketException catch (e, st) {
      _lastCheckError = 'Unable to reach update server. You may be offline.';
      ErrorLogger.log(
        'AppUpdateService.check offline',
        error: e,
        stackTrace: st,
        category: 'Updater',
      );
    } catch (e, st) {
      _lastCheckError = 'Could not check for updates. Try again later.';
      ErrorLogger.log(
        'AppUpdateService.check failed',
        error: e,
        stackTrace: st,
        category: 'Updater',
      );
    } finally {
      _isChecking = false;
    }
    return null;
  }

  /// Cancels any in-flight download.
  void cancelDownload() {
    _cancelDownload = true;
  }

  /// Downloads the release APK into the app cache directory, tracking progress from 0.0 to 1.0.
  Future<File?> downloadApk(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
    Directory? cacheDirectoryOverride,
    Duration? chunkTimeoutOverride,
  }) {
    final downloadKey = '${info.version}|${info.apkUrl ?? ''}';
    if (_isDownloading && _activeDownloadFuture != null) {
      if (_activeDownloadKey == downloadKey) {
        return _activeDownloadFuture!;
      }
      throw StateError(
        'Another update download (${_activeDownloadKey ?? 'active'}) is already in progress.',
      );
    }
    _activeDownloadKey = downloadKey;
    final future = _performDownloadApk(
      info,
      onProgress: onProgress,
      cacheDirectoryOverride: cacheDirectoryOverride,
      chunkTimeoutOverride: chunkTimeoutOverride,
    );
    _activeDownloadFuture = future;
    return future;
  }

  Future<File?> _performDownloadApk(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
    Directory? cacheDirectoryOverride,
    Duration? chunkTimeoutOverride,
  }) async {
    if (await NetworkAccessGuard.isBlocked(category: 'Updater')) {
      throw StateError('App updates are disabled in offline or Pure mode.');
    }
    final apkUrl = info.apkUrl?.trim();
    if (apkUrl == null || apkUrl.isEmpty) {
      throw StateError(
          'No APK download URL available for release ${info.version}');
    }
    if (!isAllowedApkUrl(apkUrl)) {
      throw ArgumentError.value(
        apkUrl,
        'apkUrl',
        'APK download URL must use HTTPS and an allowed GitHub release host.',
      );
    }
    final expectedSha256 = UpdateInfo._normalizeSha256(info.sha256);
    if (expectedSha256 == null) {
      throw ArgumentError.value(
        info.sha256,
        'sha256',
        'Release must provide a valid SHA-256 digest before downloading APK.',
      );
    }

    _isDownloading = true;
    _cancelDownload = false;
    IOSink? sink;
    File? targetFile;
    File? tempFile;
    var completedSuccessfully = false;

    try {
      final cacheDir =
          cacheDirectoryOverride ?? await getApplicationCacheDirectory();
      final updatesDir = Directory('${cacheDir.path}/updates');
      if (!await updatesDir.exists()) {
        await updatesDir.create(recursive: true);
      } else {
        // Clear old downloads
        try {
          final list = updatesDir.listSync();
          for (final f in list) {
            if (f is File) f.deleteSync();
          }
        } catch (e) {
          ErrorLogger.logSwallowed('AppUpdateService.clearUpdatesDir', e);
        }
      }

      final safeVersion = sanitizeVersionForFilename(info.version);
      targetFile = File('${updatesDir.path}/pulsr-$safeVersion.apk');
      tempFile = File('${targetFile.path}.tmp');

      var currentUri = Uri.parse(apkUrl);
      if (!await RemoteTargetPolicy.isSafeHost(currentUri.host)) {
        throw ArgumentError.value(
          apkUrl,
          'apkUrl',
          'APK download host resolved to a private or disallowed address.',
        );
      }

      http.StreamedResponse? response;
      const maxRedirects = 5;
      for (var hop = 0; hop <= maxRedirects; hop++) {
        final request = http.Request('GET', currentUri)
          ..followRedirects = false;
        final candidate = await _client.send(request).timeout(requestTimeout);
        final status = candidate.statusCode;

        if (status >= 300 &&
            status < 400 &&
            candidate.headers.containsKey('location')) {
          await candidate.stream.listen((_) {}, onError: (_) {}).cancel();
          if (hop == maxRedirects) {
            throw const HttpException('Too many redirects downloading APK');
          }
          final nextUri = currentUri.resolve(candidate.headers['location']!);
          final nextUrl = nextUri.toString();
          if (!isAllowedApkUrl(nextUrl) ||
              !await RemoteTargetPolicy.isSafeHost(nextUri.host)) {
            throw StateError(
              'Blocked APK redirect to untrusted target: ${nextUri.host}',
            );
          }
          currentUri = nextUri;
          continue;
        }

        response = candidate;
        break;
      }

      if (response == null) {
        throw const HttpException(
            'No HTTP response received while fetching APK');
      }
      if (response.statusCode != 200) {
        await response.stream.listen((_) {}, onError: (_) {}).cancel();
        throw HttpException(
            'HTTP download failed with code ${response.statusCode}');
      }

      final totalBytes = response.contentLength ?? 0;
      int receivedBytes = 0;
      sink = tempFile.openWrite();
      final chunkTimeout = chunkTimeoutOverride ?? streamChunkTimeout;

      await for (final chunk in response.stream.timeout(chunkTimeout)) {
        if (_cancelDownload) {
          return null;
        }

        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0 && onProgress != null) {
          final ratio = (receivedBytes / totalBytes).clamp(0.0, 1.0);
          onProgress(ratio);
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (_cancelDownload) {
        return null;
      }

      final digest = await sha256.bind(tempFile.openRead()).first;
      final actualSha256 = digest.toString().toLowerCase();
      if (actualSha256 != expectedSha256) {
        throw StateError(
          'APK SHA-256 checksum mismatch (expected $expectedSha256, got $actualSha256)',
        );
      }

      await tempFile.rename(targetFile.path);
      completedSuccessfully = true;
      return targetFile;
    } catch (e, st) {
      ErrorLogger.log(
        'AppUpdateService.downloadApk failed',
        error: e,
        stackTrace: st,
        category: 'Updater',
      );
      rethrow;
    } finally {
      try {
        await sink?.close();
      } catch (e) {
        ErrorLogger.logSwallowed('AppUpdateService.closeSink', e);
      }
      if (!completedSuccessfully) {
        for (final file in [tempFile, targetFile]) {
          if (file == null) continue;
          try {
            if (await file.exists()) {
              await file.delete();
            }
          } catch (e) {
            ErrorLogger.logSwallowed('AppUpdateService.deletePartialApk', e);
          }
        }
      }
      _isDownloading = false;
      _activeDownloadFuture = null;
      _activeDownloadKey = null;
    }
  }

  /// Triggers package installation via platform intent or channel.
  Future<bool> installApk(File file) async {
    if (!await file.exists()) {
      throw FileSystemException('APK file does not exist', file.path);
    }

    if (Platform.isAndroid) {
      try {
        final result = await _updaterChannel.invokeMethod<String>(
          'installApk',
          {'filePath': file.path},
        );
        return result == 'INSTALLING' || result == 'REQUESTED_PERMISSION';
      } catch (e, st) {
        ErrorLogger.log(
          'Failed to trigger Android installer via MethodChannel',
          error: e,
          stackTrace: st,
          category: 'Updater',
        );
      }
    }
    return false;
  }

  /// Checks for updates with interactive user feedback.
  Future<void> checkForUpdates(
    BuildContext context, {
    bool userInitiated = false,
  }) async {
    if (!context.mounted) return;

    if (userInitiated) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.updateChecking),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }

    final update = await check();
    if (!context.mounted) return;

    if (update != null) {
      UpdateDialog.show(context, update);
    } else if (userInitiated) {
      final error = _lastCheckError;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error ?? context.l10n.updateUpToDate('v${AppConfig.appVersion}'),
          ),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void dispose() {
    cancelDownload();
    _ownedClient?.close();
    _ownedClient = null;
  }
}
