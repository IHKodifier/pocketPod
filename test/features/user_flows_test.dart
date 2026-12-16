import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/core/widgets/widgets.dart';
import 'package:pocket_pod/features/library/library.dart';
import 'package:pocket_pod/features/player/player.dart';
import 'package:pocket_pod/features/playlists/playlists.dart';
import 'package:pocket_pod/features/search/search.dart';
import 'package:pocket_pod/features/settings/settings.dart';

import 'test_harness.dart';

void main() {
  group('PocketPod interactive user flows', () {
    testWidgets(
      'Flow 1: create a new playlist, add tracks, and start playback',
      (tester) async {
        configureMobileViewport(tester);
        final harness = await tester.runAsync(
          () => PocketPodTestHarness.create(
            initialSettings: const AppSettings(
              themePreference: AppThemePreference.light,
              demoLibraryEnabled: true,
            ),
            seedDemo: true,
          ),
        );
        final activeHarness = harness!;
        addTearDown(() async {
          await tester.runAsync(activeHarness.dispose);
        });

        await tester.pumpWidget(
          activeHarness.buildApp(initialLocation: '/playlists'),
        );
        await pumpWithSql(tester);

        expect(find.byType(PlaylistsScreen), findsOneWidget);

        // Open "+ New" playlist dialog and create "Midnight Drive".
        await tester.tap(find.byTooltip('Create new playlist'));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('New Playlist'), findsOneWidget);

        await tester.enterText(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          ),
          'Midnight Drive',
        );
        await tester.pump();
        await tester.tap(find.widgetWithText(FilledButton, 'Create'));
        await pumpUntilFound(
          tester,
          find.text('No Songs in This Playlist Yet'),
        );

        expect(find.byType(PlaylistDetailScreen), findsOneWidget);
        expect(find.text('Midnight Drive'), findsOneWidget);
        expect(find.text('No Songs in This Playlist Yet'), findsOneWidget);

        // Open "Add Songs" picker sheet and select 2 tracks.
        await tester.tap(find.text('Add Songs').first);
        await pumpUntilFound(tester, find.text('Select tracks for Midnight Drive'));

        await tester.tap(find.text('Aerodynamic'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('All I Need'));
        await tester.pumpAndSettle();

        expect(find.text('Add (2)'), findsOneWidget);
        await tester.tap(find.text('Add (2)'));
        await pumpWithSql(tester);

        // Tracks should now render in PlaylistDetailScreen.
        expect(find.text('No Songs in This Playlist Yet'), findsNothing);
        expect(find.text('Aerodynamic'), findsOneWidget);
        expect(find.text('All I Need'), findsOneWidget);

        // Tap Play to queue and play the playlist tracks.
        await tester.tap(find.text('Play'));
        await tester.pumpAndSettle();

        expect(activeHarness.audioController.currentState.isPlaying, isTrue);
        expect(activeHarness.audioController.currentState.queue, hasLength(2));
        expect(
          activeHarness.audioController.currentState.currentTrack?.title,
          'Aerodynamic',
        );
        expect(find.byType(MiniPlayerBar), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Flow 2: toggling Demo Library OFF & ON in Settings Hub clears & re-seeds library',
      (tester) async {
        configureMobileViewport(tester);
        final harness = await tester.runAsync(
          () => PocketPodTestHarness.create(
            initialSettings: const AppSettings(
              themePreference: AppThemePreference.light,
              demoLibraryEnabled: true,
            ),
            seedDemo: true,
          ),
        );
        final activeHarness = harness!;
        addTearDown(() async {
          await tester.runAsync(activeHarness.dispose);
        });

        await tester.pumpWidget(
          activeHarness.buildApp(initialLocation: '/artists'),
        );
        await pumpWithSql(tester);

        // Initially seeded with Demo Library tracks and artists.
        expect(find.byType(ArtistsScreen), findsOneWidget);
        expect(find.text('Daft Punk'), findsOneWidget);
        final initialTracks = await tester.runAsync(
          () => activeHarness.libraryRepository.getAllTracks(includeDemo: true),
        );
        expect(initialTracks, hasLength(34));

        // Open Settings Hub and toggle Demo Library OFF.
        await tester.tap(find.byTooltip('Settings'));
        await pumpWithSql(tester);
        expect(find.byType(SettingsHubScreen), findsOneWidget);
        expect(find.text('3 active · 34 tracks indexed'), findsOneWidget);

        await tester.tap(find.text('Demo Library'));
        await pumpUntilFound(
          tester,
          find.text('0 active · 0 tracks indexed'),
          maxRetries: 60,
        );
        expect(find.text('0 active · 0 tracks indexed'), findsOneWidget);

        final clearedTracks = await tester.runAsync(
          () => activeHarness.libraryRepository.getAllTracks(includeDemo: true),
        );
        expect(clearedTracks, isEmpty);

        // Navigate back to Artists and verify empty state.
        await tester.tap(find.byTooltip('Back'));
        await pumpUntilFound(tester, find.text('No Artists Yet'));
        expect(find.byType(ArtistsScreen), findsOneWidget);
        expect(find.text('No Artists Yet'), findsOneWidget);
        expect(find.text('Daft Punk'), findsNothing);

        // Re-open Settings Hub and toggle Demo Library back ON.
        await tester.tap(find.byTooltip('Settings'));
        await pumpWithSql(tester);
        expect(find.byType(SettingsHubScreen), findsOneWidget);
        expect(find.text('0 active · 0 tracks indexed'), findsOneWidget);

        await tester.tap(find.text('Demo Library'));
        await pumpUntilFound(
          tester,
          find.text('3 active · 34 tracks indexed'),
          maxRetries: 120,
        );
        expect(find.text('3 active · 34 tracks indexed'), findsOneWidget);

        // Wait until DemoLibrarySeeder._seedAll() finishes inserting all 34
        // tracks and demo playlists (watched folders notify before tracks).
        List<Track> reseededTracks = const [];
        for (var i = 0; i < 100; i++) {
          reseededTracks = (await tester.runAsync(
                () => activeHarness.libraryRepository
                    .getAllTracks(includeDemo: true),
              )) ??
              const [];
          final playlists = (await tester.runAsync(
                () => activeHarness.libraryRepository.getPlaylists(),
              )) ??
              const [];
          final hasLastDemoPlaylist =
              playlists.any((p) => p.name == 'Acoustic Mornings');
          if (reseededTracks.length == 34 && hasLastDemoPlaylist) {
            break;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(reseededTracks, hasLength(34));

        // Navigate back to Artists and verify demo catalog is restored.
        await tester.tap(find.byTooltip('Back'));
        await pumpUntilFound(tester, find.text('Daft Punk'));
        expect(find.byType(ArtistsScreen), findsOneWidget);
        expect(find.text('Daft Punk'), findsOneWidget);
        expect(find.text('Air'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Flow 3: selecting Rock preset and dragging a 5-band slider updates FakeAudioController',
      (tester) async {
        configureMobileViewport(tester);
        final harness = await tester.runAsync(
          () => PocketPodTestHarness.create(
            initialSettings: const AppSettings(
              themePreference: AppThemePreference.charcoal,
              demoLibraryEnabled: true,
            ),
            seedDemo: true,
          ),
        );
        final activeHarness = harness!;
        addTearDown(() async {
          await tester.runAsync(activeHarness.dispose);
        });

        await tester.pumpWidget(
          activeHarness.buildApp(initialLocation: '/equalizer'),
        );
        await pumpWithSql(tester);

        expect(find.byType(EqualizerScreen), findsOneWidget);
        expect(find.byType(Slider), findsNWidgets(5));
        expect(
          activeHarness.audioController.currentEqualizerState.enabled,
          isFalse,
        );

        // Scroll to the preset chips and tap "Rock".
        final rockChip = find.widgetWithText(PocketPodChip, 'Rock');
        await tester.ensureVisible(rockChip);
        await tester.pumpAndSettle();

        await tester.tap(rockChip);
        await tester.pumpAndSettle();

        final rockState = activeHarness.audioController.currentEqualizerState;
        expect(rockState.enabled, isTrue);
        expect(rockState.presetName, 'Rock');
        expect(rockState.bandGains, EqualizerState.builtInPresets['Rock']);
        expect(find.text('Rock · Active'), findsOneWidget);

        // Scroll back up to the 5 vertical band sliders and drag band 0 (60Hz) down.
        final firstBandSlider = find.byType(Slider).first;
        await tester.ensureVisible(firstBandSlider);
        await tester.pumpAndSettle();

        await tester.drag(firstBandSlider, const Offset(0, 60));
        await tester.pumpAndSettle();

        final customState = activeHarness.audioController.currentEqualizerState;
        expect(customState.enabled, isTrue);
        expect(customState.presetName, 'Custom');
        expect(customState.bands[0].gainDecibels, lessThan(4.5));
        expect(find.text('Custom · Active'), findsOneWidget);

        // Tap Reset to return to Flat (0.0 dB across all 5 bands).
        await tester.tap(find.byTooltip('Reset all bands to Flat'));
        await tester.pumpAndSettle();

        final flatState = activeHarness.audioController.currentEqualizerState;
        expect(flatState.presetName, 'Flat');
        expect(flatState.bandGains, const [0.0, 0.0, 0.0, 0.0, 0.0]);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Flow 4: changing Seek Step Interval in Settings Hub updates Now Playing seek buttons',
      (tester) async {
        configureMobileViewport(tester);
        final harness = await tester.runAsync(
          () => PocketPodTestHarness.create(
            initialSettings: const AppSettings(
              themePreference: AppThemePreference.light,
              demoLibraryEnabled: true,
              seekStepSeconds: 10,
            ),
            seedDemo: true,
            preloadPlayback: true,
            preloadPosition: const Duration(seconds: 60),
          ),
        );
        final activeHarness = harness!;
        addTearDown(() async {
          await tester.runAsync(activeHarness.dispose);
        });

        await tester.pumpWidget(
          activeHarness.buildApp(initialLocation: '/settings'),
        );
        await pumpWithSql(tester);

        expect(find.byType(SettingsHubScreen), findsOneWidget);
        expect(find.text('10s / 10s'), findsOneWidget);
        expect(activeHarness.audioController.seekStepSeconds, 10);

        // Cycle Seek Step Interval: 10s -> 15s -> 30s.
        await tester.tap(find.text('Seek Step Interval'));
        await tester.pumpAndSettle();
        expect(find.text('15s / 15s'), findsOneWidget);
        expect(activeHarness.audioController.seekStepSeconds, 15);

        await tester.tap(find.text('Seek Step Interval'));
        await tester.pumpAndSettle();
        expect(find.text('30s / 30s'), findsOneWidget);
        expect(activeHarness.audioController.seekStepSeconds, 30);

        // Open Now Playing from Settings top bar and verify seek buttons updated to 30s.
        // Use timed pumps rather than pumpAndSettle because VinylTurntableArtwork spins while playing.
        await tester.tap(find.byTooltip('Open Now Playing'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(NowPlayingScreen), findsOneWidget);
        expect(find.byTooltip('Seek forward 30s'), findsOneWidget);
        expect(find.byTooltip('Seek back 30s'), findsOneWidget);
        expect(find.byIcon(Icons.forward_30_rounded), findsOneWidget);
        expect(find.byIcon(Icons.replay_30_rounded), findsOneWidget);

        // Tap Seek forward 30s and confirm FakeAudioController jumped 60s -> 90s.
        await tester.tap(find.byTooltip('Seek forward 30s'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          activeHarness.audioController.currentState.position,
          const Duration(seconds: 90),
        );

        // Tap Seek back 30s and confirm FakeAudioController jumped 90s -> 60s.
        await tester.tap(find.byTooltip('Seek back 30s'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          activeHarness.audioController.currentState.position,
          const Duration(seconds: 60),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Flow 5: searching in SearchResultsScreen filters Daft Punk & Digital Love live',
      (tester) async {
        configureMobileViewport(tester);
        final harness = await tester.runAsync(
          () => PocketPodTestHarness.create(
            initialSettings: const AppSettings(
              themePreference: AppThemePreference.light,
              demoLibraryEnabled: true,
            ),
            seedDemo: true,
          ),
        );
        final activeHarness = harness!;
        addTearDown(() async {
          await tester.runAsync(activeHarness.dispose);
        });

        await tester.pumpWidget(
          activeHarness.buildApp(initialLocation: '/search'),
        );
        await pumpWithSql(tester);

        expect(find.byType(SearchResultsScreen), findsOneWidget);

        // Live-filter for "Daft Punk".
        final searchField = find.byType(TextField);
        await tester.enterText(searchField, 'Daft Punk');
        await pumpWithSql(tester);

        expect(find.text('TOP RESULT'), findsOneWidget);
        expect(find.text('Daft Punk'), findsAtLeastNWidgets(1));
        expect(find.text('Discovery'), findsAtLeastNWidgets(1));
        expect(find.text('Radiohead'), findsNothing);

        // Narrow query to "Digital Love" and play directly from Top Result.
        await tester.enterText(searchField, 'Digital Love');
        await pumpWithSql(tester);

        expect(find.text('TOP RESULT'), findsOneWidget);
        expect(find.text('Digital Love'), findsAtLeastNWidgets(1));
        expect(find.text('One More Time'), findsNothing);

        await tester.tap(find.text('Play'));
        await pumpWithSql(tester);

        expect(activeHarness.audioController.currentState.isPlaying, isTrue);
        expect(
          activeHarness.audioController.currentState.currentTrack?.title,
          'Digital Love',
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
