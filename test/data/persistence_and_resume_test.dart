import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/data/db/db.dart';
import 'package:pocket_pod/data/demo/demo.dart';
import 'package:pocket_pod/data/settings/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Track makeTrack({
    required String id,
    required String title,
    String artist = 'Daft Punk',
    String album = 'Discovery',
    String? filePath,
    int durationMs = 240000,
    int playCount = 0,
    int dateAddedMs = 1000,
    String? folderId,
    bool isDemo = false,
    int lastPositionMs = 0,
  }) {
    return Track(
      id: id,
      title: title,
      artist: artist,
      album: album,
      durationMs: durationMs,
      filePath: filePath,
      formatLabel: 'FLAC',
      sampleRateHz: 96000,
      bitDepth: 24,
      playCount: playCount,
      dateAddedMs: dateAddedMs,
      folderId: folderId,
      isDemo: isDemo,
      lastPositionMs: lastPositionMs,
    );
  }

  group('PocketPodDatabase v1 -> v2 schema upgrade', () {
    test(
      'adds last_position_ms column on upgrade without losing existing tracks or folders',
      () async {
        final tempDir = Directory.systemTemp.createTempSync(
          'pocket_pod_v1_upgrade_',
        );
        final dbPath = p.join(tempDir.path, 'pocket_pod_v1.db');
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        // Create a legacy v1 SQLite database (no last_position_ms column).
        final v1Db = await databaseFactoryFfi.openDatabase(
          dbPath,
          options: OpenDatabaseOptions(
            version: 1,
            singleInstance: false,
            onCreate: (db, version) async {
              await db.execute('''
                CREATE TABLE watched_folders (
                  id TEXT PRIMARY KEY,
                  path TEXT NOT NULL UNIQUE,
                  display_name TEXT NOT NULL,
                  storage_type TEXT NOT NULL,
                  track_count INTEGER NOT NULL DEFAULT 0,
                  last_scanned_ms INTEGER,
                  is_enabled INTEGER NOT NULL DEFAULT 1,
                  is_demo INTEGER NOT NULL DEFAULT 0
                )
              ''');
              await db.execute('''
                CREATE TABLE tracks (
                  id TEXT PRIMARY KEY,
                  title TEXT NOT NULL,
                  artist TEXT NOT NULL,
                  album TEXT NOT NULL,
                  album_artist TEXT,
                  track_number INTEGER,
                  disc_number INTEGER,
                  year INTEGER,
                  duration_ms INTEGER NOT NULL,
                  file_path TEXT,
                  asset_path TEXT,
                  mime_type TEXT,
                  format_label TEXT NOT NULL,
                  bitrate_kbps INTEGER,
                  sample_rate_hz INTEGER,
                  bit_depth INTEGER,
                  file_size_bytes INTEGER,
                  artwork_path TEXT,
                  replay_gain_track_db REAL,
                  play_count INTEGER NOT NULL DEFAULT 0,
                  date_added_ms INTEGER NOT NULL,
                  folder_id TEXT,
                  is_demo INTEGER NOT NULL DEFAULT 0
                )
              ''');
              await db.execute('''
                CREATE TABLE playlists (
                  id TEXT PRIMARY KEY,
                  name TEXT NOT NULL,
                  kind TEXT NOT NULL,
                  source_path TEXT,
                  created_at_ms INTEGER NOT NULL,
                  updated_at_ms INTEGER NOT NULL,
                  is_demo INTEGER NOT NULL DEFAULT 0
                )
              ''');
              await db.execute('''
                CREATE TABLE playlist_tracks (
                  playlist_id TEXT NOT NULL,
                  track_id TEXT NOT NULL,
                  position INTEGER NOT NULL,
                  added_at_ms INTEGER NOT NULL,
                  PRIMARY KEY (playlist_id, position)
                )
              ''');
              await db.execute('''
                CREATE TABLE play_history (
                  id INTEGER PRIMARY KEY AUTOINCREMENT,
                  track_id TEXT NOT NULL,
                  played_at_ms INTEGER NOT NULL
                )
              ''');
            },
          ),
        );

        await v1Db.insert('watched_folders', {
          'id': 'legacy_folder_1',
          'path': '/storage/emulated/0/Music',
          'display_name': 'Internal / Music',
          'storage_type': 'internal',
          'track_count': 1,
          'last_scanned_ms': 123456,
          'is_enabled': 1,
          'is_demo': 0,
        });
        await v1Db.insert('tracks', {
          'id': 'legacy_track_1',
          'title': 'Digital Love',
          'artist': 'Daft Punk',
          'album': 'Discovery',
          'duration_ms': 298000,
          'file_path': '/storage/emulated/0/Music/digital_love.flac',
          'format_label': 'FLAC',
          'play_count': 7,
          'date_added_ms': 1000,
          'folder_id': 'legacy_folder_1',
          'is_demo': 0,
        });
        await v1Db.close();

        // Reopen with PocketPodDatabase (schemaVersion == 2).
        expect(PocketPodDatabase.schemaVersion, 2);
        final upgradedDatabase = PocketPodDatabase(
          databaseFactory: databaseFactoryFfi,
          databasePath: dbPath,
        );
        final repo = SqfliteLibraryRepository(database: upgradedDatabase);
        await repo.initialize();

        final rawDb = await upgradedDatabase.open();
        final columns = await rawDb.rawQuery('PRAGMA table_info(tracks)');
        expect(
          columns.map((c) => c['name']),
          contains('last_position_ms'),
        );

        final folders = await repo.getWatchedFolders();
        expect(folders, hasLength(1));
        expect(folders.first.id, 'legacy_folder_1');

        final track = await repo.getTrackById('legacy_track_1');
        expect(track, isNotNull);
        expect(track!.title, 'Digital Love');
        expect(track.playCount, 7);
        expect(track.lastPositionMs, 0);

        // Saving and reading track resume position works on upgraded DB.
        await repo.saveTrackPosition('legacy_track_1', 64250);
        expect(await repo.getTrackPosition('legacy_track_1'), 64250);

        await repo.close();
      },
    );
  });

  group('Per-track resume position persistence', () {
    late PocketPodDatabase database;
    late SqfliteLibraryRepository repository;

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

    test(
      'saveTrackPosition/getTrackPosition clamps negatives and skips change notifications',
      () async {
        final track = makeTrack(
          id: 'track_resume_1',
          title: 'Voyager',
          filePath: '/music/voyager.flac',
        );
        await repository.upsertTracks([track]);

        expect(await repository.getTrackPosition('track_resume_1'), 0);
        expect(await repository.getTrackPosition('missing_track'), 0);

        var changeEvents = 0;
        final sub = repository.watchLibraryChanges().listen((_) {
          changeEvents++;
        });
        addTearDown(sub.cancel);

        await repository.saveTrackPosition('track_resume_1', 91500);
        expect(await repository.getTrackPosition('track_resume_1'), 91500);
        expect((await repository.getTrackById('track_resume_1'))!.lastPositionMs, 91500);

        // Negative values clamp cleanly to 0.
        await repository.saveTrackPosition('track_resume_1', -2500);
        expect(await repository.getTrackPosition('track_resume_1'), 0);

        // Saving playback position must not trigger library list rebuilds.
        await Future<void>.delayed(Duration.zero);
        expect(changeEvents, 0);
      },
    );

    test(
      'rescans (upsertTracksWithYears) and ID3 metadata edits preserve lastPositionMs',
      () async {
        final original = makeTrack(
          id: 'track_scan_1',
          title: 'Something About Us',
          filePath: '/music/discovery/09.flac',
          dateAddedMs: 5000,
        );
        await repository.upsertTracksWithYears(
          [original],
          yearsByTrackId: {'track_scan_1': 2001},
        );
        await repository.saveTrackPosition('track_scan_1', 112340);

        // Rescan matching by filePath with a new generated id and default lastPositionMs=0.
        final rescanned = makeTrack(
          id: 'rescanned_temp_id',
          title: 'Something About Us (Remaster)',
          filePath: '/music/discovery/09.flac',
          dateAddedMs: 9999,
          lastPositionMs: 0,
        );
        await repository.upsertTracksWithYears([rescanned]);

        final afterRescan = await repository.getTrackById('track_scan_1');
        expect(afterRescan, isNotNull);
        expect(afterRescan!.title, 'Something About Us (Remaster)');
        expect(afterRescan.lastPositionMs, 112340);
        expect(await repository.getTrackPosition('track_scan_1'), 112340);

        // Editing ID3 metadata must also preserve lastPositionMs.
        final afterEdit = await repository.updateTrackMetadata(
          afterRescan.copyWith(
            title: 'Something About Us (Vinyl)',
            lastPositionMs: 0,
          ),
          year: 2001,
        );
        expect(afterEdit.title, 'Something About Us (Vinyl)');
        expect(afterEdit.lastPositionMs, 112340);
        expect(await repository.getTrackPosition('track_scan_1'), 112340);
      },
    );
  });

  group('Watched folders persistence across restarts & demo seed guard', () {
    test(
      'add/toggle/delete persist across DB reopen and hasCompletedInitialDemoSeed prevents re-seeding',
      () async {
        final tempDir = Directory.systemTemp.createTempSync(
          'pocket_pod_folders_persist_',
        );
        final dbPath = p.join(tempDir.path, 'pocket_pod_folders.db');
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final settingsRepo = SharedPrefsSettingsRepository(preferences: prefs);
        addTearDown(settingsRepo.dispose);

        // --- Launch 1: Virgin launch auto-seeds Demo Library once ---
        final db1 = PocketPodDatabase(
          databaseFactory: databaseFactoryFfi,
          databasePath: dbPath,
        );
        final repo1 = SqfliteLibraryRepository(database: db1);
        await repo1.initialize();
        final seeder1 = DemoLibrarySeeder(repo1);

        var launch1Settings = await settingsRepo.loadSettings();
        expect(launch1Settings.hasCompletedInitialDemoSeed, isFalse);
        expect(launch1Settings.demoLibraryEnabled, isTrue);

        if (!launch1Settings.hasCompletedInitialDemoSeed &&
            launch1Settings.demoLibraryEnabled) {
          await seeder1.seedIfNeeded(demoEnabled: true);
          launch1Settings = launch1Settings.copyWith(
            hasCompletedInitialDemoSeed: true,
          );
          await settingsRepo.saveSettings(launch1Settings);
        }

        expect(await repo1.getWatchedFolders(), hasLength(3));

        // User adds a personal folder, pauses one demo folder, and removes two demo folders.
        const userFolder = WatchedFolder(
          id: 'user_folder_flac',
          path: '/storage/emulated/0/Lossless',
          displayName: 'Internal / Lossless',
          storageType: FolderStorageType.internal,
          trackCount: 12,
          lastScannedMs: 777777,
          isEnabled: true,
        );
        await repo1.upsertWatchedFolder(userFolder);
        await repo1.setWatchedFolderEnabled(
          DemoLibrarySeeder.internalFolderId,
          false,
        );
        await repo1.removeWatchedFolder(DemoLibrarySeeder.sdCardFolderId);
        await repo1.removeWatchedFolder(DemoLibrarySeeder.usbFolderId);

        await repo1.close();

        // --- Launch 2: Cold restart with fresh PocketPodDatabase & settings read ---
        final db2 = PocketPodDatabase(
          databaseFactory: databaseFactoryFfi,
          databasePath: dbPath,
        );
        final repo2 = SqfliteLibraryRepository(database: db2);
        await repo2.initialize();
        final seeder2 = DemoLibrarySeeder(repo2);

        final launch2Settings = await settingsRepo.loadSettings();
        expect(launch2Settings.hasCompletedInitialDemoSeed, isTrue);
        expect(launch2Settings.demoLibraryEnabled, isTrue);

        // Exact main.dart first-launch guard: must NOT re-seed deleted demo folders!
        if (!launch2Settings.hasCompletedInitialDemoSeed &&
            launch2Settings.demoLibraryEnabled) {
          await seeder2.seedIfNeeded(demoEnabled: true);
        }

        final persistedFolders = await repo2.getWatchedFolders();
        expect(persistedFolders, hasLength(2));
        final internalDemo = persistedFolders.firstWhere(
          (f) => f.id == DemoLibrarySeeder.internalFolderId,
        );
        final persistedUser = persistedFolders.firstWhere(
          (f) => f.id == 'user_folder_flac',
        );
        expect(internalDemo.isEnabled, isFalse);
        expect(persistedUser.isEnabled, isTrue);
        expect(persistedUser.path, '/storage/emulated/0/Lossless');
        expect(persistedUser.trackCount, 12);

        // User deletes the final remaining demo folder; demoLibraryEnabled stays synced.
        await repo2.removeWatchedFolder(DemoLibrarySeeder.internalFolderId);
        final afterDeletingLastDemo = await repo2.getWatchedFolders();
        final hasRemainingDemo = afterDeletingLastDemo.any(
          (f) => DemoLibrarySeeder.demoFolderIds.contains(f.id),
        );
        expect(hasRemainingDemo, isFalse);
        await settingsRepo.saveSettings(
          launch2Settings.copyWith(demoLibraryEnabled: false),
        );
        await repo2.close();

        // --- Launch 3: Restart again and verify ONLY user folder survives ---
        final db3 = PocketPodDatabase(
          databaseFactory: databaseFactoryFfi,
          databasePath: dbPath,
        );
        final repo3 = SqfliteLibraryRepository(database: db3);
        await repo3.initialize();

        final finalFolders = await repo3.getWatchedFolders();
        expect(finalFolders.map((f) => f.id), ['user_folder_flac']);
        final finalSettings = await settingsRepo.loadSettings();
        expect(finalSettings.demoLibraryEnabled, isFalse);
        expect(finalSettings.hasCompletedInitialDemoSeed, isTrue);

        await repo3.close();
      },
    );
  });

  group('SharedPrefsSettingsRepository resume, haptics & demo seed fields', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    test('round-trips rememberTrackPosition, haptics, and hasCompletedInitialDemoSeed',
        () async {
      final repo1 = SharedPrefsSettingsRepository();
      addTearDown(repo1.dispose);

      // Verify backward-compatible defaults.
      final defaults = await repo1.loadSettings();
      expect(defaults.rememberTrackPosition, isTrue);
      expect(defaults.hapticFeedbackEnabled, isTrue);
      expect(defaults.hapticIntensity, HapticIntensity.mid);
      expect(defaults.hasCompletedInitialDemoSeed, isFalse);
      expect(HapticIntensity.low.label, 'Low');
      expect(HapticIntensity.mid.label, 'Mid');
      expect(HapticIntensity.high.label, 'High');

      // Save non-default values and reload via a separate repository instance.
      const custom = AppSettings(
        rememberTrackPosition: false,
        hapticFeedbackEnabled: false,
        hapticIntensity: HapticIntensity.high,
        hasCompletedInitialDemoSeed: true,
      );
      await repo1.saveSettings(custom);

      final repo2 = SharedPrefsSettingsRepository();
      addTearDown(repo2.dispose);
      final reloaded = await repo2.loadSettings();
      expect(reloaded, custom);
      expect(reloaded.rememberTrackPosition, isFalse);
      expect(reloaded.hapticFeedbackEnabled, isFalse);
      expect(reloaded.hapticIntensity, HapticIntensity.high);
      expect(reloaded.hasCompletedInitialDemoSeed, isTrue);

      // Update to low intensity with haptics enabled.
      final updated = await repo2.updateSettings(
        (s) => s.copyWith(
          hapticFeedbackEnabled: true,
          hapticIntensity: HapticIntensity.low,
        ),
      );
      expect(updated.hapticFeedbackEnabled, isTrue);
      expect(updated.hapticIntensity, HapticIntensity.low);
      expect((await repo1.loadSettings()).hapticIntensity, HapticIntensity.low);

      // Reset restores defaults cleanly.
      final reset = await repo2.resetToDefaults();
      expect(reset, const AppSettings());
      expect(reset.rememberTrackPosition, isTrue);
      expect(reset.hapticFeedbackEnabled, isTrue);
      expect(reset.hapticIntensity, HapticIntensity.mid);
      expect(reset.hasCompletedInitialDemoSeed, isFalse);
    });

    test('falls back safely when persisted haptic intensity value is unrecognized',
        () async {
      SharedPreferences.setMockInitialValues({
        'pocketpod.haptic_intensity': 'ultra_extreme',
      });
      final repo = SharedPrefsSettingsRepository();
      addTearDown(repo.dispose);

      final loaded = await repo.loadSettings();
      expect(loaded.hapticIntensity, HapticIntensity.mid);
    });
  });
}
