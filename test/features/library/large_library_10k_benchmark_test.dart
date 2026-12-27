// test/features/library/large_library_10k_benchmark_test.dart
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:pulsr/data/db/app_database.dart';
import 'package:pulsr/features/library/domain/album_disc_grouping.dart';
import 'package:pulsr/features/library/presentation/library_quality_utils.dart';
import 'package:pulsr/features/library/presentation/library_tab_sort.dart';

import 'library_test_harness.dart';

List<SongsTableData> _generate10kSongs() {
  const codecs = ['FLAC', 'MP3', 'AAC', 'ALAC', 'WAV'];
  return List<SongsTableData>.generate(10000, (i) {
    final codec = codecs[i % codecs.length];
    final ext = codec.toLowerCase();
    final rev = 9999 - i;
    return testSong(
      id: i,
      title: 'Track ${rev.toString().padLeft(5, '0')}',
      artist: 'Artist ${(i * 37) % 500}',
      album: 'Album ${(i * 13) % 1000}',
      durationMs: 120000 + (i % 300) * 1000,
      path: '/storage/music/dir_${i % 50}/track_$i.$ext',
    ).copyWith(
      codec: Value(codec),
      bitDepth: Value(codec == 'FLAC' && i % 2 == 0 ? 24 : 16),
      sampleRate: Value(codec == 'FLAC' && i % 2 == 0 ? 96000 : 44100),
      bitrateKbps: Value(codec == 'MP3' ? 320 : 1411),
      fileSize: Value(5 * 1024 * 1024 + (i % 100) * 10240),
      playCount: i % 40,
      year: Value(1990 + (i % 37)),
      dateAdded: Value(1700000000 + rev),
    );
  });
}

void main() {
  late List<SongsTableData> library;

  setUpAll(() {
    library = _generate10kSongs();
  });

  test(
      'LibraryTabSort.sortSongs sorts 10k tracks deterministically under budget',
      () {
    final sw = Stopwatch()..start();
    final byTitle = LibraryTabSort.sortSongs(
      library,
      const LibraryTabSortSpec(sortBy: 'title', ascending: true),
    );
    final byDurationDesc = LibraryTabSort.sortSongs(
      library,
      const LibraryTabSortSpec(sortBy: 'duration', ascending: false),
    );
    final byYearDesc = LibraryTabSort.sortSongs(
      library,
      const LibraryTabSortSpec(sortBy: 'year', ascending: false),
    );
    sw.stop();

    expect(byTitle.length, 10000);
    expect(byTitle.first.title, 'Track 00000');
    expect(byTitle.last.title, 'Track 09999');
    expect(byDurationDesc.first.durationMs,
        greaterThanOrEqualTo(byDurationDesc.last.durationMs));
    expect(byYearDesc.first.year, greaterThanOrEqualTo(byYearDesc.last.year!));
    // Original list must remain untouched.
    expect(library.first.title, 'Track 09999');
    expect(sw.elapsedMilliseconds, lessThan(5000));
  });

  test('quality classification scans 10k tracks with exact counts', () {
    final sw = Stopwatch()..start();
    var losslessCount = 0;
    var hiResCount = 0;
    var badgeCount = 0;
    for (final song in library) {
      if (isLosslessSong(song)) losslessCount++;
      if (isHiResSong(song)) hiResCount++;
      if (songQualityBadge(song) != null) badgeCount++;
    }
    sw.stop();

    // 3 of 5 codecs are lossless: FLAC, ALAC, WAV => 6000 tracks.
    expect(losslessCount, 6000);
    // FLAC is every 5th track (2000 total); even indices are 24-bit/96kHz (1000).
    expect(hiResCount, 1000);
    // Every track has either lossless/hi-res badge or bitrateKbps > 0.
    expect(badgeCount, 10000);
    expect(sw.elapsedMilliseconds, lessThan(2000));
  });

  test('groupAlbumDiscs handles 10k tracks across 3 discs stably under budget',
      () {
    final tracks = [
      for (final song in library)
        AlbumDiscTrack<SongsTableData>(
          track: song,
          id: '${song.id}',
          title: song.title,
          discNumber: (song.id % 3) + 1,
          trackNumber: song.id ~/ 3,
        ),
    ];

    final sw = Stopwatch()..start();
    final groups = groupAlbumDiscs(tracks);
    sw.stop();

    expect(groups.isMultiDisc, isTrue);
    expect(groups.map((g) => g.discNumber), [1, 2, 3]);
    expect(groups.fold<int>(0, (sum, g) => sum + g.tracks.length), 10000);
    expect(sw.elapsedMilliseconds, lessThan(3000));
  });
}
