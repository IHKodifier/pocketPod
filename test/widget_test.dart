import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/core/theme/theme.dart';
import 'package:pocket_pod/core/widgets/widgets.dart';
import 'package:pocket_pod/features/library/library.dart';
import 'package:pocket_pod/features/player/player.dart';
import 'package:pocket_pod/features/playlists/playlists.dart';

import 'features/test_harness.dart';

void main() {
  late PocketPodTestHarness harness;

  setUp(() async {
    harness = await PocketPodTestHarness.create(
      initialSettings: const AppSettings(
        themePreference: AppThemePreference.light,
        demoLibraryEnabled: true,
      ),
      seedDemo: true,
      preloadPlayback: false,
    );
  });

  tearDown(() async {
    await harness.dispose();
  });

  testWidgets(
    'PocketPodApp boots on /artists, switches 4 tabs, toggles Light/Charcoal '
    'theme, populates MiniPlayerBar, and opens Now Playing',
    (tester) async {
      configureMobileViewport(tester);

      await tester.pumpWidget(harness.buildApp());
      await pumpWithSql(tester);

      // 1. Verify initial boot on /artists with seeded Demo Library.
      expect(find.byType(ArtistsScreen), findsOneWidget);
      expect(find.text('Daft Punk'), findsOneWidget);
      expect(find.text('Air'), findsOneWidget);
      expect(find.text('Justice'), findsOneWidget);
      expect(find.byType(MiniPlayerBar), findsNothing);
      expect(tester.takeException(), isNull);

      // 2. Verify bottom navigation tab switching across all 4 audio-only tabs.
      Finder navTab(String label) => find.descendant(
            of: find.byType(PocketPodBottomNav),
            matching: find.text(label),
          );

      await tester.tap(navTab('Playlists'));
      await pumpWithSql(tester);
      expect(find.byType(PlaylistsScreen), findsOneWidget);
      expect(find.text('On-The-Go'), findsOneWidget);
      expect(find.text('Top 25 Most Played'), findsOneWidget);
      expect(find.text('Recently Added'), findsOneWidget);

      await tester.tap(navTab('Songs'));
      await pumpWithSql(tester);
      expect(find.byType(SongsListScreen), findsOneWidget);
      expect(find.text('Shuffle All'), findsOneWidget);
      expect(find.text('Aerodynamic'), findsOneWidget);

      await tester.tap(navTab('Albums'));
      await pumpWithSql(tester);
      expect(find.byType(AlbumsGridScreen), findsOneWidget);
      expect(find.text('Bankrupt!'), findsAtLeastNWidgets(1));

      await tester.tap(navTab('Artists'));
      await pumpWithSql(tester);
      expect(find.byType(ArtistsScreen), findsOneWidget);
      expect(find.text('Daft Punk'), findsOneWidget);

      // 3. Verify quick Daylight <-> Smoked Charcoal theme toggle in top bar.
      final artistsContext = tester.element(find.byType(ArtistsScreen));
      expect(Theme.of(artistsContext).brightness, Brightness.light);
      expect(artistsContext.pocketPodColors.isDark, isFalse);
      expect(find.text('Charcoal'), findsOneWidget);

      await tester.tap(find.text('Charcoal'));
      await tester.pumpAndSettle();

      final darkContext = tester.element(find.byType(ArtistsScreen));
      expect(Theme.of(darkContext).brightness, Brightness.dark);
      expect(darkContext.pocketPodColors.isDark, isTrue);
      expect(find.text('Daylight'), findsOneWidget);

      await tester.tap(find.text('Daylight'));
      await tester.pumpAndSettle();

      final restoredContext = tester.element(find.byType(ArtistsScreen));
      expect(Theme.of(restoredContext).brightness, Brightness.light);
      expect(restoredContext.pocketPodColors.isDark, isFalse);

      // 4. Tap a track in Songs tab to start playback and populate MiniPlayerBar.
      await tester.tap(navTab('Songs'));
      await pumpWithSql(tester);

      await tester.tap(find.text('Aerodynamic'));
      await tester.pumpAndSettle();

      expect(harness.audioController.currentState.isPlaying, isTrue);
      expect(
        harness.audioController.currentState.currentTrack?.title,
        'Aerodynamic',
      );
      expect(find.byType(MiniPlayerBar), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(MiniPlayerBar),
          matching: find.text('Aerodynamic'),
        ),
        findsOneWidget,
      );

      // 5. Tap MiniPlayerBar to open Now Playing full-screen modal.
      // Use timed pumps because VinylTurntableArtwork spins continuously while playing.
      await tester.tap(find.byType(MiniPlayerBar));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(NowPlayingScreen), findsOneWidget);
      expect(find.text('Aerodynamic'), findsOneWidget);
      expect(find.text('Daft Punk — Discovery'), findsOneWidget);
      expect(find.text('24-BIT · FLAC'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
