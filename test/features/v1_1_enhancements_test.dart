import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/core/theme/theme.dart';
import 'package:pocket_pod/core/widgets/widgets.dart';
import 'package:pocket_pod/data/audio/audio.dart';
import 'package:pocket_pod/data/db/db.dart';
import 'package:pocket_pod/features/library/library.dart';
import 'package:pocket_pod/features/player/player.dart';
import 'package:pocket_pod/features/playlists/playlists.dart';
import 'package:pocket_pod/features/search/search.dart';
import 'package:pocket_pod/features/settings/settings.dart';

import 'test_harness.dart';

void main() {
  /// Pumps frames while letting real isolate-backed `sqflite_common_ffi` queries
  /// complete outside `FakeAsync` WITHOUT calling `pumpAndSettle()` — safe for
  /// screens with continuous repeating animations (`VinylTurntableArtwork`,
  /// overflowing `MarqueeText`).
  Future<void> pumpSqlFrames(
    WidgetTester tester, {
    int maxRetries = 20,
    Duration stepDelay = const Duration(milliseconds: 40),
    Duration finalPump = const Duration(milliseconds: 250),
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
    await tester.pump(finalPump);
  }

  /// Runs [body] inside a 390×844 mobile viewport with a fresh in-memory
  /// [PocketPodTestHarness], capturing any [FlutterError] (including layout
  /// overflows) and asserting zero exceptions on completion.
  Future<void> runWithHarness({
    required WidgetTester tester,
    required AppSettings initialSettings,
    required String initialLocation,
    bool seedDemo = true,
    bool preloadPlayback = false,
    Duration? preloadPosition,
    bool settle = true,
    required Future<void> Function(PocketPodTestHarness harness) body,
  }) async {
    configureMobileViewport(tester);

    final capturedErrors = <FlutterErrorDetails>[];
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      capturedErrors.add(details);
      originalOnError?.call(details);
    };

    PocketPodTestHarness? harness;
    try {
      harness = await tester.runAsync(
        () => PocketPodTestHarness.create(
          initialSettings: initialSettings,
          seedDemo: seedDemo,
          preloadPlayback: preloadPlayback,
          preloadPosition: preloadPosition,
        ),
      );
      final activeHarness = harness!;

      await tester.pumpWidget(
        activeHarness.buildApp(initialLocation: initialLocation),
      );
      if (settle) {
        await pumpWithSql(tester);
      } else {
        await pumpSqlFrames(tester);
      }

      await body(activeHarness);

      expect(tester.takeException(), isNull);
      expect(
        capturedErrors,
        isEmpty,
        reason: capturedErrors
            .map((e) => e.exceptionAsString())
            .join('\n---\n'),
      );
    } finally {
      FlutterError.onError = originalOnError;
      if (harness != null) {
        await tester.runAsync(harness.dispose);
      }
    }
  }

  Finder findTransportButtonByTooltip(
    String tooltip, {
    Finder? within,
  }) {
    final base = find.byWidgetPredicate(
      (widget) =>
          widget is PocketPodTransportButton && widget.tooltip == tooltip,
      description: 'PocketPodTransportButton(tooltip: "$tooltip")',
    );
    if (within == null) return base;
    return find.descendant(of: within, matching: base);
  }

  Finder findTagTextFieldByHint(String hintText) {
    return find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.hintText == hintText,
      description: 'TextField(hintText: "$hintText")',
    );
  }

  /// Yields to real SQLite FFI isolate queries until [finder] matches AND no
  /// [CircularProgressIndicator] remains spinning, then settles or pumps frames.
  Future<void> pumpUntilReady(
    WidgetTester tester,
    Finder finder, {
    int maxRetries = 30,
    Duration stepDelay = const Duration(milliseconds: 40),
    bool settle = true,
  }) async {
    for (var i = 0; i < maxRetries; i++) {
      await tester.runAsync(() => Future<void>.delayed(stepDelay));
      await tester.pump();
      final hasSpinner =
          find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
      if (finder.evaluate().isNotEmpty && !hasSpinner) {
        if (settle) {
          await tester.pumpAndSettle();
        } else {
          await tester.pump(const Duration(milliseconds: 200));
          await tester.pump(const Duration(milliseconds: 350));
        }
        return;
      }
    }
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 350));
    }
  }

  // ===========================================================================
  // 1. ID3 Tag Editing UI Flow
  // ===========================================================================
  group('v1.1 ID3 Tag Editing UI flow', () {
    testWidgets(
      'opens track action sheet, renders all 8 tag fields, and saves updated Title to DB + UI without data loss',
      (tester) async {
        await runWithHarness(
          tester: tester,
          initialSettings: const AppSettings(
            themePreference: AppThemePreference.light,
            demoLibraryEnabled: true,
          ),
          initialLocation: '/songs',
          preloadPlayback: true,
          preloadPosition: const Duration(seconds: 42),
          body: (harness) async {
            expect(find.byType(SongsListScreen), findsOneWidget);

            // Snapshot original DB metadata for Digital Love before editing.
            final originalTrack = await tester.runAsync(
              () => harness.libraryRepository.getTrackById('demo_track_03'),
            );
            final originalYear = await tester.runAsync(
              () => harness.libraryRepository.getTrackYear('demo_track_03'),
            );
            expect(originalTrack, isNotNull);
            expect(originalTrack!.title, 'Digital Love');
            expect(originalYear, 2001);

            // Scroll Songs list until Digital Love's TrackListTile is visible.
            final digitalLoveTile = find.ancestor(
              of: find.text('Digital Love'),
              matching: find.byType(TrackListTile),
            );
            final songsScrollable = find
                .descendant(
                  of: find.byType(SongsListScreen),
                  matching: find.byType(Scrollable),
                )
                .first;
            await tester.scrollUntilVisible(
              digitalLoveTile,
              180,
              scrollable: songsScrollable,
            );
            await tester.pumpAndSettle();

            final moreButton = find.descendant(
              of: digitalLoveTile,
              matching: find.byType(TrackMoreButton),
            );
            expect(moreButton, findsOneWidget);
            await tester.ensureVisible(moreButton);
            await tester.pumpAndSettle();

            // Open track action sheet -> tap Edit ID3 Tags.
            await tester.tap(moreButton);
            await tester.pumpAndSettle();

            expect(find.text('Edit ID3 Tags'), findsOneWidget);
            await tester.tap(find.text('Edit ID3 Tags'));
            await pumpWithSql(tester);

            // Verify sheet header + all 8 metadata fields render cleanly.
            expect(find.text('Edit ID3 Tags'), findsOneWidget);
            expect(find.text('Save Tags'), findsOneWidget);
            expect(find.text('Cancel'), findsOneWidget);

            for (final label in const <String>[
              'TITLE',
              'ARTIST',
              'ALBUM',
              'ALBUM ARTIST',
              'TRACK #',
              'DISC #',
              'YEAR',
              'GENRE',
            ]) {
              expect(find.text(label), findsOneWidget);
            }

            final titleField = findTagTextFieldByHint('Track title');
            final artistField = findTagTextFieldByHint('Unknown Artist');
            final albumField = findTagTextFieldByHint('Unknown Album');
            final albumArtistField = findTagTextFieldByHint(
              'Optional (e.g. Various Artists)',
            );
            final trackAndDiscFields = findTagTextFieldByHint('e.g. 1');
            final yearField = findTagTextFieldByHint('e.g. 2001');
            final genreField = findTagTextFieldByHint('e.g. Electronic');

            expect(titleField, findsOneWidget);
            expect(artistField, findsOneWidget);
            expect(albumField, findsOneWidget);
            expect(albumArtistField, findsOneWidget);
            expect(trackAndDiscFields, findsNWidgets(2));
            expect(yearField, findsOneWidget);
            expect(genreField, findsOneWidget);

            // Verify initial tag hydration from DB.
            expect(
              tester.widget<TextField>(titleField).controller?.text,
              'Digital Love',
            );
            expect(
              tester.widget<TextField>(artistField).controller?.text,
              'Daft Punk',
            );
            expect(
              tester.widget<TextField>(albumField).controller?.text,
              'Discovery',
            );
            expect(
              tester.widget<TextField>(albumArtistField).controller?.text,
              'Daft Punk',
            );
            expect(
              tester.widget<TextField>(trackAndDiscFields.at(0)).controller?.text,
              '3',
            );
            expect(
              tester.widget<TextField>(trackAndDiscFields.at(1)).controller?.text,
              '1',
            );
            expect(
              tester.widget<TextField>(yearField).controller?.text,
              '2001',
            );

            // Edit Title and save.
            await tester.enterText(titleField, 'Digital Love (Remastered)');
            await tester.pump();

            await tester.tap(find.text('Save Tags'));
            final updatedSongInList = find.descendant(
              of: find.byType(SongsListScreen),
              matching: find.text('Digital Love (Remastered)'),
            );
            // settle: false because the renamed title overflows MiniPlayerBar's
            // MarqueeText and starts its continuous ticker animation.
            await pumpUntilReady(tester, updatedSongInList, settle: false);

            // Sheet dismissed and UI updated in both SongsListScreen & MiniPlayerBar.
            expect(find.text('Save Tags'), findsNothing);
            expect(updatedSongInList, findsOneWidget);
            expect(
              find.descendant(
                of: find.byType(SongsListScreen),
                matching: find.text('Digital Love'),
              ),
              findsNothing,
            );
            expect(
              find.descendant(
                of: find.byType(MiniPlayerBar),
                matching: find.text('Digital Love (Remastered)'),
              ),
              findsOneWidget,
            );
            expect(
              harness.audioController.currentState.currentTrack?.title,
              'Digital Love (Remastered)',
            );
            expect(harness.audioController.currentState.isPlaying, isTrue);

            // Verify SQLite persistence preserved all non-edited track data & links.
            final updatedTrack = await tester.runAsync(
              () => harness.libraryRepository.getTrackById('demo_track_03'),
            );
            final updatedYear = await tester.runAsync(
              () => harness.libraryRepository.getTrackYear('demo_track_03'),
            );
            final onTheGoTracks = await tester.runAsync(
              () => harness.libraryRepository.getPlaylistTracks(
                PocketPodDatabase.onTheGoPlaylistId,
              ),
            );

            expect(updatedTrack, isNotNull);
            expect(updatedTrack!.title, 'Digital Love (Remastered)');
            expect(updatedTrack.artist, originalTrack.artist);
            expect(updatedTrack.album, originalTrack.album);
            expect(updatedTrack.albumArtist, originalTrack.albumArtist);
            expect(updatedTrack.trackNumber, originalTrack.trackNumber);
            expect(updatedTrack.discNumber, originalTrack.discNumber);
            expect(updatedTrack.durationMs, originalTrack.durationMs);
            expect(updatedTrack.playCount, originalTrack.playCount);
            expect(updatedTrack.formatLabel, originalTrack.formatLabel);
            expect(updatedTrack.bitrateKbps, originalTrack.bitrateKbps);
            expect(updatedTrack.sampleRateHz, originalTrack.sampleRateHz);
            expect(updatedTrack.bitDepth, originalTrack.bitDepth);
            expect(
              updatedTrack.replayGainTrackDb,
              originalTrack.replayGainTrackDb,
            );
            expect(updatedTrack.assetPath, originalTrack.assetPath);
            expect(updatedYear, 2001);
            expect(
              onTheGoTracks!.any(
                (t) =>
                    t.id == 'demo_track_03' &&
                    t.title == 'Digital Love (Remastered)',
              ),
              isTrue,
            );
          },
        );
      },
    );

    testWidgets(
      'tag editor renders cleanly in Smoked Charcoal and validates empty Title',
      (tester) async {
        await runWithHarness(
          tester: tester,
          initialSettings: const AppSettings(
            themePreference: AppThemePreference.charcoal,
            demoLibraryEnabled: true,
          ),
          initialLocation: '/albums/Daft%20Punk/Discovery',
          body: (harness) async {
            expect(find.byType(AlbumDetailScreen), findsOneWidget);
            final ctx = tester.element(find.byType(AlbumDetailScreen));
            expect(Theme.of(ctx).brightness, Brightness.dark);

            final digitalLoveTile = find.ancestor(
              of: find.text('Digital Love'),
              matching: find.byType(TrackListTile),
            );
            final moreButton = find.descendant(
              of: digitalLoveTile,
              matching: find.byType(TrackMoreButton),
            );
            await tester.tap(moreButton);
            await tester.pumpAndSettle();

            await tester.tap(find.text('Edit ID3 Tags'));
            await pumpWithSql(tester);

            final titleField = findTagTextFieldByHint('Track title');
            await tester.enterText(titleField, '   ');
            await tester.pump();
            await tester.tap(find.text('Save Tags'));
            await tester.pumpAndSettle();

            expect(find.text('Title is required.'), findsOneWidget);

            await tester.tap(find.text('Cancel'));
            await tester.pumpAndSettle();
            expect(find.text('Save Tags'), findsNothing);
          },
        );
      },
    );
  });

  // ===========================================================================
  // 2. Full Playlist CRUD Flow
  // ===========================================================================
  group('v1.1 Full Playlist CRUD flow', () {
    testWidgets(
      'creates playlist via + New, adds songs via picker, renames & persists, removes a track, and deletes with confirmation',
      (tester) async {
        await runWithHarness(
          tester: tester,
          initialSettings: const AppSettings(
            themePreference: AppThemePreference.light,
            demoLibraryEnabled: true,
          ),
          initialLocation: '/playlists',
          body: (harness) async {
            expect(find.byType(PlaylistsScreen), findsOneWidget);

            // 1. Create a new playlist via "+ New".
            await tester.tap(find.byTooltip('Create new playlist'));
            await tester.pumpAndSettle();

            expect(find.byType(AlertDialog), findsOneWidget);
            expect(find.text('New Playlist'), findsOneWidget);

            // Create button stays disabled while input is empty.
            final createButtonFinder = find.widgetWithText(
              FilledButton,
              'Create',
            );
            expect(
              tester.widget<FilledButton>(createButtonFinder).onPressed,
              isNull,
            );

            await tester.enterText(
              find.descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(TextField),
              ),
              'Synthwave Cruising',
            );
            await tester.pump();
            expect(
              tester.widget<FilledButton>(createButtonFinder).onPressed,
              isNotNull,
            );

            await tester.tap(createButtonFinder);
            await pumpUntilReady(
              tester,
              find.text('No Songs in This Playlist Yet'),
            );

            expect(find.byType(PlaylistDetailScreen), findsOneWidget);
            expect(find.text('Synthwave Cruising'), findsOneWidget);
            expect(find.text('No Songs in This Playlist Yet'), findsOneWidget);

            final playlistsAfterCreate = await tester.runAsync(
              () => harness.libraryRepository.getPlaylists(),
            );
            final createdPlaylist = playlistsAfterCreate!.firstWhere(
              (p) => p.name == 'Synthwave Cruising',
            );
            final createdId = createdPlaylist.id;

            // 2. Add Songs via searchable multi-select picker.
            await tester.tap(find.text('Add Songs').first);
            await pumpUntilReady(
              tester,
              find.text('Select tracks for Synthwave Cruising'),
            );
            expect(find.byType(AddSongsPickerSheet), findsOneWidget);

            await tester.tap(find.text('Aerodynamic'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('All I Need'));
            await tester.pumpAndSettle();

            expect(find.text('Add (2)'), findsOneWidget);
            expect(find.text('Add 2 Songs'), findsOneWidget);

            await tester.tap(find.text('Add 2 Songs'));
            await pumpWithSql(tester);

            expect(find.text('No Songs in This Playlist Yet'), findsNothing);
            expect(find.text('Aerodynamic'), findsOneWidget);
            expect(find.text('All I Need'), findsOneWidget);

            final tracksAfterAdd = await tester.runAsync(
              () => harness.libraryRepository.getPlaylistTracks(createdId),
            );
            expect(
              tracksAfterAdd!.map((t) => t.title).toList(),
              const <String>['Aerodynamic', 'All I Need'],
            );

            // 3. Rename playlist and verify renamed title persists in UI + DB.
            await tester.tap(find.text('Rename'));
            await tester.pumpAndSettle();

            expect(find.byType(AlertDialog), findsOneWidget);
            expect(find.text('Rename Playlist'), findsOneWidget);

            final renameField = find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(TextField),
            );
            expect(
              tester.widget<TextField>(renameField).controller?.text,
              'Synthwave Cruising',
            );

            await tester.enterText(renameField, 'Midnight Lossless');
            await tester.pump();
            await tester.tap(find.widgetWithText(FilledButton, 'Save'));
            await pumpWithSql(tester);

            expect(find.text('Midnight Lossless'), findsOneWidget);
            expect(find.text('Synthwave Cruising'), findsNothing);

            final renamedInDb = await tester.runAsync(
              () => harness.libraryRepository.getPlaylistById(createdId),
            );
            expect(renamedInDb?.name, 'Midnight Lossless');

            // Navigate back to PlaylistsScreen and verify persisted rename, then re-open.
            await tester.tap(find.byTooltip('Back'));
            await pumpUntilReady(
              tester,
              find.descendant(
                of: find.byType(PlaylistsScreen),
                matching: find.text('Midnight Lossless'),
              ),
            );

            await tester.ensureVisible(find.text('Midnight Lossless'));
            await tester.pumpAndSettle();
            expect(find.text('Midnight Lossless'), findsOneWidget);
            expect(find.text('Synthwave Cruising'), findsNothing);

            await tester.tap(find.text('Midnight Lossless'));
            await pumpUntilReady(
              tester,
              find.descendant(
                of: find.byType(PlaylistDetailScreen),
                matching: find.text('Aerodynamic'),
              ),
            );

            expect(find.text('Midnight Lossless'), findsOneWidget);
            expect(find.text('Aerodynamic'), findsOneWidget);
            expect(find.text('All I Need'), findsOneWidget);

            // 4. Remove a track from the playlist.
            final aerodynamicTile = find.ancestor(
              of: find.text('Aerodynamic'),
              matching: find.byType(TrackListTile),
            );
            final removeButton = find.descendant(
              of: aerodynamicTile,
              matching: find.byTooltip('Remove from playlist'),
            );
            expect(removeButton, findsOneWidget);

            await tester.tap(removeButton);
            await pumpWithSql(tester);

            expect(find.text('Aerodynamic'), findsNothing);
            expect(find.text('All I Need'), findsOneWidget);

            final tracksAfterRemove = await tester.runAsync(
              () => harness.libraryRepository.getPlaylistTracks(createdId),
            );
            expect(
              tracksAfterRemove!.map((t) => t.title).toList(),
              const <String>['All I Need'],
            );

            // 5. Delete playlist with confirmation dialog -> verify removed from UI & SQLite.
            await tester.tap(find.text('Delete Playlist'));
            await tester.pumpAndSettle();

            expect(find.byType(AlertDialog), findsOneWidget);
            expect(find.text('Delete Playlist?'), findsOneWidget);
            expect(
              find.textContaining('Midnight Lossless'),
              findsAtLeastNWidgets(1),
            );
            expect(find.textContaining('1 song'), findsOneWidget);

            await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
            await pumpUntilReady(
              tester,
              find.descendant(
                of: find.byType(PlaylistsScreen),
                matching: find.text('Your Playlists'),
              ),
            );

            expect(find.byType(PlaylistsScreen), findsOneWidget);
            expect(find.text('Midnight Lossless'), findsNothing);
            expect(find.text('Synthwave Cruising'), findsNothing);

            final deletedInDb = await tester.runAsync(
              () => harness.libraryRepository.getPlaylistById(createdId),
            );
            expect(deletedInDb, isNull);

            final playlistsAfterDelete = await tester.runAsync(
              () => harness.libraryRepository.getPlaylists(),
            );
            expect(
              playlistsAfterDelete!.any((p) => p.id == createdId),
              isFalse,
            );

            // Deleting a playlist must never remove tracks from the library.
            final remainingTracks = await tester.runAsync(
              () => harness.libraryRepository.getAllTracks(includeDemo: true),
            );
            expect(remainingTracks, hasLength(34));
          },
        );
      },
    );

    testWidgets(
      'Smart Lists and On-The-Go cannot be deleted in UI or SQLite',
      (tester) async {
        await runWithHarness(
          tester: tester,
          initialSettings: const AppSettings(
            themePreference: AppThemePreference.charcoal,
            demoLibraryEnabled: true,
          ),
          initialLocation: '/playlists',
          body: (harness) async {
            expect(find.byType(PlaylistsScreen), findsOneWidget);

            // Built-in & Smart playlists are never wrapped in Dismissible.
            for (final builtInName in const <String>[
              'On-The-Go',
              'Top 25 Most Played',
              'Recently Added',
            ]) {
              expect(find.text(builtInName), findsOneWidget);
              expect(
                find.ancestor(
                  of: find.text(builtInName),
                  matching: find.byType(Dismissible),
                ),
                findsNothing,
              );
            }

            // Long-press On-The-Go -> options sheet must NOT offer Delete or Rename.
            await tester.longPress(find.text('On-The-Go'));
            await tester.pumpAndSettle();

            expect(find.byType(PlaylistMenuRow), findsAtLeastNWidgets(3));
            expect(find.text('Clear On-The-Go'), findsOneWidget);
            expect(find.text('Delete'), findsNothing);
            expect(find.text('Rename'), findsNothing);

            Navigator.of(
              tester.element(find.byType(PlaylistMenuRow).first),
            ).pop();
            await tester.pumpAndSettle();

            // Long-press Top 25 Most Played -> must NOT offer Delete, Rename, or Add Songs.
            await tester.longPress(find.text('Top 25 Most Played'));
            await tester.pumpAndSettle();

            expect(find.byType(PlaylistMenuRow), findsAtLeastNWidgets(2));
            expect(find.text('Delete'), findsNothing);
            expect(find.text('Rename'), findsNothing);
            expect(find.text('Add Songs'), findsNothing);

            Navigator.of(
              tester.element(find.byType(PlaylistMenuRow).first),
            ).pop();
            await tester.pumpAndSettle();

            // Open On-The-Go detail -> no Delete Playlist or Rename chip.
            await tester.tap(find.text('On-The-Go'));
            await pumpUntilReady(
              tester,
              find.descendant(
                of: find.byType(PlaylistDetailScreen),
                matching: find.text('Save as Playlist'),
              ),
            );

            expect(find.text('Delete Playlist'), findsNothing);
            expect(find.text('Rename'), findsNothing);
            expect(find.text('Save as Playlist'), findsOneWidget);
            expect(find.text('Clear'), findsOneWidget);

            await tester.tap(find.byTooltip('Back'));
            await pumpUntilReady(
              tester,
              find.descendant(
                of: find.byType(PlaylistsScreen),
                matching: find.text('On-The-Go'),
              ),
            );

            // Open Smart List detail -> no Delete Playlist, Rename, Add Songs, or Clear chip.
            await tester.tap(find.text('Top 25 Most Played'));
            await pumpUntilReady(
              tester,
              find.descendant(
                of: find.byType(PlaylistDetailScreen),
                matching: find.text('Export .m3u8'),
              ),
            );

            expect(find.text('Delete Playlist'), findsNothing);
            expect(find.text('Rename'), findsNothing);
            expect(find.text('Add Songs'), findsNothing);
            expect(find.text('Clear'), findsNothing);

            // Repository guard: deleting protected IDs is a no-op in SQLite.
            await tester.runAsync(() async {
              await harness.libraryRepository.deletePlaylist(
                PocketPodDatabase.onTheGoPlaylistId,
              );
              await harness.libraryRepository.deletePlaylist(
                PocketPodDatabase.smartMostPlayedPlaylistId,
              );
              await harness.libraryRepository.deletePlaylist(
                PocketPodDatabase.smartRecentlyAddedPlaylistId,
              );
            });

            final playlists = await tester.runAsync(
              () => harness.libraryRepository.getPlaylists(),
            );
            final ids = playlists!.map((p) => p.id).toSet();
            expect(ids, contains(PocketPodDatabase.onTheGoPlaylistId));
            expect(ids, contains(PocketPodDatabase.smartMostPlayedPlaylistId));
            expect(
              ids,
              contains(PocketPodDatabase.smartRecentlyAddedPlaylistId),
            );
          },
        );
      },
    );
  });

  // ===========================================================================
  // 3. Now Playing & MiniPlayerBar Circular Animated Controls + Lock Screen 1:1
  // ===========================================================================
  const themes = <(String label, AppThemePreference pref, Brightness expected)>[
    ('Daylight', AppThemePreference.light, Brightness.light),
    ('Smoked Charcoal', AppThemePreference.charcoal, Brightness.dark),
  ];

  for (final (themeName, themePref, expectedBrightness) in themes) {
    group(
      'v1.1 Now Playing & MiniPlayerBar circular controls ($themeName)',
      () {
        testWidgets(
          'NowPlayingScreen matches exact Stitch Now Playing 2026 scrubber & primary transport layout and responds to all taps',
          (tester) async {
            await runWithHarness(
              tester: tester,
              initialSettings: AppSettings(
                themePreference: themePref,
                demoLibraryEnabled: true,
                seekStepSeconds: 10,
              ),
              initialLocation: '/now-playing',
              preloadPlayback: true,
              preloadPosition: const Duration(seconds: 75),
              settle: false,
              body: (harness) async {
                expect(find.byType(NowPlayingScreen), findsOneWidget);
                final ctx = tester.element(find.byType(NowPlayingScreen));
                expect(Theme.of(ctx).brightness, expectedBrightness);
                expect(
                  ctx.pocketPodColors.isDark,
                  expectedBrightness == Brightness.dark,
                );

                // Verify PocketPodAudioHandler's Android 13+ 5-button Stitch lock
                // screen control order (with explicit CustomActions for seek).
                final lockControlsPlaying =
                    PocketPodAudioHandler.buildLockScreenControls(
                  playing: true,
                  seekStepSeconds: 10,
                );
                expect(lockControlsPlaying, hasLength(5));
                expect(
                  lockControlsPlaying.map((c) => c.action).toList(),
                  const <MediaAction>[
                    MediaAction.skipToPrevious,
                    MediaAction.custom,
                    MediaAction.pause,
                    MediaAction.custom,
                    MediaAction.skipToNext,
                  ],
                );
                expect(
                  lockControlsPlaying[1].customAction?.name,
                  PocketPodAudioHandler.customActionSeekBackward,
                );
                expect(
                  lockControlsPlaying[3].customAction?.name,
                  PocketPodAudioHandler.customActionSeekForward,
                );

                // 1. Exact Stitch Scrubber Row:
                //    [Previous track] — ZoomLensScrubber — [Next track]
                final prevButton =
                    findTransportButtonByTooltip('Previous track');
                final scrubber = find.byType(ZoomLensScrubber);
                final nextButton = findTransportButtonByTooltip('Next track');

                expect(prevButton, findsOneWidget);
                expect(scrubber, findsOneWidget);
                expect(nextButton, findsOneWidget);

                expect(
                  tester
                      .widget<PocketPodTransportButton>(prevButton)
                      .motion,
                  TransportButtonMotion.skipPrevious,
                );
                expect(
                  tester
                      .widget<PocketPodTransportButton>(nextButton)
                      .motion,
                  TransportButtonMotion.skipNext,
                );

                // 2. Exact Stitch Primary Transport Bar below scrubber:
                //    [Shuffle · Seek back 10s · Pause · Seek forward 10s · Repeat]
                final shuffleButton =
                    findTransportButtonByTooltip('Shuffle Off');
                final seekBackButton =
                    findTransportButtonByTooltip(lockControlsPlaying[1].label);
                final pauseButton =
                    findTransportButtonByTooltip(lockControlsPlaying[2].label);
                final seekForwardButton =
                    findTransportButtonByTooltip(lockControlsPlaying[3].label);
                final repeatButton = findTransportButtonByTooltip('Repeat Off');

                final primaryFinders = <Finder>[
                  shuffleButton,
                  seekBackButton,
                  pauseButton,
                  seekForwardButton,
                  repeatButton,
                ];

                for (final finder in primaryFinders) {
                  expect(finder, findsOneWidget);
                }

                // Verify heroPrimary, directional micro-motion & haptic eligibility.
                expect(
                  tester
                      .widget<PocketPodTransportButton>(shuffleButton)
                      .enableHaptics,
                  isFalse,
                );
                expect(
                  tester
                      .widget<PocketPodTransportButton>(seekBackButton)
                      .motion,
                  TransportButtonMotion.seekBackward,
                );
                expect(
                  tester
                      .widget<PocketPodTransportButton>(pauseButton)
                      .heroPrimary,
                  isTrue,
                );
                expect(
                  tester
                      .widget<PocketPodTransportButton>(seekForwardButton)
                      .motion,
                  TransportButtonMotion.seekForward,
                );
                expect(
                  tester
                      .widget<PocketPodTransportButton>(repeatButton)
                      .enableHaptics,
                  isFalse,
                );

                // Verify Scrubber Row geometry & placement strictly above primary bar.
                final prevRect = tester.getRect(prevButton);
                final scrubberRect = tester.getRect(scrubber);
                final nextRect = tester.getRect(nextButton);
                final primaryRects = primaryFinders
                    .map(tester.getRect)
                    .toList(growable: false);
                final pauseRect = primaryRects[2];

                for (final rect in <Rect>[prevRect, scrubberRect, nextRect]) {
                  expect(rect.left, greaterThanOrEqualTo(0.0));
                  expect(rect.right, lessThanOrEqualTo(390.0));
                  expect(rect.top, greaterThanOrEqualTo(0.0));
                  expect(rect.bottom, lessThanOrEqualTo(844.0));
                }
                expect(prevRect.center.dx, lessThan(scrubberRect.center.dx));
                expect(scrubberRect.center.dx, lessThan(nextRect.center.dx));
                expect(
                  (prevRect.center.dy - scrubberRect.center.dy).abs(),
                  lessThan(4.0),
                );
                expect(
                  (nextRect.center.dy - scrubberRect.center.dy).abs(),
                  lessThan(4.0),
                );
                expect(prevRect.center.dy, lessThan(pauseRect.center.dy));
                expect(scrubberRect.center.dy, lessThan(pauseRect.center.dy));
                expect(nextRect.center.dy, lessThan(pauseRect.center.dy));

                // Verify Primary Transport Bar exact left-to-right dx ordering,
                // horizontal alignment, and 390×844 viewport bounds.
                for (var i = 0; i < primaryRects.length; i++) {
                  expect(primaryRects[i].left, greaterThanOrEqualTo(0.0));
                  expect(primaryRects[i].right, lessThanOrEqualTo(390.0));
                  expect(primaryRects[i].top, greaterThanOrEqualTo(0.0));
                  expect(primaryRects[i].bottom, lessThanOrEqualTo(844.0));
                  expect(
                    (primaryRects[i].center.dy - pauseRect.center.dy).abs(),
                    lessThan(2.0),
                  );
                  if (i > 0) {
                    expect(
                      primaryRects[i - 1].center.dx,
                      lessThan(primaryRects[i].center.dx),
                      reason:
                          'Primary transport control ${i - 1} must lie strictly left of control $i',
                    );
                  }
                }

                // Tap every transport button and verify interactive response
                // (use timed pump instead of pumpAndSettle while VinylTurntableArtwork spins).
                expect(
                  harness.audioController.currentState.currentTrack?.title,
                  'Digital Love',
                );
                expect(
                  harness.audioController.currentState.position,
                  const Duration(seconds: 75),
                );

                // 1. Seek forward 10s: 75s -> 85s.
                await tester.tap(seekForwardButton);
                await tester.pump(const Duration(milliseconds: 200));
                expect(
                  harness.audioController.currentState.position,
                  const Duration(seconds: 85),
                );

                // 2. Seek back 10s: 85s -> 75s.
                await tester.tap(seekBackButton);
                await tester.pump(const Duration(milliseconds: 200));
                expect(
                  harness.audioController.currentState.position,
                  const Duration(seconds: 75),
                );

                // 3. Pause -> switches center button to Play (matching paused lock screen control).
                await tester.tap(pauseButton);
                await tester.pump(const Duration(milliseconds: 200));
                expect(harness.audioController.currentState.isPlaying, isFalse);

                final lockControlsPaused =
                    PocketPodAudioHandler.buildLockScreenControls(
                  playing: false,
                  seekStepSeconds: 10,
                );
                expect(lockControlsPaused[2].action, MediaAction.play);
                final playButton = findTransportButtonByTooltip(
                  lockControlsPaused[2].label,
                );
                expect(playButton, findsOneWidget);

                // 4. Play -> resumes playback & switches back to Pause.
                await tester.tap(playButton);
                await tester.pump(const Duration(milliseconds: 200));
                expect(harness.audioController.currentState.isPlaying, isTrue);
                expect(findTransportButtonByTooltip('Pause'), findsOneWidget);

                // 5. Shuffle toggle on primary bar -> On, then back Off.
                await tester.tap(shuffleButton);
                await tester.pump(const Duration(milliseconds: 200));
                expect(
                  harness.audioController.currentState.shuffleEnabled,
                  isTrue,
                );
                final shuffleOnButton =
                    findTransportButtonByTooltip('Shuffle On');
                expect(shuffleOnButton, findsOneWidget);
                await tester.tap(shuffleOnButton);
                await tester.pump(const Duration(milliseconds: 200));
                expect(
                  harness.audioController.currentState.shuffleEnabled,
                  isFalse,
                );

                // 6. Repeat cycle on primary bar -> All -> One -> Off.
                await tester.tap(repeatButton);
                await tester.pump(const Duration(milliseconds: 200));
                expect(
                  harness.audioController.currentState.repeatMode,
                  PlaybackRepeatMode.all,
                );
                await tester.tap(findTransportButtonByTooltip('Repeat All'));
                await tester.pump(const Duration(milliseconds: 200));
                expect(
                  harness.audioController.currentState.repeatMode,
                  PlaybackRepeatMode.one,
                );
                await tester.tap(findTransportButtonByTooltip('Repeat One'));
                await tester.pump(const Duration(milliseconds: 200));
                expect(
                  harness.audioController.currentState.repeatMode,
                  PlaybackRepeatMode.off,
                );

                // 7. Next track (scrubber row) -> Harder, Better, Faster, Stronger (pos 0s).
                await tester.tap(nextButton);
                await tester.pump(const Duration(milliseconds: 200));
                expect(
                  harness.audioController.currentState.currentTrack?.title,
                  'Harder, Better, Faster, Stronger',
                );
                expect(
                  harness.audioController.currentState.position,
                  Duration.zero,
                );

                // 8. Previous track (scrubber row, from pos 0s) -> returns to Digital Love.
                await tester.tap(prevButton);
                await tester.pump(const Duration(milliseconds: 200));
                expect(
                  harness.audioController.currentState.currentTrack?.title,
                  'Digital Love',
                );
              },
            );
          },
        );

        testWidgets(
          'MiniPlayerBar renders Prev / Play-Pause / Next circular PocketPodTransportButtons cleanly at 390×844',
          (tester) async {
            await runWithHarness(
              tester: tester,
              initialSettings: AppSettings(
                themePreference: themePref,
                demoLibraryEnabled: true,
                seekStepSeconds: 10,
              ),
              initialLocation: '/songs',
              preloadPlayback: true,
              preloadPosition: const Duration(seconds: 75),
              body: (harness) async {
                final miniPlayer = find.byType(MiniPlayerBar);
                expect(miniPlayer, findsOneWidget);

                final miniButtons = find.descendant(
                  of: miniPlayer,
                  matching: find.byType(PocketPodTransportButton),
                );
                expect(miniButtons, findsNWidgets(3));

                final prevButton = findTransportButtonByTooltip(
                  'Previous track',
                  within: miniPlayer,
                );
                final pauseButton = findTransportButtonByTooltip(
                  'Pause',
                  within: miniPlayer,
                );
                final nextButton = findTransportButtonByTooltip(
                  'Next track',
                  within: miniPlayer,
                );

                expect(prevButton, findsOneWidget);
                expect(pauseButton, findsOneWidget);
                expect(nextButton, findsOneWidget);
                expect(
                  tester
                      .widget<PocketPodTransportButton>(pauseButton)
                      .heroPrimary,
                  isTrue,
                );

                final prevRect = tester.getRect(prevButton);
                final pauseRect = tester.getRect(pauseButton);
                final nextRect = tester.getRect(nextButton);
                final miniRect = tester.getRect(miniPlayer);

                expect(prevRect.center.dx, lessThan(pauseRect.center.dx));
                expect(pauseRect.center.dx, lessThan(nextRect.center.dx));
                expect(miniRect.left, greaterThanOrEqualTo(0.0));
                expect(miniRect.right, lessThanOrEqualTo(390.0));
                expect(nextRect.right, lessThanOrEqualTo(miniRect.right));

                // Interactive tap checks on MiniPlayerBar circular buttons.
                await tester.tap(pauseButton);
                await tester.pump(const Duration(milliseconds: 250));
                expect(harness.audioController.currentState.isPlaying, isFalse);

                final playButton = findTransportButtonByTooltip(
                  'Play',
                  within: miniPlayer,
                );
                expect(playButton, findsOneWidget);
                await tester.tap(playButton);
                await tester.pump(const Duration(milliseconds: 250));
                expect(harness.audioController.currentState.isPlaying, isTrue);

                await tester.tap(nextButton);
                await tester.pump(const Duration(milliseconds: 250));
                expect(
                  harness.audioController.currentState.currentTrack?.title,
                  'Harder, Better, Faster, Stronger',
                );

                await tester.tap(prevButton);
                await tester.pump(const Duration(milliseconds: 250));
                expect(
                  harness.audioController.currentState.currentTrack?.title,
                  'Digital Love',
                );
              },
            );
          },
        );
      },
    );
  }

  // ===========================================================================
  // 4. Universal Persistent MiniPlayerBar Across Utility Screens
  // ===========================================================================
  group('v1.1 Universal Persistent MiniPlayerBar', () {
    const utilityRoutes = <(String route, Type screenType)>[
      ('/settings', SettingsHubScreen),
      ('/settings/folders', WatchedFoldersScreen),
      ('/equalizer', EqualizerScreen),
      ('/search', SearchResultsScreen),
    ];

    for (final (route, screenType) in utilityRoutes) {
      testWidgets(
        'renders compact MiniPlayerBar cleanly at bottom of $route at 390×844 when playing',
        (tester) async {
          await runWithHarness(
            tester: tester,
            initialSettings: const AppSettings(
              themePreference: AppThemePreference.light,
              demoLibraryEnabled: true,
            ),
            initialLocation: route,
            preloadPlayback: true,
            preloadPosition: const Duration(seconds: 45),
            body: (harness) async {
              expect(find.byType(screenType), findsOneWidget);

              final miniPlayer = find.byType(MiniPlayerBar);
              expect(miniPlayer, findsOneWidget);
              expect(
                find.descendant(
                  of: miniPlayer,
                  matching: find.text('Digital Love'),
                ),
                findsOneWidget,
              );
              expect(
                find.descendant(
                  of: miniPlayer,
                  matching: find.byType(PocketPodTransportButton),
                ),
                findsNWidgets(3),
              );

              final miniRect = tester.getRect(miniPlayer);
              expect(miniRect.left, greaterThanOrEqualTo(0.0));
              expect(miniRect.right, lessThanOrEqualTo(390.0));
              expect(miniRect.top, greaterThan(700.0));
              expect(miniRect.bottom, lessThanOrEqualTo(844.0));
            },
          );
        },
      );
    }

    testWidgets(
      'tapping MiniPlayerBar from /settings navigates directly to NowPlayingScreen',
      (tester) async {
        await runWithHarness(
          tester: tester,
          initialSettings: const AppSettings(
            themePreference: AppThemePreference.charcoal,
            demoLibraryEnabled: true,
          ),
          initialLocation: '/settings',
          preloadPlayback: true,
          preloadPosition: const Duration(seconds: 75),
          body: (harness) async {
            expect(find.byType(SettingsHubScreen), findsOneWidget);

            final miniPlayer = find.byType(MiniPlayerBar);
            expect(miniPlayer, findsOneWidget);

            final miniTitle = find.descendant(
              of: miniPlayer,
              matching: find.text('Digital Love'),
            );
            expect(miniTitle, findsOneWidget);

            await tester.tap(miniTitle);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));

            expect(find.byType(NowPlayingScreen), findsOneWidget);
            expect(find.text('Digital Love'), findsOneWidget);
            expect(find.text('Daft Punk — Discovery'), findsOneWidget);
          },
        );
      },
    );
  });
}
