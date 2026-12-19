import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/core/theme/theme.dart';
import 'package:pocket_pod/data/db/db.dart';
import 'package:pocket_pod/features/library/library.dart';
import 'package:pocket_pod/features/player/player.dart';
import 'package:pocket_pod/features/playlists/playlists.dart';
import 'package:pocket_pod/features/search/search.dart';
import 'package:pocket_pod/features/settings/settings.dart';

import 'test_harness.dart';

void main() {
  const themes = <(String label, AppThemePreference pref, Brightness expected)>[
    ('Daylight', AppThemePreference.light, Brightness.light),
    ('Smoked Charcoal', AppThemePreference.charcoal, Brightness.dark),
  ];

  for (final (themeName, themePref, expectedBrightness) in themes) {
    group('All 13 screens render cleanly in $themeName ($themePref)', () {
      Future<void> verifyScreen({
        required WidgetTester tester,
        required String route,
        required Type screenType,
        bool preloadPlayback = false,
        Duration? preloadPosition,
        bool settle = true,
        required Future<void> Function(WidgetTester tester) assertions,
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
              initialSettings: AppSettings(
                themePreference: themePref,
                demoLibraryEnabled: true,
              ),
              seedDemo: true,
              preloadPlayback: preloadPlayback,
              preloadPosition: preloadPosition,
            ),
          );
          final activeHarness = harness!;

          await tester.pumpWidget(
            activeHarness.buildApp(initialLocation: route),
          );
          await pumpWithSql(tester, settle: settle);

          expect(find.byType(screenType), findsOneWidget);

          final ctx = tester.element(find.byType(screenType));
          expect(Theme.of(ctx).brightness, expectedBrightness);
          expect(
            ctx.pocketPodColors.isDark,
            expectedBrightness == Brightness.dark,
          );

          await assertions(tester);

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

      testWidgets('1. ArtistsScreen (/artists)', (tester) async {
        await verifyScreen(
          tester: tester,
          route: '/artists',
          screenType: ArtistsScreen,
          assertions: (tester) async {
            expect(find.text('Daft Punk'), findsOneWidget);
            expect(find.text('Air'), findsOneWidget);
            expect(find.text('Justice'), findsOneWidget);
            expect(find.text('Radiohead'), findsOneWidget);
          },
        );
      });

      testWidgets('2. ArtistDetailScreen (/artists/Daft%20Punk)',
          (tester) async {
        await verifyScreen(
          tester: tester,
          route: '/artists/Daft%20Punk',
          screenType: ArtistDetailScreen,
          assertions: (tester) async {
            expect(find.text('Daft Punk'), findsAtLeastNWidgets(1));
            expect(find.text('Play All'), findsOneWidget);
            expect(find.text('Shuffle'), findsOneWidget);
            expect(find.text('Discovery'), findsAtLeastNWidgets(1));
            expect(find.text('One More Time'), findsOneWidget);
          },
        );
      });

      testWidgets('3. AlbumsGridScreen (/albums)', (tester) async {
        await verifyScreen(
          tester: tester,
          route: '/albums',
          screenType: AlbumsGridScreen,
          assertions: (tester) async {
            expect(find.text('A–Z'), findsOneWidget);
            expect(find.text('Bankrupt!'), findsAtLeastNWidgets(1));
            expect(find.text('Discovery'), findsAtLeastNWidgets(1));
          },
        );
      });

      testWidgets(
        '4. AlbumDetailScreen (/albums/Daft%20Punk/Discovery)',
        (tester) async {
          await verifyScreen(
            tester: tester,
            route: '/albums/Daft%20Punk/Discovery',
            screenType: AlbumDetailScreen,
            assertions: (tester) async {
              expect(find.text('Discovery'), findsAtLeastNWidgets(1));
              expect(find.text('Daft Punk'), findsAtLeastNWidgets(1));
              expect(find.text('One More Time'), findsOneWidget);
              expect(find.text('Digital Love'), findsOneWidget);
              expect(find.text('Play'), findsOneWidget);
              expect(find.text('Shuffle'), findsOneWidget);
            },
          );
        },
      );

      testWidgets('5. SongsListScreen (/songs)', (tester) async {
        await verifyScreen(
          tester: tester,
          route: '/songs',
          screenType: SongsListScreen,
          assertions: (tester) async {
            expect(find.text('Shuffle All'), findsOneWidget);
            expect(find.text('Aerodynamic'), findsOneWidget);
            expect(find.text('All I Need'), findsOneWidget);
          },
        );
      });

      testWidgets('6. SearchResultsScreen (/search)', (tester) async {
        await verifyScreen(
          tester: tester,
          route: '/search',
          screenType: SearchResultsScreen,
          assertions: (tester) async {
            expect(find.text('Library'), findsOneWidget);
            expect(find.text('Cancel'), findsOneWidget);
            expect(find.text('All'), findsOneWidget);
            expect(find.text('Songs'), findsOneWidget);
            expect(find.text('Artists'), findsOneWidget);
            expect(find.text('Albums'), findsOneWidget);
            expect(find.text('Playlists'), findsOneWidget);
          },
        );
      });

      testWidgets('7. NowPlayingScreen (/now-playing)', (tester) async {
        await verifyScreen(
          tester: tester,
          route: '/now-playing',
          screenType: NowPlayingScreen,
          preloadPlayback: true,
          preloadPosition: const Duration(seconds: 75),
          settle: false,
          assertions: (tester) async {
            expect(find.text('Digital Love'), findsOneWidget);
            expect(find.text('Daft Punk — Discovery'), findsOneWidget);
            expect(find.text('24-BIT · FLAC'), findsOneWidget);
            expect(find.text('3 of 5'), findsOneWidget);
            expect(find.byType(Slider), findsNWidgets(2));
          },
        );
      });

      testWidgets('8. UpNextQueueScreen (/queue)', (tester) async {
        await verifyScreen(
          tester: tester,
          route: '/queue',
          screenType: UpNextQueueScreen,
          preloadPlayback: true,
          preloadPosition: const Duration(seconds: 30),
          assertions: (tester) async {
            expect(find.text('Up Next'), findsOneWidget);
            expect(find.text('NOW PLAYING'), findsOneWidget);
            expect(find.text('Digital Love'), findsOneWidget);
            expect(
              find.text('Harder, Better, Faster, Stronger'),
              findsOneWidget,
            );
            expect(find.text('Something About Us'), findsOneWidget);
            expect(find.text('Save as Playlist'), findsOneWidget);
            expect(find.text('Clear'), findsOneWidget);
          },
        );
      });

      testWidgets(
        '9. EqualizerScreen (/equalizer) shows 5 real hardware bands & presets',
        (tester) async {
          await verifyScreen(
            tester: tester,
            route: '/equalizer',
            screenType: EqualizerScreen,
            assertions: (tester) async {
              expect(find.text('Equalizer'), findsAtLeastNWidgets(1));

              // Exactly 5 genuine hardware EQ bands (60Hz..14kHz).
              expect(find.text('60Hz'), findsOneWidget);
              expect(find.text('230Hz'), findsOneWidget);
              expect(find.text('910Hz'), findsOneWidget);
              expect(find.text('3.6kHz'), findsOneWidget);
              expect(find.text('14kHz'), findsOneWidget);
              expect(find.byType(Slider), findsNWidgets(5));

              // Verify NO fake 10-band controls or fake preamp.
              expect(find.text('31Hz'), findsNothing);
              expect(find.text('32Hz'), findsNothing);
              expect(find.text('16kHz'), findsNothing);
              expect(find.textContaining('Preamp'), findsNothing);
              expect(find.textContaining('preamp'), findsNothing);

              // Scroll to inspect built-in presets.
              final eqScroll = find.byType(SingleChildScrollView);
              await tester.drag(eqScroll, const Offset(0, -350));
              await tester.pumpAndSettle();

              expect(find.text('Flat'), findsAtLeastNWidgets(1));
              expect(find.text('Rock'), findsAtLeastNWidgets(1));
              expect(find.text('Acoustic'), findsAtLeastNWidgets(1));
              expect(find.text('Bass Boost'), findsAtLeastNWidgets(1));
              expect(find.text('Jazz'), findsAtLeastNWidgets(1));
              expect(find.text('Vocal'), findsAtLeastNWidgets(1));
              expect(find.text('Electronic'), findsAtLeastNWidgets(1));
            },
          );
        },
      );

      testWidgets('10. PlaylistsScreen (/playlists)', (tester) async {
        await verifyScreen(
          tester: tester,
          route: '/playlists',
          screenType: PlaylistsScreen,
          assertions: (tester) async {
            expect(find.text('On-The-Go'), findsOneWidget);
            expect(find.text('Top 25 Most Played'), findsOneWidget);
            expect(find.text('Recently Added'), findsOneWidget);

            // Scroll down so all seeded custom & .m3u8 playlists are in view.
            await tester.drag(
              find.byType(ListView).first,
              const Offset(0, -240),
            );
            await tester.pumpAndSettle();

            expect(find.text('Late Night Synth'), findsOneWidget);
            expect(find.text('Roadtrip Lossless'), findsOneWidget);
            expect(find.text('.M3U8'), findsOneWidget);
            expect(find.text('Acoustic Mornings'), findsOneWidget);
          },
        );
      });

      testWidgets(
        '11. PlaylistDetailScreen (/playlists/${PocketPodDatabase.onTheGoPlaylistId})',
        (tester) async {
          await verifyScreen(
            tester: tester,
            route: '/playlists/${PocketPodDatabase.onTheGoPlaylistId}',
            screenType: PlaylistDetailScreen,
            assertions: (tester) async {
              expect(find.text('On-The-Go'), findsAtLeastNWidgets(1));
              expect(find.text('Digital Love'), findsOneWidget);
              expect(
                find.text('Harder, Better, Faster, Stronger'),
                findsOneWidget,
              );
              expect(find.text('Play'), findsOneWidget);
              expect(find.text('Shuffle'), findsOneWidget);
              expect(find.text('Add Songs'), findsOneWidget);
            },
          );
        },
      );

      testWidgets(
        '12. SettingsHubScreen (/settings) matches PocketPod v1.3.0 compliance',
        (tester) async {
          await verifyScreen(
            tester: tester,
            route: '/settings',
            screenType: SettingsHubScreen,
            assertions: (tester) async {
              expect(find.text('Settings'), findsOneWidget);
              expect(find.text('PocketPod · v1.3.0'), findsOneWidget);
              expect(find.text('Watched Folders'), findsOneWidget);
              expect(find.text('Demo Library'), findsOneWidget);
              expect(find.text('Equalizer (EQ)'), findsOneWidget);
              expect(find.text('Seek Step Interval'), findsOneWidget);

              // Strictly forbidden legacy copy must never appear.
              expect(find.textContaining('Shake'), findsNothing);
              expect(find.textContaining('shake'), findsNothing);
              expect(find.textContaining('v2.6'), findsNothing);
              expect(find.textContaining('iPod'), findsNothing);

              await tester.scrollUntilVisible(
                find.text('100% Local · No Account Required'),
                150,
                scrollable: find.byType(Scrollable).first,
              );
              await tester.pumpAndSettle();

              expect(find.text('Theme Mode'), findsOneWidget);
              expect(find.text('Light'), findsOneWidget);
              expect(find.text('System'), findsOneWidget);
              expect(find.text('About PocketPod'), findsOneWidget);
              expect(
                find.text('100% Local · No Account Required'),
                findsOneWidget,
              );
              expect(find.textContaining('Shake'), findsNothing);
              expect(find.textContaining('v2.6'), findsNothing);
            },
          );
        },
      );

      testWidgets('13. WatchedFoldersScreen (/settings/folders)',
          (tester) async {
        await verifyScreen(
          tester: tester,
          route: '/settings/folders',
          screenType: WatchedFoldersScreen,
          assertions: (tester) async {
            expect(find.text('Watched Folders'), findsOneWidget);
            expect(find.text('+ Add Folder'), findsOneWidget);
            expect(find.text('Rescan All'), findsOneWidget);
            expect(find.text('Internal Storage / Music'), findsOneWidget);
            expect(find.text('SD Card / Lossless FLAC'), findsOneWidget);

            await tester.scrollUntilVisible(
              find.text('Auto-scan on USB / MTP drop'),
              150,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();

            expect(find.text('USB OTG / Laptop Sync'), findsOneWidget);
            expect(find.text('Auto-scan on USB / MTP drop'), findsOneWidget);
          },
        );
      });
    });
  }
}
