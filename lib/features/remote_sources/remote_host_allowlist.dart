// lib/features/remote_sources/remote_host_allowlist.dart
//
// The narrow bridge between "the user configured this library" and the SSRF
// policy used by the artwork and widget fetchers.
//
// Those fetchers must keep rejecting arbitrary private hosts (a track tag or a
// playlist can carry any URL), but a library the user added on the LAN is a
// deliberate destination: its cover art lives on `192.168.1.10` and asking for
// it is not an attack. This singleton holds exactly the hosts of configured
// sources; it is populated by RemoteSourceStore on load/add and emptied when a
// source disappears. It is *not* consulted by radio, updater or WebView paths.
import '../../core/network/remote_target_policy.dart';
import '../../domain/models/remote_source.dart';

/// Hosts of the user's configured remote libraries.
///
/// Deliberately tiny: one set of lowercase host names derived from
/// [RemoteSource] records. Fetchers pass [hosts] to
/// [RemoteTargetPolicy.classify] as `allowedHostSuffixes`, which matches on a
/// dot boundary (so `evil.example` never matches `example`).
class RemoteHostAllowlist {
  RemoteHostAllowlist();

  /// Process-wide instance used by the fetchers and the source store.
  static final RemoteHostAllowlist instance = RemoteHostAllowlist();

  final Map<String, String> _hostsBySource = <String, String>{};

  /// Every allowed host, lowercased.
  Set<String> get hosts => Set<String>.unmodifiable(_hostsBySource.values);

  /// Whether the allowlist currently carries any host.
  bool get isEmpty => _hostsBySource.isEmpty;

  /// Allows [source]'s host under its source id.
  ///
  /// A blank host is ignored; a source whose host changes replaces the old
  /// entry because the map is keyed by source id.
  void allowSource(RemoteSource source) {
    final host = source.host.trim().toLowerCase();
    if (host.isEmpty) return;
    _hostsBySource[source.id] = host;
  }

  /// Allows [host] without tying it to a source (manual user action).
  ///
  /// Returns whether the host was syntactically usable.
  bool allowHost(String host) {
    final normalized = host.trim().toLowerCase();
    if (normalized.isEmpty) return false;
    final bare = (normalized.startsWith('[') && normalized.endsWith(']'))
        ? normalized.substring(1, normalized.length - 1).trim()
        : normalized;
    if (bare.isEmpty) return false;
    if (bare == 'localhost' || bare.endsWith('.localhost')) return false;

    if (bare.contains(':')) {
      final zoneIdx = bare.indexOf('%');
      final ipv6 = zoneIdx == -1 ? bare : bare.substring(0, zoneIdx);
      final List<int> bytes;
      try {
        bytes = Uri.parseIPv6Address(ipv6);
      } on FormatException {
        return false;
      }
      final allZeroPrefix = bytes.sublist(0, 15).every((b) => b == 0);
      if (allZeroPrefix && (bytes[15] == 0 || bytes[15] == 1)) return false;
      if (bytes[0] == 0xfe && (bytes[1] & 0xc0) == 0x80) return false;
      _hostsBySource['host:$normalized'] = normalized;
      return true;
    }

    if (bare.startsWith('.') || bare.endsWith('.') || bare.contains('..')) {
      return false;
    }
    final labels = bare.split('.');
    if (labels.length < 2 || labels.any((l) => l.isEmpty)) return false;

    if (RemoteTargetPolicy.isIpLiteral(bare)) {
      final octets = labels.map(int.parse).toList(growable: false);
      if (octets[0] == 127) return false; // 127.0.0.0/8 loopback
      if (octets[0] == 169 && octets[1] == 254) {
        return false; // 169.254.0.0/16 link-local / metadata
      }
    }

    _hostsBySource['host:$normalized'] = normalized;
    return true;
  }

  /// Forgets the host registered for [sourceId].
  void removeSource(String sourceId) {
    _hostsBySource.remove(sourceId);
  }

  /// Drops every entry (used by [RemoteSourceStore.reload] and by tests).
  void clear() => _hostsBySource.clear();

  /// Whether [host] is one of the allowed hosts (dot-boundary match).
  bool allows(String host) =>
      RemoteTargetPolicy.hostMatchesAnySuffix(host, hosts);
}
