import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/providers/app_providers.dart';
import 'data/audio/audio.dart';
import 'data/db/db.dart';
import 'data/demo/demo.dart';
import 'data/scanner/scanner.dart';
import 'data/settings/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Enable modern Android edge-to-edge rendering with transparent system bars.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // 1. Load persisted local user preferences.
  final sharedPrefs = await SharedPreferences.getInstance();
  final settingsRepository = SharedPrefsSettingsRepository(
    preferences: sharedPrefs,
  );
  var initialSettings = await settingsRepository.loadSettings();

  // 2. Initialize local SQLite database & library repository.
  final database = PocketPodDatabase();
  final libraryRepository = SqfliteLibraryRepository(database: database);
  await libraryRepository.initialize();

  // 3. Wire local audio scanner & Stitch-faithful Demo Library seeder.
  final demoSeeder = DemoLibrarySeeder(libraryRepository);
  final libraryScanner = LocalLibraryScanner(
    repository: libraryRepository,
    demoSeeder: demoSeeder,
  );

  // Auto-seed bundled Demo Library ONLY on virgin first launch so user edits
  // or deletions to Watched Folders are never overwritten on app restart.
  if (!initialSettings.hasCompletedInitialDemoSeed &&
      initialSettings.demoLibraryEnabled) {
    try {
      await demoSeeder.seedIfNeeded(demoEnabled: true);
      initialSettings = initialSettings.copyWith(
        hasCompletedInitialDemoSeed: true,
      );
      await settingsRepository.saveSettings(initialSettings);
    } catch (error, stackTrace) {
      debugPrint('PocketPod demo seeding warning: $error\n$stackTrace');
    }
  }

  // 4. Initialize audio playback & 5-band hardware EQ controller.
  ProviderContainer? container;
  final audioController = JustAudioController(
    onTrackPlayed: (track) async {
      await libraryRepository.incrementPlayCount(track.id);
      container?.read(libraryRevisionProvider.notifier).state++;
    },
    onSaveTrackPosition: (trackId, positionMs) =>
        libraryRepository.saveTrackPosition(trackId, positionMs),
    loadTrackPosition: (trackId) =>
        libraryRepository.getTrackPosition(trackId),
  );

  try {
    await audioController.initialize();
    await audioController.applySettings(initialSettings);
  } catch (error, stackTrace) {
    debugPrint('PocketPod audio initialization warning: $error\n$stackTrace');
  }

  // 5. Launch PocketPod with fully wired Riverpod overrides.
  container = ProviderContainer(
    overrides: [
      libraryRepositoryProvider.overrideWithValue(libraryRepository),
      settingsRepositoryProvider.overrideWithValue(settingsRepository),
      audioControllerProvider.overrideWithValue(audioController),
      libraryScannerProvider.overrideWithValue(libraryScanner),
      initialSettingsProvider.overrideWithValue(initialSettings),
    ],
  );

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const PocketPodApp(),
    ),
  );
}
