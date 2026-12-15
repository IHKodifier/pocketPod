import 'dart:io';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/data/db/db.dart';
import 'package:pocket_pod/data/scanner/scanner.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Builds a minimal valid 16-bit mono PCM WAV buffer as a fallback if the demo
/// asset path is unavailable from the test working directory.
Uint8List _buildMinimalWavBytes() {
  const dataSize = 1000;
  final byteData = ByteData(44 + dataSize);
  // "RIFF"
  byteData.setUint8(0, 0x52);
  byteData.setUint8(1, 0x49);
  byteData.setUint8(2, 0x46);
  byteData.setUint8(3, 0x46);
  byteData.setUint32(4, 36 + dataSize, Endian.little);
  // "WAVE"
  byteData.setUint8(8, 0x57);
  byteData.setUint8(9, 0x41);
  byteData.setUint8(10, 0x56);
  byteData.setUint8(11, 0x45);
  // "fmt "
  byteData.setUint8(12, 0x66);
  byteData.setUint8(13, 0x6D);
  byteData.setUint8(14, 0x74);
  byteData.setUint8(15, 0x20);
  byteData.setUint32(16, 16, Endian.little); // PCM header length
  byteData.setUint16(20, 1, Endian.little); // PCM format
  byteData.setUint16(22, 1, Endian.little); // Mono
  byteData.setUint32(24, 44100, Endian.little); // Sample rate
  byteData.setUint32(28, 88200, Endian.little); // Byte rate
  byteData.setUint16(32, 2, Endian.little); // Block align
  byteData.setUint16(34, 16, Endian.little); // Bits per sample
  // "data"
  byteData.setUint8(36, 0x64);
  byteData.setUint8(37, 0x61);
  byteData.setUint8(38, 0x74);
  byteData.setUint8(39, 0x61);
  byteData.setUint32(40, dataSize, Endian.little);
  return byteData.buffer.asUint8List();
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late PocketPodDatabase database;
  late SqfliteLibraryRepository repository;
  late TagEditorService service;
  late Directory tempDir;

  setUp(() async {
    database = PocketPodDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    repository = SqfliteLibraryRepository(database: database);
    await repository.initialize();
    service = TagEditorService(repository: repository);
    tempDir = await Directory.systemTemp.createTemp('pocket_pod_tag_editor_');
  });

  tearDown(() async {
    await repository.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<File> createTempWavFile(String fileName) async {
    final target = File(p.join(tempDir.path, fileName));
    final demoAsset = File('assets/demo_audio/track_01.wav');
    if (await demoAsset.exists()) {
      await demoAsset.copy(target.path);
    } else {
      await target.writeAsBytes(_buildMinimalWavBytes(), flush: true);
    }
    return target;
  }

  group('TagEditorService', () {
    test(
      'writes RIFF/WAV tags to disk, updates SQLite & aggregations, and '
      'preserves playCount, play history, and playlist links',
      () async {
        final wavFile = await createTempWavFile('studio_master.wav');
        final originalTrack = Track(
          id: 'local_wav_1',
          title: 'Untitled Take',
          artist: 'Old Artist',
          album: 'Rough Demos',
          trackNumber: 1,
          discNumber: 1,
          durationMs: 2250,
          filePath: wavFile.path,
          mimeType: 'audio/wav',
          formatLabel: 'WAV',
          sampleRateHz: 44100,
          bitDepth: 16,
          fileSizeBytes: await wavFile.length(),
          dateAddedMs: 1700000000000,
          isDemo: false,
        );

        await repository.upsertTracks([originalTrack]);
        await repository.incrementPlayCount(originalTrack.id);
        await repository.incrementPlayCount(originalTrack.id);

        final customPlaylist = await repository.createPlaylist(
          name: 'Audiophile Picks',
        );
        await repository.addTrackToPlaylist(
          PocketPodDatabase.onTheGoPlaylistId,
          originalTrack.id,
        );
        await repository.addTrackToPlaylist(
          customPlaylist.id,
          originalTrack.id,
        );

        var changeNotified = false;
        final changeFuture = repository.watchLibraryChanges().first.then((_) {
          changeNotified = true;
        });

        final result = await service.updateTrackTags(
          originalTrack,
          const TrackTagEdit(
            title: 'Midnight Horizon',
            artist: 'Daft Punk',
            album: 'Discovery Deluxe',
            albumArtist: 'Daft Punk',
            trackNumber: 7,
            discNumber: 2,
            year: 2024,
            genre: 'Electronic',
          ),
        );

        await changeFuture.timeout(const Duration(seconds: 2));

        expect(result.wroteToFile, isTrue, reason: result.warningMessage);
        expect(result.wroteToDatabase, isTrue);
        expect(result.hasWarning, isFalse);
        expect(result.warningMessage, isNull);
        expect(changeNotified, isTrue);

        // Verify metadata was physically written to the WAV file on disk.
        final diskMetadata = readMetadata(wavFile, getImage: false);
        expect(diskMetadata.title, 'Midnight Horizon');
        expect(diskMetadata.artist, 'Daft Punk');
        expect(diskMetadata.album, 'Discovery Deluxe');
        expect(diskMetadata.trackNumber, 7);
        expect(diskMetadata.year?.year, 2024);
        expect(diskMetadata.genres, contains('Electronic'));

        // Verify a second consecutive edit replaces the existing LIST/INFO chunk cleanly.
        final secondResult = await service.updateTrackTags(
          result.updatedTrack,
          const TrackTagEdit(
            title: 'Midnight Horizon (Master)',
            artist: 'Daft Punk',
            album: 'Discovery Deluxe',
            albumArtist: 'Daft Punk',
            trackNumber: 7,
            discNumber: 2,
            year: 2024,
            genre: 'Electronic',
          ),
        );
        expect(
          secondResult.wroteToFile,
          isTrue,
          reason: secondResult.warningMessage,
        );
        final secondDiskMeta = readMetadata(wavFile, getImage: false);
        expect(secondDiskMeta.title, 'Midnight Horizon (Master)');

        // Restore expected title for subsequent DB assertions.
        await service.updateTrackTags(
          secondResult.updatedTrack,
          const TrackTagEdit(
            title: 'Midnight Horizon',
            artist: 'Daft Punk',
            album: 'Discovery Deluxe',
            albumArtist: 'Daft Punk',
            trackNumber: 7,
            discNumber: 2,
            year: 2024,
            genre: 'Electronic',
          ),
        );

        // Verify SQLite row and preserved stats/relations.
        final persisted = await repository.getTrackById(originalTrack.id);
        expect(persisted, isNotNull);
        expect(persisted!.title, 'Midnight Horizon');
        expect(persisted.artist, 'Daft Punk');
        expect(persisted.album, 'Discovery Deluxe');
        expect(persisted.albumArtist, 'Daft Punk');
        expect(persisted.trackNumber, 7);
        expect(persisted.discNumber, 2);
        expect(persisted.playCount, 2);
        expect(persisted.dateAddedMs, 1700000000000);
        expect(await repository.getTrackYear(originalTrack.id), 2024);

        final playHistory = await repository.getPlayHistory(
          trackId: originalTrack.id,
        );
        expect(playHistory, hasLength(2));

        final onTheGoTracks = await repository.getPlaylistTracks(
          PocketPodDatabase.onTheGoPlaylistId,
        );
        expect(onTheGoTracks.map((t) => t.id), [originalTrack.id]);
        expect(onTheGoTracks.first.title, 'Midnight Horizon');

        final customTracks = await repository.getPlaylistTracks(
          customPlaylist.id,
        );
        expect(customTracks.map((t) => t.id), [originalTrack.id]);
        expect(customTracks.first.artist, 'Daft Punk');

        // Verify Artists, Albums, and Search immediately reflect updated tags.
        final artists = await repository.getArtists();
        expect(artists.map((a) => a.name), ['Daft Punk']);

        final albums = await repository.getAlbums();
        expect(albums, hasLength(1));
        expect(albums.first.name, 'Discovery Deluxe');
        expect(albums.first.year, 2024);

        final search = await repository.search('Midnight Horizon');
        expect(search.tracks.map((t) => t.id), [originalTrack.id]);

        // Verify loadInitialTags hydrates persisted year & fields cleanly.
        final hydrated = await service.loadInitialTags(persisted);
        expect(hydrated.title, 'Midnight Horizon');
        expect(hydrated.artist, 'Daft Punk');
        expect(hydrated.album, 'Discovery Deluxe');
        expect(hydrated.year, 2024);
        expect(hydrated.trackNumber, 7);
        expect(hydrated.discNumber, 2);
      },
    );

    test(
      'skips disk write for demo tracks, applies default artist/album, and '
      'updates PocketPod database',
      () async {
        const demoTrack = Track(
          id: 'demo_track_1',
          title: 'Digital Love',
          artist: 'Daft Punk',
          album: 'Discovery',
          durationMs: 298000,
          assetPath: 'assets/demo_audio/track_01.wav',
          formatLabel: 'FLAC',
          sampleRateHz: 96000,
          bitDepth: 24,
          dateAddedMs: 1700000001000,
          isDemo: true,
        );
        await repository.upsertTracks([demoTrack]);

        final result = await service.updateTrackTags(
          demoTrack,
          const TrackTagEdit(
            title: '  Digital Love (Live)  ',
            artist: '   ',
            album: '',
            albumArtist: '   ',
            year: 2001,
          ),
        );

        expect(result.wroteToFile, isFalse);
        expect(result.wroteToDatabase, isTrue);
        expect(result.hasWarning, isTrue);
        expect(
          result.warningMessage,
          'Demo track — updated in PocketPod library',
        );
        expect(result.updatedTrack.title, 'Digital Love (Live)');
        expect(result.updatedTrack.artist, TagEditorService.defaultArtist);
        expect(result.updatedTrack.album, TagEditorService.defaultAlbum);
        expect(result.updatedTrack.albumArtist, isNull);
        expect(await repository.getTrackYear(demoTrack.id), 2001);
      },
    );

    test(
      'updates SQLite with warning when local file path no longer exists',
      () async {
        final missingPath = p.join(tempDir.path, 'deleted_song.mp3');
        final track = Track(
          id: 'local_missing_1',
          title: 'Vanished File',
          artist: 'Phoenix',
          album: 'Wolfgang',
          durationMs: 180000,
          filePath: missingPath,
          formatLabel: 'MP3',
          dateAddedMs: 1700000002000,
          isDemo: false,
        );
        await repository.upsertTracks([track]);

        final result = await service.updateTrackTags(
          track,
          const TrackTagEdit(
            title: 'Vanished File (Edited)',
            artist: 'Phoenix',
            album: 'Wolfgang Amadeus Phoenix',
            year: 2009,
          ),
        );

        expect(result.wroteToFile, isFalse);
        expect(result.wroteToDatabase, isTrue);
        expect(result.hasWarning, isTrue);
        expect(result.updatedTrack.title, 'Vanished File (Edited)');
        expect(result.updatedTrack.album, 'Wolfgang Amadeus Phoenix');
      },
    );

    test('rejects empty or whitespace-only title without mutating DB',
        () async {
      const track = Track(
        id: 't_validate_1',
        title: 'Original Title',
        artist: 'Air',
        album: 'Moon Safari',
        durationMs: 240000,
        formatLabel: 'FLAC',
        dateAddedMs: 1700000003000,
        isDemo: true,
      );
      await repository.upsertTracks([track]);

      await expectLater(
        () => service.updateTrackTags(
          track,
          const TrackTagEdit(
            title: '   ',
            artist: 'Air',
            album: 'Moon Safari',
          ),
        ),
        throwsArgumentError,
      );

      final unchanged = await repository.getTrackById(track.id);
      expect(unchanged?.title, 'Original Title');
    });

    test('parses optional numeric fields and years safely', () {
      expect(TagEditorService.parseOptionalPositiveInt(''), isNull);
      expect(TagEditorService.parseOptionalPositiveInt('0'), isNull);
      expect(TagEditorService.parseOptionalPositiveInt('-3'), isNull);
      expect(TagEditorService.parseOptionalPositiveInt('abc'), isNull);
      expect(TagEditorService.parseOptionalPositiveInt(' 12 '), 12);

      expect(TagEditorService.parseOptionalYear(''), isNull);
      expect(TagEditorService.parseOptionalYear('99'), isNull);
      expect(TagEditorService.parseOptionalYear('3500'), isNull);
      expect(TagEditorService.parseOptionalYear('2001'), 2001);
    });
  });
}
