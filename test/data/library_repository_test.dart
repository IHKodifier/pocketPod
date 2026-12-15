import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/data/db/db.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late PocketPodDatabase database;
  late SqfliteLibraryRepository repository;

  Track makeTrack({
    required String id,
    required String title,
    String artist = 'Daft Punk',
    String album = 'Discovery',
    String? albumArtist,
    int? trackNumber,
    int? discNumber = 1,
    int durationMs = 240000,
    String? filePath,
    String? assetPath,
    String formatLabel = 'FLAC',
    int? sampleRateHz = 96000,
    int? bitDepth = 24,
    int playCount = 0,
    int dateAddedMs = 1000,
    String? folderId,
    bool isDemo = false,
  }) {
    return Track(
      id: id,
      title: title,
      artist: artist,
      album: album,
      albumArtist: albumArtist,
      trackNumber: trackNumber,
      discNumber: discNumber,
      durationMs: durationMs,
      filePath: filePath,
      assetPath: assetPath,
      formatLabel: formatLabel,
      sampleRateHz: sampleRateHz,
      bitDepth: bitDepth,
      playCount: playCount,
      dateAddedMs: dateAddedMs,
      folderId: folderId,
      isDemo: isDemo,
    );
  }

  setUp(() async {
    database = PocketPodDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    repository = SqfliteLibraryRepository(database: database);
    await repository.initialize();
  });

  tearDown(() async {
    await repository.close();
  });

  group('Tracks CRUD & Aggregations', () {
    test('upserts tracks, sorts A-Z, and preserves play count on path re-scan',
        () async {
      final t1 = makeTrack(
        id: 't1',
        title: 'Digital Love',
        trackNumber: 3,
        filePath: '/music/discovery/03.flac',
        dateAddedMs: 2000,
      );
      final t2 = makeTrack(
        id: 't2',
        title: 'Aerodynamic',
        trackNumber: 2,
        filePath: '/music/discovery/02.flac',
        dateAddedMs: 1000,
      );

      await repository.upsertTracks([t1, t2]);
      await repository.incrementPlayCount('t1');
      await repository.incrementPlayCount('t1');

      final all = await repository.getAllTracks();
      expect(all.map((t) => t.title), ['Aerodynamic', 'Digital Love']);

      // Re-scan same filePath with a different generated id and playCount=0.
      final rescanned = makeTrack(
        id: 'different_id',
        title: 'Digital Love (Remastered)',
        trackNumber: 3,
        filePath: '/music/discovery/03.flac',
        playCount: 0,
        dateAddedMs: 9999,
      );
      await repository.upsertTracks([rescanned]);

      final updated = await repository.getTrackById('t1');
      expect(updated, isNotNull);
      expect(updated!.title, 'Digital Love (Remastered)');
      expect(updated.playCount, 2);
      expect(updated.dateAddedMs, 2000);

      final history = await repository.getPlayHistory(trackId: 't1');
      expect(history, hasLength(2));
    });

    test('computes ArtistSummary, AlbumSummary, and ordered album tracks',
        () async {
      await repository.upsertTracksWithYears(
        [
          makeTrack(
            id: 'dp1',
            title: 'One More Time',
            artist: 'Daft Punk',
            album: 'Discovery',
            trackNumber: 1,
            durationMs: 320000,
            formatLabel: 'FLAC',
            sampleRateHz: 96000,
            bitDepth: 24,
          ),
          makeTrack(
            id: 'dp2',
            title: 'Digital Love',
            artist: 'Daft Punk',
            album: 'Discovery',
            trackNumber: 3,
            durationMs: 298000,
            formatLabel: 'FLAC',
            sampleRateHz: 96000,
            bitDepth: 24,
          ),
          makeTrack(
            id: 'dp3',
            title: 'Da Funk',
            artist: 'Daft Punk',
            album: 'Homework',
            trackNumber: 4,
            durationMs: 328000,
            formatLabel: 'FLAC',
            sampleRateHz: 44100,
            bitDepth: 16,
          ),
          makeTrack(
            id: 'ph1',
            title: '1901',
            artist: 'Phoenix',
            album: 'Wolfgang Amadeus Phoenix',
            trackNumber: 2,
            durationMs: 193000,
            formatLabel: 'MP3',
            sampleRateHz: 44100,
            bitDepth: null,
          ),
        ],
        yearsByTrackId: {
          'dp1': 2001,
          'dp2': 2001,
          'dp3': 1997,
          'ph1': 2009,
        },
      );

      final artists = await repository.getArtists();
      expect(artists, hasLength(2));
      expect(artists[0].name, 'Daft Punk');
      expect(artists[0].albumCount, 2);
      expect(artists[0].trackCount, 3);
      expect(artists[0].isHiRes, isTrue);
      expect(artists[0].initials, 'DP');

      expect(artists[1].name, 'Phoenix');
      expect(artists[1].albumCount, 1);
      expect(artists[1].trackCount, 1);
      expect(artists[1].isHiRes, isFalse);
      expect(artists[1].initials, 'PH');

      final dpAlbums = await repository.getAlbumsByArtist('Daft Punk');
      expect(dpAlbums.map((a) => a.name), ['Discovery', 'Homework']);
      expect(dpAlbums.first.year, 2001);
      expect(dpAlbums.first.trackCount, 2);
      expect(dpAlbums.first.totalDurationMs, 618000);
      expect(dpAlbums.first.formatLabel, 'FLAC');

      final discoveryTracks = await repository.getTracksByAlbum(
        'Discovery',
        artist: 'Daft Punk',
      );
      expect(
        discoveryTracks.map((t) => t.title),
        ['One More Time', 'Digital Love'],
      );
    });

    test('filters demo tracks and deletes demo tracks cleanly', () async {
      await repository.upsertTracks([
        makeTrack(id: 'demo1', title: 'Demo Song', isDemo: true),
        makeTrack(id: 'user1', title: 'User Song', isDemo: false),
      ]);

      expect(await repository.getAllTracks(includeDemo: true), hasLength(2));
      expect(await repository.getAllTracks(includeDemo: false), hasLength(1));

      await repository.deleteDemoTracks();
      final remaining = await repository.getAllTracks(includeDemo: true);
      expect(remaining.map((t) => t.id), ['user1']);
    });

    test('search matches tracks, artists, albums, and playlists', () async {
      await repository.upsertTracks([
        makeTrack(
          id: 't1',
          title: 'Digital Love',
          artist: 'Daft Punk',
          album: 'Discovery',
        ),
        makeTrack(
          id: 't2',
          title: '1901',
          artist: 'Phoenix',
          album: 'Wolfgang Amadeus Phoenix',
        ),
      ]);
      await repository.createPlaylist(name: 'Daft Classics');

      final result = await repository.search('daft');
      expect(result.tracks.map((t) => t.id), ['t1']);
      expect(result.artists.map((a) => a.name), ['Daft Punk']);
      expect(result.albums.map((a) => a.name), ['Discovery']);
      expect(result.playlists.map((p) => p.name), ['Daft Classics']);

      final emptyResult = await repository.search('   ');
      expect(emptyResult.isEmpty, isTrue);
    });
  });

  group('Playlists & Smart Lists', () {
    test('always provides On-The-Go and dynamic smart playlists', () async {
      await repository.upsertTracks([
        makeTrack(id: 'a', title: 'Alpha', playCount: 10, dateAddedMs: 100),
        makeTrack(id: 'b', title: 'Beta', playCount: 25, dateAddedMs: 300),
        makeTrack(id: 'c', title: 'Gamma', playCount: 0, dateAddedMs: 200),
      ]);

      final playlists = await repository.getPlaylists();
      expect(playlists.length, greaterThanOrEqualTo(3));
      expect(playlists[0].kind, PlaylistKind.onTheGo);
      expect(playlists[1].kind, PlaylistKind.smartMostPlayed);
      expect(playlists[2].kind, PlaylistKind.smartRecentlyAdded);

      final mostPlayed = await repository.getPlaylistTracks(
        PocketPodDatabase.smartMostPlayedPlaylistId,
      );
      expect(mostPlayed.map((t) => t.id), ['b', 'a']);

      final recentlyAdded = await repository.getPlaylistTracks(
        PocketPodDatabase.smartRecentlyAddedPlaylistId,
      );
      expect(recentlyAdded.map((t) => t.id), ['b', 'c', 'a']);
    });

    test('supports custom playlist CRUD, reorder, remove, and save On-The-Go',
        () async {
      await repository.upsertTracks([
        makeTrack(id: 't1', title: 'Track 1', durationMs: 100000),
        makeTrack(id: 't2', title: 'Track 2', durationMs: 200000),
        makeTrack(id: 't3', title: 'Track 3', durationMs: 300000),
      ]);

      await repository.addTracksToPlaylist(
        PocketPodDatabase.onTheGoPlaylistId,
        ['t1', 't2', 't3'],
      );

      // Reorder: move t1 (index 0) -> index 2 => [t2, t3, t1]
      await repository.reorderPlaylistTracks(
        PocketPodDatabase.onTheGoPlaylistId,
        0,
        2,
      );
      var tracks = await repository.getPlaylistTracks(
        PocketPodDatabase.onTheGoPlaylistId,
      );
      expect(tracks.map((t) => t.id), ['t2', 't3', 't1']);

      // Save On-The-Go as custom playlist
      final saved = await repository.saveOnTheGoAsPlaylist('Evening Mix');
      expect(saved.name, 'Evening Mix');
      expect(saved.kind, PlaylistKind.custom);
      expect(saved.trackCount, 3);
      expect(saved.totalDurationMs, 600000);

      // Rename, remove middle track, and verify order compaction
      await repository.renamePlaylist(saved.id, 'Night Mix');
      await repository.removeTrackFromPlaylist(saved.id, 't3');
      final reloaded = await repository.getPlaylistById(saved.id);
      expect(reloaded!.name, 'Night Mix');
      expect(reloaded.trackCount, 2);

      final savedTracks = await repository.getPlaylistTracks(saved.id);
      expect(savedTracks.map((t) => t.id), ['t2', 't1']);

      // Clear On-The-Go and delete custom playlist
      await repository.clearOnTheGo();
      expect(
        await repository.getPlaylistTracks(PocketPodDatabase.onTheGoPlaylistId),
        isEmpty,
      );

      await repository.deletePlaylist(saved.id);
      expect(await repository.getPlaylistById(saved.id), isNull);

      // On-The-Go cannot be deleted
      await repository.deletePlaylist(PocketPodDatabase.onTheGoPlaylistId);
      expect(
        await repository.getPlaylistById(PocketPodDatabase.onTheGoPlaylistId),
        isNotNull,
      );
    });
  });

  group('Watched Folders', () {
    test('CRUD, pause hides folder tracks from catalog, and removal cascades',
        () async {
      const folder = WatchedFolder(
        id: 'folder_sd',
        path: '/storage/1234-ABCD/FLAC',
        displayName: 'SD Card / FLAC',
        storageType: FolderStorageType.sdCard,
        trackCount: 0,
        isEnabled: true,
      );
      await repository.upsertWatchedFolder(folder);
      await repository.upsertTracks([
        makeTrack(id: 'f_t1', title: 'SD Song', folderId: 'folder_sd'),
        makeTrack(id: 'other_t1', title: 'Other Song', folderId: null),
      ]);
      await repository.updateFolderStats(
        'folder_sd',
        trackCount: 1,
        lastScannedMs: 5555,
      );

      final folders = await repository.getWatchedFolders();
      expect(folders, hasLength(1));
      expect(folders.first.trackCount, 1);
      expect(folders.first.lastScannedMs, 5555);

      // Pausing folder hides its tracks from active catalog queries
      await repository.setWatchedFolderEnabled('folder_sd', false);
      expect(
        (await repository.getAllTracks()).map((t) => t.id),
        ['other_t1'],
      );
      // Still visible via direct folder inspection
      expect(await repository.getTracksByFolder('folder_sd'), hasLength(1));

      // Re-enabling restores visibility
      await repository.setWatchedFolderEnabled('folder_sd', true);
      expect(await repository.getAllTracks(), hasLength(2));

      // Removing folder deletes its tracks as well
      await repository.removeWatchedFolder('folder_sd');
      expect(await repository.getWatchedFolders(), isEmpty);
      expect(
        (await repository.getAllTracks()).map((t) => t.id),
        ['other_t1'],
      );
    });
  });
}
