import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/data/db/db.dart';
import 'package:pocket_pod/data/scanner/scanner.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  const parser = M3u8Parser();

  group('M3u8Parser', () {
    test('parses #EXTM3U, #PLAYLIST, #EXTINF, comments, relative & absolute paths',
        () {
      const sample = '\uFEFF#EXTM3U\r\n'
          '#PLAYLIST:Roadtrip Lossless\r\n'
          '# User comment line\r\n'
          '\r\n'
          '#EXTINF:298,Daft Punk - Digital Love\r\n'
          '../Discovery/03 - Digital Love.flac\r\n'
          '#EXTINF:224.6,Daft Punk - Harder, Better, Faster, Stronger\r\n'
          '/storage/emulated/0/Music/HBFS.flac\r\n'
          '#EXTINF:-1,Stream Radio\r\n'
          'https://example.com/live.m3u8\r\n'
          'file:///storage/emulated/0/Music/One%20More%20Time.flac\r\n';

      final parsed = parser.parse(
        sample,
        baseDirectory: '/storage/emulated/0/Music/Playlists',
      );

      expect(parsed.playlistName, 'Roadtrip Lossless');
      expect(parsed.entries, hasLength(4));

      expect(
        parsed.entries[0].resolvedPath,
        '/storage/emulated/0/Music/Discovery/03 - Digital Love.flac',
      );
      expect(parsed.entries[0].durationSeconds, 298);
      expect(parsed.entries[0].title, 'Daft Punk - Digital Love');
      expect(parsed.entries[0].isRemote, isFalse);

      expect(
        parsed.entries[1].resolvedPath,
        '/storage/emulated/0/Music/HBFS.flac',
      );
      expect(parsed.entries[1].durationSeconds, 225);

      expect(parsed.entries[2].isRemote, isTrue);
      expect(parsed.entries[2].durationSeconds, isNull);

      expect(
        parsed.entries[3].resolvedPath,
        '/storage/emulated/0/Music/One More Time.flac',
      );

      expect(parsed.localPaths, hasLength(3));
    });

    test('exports tracks to valid #EXTM3U UTF-8 text and round-trips cleanly',
        () {
      const tracks = [
        Track(
          id: '1',
          title: 'Digital Love',
          artist: 'Daft Punk',
          album: 'Discovery',
          durationMs: 298000,
          filePath: '/music/Discovery/03 Digital Love.flac',
          formatLabel: 'FLAC',
          dateAddedMs: 1000,
        ),
        Track(
          id: '2',
          title: '1901',
          artist: 'Phoenix',
          album: 'Wolfgang Amadeus Phoenix',
          durationMs: 193000,
          filePath: '/music/Phoenix/02 1901.mp3',
          formatLabel: 'MP3',
          dateAddedMs: 2000,
        ),
      ];

      final exported = parser.export(
        tracks,
        playlistName: 'Night Drive',
        relativeToDirectory: '/music/Playlists',
      );

      expect(exported, startsWith('#EXTM3U\n#PLAYLIST:Night Drive\n'));
      expect(exported, contains('#EXTINF:298,Daft Punk - Digital Love'));
      expect(exported, contains('../Discovery/03 Digital Love.flac'));

      final reparsed = parser.parse(
        exported,
        baseDirectory: '/music/Playlists',
      );
      expect(reparsed.playlistName, 'Night Drive');
      expect(reparsed.entries, hasLength(2));
      expect(
        reparsed.entries[0].resolvedPath,
        '/music/Discovery/03 Digital Love.flac',
      );
      expect(reparsed.entries[1].resolvedPath, '/music/Phoenix/02 1901.mp3');
    });
  });

  group('LocalLibraryScanner helpers & filesystem scan', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    test('classifies internal, SD card, and USB OTG storage paths', () {
      expect(
        LocalLibraryScanner.classifyStorageType('/storage/emulated/0/Music'),
        FolderStorageType.internal,
      );
      expect(
        LocalLibraryScanner.classifyStorageType('/storage/9C33-6BBD/Lossless'),
        FolderStorageType.sdCard,
      );
      expect(
        LocalLibraryScanner.classifyStorageType('/mnt/media_rw/usb-otg/Sync'),
        FolderStorageType.usb,
      );
    });

    test('resolves Android SAF tree URIs cleanly', () {
      final internalUri = Uri.parse(
        'content://com.android.externalstorage.documents/tree/primary%3AMusic%2FFLAC',
      );
      expect(
        LocalLibraryScanner.resolveDirectoryUri(internalUri),
        '/storage/emulated/0/Music/FLAC',
      );

      final sdUri = Uri.parse(
        'content://com.android.externalstorage.documents/tree/9C33-6BBD%3ALossless',
      );
      expect(
        LocalLibraryScanner.resolveDirectoryUri(sdUri),
        '/storage/9C33-6BBD/Lossless',
      );
    });

    test('scans local audio directory and auto-imports .m3u8 playlist',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('pocketpod_scan_');
      final artCacheDir =
          await Directory.systemTemp.createTemp('pocketpod_art_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
        if (await artCacheDir.exists()) {
          await artCacheDir.delete(recursive: true);
        }
      });

      final albumDir = Directory(p.join(tempDir.path, 'Discovery'));
      await albumDir.create(recursive: true);

      // Copy two real bundled demo WAV clips into the temp directory.
      final demo1 = File(p.join('assets', 'demo_audio', 'track_01.wav'));
      final demo2 = File(p.join('assets', 'demo_audio', 'track_02.wav'));
      final dest1 = File(p.join(albumDir.path, '01 - One More Time.wav'));
      final dest2 = File(p.join(albumDir.path, '02 - Aerodynamic.wav'));
      await demo1.copy(dest1.path);
      await demo2.copy(dest2.path);

      // Write an .m3u8 playlist referencing those local files via relative paths.
      final playlistFile = File(p.join(tempDir.path, 'Favorites.m3u8'));
      await playlistFile.writeAsString(
        '#EXTM3U\n'
        '#PLAYLIST:My Favorites\n'
        '#EXTINF:5,One More Time\n'
        'Discovery/01 - One More Time.wav\n'
        '#EXTINF:5,Aerodynamic\n'
        'Discovery/02 - Aerodynamic.wav\n',
      );

      final db = PocketPodDatabase(
        databaseFactory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      final repo = SqfliteLibraryRepository(database: db);
      await repo.initialize();
      addTearDown(repo.close);

      final scanner = LocalLibraryScanner(
        repository: repo,
        artworkCacheDirectory: artCacheDir,
        pickDirectoryOverride: () async => tempDir.path,
        hasPermissionOverride: () async => true,
        requestPermissionOverride: () async => true,
      );
      addTearDown(scanner.dispose);

      final folder = await scanner.pickAndAddFolder();
      expect(folder, isNotNull);

      final result = await scanner.scanFolder(folder!);
      expect(result.foldersScanned, 1);
      expect(result.tracksFound, 2);
      expect(result.playlistsImported, 1);

      final tracks = await repo.getAllTracks(includeDemo: false);
      expect(tracks, hasLength(2));
      expect(
        tracks.map((t) => t.title),
        containsAll(['One More Time', 'Aerodynamic']),
      );
      expect(tracks.every((t) => t.formatLabel == 'WAV'), isTrue);

      final playlists = await repo.getPlaylists();
      final imported = playlists.firstWhere(
        (pl) => pl.kind == PlaylistKind.m3u8 && pl.name == 'My Favorites',
      );
      expect(imported.trackCount, 2);
      final importedTracks = await repo.getPlaylistTracks(imported.id);
      expect(
        importedTracks.map((t) => t.title),
        ['One More Time', 'Aerodynamic'],
      );
    });
  });
}
