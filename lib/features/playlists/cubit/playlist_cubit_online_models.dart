part of 'playlist_cubit.dart';


enum YtmFetchStatus { idle, loading, error, done }

/// A single fetched online (YouTube Music) playlist held in memory.
class OnlinePlaylistEntry {
  final String id; // playlist URL or 'liked'
  final String title;
  final String uploader;
  final List<YtmTrack> tracks;

  const OnlinePlaylistEntry({
    required this.id,
    required this.title,
    required this.uploader,
    required this.tracks,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'uploader': uploader,
        'tracks': tracks.map((t) => t.toJson()).toList(),
      };

  factory OnlinePlaylistEntry.fromJson(Map<String, dynamic> json) =>
      OnlinePlaylistEntry(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? 'YouTube Playlist',
        uploader: json['uploader'] as String? ?? '',
        tracks: (json['tracks'] as List<dynamic>? ?? [])
            .map((t) => YtmTrack.fromJson(t as Map<String, dynamic>))
            .toList(),
      );
}

/// One playlist queued for the background full-metadata cache.
class _OnlineCacheJob {
  final String playlistId;
  final String kind;
  final String title;
  final String author;
  final String? artworkUrl;
  final int sortOrder;

  const _OnlineCacheJob({
    required this.playlistId,
    required this.kind,
    required this.title,
    this.author = '',
    this.artworkUrl,
    this.sortOrder = 0,
  });

  _OnlineCacheJob copyWithPlaylistId(String id) => _OnlineCacheJob(
        playlistId: id,
        kind: kind,
        title: title,
        author: author,
        artworkUrl: artworkUrl,
        sortOrder: sortOrder,
      );
}

/// Reactive state for the online-playlists section, exposed as a
/// [ValueNotifier] so the UI can subscribe without touching the freezed state.
class YtmOnlineState {
  final YtmFetchStatus likedStatus;
  final String? likedError;
  final List<YtmTrack> likedTracks;

  final YtmFetchStatus accountStatus;
  final String? accountError;
  final List<YtmAccountPlaylist> accountPlaylists;

  final YtmFetchStatus customStatus;
  final String? customError;
  final List<OnlinePlaylistEntry> customPlaylists;

  final bool isAutoFetching;

  /// Background full-metadata cache progress for the online library.
  final bool isCachingLibrary;
  final int cacheCompleted;
  final int cacheTotal;
  final String? cacheError;

  const YtmOnlineState({
    this.likedStatus = YtmFetchStatus.idle,
    this.likedError,
    this.likedTracks = const [],
    this.accountStatus = YtmFetchStatus.idle,
    this.accountError,
    this.accountPlaylists = const [],
    this.customStatus = YtmFetchStatus.idle,
    this.customError,
    this.customPlaylists = const [],
    this.isAutoFetching = false,
    this.isCachingLibrary = false,
    this.cacheCompleted = 0,
    this.cacheTotal = 0,
    this.cacheError,
  });

  YtmOnlineState copyWith({
    YtmFetchStatus? likedStatus,
    String? likedError,
    List<YtmTrack>? likedTracks,
    YtmFetchStatus? accountStatus,
    String? accountError,
    List<YtmAccountPlaylist>? accountPlaylists,
    YtmFetchStatus? customStatus,
    String? customError,
    List<OnlinePlaylistEntry>? customPlaylists,
    bool? isAutoFetching,
    bool? isCachingLibrary,
    int? cacheCompleted,
    int? cacheTotal,
    String? cacheError,
    bool clearLikedError = false,
    bool clearAccountError = false,
    bool clearCustomError = false,
    bool clearCacheError = false,
  }) {
    return YtmOnlineState(
      likedStatus: likedStatus ?? this.likedStatus,
      likedError: clearLikedError ? null : (likedError ?? this.likedError),
      likedTracks: likedTracks ?? this.likedTracks,
      accountStatus: accountStatus ?? this.accountStatus,
      accountError:
          clearAccountError ? null : (accountError ?? this.accountError),
      accountPlaylists: accountPlaylists ?? this.accountPlaylists,
      customStatus: customStatus ?? this.customStatus,
      customError: clearCustomError ? null : (customError ?? this.customError),
      customPlaylists: customPlaylists ?? this.customPlaylists,
      isAutoFetching: isAutoFetching ?? this.isAutoFetching,
      isCachingLibrary: isCachingLibrary ?? this.isCachingLibrary,
      cacheCompleted: cacheCompleted ?? this.cacheCompleted,
      cacheTotal: cacheTotal ?? this.cacheTotal,
      cacheError: clearCacheError ? null : (cacheError ?? this.cacheError),
    );
  }
}
