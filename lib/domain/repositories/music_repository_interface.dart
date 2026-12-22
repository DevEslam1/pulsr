import '../../core/errors/failures.dart';
import '../../data/db/app_database.dart';
import '../models/genre_item.dart';
import '../models/year_item.dart';
import '../models/ytm_track.dart';

abstract class IMusicRepository {
  // --- SONGS ---
  Stream<Result<List<SongsTableData>>> watchAllSongs({
    String sortBy = 'title',
    bool ascending = true,
    int? limit,
    int? offset,
    String? searchQuery,
    List<String> excludedFolders = const [],
  });

  Future<Result<List<SongsTableData>>> getAllSongs({
    String sortBy = 'title',
    bool ascending = true,
    int? limit,
    int? offset,
    List<String> excludedFolders = const [],
  });

  /// Lightweight song entry used for folder aggregation with artwork metadata.
  Future<Result<List<FolderSongEntry>>> getLocalSongEntries() async {
    final pathsResult = await getLocalSongPaths();
    return pathsResult.map(
        (paths) => paths.map((p) => FolderSongEntry(path: p, id: 0)).toList());
  }

  /// Path-only listing of local songs. Folder aggregation uses this instead of
  /// [getAllSongs] so it never materializes full song rows. The production
  /// repository overrides this with a column-projected query.
  Future<Result<List<String>>> getLocalSongPaths() async {
    final res = await getAllSongs();
    return res.map((songs) => songs
        .where((s) =>
            s.source == SongSource.local && !s.path.startsWith('ytmusic://'))
        .map((s) => s.path)
        .toList());
  }

  /// Songs directly inside [folderPath] (not recursive). The production
  /// repository overrides this with a SQL prefix filter to avoid watching the
  /// whole table.
  Stream<Result<List<SongsTableData>>> watchSongsInFolder(String folderPath) {
    final target = _normalizeDir(folderPath);
    return watchAllSongs().map((result) => result.map((songs) => songs
        .where((s) =>
            s.source == SongSource.local &&
            _normalizeDir(_parentDir(s.path)) == target)
        .toList()));
  }

  Future<Result<SongsTableData?>> getSongById(int id);
  Future<Result<SongsTableData?>> getSongByPath(String path);
  Future<Result<SongsTableData?>> getSongByUri(String uri);
  Future<Result<SongsTableData?>> getSongByRemoteId(String remoteId);
  Future<Result<SongsTableData?>> findMatchingLocalSong(
      {String? remoteId, String? title, String? artist});
  Future<Result<List<SongsTableData>>> getSongsByIds(List<int> ids);

  /// Permanently removes the given song rows and, for local files, deletes the
  /// backing file from disk. Never touches `ytmusic://` sentinel rows.
  /// NOTE: playlist_entries/play_history/queue_items cascade at the FK level,
  /// so callers must confirm with the user first or offer mark-missing.
  /// Use [deleteSongsWithReport] when the UI needs the affected playlist ids.
  Future<Result<void>> deleteSongs(List<int> ids);

  /// Same as [deleteSongs] but returns the ids of playlists that lost at
  /// least one member, so the UI can offer undo / show what changed.
  Future<Result<List<int>>> deleteSongsWithReport(List<int> ids);
  Future<Result<int>> hardDeleteMissingSongs();

  /// Folds a downloaded YouTube row (negative [oldId]) into the positive-id
  /// row the scanner created for [newPath]: merges play stats and re-points
  /// playlist/queue/history children, then deletes the YouTube row. Returns
  /// the surviving positive id, or null when no scanned row could be matched.
  Future<Result<int?>> reconcileDownloadedSong({
    required int oldId,
    required String newPath,
    String? contentUri,
    SongsTableData? fallbackSong,
  });

  Stream<Result<List<SongsTableData>>> watchFavorites();
  Future<Result<List<SongsTableData>>> getFavorites();
  Future<Result<int>> importOnlineTracksAsFavorites(List<YtmTrack> tracks);

  /// Every downloaded row in the database (not limited to the paginated
  /// library window). Callers apply the shared download classifier on top.
  Stream<Result<List<SongsTableData>>> watchDownloadedSongs({
    List<String> excludedFolders = const [],
  });

  /// Returns a `songs.id` that is guaranteed to exist, so FK-constrained
  /// children (playlists, queue) can reference [song].
  ///
  /// An in-memory YouTube result has no row yet, and a stale local object may
  /// point at an id a rescan has since replaced. Existing rows are matched by
  /// id, then remote id, then path; a YouTube track with no row is persisted
  /// (without marking it favorite). Fails when no row can be established.
  Future<Result<int>> ensureSongPersisted(SongsTableData song);

  Stream<Result<List<SongsTableData>>> watchRecentlyPlayed({
    int limit = 20,
    List<String> excludedFolders = const [],
  });
  Future<Result<List<SongsTableData>>> getRecentlyPlayed({
    int limit = 20,
    List<String> excludedFolders = const [],
  });
  Future<Result<void>> clearRecentlyPlayed();

  Stream<Result<List<SongsTableData>>> watchRecentlyAdded({
    int? limit,
    List<String> excludedFolders = const [],
  });
  Future<Result<List<SongsTableData>>> getRecentlyAdded({
    int? limit = 20,
    List<String> excludedFolders = const [],
  });
  Stream<Result<List<SongsTableData>>> watchTopPlayed({
    int limit = 30,
    List<String> excludedFolders = const [],
  });

  Future<Result<bool>> toggleFavorite(int songId);
  Future<Result<void>> recordPlayHistory(int songId, {bool completed = false});
  Future<Result<void>> updateLastPosition(int songId, int positionMs);

  // --- ALBUMS ---
  Stream<Result<List<AlbumsTableData>>> watchAlbums();
  Stream<Result<List<SongsTableData>>> watchAlbumSongs(int albumId);
  Future<Result<List<AlbumsTableData>>> getAlbums();
  Future<Result<AlbumsTableData?>> getAlbumById(int albumId) async {
    final res = await getAlbums();
    return res.map((list) => list.where((a) => a.id == albumId).firstOrNull);
  }

  Future<Result<List<SongsTableData>>> getAlbumSongs(int albumId);
  Future<Result<void>> updateAlbumArtwork(int albumId, String artworkUrl);

  // --- ARTISTS ---
  Stream<Result<List<ArtistsTableData>>> watchArtists();
  Stream<Result<List<SongsTableData>>> watchArtistSongs(int artistId);
  Future<Result<List<ArtistsTableData>>> getArtists();
  Future<Result<ArtistsTableData?>> getArtistById(int artistId) async {
    final res = await getArtists();
    return res.map((list) => list.where((a) => a.id == artistId).firstOrNull);
  }

  Future<Result<List<SongsTableData>>> getArtistSongs(int artistId);
  Stream<Result<List<AlbumsTableData>>> watchArtistAlbums(int artistId);

  // --- PLAYLISTS ---
  Stream<Result<List<PlaylistsTableData>>> watchPlaylists();
  Future<Result<PlaylistsTableData?>> getPlaylistById(int playlistId) async {
    final res = await getPlaylists();
    return res.map((list) => list.where((p) => p.id == playlistId).firstOrNull);
  }

  Future<Result<int>> createPlaylist(String name,
      {bool isSmart = false, String? smartCriteria});
  Future<Result<void>> renamePlaylist(int playlistId, String newName);
  Future<Result<void>> updateSmartPlaylist(
      int playlistId, String name, String smartCriteria);
  Future<Result<void>> deletePlaylist(int playlistId);
  Future<Result<List<PlaylistsTableData>>> getPlaylists();
  Stream<Result<List<SongsTableData>>> watchPlaylistSongs(int playlistId);
  Future<Result<List<SongsTableData>>> getPlaylistSongs(int playlistId);
  Future<Result<void>> addSongToPlaylist(int playlistId, int songId);
  Future<Result<void>> addSongsToPlaylist(int playlistId, List<int> songIds);
  Future<Result<void>> removeSongFromPlaylist(int playlistId, int songId);
  Future<Result<void>> reorderPlaylistSongs(
      int playlistId, List<int> orderedSongIds);

  // --- ONLINE LIBRARY CACHE ---
  /// Cached tracks for an online playlist, ordered by the user's saved order.
  Stream<Result<List<YtmTrack>>> watchOnlinePlaylistTracks(String playlistId);
  Future<Result<List<YtmTrack>>> getOnlinePlaylistTracks(String playlistId);
  Future<Result<OnlinePlaylistsTableData?>> getOnlinePlaylist(
      String playlistId);
  Future<Result<List<OnlinePlaylistsTableData>>> getOnlinePlaylists();

  /// Upserts playlist metadata and its full track snapshot.
  ///
  /// When the playlist already has a custom order, the merge keeps that order
  /// for tracks still present remotely and appends new tracks at the end.
  /// [fullSnapshot] is false when seeding a preview so the row is not marked
  /// as freshly cached.
  Future<Result<void>> cacheOnlinePlaylist({
    required String playlistId,
    required String kind,
    required String title,
    String author = '',
    String? artworkUrl,
    int sortOrder = 0,
    required List<YtmTrack> tracks,
    bool fullSnapshot = true,
  });

  Future<Result<void>> reorderOnlinePlaylistTracks(
      String playlistId, List<String> orderedVideoIds);
  Future<Result<void>> renameOnlinePlaylist(String playlistId, String newTitle);
  Future<Result<void>> removeOnlinePlaylist(String playlistId);
  Future<Result<void>> clearOnlineLibraryCache({bool onlyAccount = false});
  Future<Result<int>> getTotalSongCount({List<String>? excludedFolders});

  // --- EXCLUDED FOLDERS ---
  Stream<Result<List<ExcludedFoldersTableData>>> watchExcludedFolders();
  Future<Result<List<String>>> getExcludedFolderPaths();
  Future<Result<void>> toggleFolderExclusion(String folderPath);

  // --- QUEUE PERSISTENCE ---
  Future<Result<void>> saveQueue(
      List<int> songIds, int currentIndex, int positionMs);
  Future<Result<List<QueueItemsTableData>>> getSavedQueue();

  /// Refreshes only the saved position of the current queue row, without
  /// rewriting the whole table. Called on the periodic position flush so a
  /// cold resume lands where the user left off instead of at the position from
  /// the last structural queue edit.
  Future<Result<void>> updateQueuePosition(int positionMs);

  // --- SCAN SYNC ---
  Future<Result<void>> syncScannedMusic({
    required List<SongsTableCompanion> songs,
    required List<AlbumsTableCompanion> albums,
    required List<ArtistsTableCompanion> artists,
  });

  /// Marks library rows the scan did not see as missing.
  ///
  /// [excludedFolderPrefixes] are user-hidden folders: rows inside them are
  /// intentionally absent from [scannedSongIds] and must be left untouched,
  /// otherwise hiding a folder would slowly destroy the rows behind it.
  Future<Result<int>> cleanupOrphanedSongs(
    Set<int> scannedSongIds, {
    List<String> excludedFolderPrefixes = const [],
  });

  /// Marks the given local song rows as missing (`isMissing = true`).
  ///
  /// Used when playback discovers that a file vanished from disk between
  /// scans; the rows (favourites, play counts, ratings) are preserved and a
  /// later scan that sees the file again clears the flag.
  Future<Result<void>> markSongsMissing(List<int> ids);

  /// Expands single-file CUE sheets into virtual song rows that share the
  /// backing audio file's `path`. Real file rows covered by a cue keep their
  /// row but are tagged with `cueFile` and hidden from the standard library
  /// queries. Idempotent: repeat scans upsert the same deterministic ids.
  Future<Result<int>> expandCueSheets();

  // --- TAG UPDATES ---
  Future<Result<void>> updateSongTags({
    required String path,
    required String title,
    required String artist,
    required String album,
    String? genre,
    int? year,
    int? trackNumber,
  });

  /// Persists real audio-header fields (read from the file) so the quality
  /// Updates audio quality fields in batch.
  Future<Result<void>> updateAudioQualityBatch(
      List<
              ({
                int songId,
                String path,
                int? sampleRate,
                int? bitDepth,
                int? bitrateKbps,
                String? codec,
                double? loudnessRange
              })>
          updates);

  Future<Result<void>> updateAudioQuality({
    required int songId,
    int? sampleRate,
    int? bitDepth,
    int? bitrateKbps,
    String? codec,
    double? loudnessRange,
  });

  // --- GENRES ---
  Stream<Result<List<GenreItem>>> watchGenres({
    List<String> excludedFolders = const [],
  });
  Future<Result<List<GenreItem>>> getGenres({
    List<String> excludedFolders = const [],
  });
  Stream<Result<List<SongsTableData>>> watchGenreSongs(String genre);
  Future<Result<List<SongsTableData>>> getGenreSongs(String genre);

  // --- YEARS ---
  Stream<Result<List<YearItem>>> watchYears({
    List<String> excludedFolders = const [],
  });
  Stream<Result<List<SongsTableData>>> watchYearSongs(int year);
}

String _normalizeDir(String path) =>
    path.replaceAll('\\', '/').toLowerCase().trim();

String _parentDir(String path) {
  final slash = path.lastIndexOf('/');
  final backslash = path.lastIndexOf('\\');
  final i = slash > backslash ? slash : backslash;
  return i <= 0 ? path : path.substring(0, i);
}

class FolderSongEntry {
  final String path;
  final int id;
  final int? albumId;
  final String? artworkUri;
  final String? remoteArtworkUrl;

  const FolderSongEntry({
    required this.path,
    required this.id,
    this.albumId,
    this.artworkUri,
    this.remoteArtworkUrl,
  });
}
