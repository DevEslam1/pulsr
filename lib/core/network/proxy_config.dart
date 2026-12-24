// lib/core/network/proxy_config.dart

enum AppProxyType {
  http,
  socks5;

  String get displayName {
    switch (this) {
      case AppProxyType.http:
        return 'HTTP / HTTPS';
      case AppProxyType.socks5:
        return 'SOCKS5';
    }
  }
}

/// NOTE: SOCKS5 proxy requires native OkHttp (`YtmHttpClient`) — Dart
/// `HttpClient` (used by `YtmAccountService`/`YtmService` Dart fallback) does
/// NOT support SOCKS. When SOCKS is configured, Dart Innertube fallbacks will
/// still use DIRECT/VPN. The native Kotlin extractor (primary path) handles
/// SOCKS correctly via `Proxy.Type.SOCKS`.
class ProxyConfig {
  final bool enabled;
  final AppProxyType type;
  final String host;
  final int port;
  final String username;
  final String password;
  final String bypassHosts;

  const ProxyConfig({
    this.enabled = false,
    this.type = AppProxyType.http,
    this.host = '',
    this.port = 8080,
    this.username = '',
    this.password = '',
    this.bypassHosts = 'localhost, 127.0.0.1',
  });

  static final RegExp _unsafeHostChars = RegExp(r'[\s;\r\n]');

  bool get isValid {
    final trimmed = host.trim();
    return trimmed.isNotEmpty &&
        !_unsafeHostChars.hasMatch(trimmed) &&
        port > 0 &&
        port <= 65535;
  }

  bool get hasAuth => username.trim().isNotEmpty;

  List<String> get bypassList => bypassHosts
      .split(',')
      .map((s) => s.trim().toLowerCase())
      .where((s) => s.isNotEmpty)
      .toList();

  static String _normalizeHost(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower.startsWith('[') && lower.endsWith(']')) {
      return lower.substring(1, lower.length - 1).trim();
    }
    return lower;
  }

  static bool _isLocalhost(String host) =>
      host == 'localhost' || host == '127.0.0.1' || host == '::1';

  bool isBypassed(Uri uri) {
    final host = _normalizeHost(uri.host);
    for (final rawPattern in bypassList) {
      final pattern = _normalizeHost(rawPattern);
      if (pattern == host) return true;
      if (pattern.startsWith('*.')) {
        final domain = pattern.substring(2);
        // Require a dot boundary so *.example.com does NOT match fakeexample.com.
        if (host == domain || host.endsWith('.$domain')) return true;
      }
      if (_isLocalhost(pattern) && _isLocalhost(host)) {
        return true;
      }
    }
    return false;
  }

  /// Returns proxy string for Dart `HttpClient.findProxy`.
  ///
  /// Dart's `HttpClient` speaks HTTP proxies only — emitting a SOCKS token
  /// here would fail closed on the Dart fallback path. SOCKS5 is applied on
  /// the native OkHttp extractor (`YtmHttpClient` → `Proxy.Type.SOCKS`), so
  /// this method honestly returns DIRECT for SOCKS and the UI must say so.
  String toFindProxyString(Uri uri) {
    if (!enabled || !isValid || isBypassed(uri)) {
      return 'DIRECT';
    }
    final cleanHost = host.trim();
    // Don't double-wrap already-bracketed IPv6 like [::1].
    final formattedHost = (cleanHost.contains(':') &&
            !(cleanHost.startsWith('[') && cleanHost.endsWith(']')))
        ? '[$cleanHost]'
        : cleanHost;
    switch (type) {
      case AppProxyType.http:
        return 'PROXY $formattedHost:$port';
      case AppProxyType.socks5:
        // Dart fallback cannot speak SOCKS — native extractor owns it.
        return 'DIRECT';
    }
  }

  /// True when the Dart `HttpClient` path can apply this config.
  bool get isSupportedOnDart =>
      !enabled || !isValid || type == AppProxyType.http;

  Map<String, dynamic> toMap() {
    return {
      'enabled': enabled,
      'type': type.name,
      'host': host.trim(),
      'port': port,
      'username': username.trim(),
      'password': password,
      'bypassHosts': bypassHosts,
    };
  }

  factory ProxyConfig.fromMap(Map<String, dynamic> map) {
    final typeStr = map['type'] as String? ?? AppProxyType.http.name;
    final type = AppProxyType.values.firstWhere(
      (e) => e.name == typeStr,
      orElse: () => AppProxyType.http,
    );
    return ProxyConfig(
      enabled: map['enabled'] as bool? ?? false,
      type: type,
      host: map['host'] as String? ?? '',
      port: (map['port'] as num?)?.toInt() ?? 8080,
      username: map['username'] as String? ?? '',
      password: map['password'] as String? ?? '',
      bypassHosts: map['bypassHosts'] as String? ?? 'localhost, 127.0.0.1',
    );
  }

  ProxyConfig copyWith({
    bool? enabled,
    AppProxyType? type,
    String? host,
    int? port,
    String? username,
    String? password,
    String? bypassHosts,
  }) {
    return ProxyConfig(
      enabled: enabled ?? this.enabled,
      type: type ?? this.type,
      host: host ?? this.host,
      port: port ?? this.port,
      username: username ?? this.username,
      password: password ?? this.password,
      bypassHosts: bypassHosts ?? this.bypassHosts,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProxyConfig &&
          runtimeType == other.runtimeType &&
          enabled == other.enabled &&
          type == other.type &&
          host == other.host &&
          port == other.port &&
          username == other.username &&
          password == other.password &&
          bypassHosts == other.bypassHosts;

  @override
  int get hashCode => Object.hash(
        enabled,
        type,
        host,
        port,
        username,
        password,
        bypassHosts,
      );
}

/// An individual proxy item in a multi-proxy pool / list.
class ProxyEntry {
  final String id;
  final String host;
  final int port;
  final String username;
  final String password;
  final AppProxyType type;
  final String label;
  final int? latencyMs;
  final bool? isWorking;
  final String? lastError;
  final bool isTesting;

  const ProxyEntry({
    required this.id,
    required this.host,
    required this.port,
    this.username = '',
    this.password = '',
    this.type = AppProxyType.http,
    this.label = '',
    this.latencyMs,
    this.isWorking,
    this.lastError,
    this.isTesting = false,
  });

  bool get isValid => host.trim().isNotEmpty && port > 0 && port <= 65535;
  bool get hasAuth => username.trim().isNotEmpty;
  String get displayAddress => '$host:$port';
  String get displayTitle =>
      label.trim().isNotEmpty ? label.trim() : displayAddress;

  ProxyConfig toProxyConfig(
      {bool enabled = true, String bypassHosts = 'localhost, 127.0.0.1'}) {
    return ProxyConfig(
      enabled: enabled,
      type: type,
      host: host.trim(),
      port: port,
      username: username.trim(),
      password: password,
      bypassHosts: bypassHosts,
    );
  }

  /// Parses a single raw string line into a [ProxyEntry].
  /// Supported formats:
  /// - `host:port:user:pass`
  /// - `host:port`
  /// - `protocol://user:pass@host:port`
  /// - `user:pass@host:port`
  /// - `host,port,user,pass`
  static ProxyEntry? parse(String rawLine) {
    var line = rawLine.trim();
    if (line.isEmpty || line.startsWith('#') || line.startsWith('//')) {
      return null;
    }

    AppProxyType detectedType = AppProxyType.http;

    // Handle URI scheme prefix like http:// or socks5://
    if (line.contains('://')) {
      final uri = Uri.tryParse(line);
      if (uri != null && uri.host.isNotEmpty) {
        if (uri.scheme.toLowerCase().contains('socks')) {
          detectedType = AppProxyType.socks5;
        }
        final userInfo = uri.userInfo;
        String user = '';
        String pass = '';
        if (userInfo.isNotEmpty) {
          final userParts = userInfo.split(':');
          try {
            user = Uri.decodeComponent(userParts[0]);
          } on ArgumentError {
            user = userParts[0];
          }
          if (userParts.length > 1) {
            final rawPass = userParts.sublist(1).join(':');
            try {
              pass = Uri.decodeComponent(rawPass);
            } on ArgumentError {
              pass = rawPass;
            }
          }
        }
        final defaultPort = detectedType == AppProxyType.socks5 ? 1080 : 8080;
        final port = uri.port > 0 ? uri.port : defaultPort;
        return ProxyEntry(
          id: '${uri.host}:$port:${DateTime.now().microsecondsSinceEpoch}',
          host: uri.host,
          port: port,
          username: user,
          password: pass,
          type: detectedType,
        );
      }
      // If Uri.tryParse failed, strip scheme
      if (line.toLowerCase().startsWith('socks5://') ||
          line.toLowerCase().startsWith('socks://')) {
        detectedType = AppProxyType.socks5;
      }
      line = line.replaceFirst(RegExp(r'^[a-zA-Z0-9]+:\/\/'), '');
    }

    final defaultPort = detectedType == AppProxyType.socks5 ? 1080 : 8080;

    // Handle user:pass@host:port format (host may be bracketed IPv6 [::1]).
    if (line.contains('@')) {
      final lastAtIndex = line.lastIndexOf('@');
      final authPart = line.substring(0, lastAtIndex);
      final serverPart = line.substring(lastAtIndex + 1);

      final authTokens = authPart.split(':');
      final user = authTokens[0].trim();
      final pass = authTokens.length > 1 ? authTokens.sublist(1).join(':') : '';

      String host;
      int port = defaultPort;
      final bracketed =
          RegExp(r'^\[(.+)\](?::(\d+))?$').firstMatch(serverPart.trim());
      if (bracketed != null) {
        host = bracketed.group(1)!.trim();
        final portStr = bracketed.group(2);
        if (portStr != null) port = int.tryParse(portStr) ?? defaultPort;
      } else {
        final serverTokens = serverPart.split(':');
        host = serverTokens[0].trim();
        port = serverTokens.length > 1
            ? int.tryParse(serverTokens[1].trim()) ?? defaultPort
            : defaultPort;
      }

      if (host.isNotEmpty) {
        return ProxyEntry(
          id: '$host:$port:${DateTime.now().microsecondsSinceEpoch}',
          host: host,
          port: port,
          username: user,
          password: pass,
          type: detectedType,
        );
      }
    }

    // Handle delimiters: bracketed IPv6 [::1]:port, then colon, comma, tab, whitespace
    List<String> parts;
    final bracketedIpv6 =
        RegExp(r'^\[(.+)\](?::(\d+))?(?::([^:]*)(?::(.*))?)?$')
            .firstMatch(line);
    if (bracketedIpv6 != null) {
      parts = [
        bracketedIpv6.group(1) ?? '',
        if (bracketedIpv6.group(2) != null) bracketedIpv6.group(2)!,
        if (bracketedIpv6.group(3) != null) bracketedIpv6.group(3)!,
        if (bracketedIpv6.group(4) != null) bracketedIpv6.group(4)!,
      ];
    } else if (line.startsWith('[')) {
      // Malformed bracketed entry — reject instead of shredding on ':'.
      return null;
    } else if (line.contains(':') &&
        !RegExp(r'^\d{0,4}(:[\da-fA-F]{0,4}){2,}').hasMatch(line)) {
      parts = line.split(':');
    } else if (RegExp(r'^\d{0,4}(:[\da-fA-F]{0,4}){2,}').hasMatch(line)) {
      // Bare IPv6 without port/brackets — treat whole line as host, default port.
      parts = [line];
    } else if (line.contains(',')) {
      parts = line.split(',');
    } else if (line.contains('\t')) {
      parts = line.split('\t');
    } else {
      parts = line.split(RegExp(r'\s+'));
    }

    parts = parts.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return null;

    final host = parts[0];
    final port = parts.length > 1
        ? (int.tryParse(parts[1]) ?? defaultPort)
        : defaultPort;
    final username = parts.length > 2 ? parts[2] : '';
    final password = parts.length > 3 ? parts.sublist(3).join(':') : '';

    if (host.isEmpty) return null;

    return ProxyEntry(
      id: '$host:$port:${DateTime.now().microsecondsSinceEpoch}',
      host: host,
      port: port,
      username: username,
      password: password,
      type: detectedType,
    );
  }

  /// Parses multiple lines of text into a list of [ProxyEntry].
  /// Guards against pathological inputs: caps text at 10MB and entries at
  /// 5000 so a huge paste cannot OOM the settings screen.
  static List<ProxyEntry> parseList(String multiLineText) {
    var text = multiLineText;
    if (text.length > 10 * 1024 * 1024) {
      text = text.substring(0, 10 * 1024 * 1024);
    }
    final lines = text.split(RegExp(r'[\r\n]+'));
    final results = <ProxyEntry>[];
    final seen = <String>{};

    for (int i = 0; i < lines.length && results.length < 5000; i++) {
      final entry = parse(lines[i]);
      if (entry != null && entry.isValid) {
        final key =
            '${entry.type.name}:${entry.host.toLowerCase()}:${entry.port}:${entry.username}';
        if (!seen.contains(key)) {
          seen.add(key);
          results.add(entry.copyWith(
              id: 'proxy_${results.length + 1}_${DateTime.now().millisecondsSinceEpoch}'));
        }
      }
    }
    return results;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'host': host.trim(),
      'port': port,
      'username': username.trim(),
      'password': password,
      'type': type.name,
      'label': label,
      'latencyMs': latencyMs,
      'isWorking': isWorking,
      'lastError': lastError,
    };
  }

  factory ProxyEntry.fromMap(Map<String, dynamic> map) {
    final typeStr = map['type'] as String? ?? AppProxyType.http.name;
    final type = AppProxyType.values.firstWhere(
      (e) => e.name == typeStr,
      orElse: () => AppProxyType.http,
    );
    return ProxyEntry(
      id: map['id'] as String? ?? '${map['host']}:${map['port']}',
      host: map['host'] as String? ?? '',
      port: (map['port'] as num?)?.toInt() ?? 8080,
      username: map['username'] as String? ?? '',
      password: map['password'] as String? ?? '',
      type: type,
      label: map['label'] as String? ?? '',
      latencyMs: (map['latencyMs'] as num?)?.toInt(),
      isWorking: map['isWorking'] as bool?,
      lastError: map['lastError'] as String?,
    );
  }

  ProxyEntry copyWith({
    String? id,
    String? host,
    int? port,
    String? username,
    String? password,
    AppProxyType? type,
    String? label,
    int? latencyMs,
    bool? isWorking,
    String? lastError,
    bool clearLastError = false,
    bool? isTesting,
  }) {
    return ProxyEntry(
      id: id ?? this.id,
      host: host ?? this.host,
      port: port ?? this.port,
      username: username ?? this.username,
      password: password ?? this.password,
      type: type ?? this.type,
      label: label ?? this.label,
      latencyMs: latencyMs ?? this.latencyMs,
      isWorking: isWorking ?? this.isWorking,
      lastError: clearLastError ? null : (lastError ?? this.lastError),
      isTesting: isTesting ?? this.isTesting,
    );
  }
}
