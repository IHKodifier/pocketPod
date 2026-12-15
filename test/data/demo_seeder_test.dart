import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/data/db/db.dart';
import 'package:pocket_pod/data/demo/demo.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late PocketPodDatabase database;
  late SqfliteLibraryRepository repository;
  late DemoLibrarySeeder seeder;

  setUp(() async {
    database = PocketPodDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    repository = SqfliteLibraryRepository(database: database);
    await repository.initialize();
    seeder = DemoLibrarySeeder(repository);
  });

  tearDown(() async {
    await repository.close();
  });

  test('seeds Stitch-faithful demo catalog, playlists, and watched folders',
      () async {
    await seeder.seedIfNeeded(demoEnabled: true);

    final tracks = await repository.getAllTracks(includeDemo: true);
    expect(tracks.length, inInclusiveRange(28, 36));
    expect(tracks.every((t) => t.isDemo), isTrue);
    expect(
      tracks.every(
        (t) =>
            t.assetPath != null &&
            DemoLibrarySeeder.bundledAudioAssets.contains(t.assetPath),
      ),
      isTrue,
    );

    final artists = await repository.getArtists();
    expect(
      artists.map((a) => a.name),
      containsAll([
        'Daft Punk',
        'Air',
        'Justice',
        'Phoenix',
        'Radiohead',
        'The Strokes',
      ]),
    );
    final daftPunk = artists.firstWhere((a) => a.name == 'Daft Punk');
    expect(daftPunk.albumCount, 3);
    expect(daftPunk.isHiRes, isTrue);

    final daftAlbums = await repository.getAlbumsByArtist('Daft Punk');
    expect(
      daftAlbums.map((a) => a.name),
      containsAll(['Discovery', 'Homework', 'Random Access Memories']),
    );

    final playlists = await repository.getPlaylists();
    expect(
      playlists.map((p) => p.name),
      containsAll([
        'On-The-Go',
        'Top 25 Most Played',
        'Recently Added',
        'Late Night Synth',
        'Roadtrip Lossless',
        'Acoustic Mornings',
      ]),
    );

    final roadtrip =
        playlists.firstWhere((p) => p.name == 'Roadtrip Lossless');
    expect(roadtrip.kind, PlaylistKind.m3u8);
    expect(roadtrip.trackCount, greaterThan(0));

    final folders = await repository.getWatchedFolders();
    expect(folders, hasLength(3));
    expect(
      folders.map((f) => f.storageType),
      containsAll([
        FolderStorageType.internal,
        FolderStorageType.sdCard,
        FolderStorageType.usb,
      ]),
    );
  });

  test('is idempotent when enabled repeatedly and preserves play counts',
      () async {
    await seeder.seedIfNeeded(demoEnabled: true);
    final initial = await repository.getTrackById('demo_track_03');
    expect(initial, isNotNull);
    final initialPlays = initial!.playCount;

    await repository.incrementPlayCount('demo_track_03');
    await seeder.seedIfNeeded(demoEnabled: true);

    final afterReseed = await repository.getTrackById('demo_track_03');
    expect(afterReseed!.playCount, initialPlays + 1);
  });

  test('cleanly removes all demo rows when toggled off without touching user data',
      () async {
    await seeder.seedIfNeeded(demoEnabled: true);

    // Add real user data alongside demo data.
    const userFolder = WatchedFolder(
      id: 'user_folder_1',
      path: '/storage/emulated/0/MyMusic',
      displayName: 'Internal / MyMusic',
      storageType: FolderStorageType.internal,
      trackCount: 1,
    );
    await repository.upsertWatchedFolder(userFolder);
    await repository.upsertTracks([
      const Track(
        id: 'user_track_1',
        title: 'My Own Track',
        artist: 'Indie Band',
        album: 'Debut',
        durationMs: 210000,
        filePath: '/storage/emulated/0/MyMusic/track.flac',
        formatLabel: 'FLAC',
        dateAddedMs: 5000,
        folderId: 'user_folder_1',
        isDemo: false,
      ),
    ]);
    final userPlaylist = await repository.createPlaylist(name: 'My Mix');
    await repository.addTrackToPlaylist(userPlaylist.id, 'user_track_1');
    await repository.addTrackToPlaylist(
      PocketPodDatabase.onTheGoPlaylistId,
      'user_track_1',
    );

    // Toggle demo mode OFF.
    await seeder.seedIfNeeded(demoEnabled: false);

    final remainingTracks = await repository.getAllTracks(includeDemo: true);
    expect(remainingTracks.map((t) => t.id), ['user_track_1']);

    final remainingFolders = await repository.getWatchedFolders();
    expect(remainingFolders.map((f) => f.id), ['user_folder_1']);

    final remainingPlaylists = await repository.getPlaylists();
    expect(
      remainingPlaylists.map((p) => p.name),
      containsAll([
        'On-The-Go',
        'Top 25 Most Played',
        'Recently Added',
        'My Mix',
      ]),
    );
    expect(
      remainingPlaylists.map((p) => p.name),
      isNot(contains('Late Night Synth')),
    );
    expect(
      remainingPlaylists.map((p) => p.name),
      isNot(contains('Roadtrip Lossless')),
    );

    // User track in On-The-Go survived while demo tracks were cascaded out.
    final onTheGoTracks = await repository.getPlaylistTracks(
      PocketPodDatabase.onTheGoPlaylistId,
    );
    expect(onTheGoTracks.map((t) => t.id), ['user_track_1']);
  });

  test('rapid OFF -> ON toggling with concurrent reads is atomic and emits one change per seed',
      () async {
    await seeder.seedIfNeeded(demoEnabled: true);

    var changeEvents = 0;
    final sub = repository.watchLibraryChanges().listen((_) {
      changeEvents++;
    });
    addTearDown(sub.cancel);

    await seeder.seedIfNeeded(demoEnabled: false);
    expect(await repository.getAllTracks(includeDemo: true), isEmpty);
    expect(await repository.getWatchedFolders(), isEmpty);

    changeEvents = 0;
    // Trigger re-seed alongside concurrent UI-style provider reads.
    await Future.wait<void>([
      seeder.seedIfNeeded(demoEnabled: true),
      repository.getWatchedFolders(),
      repository.getArtists(),
      repository.getPlaylists(),
      repository.getAllTracks(includeDemo: true),
    ]);

    // Single atomic seed transaction emits exactly one change notification.
    await Future<void>.delayed(Duration.zero);
    expect(changeEvents, 1);

    final tracks = await repository.getAllTracks(includeDemo: true);
    final folders = await repository.getWatchedFolders();
    final playlists = await repository.getPlaylists();
    expect(tracks, hasLength(34));
    expect(folders, hasLength(3));
    expect(
      playlists.map((p) => p.name),
      containsAll(['Late Night Synth', 'Roadtrip Lossless', 'Acoustic Mornings']),
    );
  });
}
