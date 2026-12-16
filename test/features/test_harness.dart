import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pocket_pod/app.dart';
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/core/providers/app_providers.dart';
import 'package:pocket_pod/data/audio/audio.dart';
import 'package:pocket_pod/data/db/db.dart';
import 'package:pocket_pod/data/demo/demo.dart';
import 'package:pocket_pod/data/scanner/scanner.dart';
import 'package:pocket_pod/data/settings/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

bool _testEnvInitialized = false;

/// One-time initialization for PocketPod widget tests:
/// - Disables runtime Google Fonts network fetches
/// - Initializes in-memory `sqflite_common_ffi`
void ensurePocketPodTestEnvironment() {
  if (_testEnvInitialized) return;
  _testEnvInitialized = true;
  GoogleFonts.config.allowRuntimeFetching = false;
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
}

/// Configures a mobile logical viewport (`390 × 844`, 1.0 DPR) matching the
/// Stitch reference design frame and resets it cleanly after the test.
void configureMobileViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

/// Pumps frames while letting real isolate-backed `sqflite_common_ffi` queries
/// complete outside `FakeAsync`, then settles animations unless [settle] is
/// false (use `settle: false` on screens with continuous repeating animations
/// such as `VinylTurntableArtwork` or overflowing `MarqueeText`).
Future<void> pumpWithSql(
  WidgetTester tester, {
  int maxRetries = 20,
  Duration stepDelay = const Duration(milliseconds: 40),
  bool settle = true,
  Duration fallbackPump = const Duration(milliseconds: 250),
}) async {
  for (var i = 0; i < maxRetries; i++) {
    await tester.runAsync(() => Future<void>.delayed(stepDelay));
    await tester.pump();
    final hasSpinner =
        find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
    if (!hasSpinner && i >= 1) {
      break;
    }
  }
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(fallbackPump);
  }
}

/// Pumps frames until [finder] matches at least one widget (or throws if not
/// found within [maxRetries]), yielding to the real event loop for SQLite FFI.
Future<void> pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int maxRetries = 25,
  Duration stepDelay = const Duration(milliseconds: 40),
  bool settle = true,
  Duration fallbackPump = const Duration(milliseconds: 250),
}) async {
  for (var i = 0; i < maxRetries; i++) {
    await tester.runAsync(() => Future<void>.delayed(stepDelay));
    await tester.pump();
    if (finder.evaluate().isNotEmpty) {
      if (settle) {
        await tester.pumpAndSettle();
      } else {
        await tester.pump(fallbackPump);
      }
      return;
    }
  }
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(fallbackPump);
  }
}

/// Self-contained in-memory PocketPod dependency harness for widget tests.
class PocketPodTestHarness {
  PocketPodTestHarness._({
    required this.database,
    required this.libraryRepository,
    required this.settingsRepository,
    required this.demoSeeder,
    required this.libraryScanner,
    required this.audioController,
    required this.initialSettings,
  });

  final PocketPodDatabase database;
  final SqfliteLibraryRepository libraryRepository;
  final SharedPrefsSettingsRepository settingsRepository;
  final DemoLibrarySeeder demoSeeder;
  final LocalLibraryScanner libraryScanner;
  final FakeAudioController audioController;
  final AppSettings initialSettings;

  /// Creates and initializes a full in-memory PocketPod environment.
  ///
  /// Must be called outside `FakeAsync` (e.g. in `setUp`) or wrapped inside
  /// `tester.runAsync(...)` so `sqflite_common_ffi` isolate calls complete.
  static Future<PocketPodTestHarness> create({
    AppSettings initialSettings = const AppSettings(
      themePreference: AppThemePreference.light,
    ),
    bool seedDemo = true,
    bool preloadPlayback = false,
    Duration? preloadPosition,
  }) async {
    ensurePocketPodTestEnvironment();

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final sharedPrefs = await SharedPreferences.getInstance();
    final settingsRepository = SharedPrefsSettingsRepository(
      preferences: sharedPrefs,
    );
    await settingsRepository.saveSettings(initialSettings);

    final database = PocketPodDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    final libraryRepository = SqfliteLibraryRepository(database: database);
    await libraryRepository.initialize();

    final demoSeeder = DemoLibrarySeeder(libraryRepository);
    if (seedDemo && initialSettings.demoLibraryEnabled) {
      await demoSeeder.seedIfNeeded(demoEnabled: true);
    }

    final libraryScanner = LocalLibraryScanner(
      repository: libraryRepository,
      demoSeeder: demoSeeder,
      hasPermissionOverride: () async => true,
      requestPermissionOverride: () async => true,
      pickDirectoryOverride: () async => null,
    );

    final audioController = FakeAudioController();
    await audioController.initialize();
    await audioController.applySettings(initialSettings);

    if (preloadPlayback) {
      final discoveryTracks = await libraryRepository.getTracksByAlbum(
        'Discovery',
        artist: 'Daft Punk',
        includeDemo: true,
      );
      if (discoveryTracks.isNotEmpty) {
        final digitalLoveIdx = discoveryTracks.indexWhere(
          (t) => t.title == 'Digital Love',
        );
        await audioController.setQueueAndPlay(
          discoveryTracks,
          initialIndex: digitalLoveIdx >= 0 ? digitalLoveIdx : 0,
          autoPlay: true,
        );
        if (preloadPosition != null) {
          audioController.simulatePosition(preloadPosition);
        }
      }
    }

    return PocketPodTestHarness._(
      database: database,
      libraryRepository: libraryRepository,
      settingsRepository: settingsRepository,
      demoSeeder: demoSeeder,
      libraryScanner: libraryScanner,
      audioController: audioController,
      initialSettings: initialSettings,
    );
  }

  /// Builds the real [PocketPodApp] wrapped in a configured [ProviderScope].
  Widget buildApp({String initialLocation = '/artists'}) {
    return ProviderScope(
      overrides: [
        libraryRepositoryProvider.overrideWithValue(libraryRepository),
        settingsRepositoryProvider.overrideWithValue(settingsRepository),
        audioControllerProvider.overrideWithValue(audioController),
        libraryScannerProvider.overrideWithValue(libraryScanner),
        initialSettingsProvider.overrideWithValue(initialSettings),
      ],
      child: PocketPodApp(initialLocation: initialLocation),
    );
  }

  /// Releases all open streams and the in-memory SQLite database.
  Future<void> dispose() async {
    await audioController.dispose();
    await libraryScanner.dispose();
    await settingsRepository.dispose();
    await libraryRepository.close();
  }
}
