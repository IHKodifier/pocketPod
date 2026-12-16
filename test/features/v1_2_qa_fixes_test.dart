import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/core/theme/theme.dart';
import 'package:pocket_pod/core/widgets/widgets.dart';
import 'package:pocket_pod/features/player/player.dart';
import 'package:pocket_pod/features/settings/settings.dart';

import 'test_harness.dart';

void main() {
  const themes = <(String label, AppThemePreference pref, Brightness expected)>[
    ('Daylight', AppThemePreference.light, Brightness.light),
    ('Smoked Charcoal', AppThemePreference.charcoal, Brightness.dark),
  ];

  /// Pumps frames while letting real isolate-backed `sqflite_common_ffi` queries
  /// complete outside `FakeAsync` without calling `pumpAndSettle()` — safe for
  /// screens running continuous repeating animations (`VinylTurntableArtwork`,
  /// overflowing `MarqueeText`).
  Future<void> pumpSqlFrames(
    WidgetTester tester, {
    int maxRetries = 20,
    Duration stepDelay = const Duration(milliseconds: 40),
    Duration finalPump = const Duration(milliseconds: 200),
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
    bool settle = false,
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

  Finder findSwitchBySemanticLabel(String label) {
    return find.byWidgetPredicate(
      (widget) => widget is PocketPodSwitch && widget.semanticLabel == label,
      description: 'PocketPodSwitch(semanticLabel: "$label")',
    );
  }

  for (final (themeName, themePref, expectedBrightness) in themes) {
    // =========================================================================
    // 1. Settings Hub New v1.2 Controls
    // =========================================================================
    group('v1.2 Settings Hub new controls ($themeName)', () {
      testWidgets(
        'Remember Playback Position toggle, Media Button Haptics toggle, and Low/Mid/High intensity segmented control persist & disable cleanly at 390×844',
        (tester) async {
          await runWithHarness(
            tester: tester,
            initialSettings: AppSettings(
              themePreference: themePref,
              demoLibraryEnabled: true,
              rememberTrackPosition: true,
              hapticFeedbackEnabled: true,
              hapticIntensity: HapticIntensity.mid,
            ),
            initialLocation: '/settings',
            settle: true,
            body: (harness) async {
              expect(find.byType(SettingsHubScreen), findsOneWidget);
              final ctx = tester.element(find.byType(SettingsHubScreen));
              expect(Theme.of(ctx).brightness, expectedBrightness);
              expect(
                ctx.pocketPodColors.isDark,
                expectedBrightness == Brightness.dark,
              );

              final scrollable = find.byType(Scrollable).first;

              // --- Remember Playback Position ---
              await tester.scrollUntilVisible(
                find.text('Remember Playback Position'),
                140,
                scrollable: scrollable,
              );
              await tester.pumpAndSettle();

              final rememberSwitchFinder =
                  findSwitchBySemanticLabel('Remember Playback Position');
              expect(rememberSwitchFinder, findsOneWidget);
              expect(
                tester.widget<PocketPodSwitch>(rememberSwitchFinder).value,
                isTrue,
              );
              expect(harness.audioController.rememberTrackPosition, isTrue);

              // Toggle OFF -> updates widget, FakeAudioController & SharedPreferences.
              await tester.tap(rememberSwitchFinder);
              await tester.pumpAndSettle();

              expect(
                tester.widget<PocketPodSwitch>(rememberSwitchFinder).value,
                isFalse,
              );
              expect(harness.audioController.rememberTrackPosition, isFalse);
              final savedAfterRememberOff = await tester.runAsync(
                () => harness.settingsRepository.loadSettings(),
              );
              expect(savedAfterRememberOff?.rememberTrackPosition, isFalse);

              // Toggle back ON -> persists true.
              await tester.tap(rememberSwitchFinder);
              await tester.pumpAndSettle();

              expect(
                tester.widget<PocketPodSwitch>(rememberSwitchFinder).value,
                isTrue,
              );
              expect(harness.audioController.rememberTrackPosition, isTrue);
              final savedAfterRememberOn = await tester.runAsync(
                () => harness.settingsRepository.loadSettings(),
              );
              expect(savedAfterRememberOn?.rememberTrackPosition, isTrue);

              // --- Media Button Haptics & Haptic Intensity (Low / Mid / High) ---
              await tester.scrollUntilVisible(
                find.text('100% Local · No Account Required'),
                140,
                scrollable: scrollable,
              );
              await tester.pumpAndSettle();

              expect(find.text('Media Button Haptics'), findsOneWidget);
              expect(find.text('Haptic Intensity'), findsOneWidget);
              expect(find.text('Low'), findsOneWidget);
              expect(find.text('Mid'), findsOneWidget);
              expect(find.text('High'), findsOneWidget);
              expect(find.text('Disabled'), findsNothing);

              final hapticsSwitchFinder =
                  findSwitchBySemanticLabel('Media Button Haptics');
              final intensityControlFinder =
                  find.byType(PocketPodSegmentedControl<HapticIntensity>);
              expect(hapticsSwitchFinder, findsOneWidget);
              expect(intensityControlFinder, findsOneWidget);

              expect(
                tester.widget<PocketPodSwitch>(hapticsSwitchFinder).value,
                isTrue,
              );
              expect(
                tester
                    .widget<PocketPodSegmentedControl<HapticIntensity>>(
                      intensityControlFinder,
                    )
                    .selected,
                HapticIntensity.mid,
              );

              // Select Low -> Mid -> High and confirm persistence on every tap.
              await tester.tap(
                find.descendant(
                  of: intensityControlFinder,
                  matching: find.text('Low'),
                ),
              );
              await tester.pumpAndSettle();
              expect(
                tester
                    .widget<PocketPodSegmentedControl<HapticIntensity>>(
                      intensityControlFinder,
                    )
                    .selected,
                HapticIntensity.low,
              );
              final savedLow = await tester.runAsync(
                () => harness.settingsRepository.loadSettings(),
              );
              expect(savedLow?.hapticIntensity, HapticIntensity.low);

              await tester.tap(
                find.descendant(
                  of: intensityControlFinder,
                  matching: find.text('High'),
                ),
              );
              await tester.pumpAndSettle();
              expect(
                tester
                    .widget<PocketPodSegmentedControl<HapticIntensity>>(
                      intensityControlFinder,
                    )
                    .selected,
                HapticIntensity.high,
              );
              final savedHigh = await tester.runAsync(
                () => harness.settingsRepository.loadSettings(),
              );
              expect(savedHigh?.hapticIntensity, HapticIntensity.high);

              await tester.tap(
                find.descendant(
                  of: intensityControlFinder,
                  matching: find.text('Mid'),
                ),
              );
              await tester.pumpAndSettle();
              expect(
                tester
                    .widget<PocketPodSegmentedControl<HapticIntensity>>(
                      intensityControlFinder,
                    )
                    .selected,
                HapticIntensity.mid,
              );

              // Turn Media Button Haptics OFF -> intensity dims & disables cleanly.
              await tester.tap(hapticsSwitchFinder);
              await tester.pumpAndSettle();

              expect(
                tester.widget<PocketPodSwitch>(hapticsSwitchFinder).value,
                isFalse,
              );
              expect(find.text('Disabled'), findsOneWidget);

              final savedHapticsOff = await tester.runAsync(
                () => harness.settingsRepository.loadSettings(),
              );
              expect(savedHapticsOff?.hapticFeedbackEnabled, isFalse);

              final intensityOpacity = tester.widget<AnimatedOpacity>(
                find.ancestor(
                  of: intensityControlFinder,
                  matching: find.byType(AnimatedOpacity),
                ),
              );
              expect(intensityOpacity.opacity, closeTo(0.42, 0.01));

              final intensityIgnorePointer = tester.widget<IgnorePointer>(
                find
                    .ancestor(
                      of: intensityControlFinder,
                      matching: find.byType(IgnorePointer),
                    )
                    .first,
              );
              expect(intensityIgnorePointer.ignoring, isTrue);

              // Tapping a dimmed segment while disabled must NOT mutate intensity.
              await tester.tap(
                find.descendant(
                  of: intensityControlFinder,
                  matching: find.text('High'),
                ),
                warnIfMissed: false,
              );
              await tester.pumpAndSettle();
              expect(
                tester
                    .widget<PocketPodSegmentedControl<HapticIntensity>>(
                      intensityControlFinder,
                    )
                    .selected,
                HapticIntensity.mid,
              );

              // Turn Media Button Haptics back ON -> restores full opacity & input.
              await tester.tap(hapticsSwitchFinder);
              await tester.pumpAndSettle();

              expect(
                tester.widget<PocketPodSwitch>(hapticsSwitchFinder).value,
                isTrue,
              );
              expect(find.text('Disabled'), findsNothing);
              final restoredOpacity = tester.widget<AnimatedOpacity>(
                find.ancestor(
                  of: intensityControlFinder,
                  matching: find.byType(AnimatedOpacity),
                ),
              );
              expect(restoredOpacity.opacity, 1.0);

              final restoredIgnorePointer = tester.widget<IgnorePointer>(
                find
                    .ancestor(
                      of: intensityControlFinder,
                      matching: find.byType(IgnorePointer),
                    )
                    .first,
              );
              expect(restoredIgnorePointer.ignoring, isFalse);

              await tester.tap(
                find.descendant(
                  of: intensityControlFinder,
                  matching: find.text('High'),
                ),
              );
              await tester.pumpAndSettle();
              expect(
                tester
                    .widget<PocketPodSegmentedControl<HapticIntensity>>(
                      intensityControlFinder,
                    )
                    .selected,
                HapticIntensity.high,
              );
              final savedHapticsOn = await tester.runAsync(
                () => harness.settingsRepository.loadSettings(),
              );
              expect(savedHapticsOn?.hapticFeedbackEnabled, isTrue);
              expect(savedHapticsOn?.hapticIntensity, HapticIntensity.high);
            },
          );
        },
      );
    });

    // =========================================================================
    // 2. Vinyl Turntable Artwork
    // =========================================================================
    group('v1.2 Vinyl Turntable Artwork ($themeName)', () {
      testWidgets(
        'rotates smoothly while playing, stops and holds exact angle on Pause, and resumes seamlessly on Play at 390×844',
        (tester) async {
          await runWithHarness(
            tester: tester,
            initialSettings: AppSettings(
              themePreference: themePref,
              demoLibraryEnabled: true,
            ),
            initialLocation: '/now-playing',
            preloadPlayback: true,
            preloadPosition: const Duration(seconds: 42),
            settle: false,
            body: (harness) async {
              expect(find.byType(NowPlayingScreen), findsOneWidget);

              final turntableFinder = find.byType(VinylTurntableArtwork);
              expect(turntableFinder, findsOneWidget);
              expect(
                tester.widget<VinylTurntableArtwork>(turntableFinder).isPlaying,
                isTrue,
              );

              final rotationFinder = find.descendant(
                of: turntableFinder,
                matching: find.byType(RotationTransition),
              );
              expect(rotationFinder, findsOneWidget);

              // Rotation progresses continuously across frames while playing.
              final turns0 =
                  tester.widget<RotationTransition>(rotationFinder).turns.value;
              await tester.pump(const Duration(milliseconds: 600));
              final turns1 =
                  tester.widget<RotationTransition>(rotationFinder).turns.value;
              await tester.pump(const Duration(milliseconds: 600));
              final turns2 =
                  tester.widget<RotationTransition>(rotationFinder).turns.value;

              expect(turns1, greaterThan(turns0));
              expect(turns2, greaterThan(turns1));

              // Tap Pause -> vinyl stops spinning and holds its exact angle.
              await tester.tap(findTransportButtonByTooltip('Pause'));
              await tester.pump(const Duration(milliseconds: 100));

              expect(harness.audioController.currentState.isPlaying, isFalse);
              expect(
                tester.widget<VinylTurntableArtwork>(turntableFinder).isPlaying,
                isFalse,
              );

              final pausedTurns =
                  tester.widget<RotationTransition>(rotationFinder).turns.value;
              expect(pausedTurns, greaterThan(0.0));

              await tester.pump(const Duration(milliseconds: 800));
              await tester.pump(const Duration(milliseconds: 800));
              final afterWaitTurns =
                  tester.widget<RotationTransition>(rotationFinder).turns.value;
              expect(afterWaitTurns, pausedTurns);

              // Tap Play -> resumes smoothly from the held angle.
              await tester.tap(findTransportButtonByTooltip('Play'));
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 600));

              expect(harness.audioController.currentState.isPlaying, isTrue);
              expect(
                tester.widget<VinylTurntableArtwork>(turntableFinder).isPlaying,
                isTrue,
              );
              final resumedTurns =
                  tester.widget<RotationTransition>(rotationFinder).turns.value;
              expect(resumedTurns, greaterThan(pausedTurns));
            },
          );
        },
      );
    });

    // =========================================================================
    // 3. Marquee News-Ticker
    // =========================================================================
    group('v1.2 Marquee News-Ticker ($themeName)', () {
      testWidgets(
        'long track title & album scroll horizontally with zero RenderFlex overflow while short titles stay static at 390×844',
        (tester) async {
          await runWithHarness(
            tester: tester,
            initialSettings: AppSettings(
              themePreference: themePref,
              demoLibraryEnabled: true,
            ),
            initialLocation: '/now-playing',
            preloadPlayback: false,
            settle: false,
            body: (harness) async {
              const longTrack = Track(
                id: 'v12_long_marquee_track',
                title:
                    'The Grand Symphonic Overture in C Minor (24-Bit Hi-Res Audiophile Master Edition)',
                artist: 'Orchestra of the Midnight Horizon',
                album:
                    'Chronicles of the Infinite Analog Vinyl Turntable Sessions Vol. IV',
                durationMs: 285000,
                formatLabel: 'FLAC',
                bitDepth: 24,
                sampleRateHz: 96000,
                dateAddedMs: 1700000000000,
              );
              const shortTrack = Track(
                id: 'v12_short_static_track',
                title: 'Nova',
                artist: 'Air',
                album: 'Moon',
                durationMs: 195000,
                formatLabel: 'FLAC',
                bitDepth: 24,
                sampleRateHz: 96000,
                dateAddedMs: 1700000000001,
              );

              // 1. Load very long track title & album -> both MarqueeText overflow and scroll.
              await tester.runAsync(
                () => harness.audioController.setQueueAndPlay(
                  const <Track>[longTrack, shortTrack],
                  initialIndex: 0,
                  autoPlay: true,
                ),
              );
              await tester.pump();
              // Allow post-frame callback in MarqueeText to start ticker animation.
              await tester.pump(const Duration(milliseconds: 50));

              const longSubtitle =
                  'Orchestra of the Midnight Horizon — Chronicles of the Infinite Analog Vinyl Turntable Sessions Vol. IV';
              final longTitleMarquee = find.byWidgetPredicate(
                (w) => w is MarqueeText && w.text == longTrack.title,
              );
              final longSubtitleMarquee = find.byWidgetPredicate(
                (w) => w is MarqueeText && w.text == longSubtitle,
              );
              expect(longTitleMarquee, findsOneWidget);
              expect(longSubtitleMarquee, findsOneWidget);

              // Overflowing marquees build ShaderMask + OverflowBox + Transform.translate.
              expect(
                find.descendant(
                  of: longTitleMarquee,
                  matching: find.byType(ShaderMask),
                ),
                findsOneWidget,
              );
              expect(
                find.descendant(
                  of: longTitleMarquee,
                  matching: find.byType(OverflowBox),
                ),
                findsOneWidget,
              );
              expect(
                find.descendant(
                  of: longSubtitleMarquee,
                  matching: find.byType(ShaderMask),
                ),
                findsOneWidget,
              );
              expect(
                find.descendant(
                  of: longSubtitleMarquee,
                  matching: find.byType(OverflowBox),
                ),
                findsOneWidget,
              );

              double readTranslateX(Finder marqueeFinder) {
                final transformWidget = tester.widget<Transform>(
                  find.descendant(
                    of: marqueeFinder,
                    matching: find.byType(Transform),
                  ),
                );
                return transformWidget.transform.storage[12];
              }

              // Advance past the 1400ms leading startPause so scrolling begins.
              await tester.pump(const Duration(milliseconds: 1800));
              final titleTx1 = readTranslateX(longTitleMarquee);
              final subtitleTx1 = readTranslateX(longSubtitleMarquee);
              expect(titleTx1, lessThan(0.0));
              expect(subtitleTx1, lessThan(0.0));

              // Advance further and confirm both marquees keep scrolling left.
              await tester.pump(const Duration(milliseconds: 600));
              final titleTx2 = readTranslateX(longTitleMarquee);
              final subtitleTx2 = readTranslateX(longSubtitleMarquee);
              expect(titleTx2, lessThan(titleTx1));
              expect(subtitleTx2, lessThan(subtitleTx1));

              // 2. Switch to short track -> MarqueeText stays static (no ShaderMask/OverflowBox).
              await tester.runAsync(
                () => harness.audioController.skipToIndex(1),
              );
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 2000));

              final shortTitleMarquee = find.byWidgetPredicate(
                (w) => w is MarqueeText && w.text == shortTrack.title,
              );
              final shortSubtitleMarquee = find.byWidgetPredicate(
                (w) => w is MarqueeText && w.text == 'Air — Moon',
              );
              expect(shortTitleMarquee, findsOneWidget);
              expect(shortSubtitleMarquee, findsOneWidget);

              expect(
                find.descendant(
                  of: shortTitleMarquee,
                  matching: find.byType(ShaderMask),
                ),
                findsNothing,
              );
              expect(
                find.descendant(
                  of: shortTitleMarquee,
                  matching: find.byType(OverflowBox),
                ),
                findsNothing,
              );
              expect(
                find.descendant(
                  of: shortSubtitleMarquee,
                  matching: find.byType(ShaderMask),
                ),
                findsNothing,
              );
              expect(
                find.descendant(
                  of: shortSubtitleMarquee,
                  matching: find.byType(OverflowBox),
                ),
                findsNothing,
              );
              expect(find.text('Nova'), findsOneWidget);
              expect(find.text('Air — Moon'), findsOneWidget);
            },
          );
        },
      );
    });

    // =========================================================================
    // 4. Zoom Lens Scrubber
    // =========================================================================
    group('v1.2 Zoom Lens Scrubber ($themeName)', () {
      testWidgets(
        'dragging ZoomLensScrubber reveals floating Zoom Lens Timer Pill with live scrubbed timestamp and dismisses cleanly on drag end at 390×844',
        (tester) async {
          await runWithHarness(
            tester: tester,
            initialSettings: AppSettings(
              themePreference: themePref,
              demoLibraryEnabled: true,
            ),
            initialLocation: '/now-playing',
            preloadPlayback: true,
            preloadPosition: const Duration(seconds: 75),
            settle: false,
            body: (harness) async {
              expect(find.byType(NowPlayingScreen), findsOneWidget);

              final scrubberFinder = find.byType(ZoomLensScrubber);
              expect(scrubberFinder, findsOneWidget);

              final totalDuration =
                  harness.audioController.currentState.duration;
              expect(totalDuration, greaterThan(const Duration(seconds: 150)));
              final expectedTotalLabel =
                  '/ ${DurationFormatter.format(totalDuration)}';

              final lensBackdropFinder = find.descendant(
                of: scrubberFinder,
                matching: find.byType(BackdropFilter),
              );

              // Resting state: Zoom Lens Timer Pill is not mounted.
              expect(lensBackdropFinder, findsNothing);
              expect(
                find.descendant(
                  of: scrubberFinder,
                  matching: find.text(expectedTotalLabel),
                ),
                findsNothing,
              );

              // Start dragging horizontally across the ZoomLensScrubber track.
              final scrubberRect = tester.getRect(scrubberFinder);
              final startOffset = Offset(
                scrubberRect.left + scrubberRect.width * 0.25,
                scrubberRect.center.dy,
              );
              final midOffset = Offset(
                scrubberRect.left + scrubberRect.width * 0.50,
                scrubberRect.center.dy,
              );
              final targetOffset = Offset(
                scrubberRect.left + scrubberRect.width * 0.72,
                scrubberRect.center.dy,
              );

              final gesture = await tester.startGesture(startOffset);
              await tester.pump();
              await gesture.moveTo(midOffset);
              await tester.pump(const Duration(milliseconds: 60));
              await gesture.moveTo(targetOffset);
              await tester.pump(const Duration(milliseconds: 180));

              // Floating Zoom Lens Timer Pill is now visible above the scrubber
              // displaying the live scrubbed timestamp and total duration.
              expect(lensBackdropFinder, findsOneWidget);
              expect(
                find.descendant(
                  of: scrubberFinder,
                  matching: find.text(expectedTotalLabel),
                ),
                findsOneWidget,
              );

              final lensTexts = tester
                  .widgetList<Text>(
                    find.descendant(
                      of: scrubberFinder,
                      matching: find.byType(Text),
                    ),
                  )
                  .map((t) => t.data ?? '')
                  .toList(growable: false);
              expect(lensTexts, contains(expectedTotalLabel));
              final liveScrubbedTime =
                  lensTexts.firstWhere((text) => text != expectedTotalLabel);
              expect(liveScrubbedTime, matches(RegExp(r'^\d+:\d{2}$')));
              expect(
                liveScrubbedTime,
                isNot(DurationFormatter.format(const Duration(seconds: 75))),
              );

              final pillRect = tester.getRect(lensBackdropFinder);
              expect(pillRect.bottom, lessThanOrEqualTo(scrubberRect.top + 4));
              expect(pillRect.left, greaterThanOrEqualTo(0.0));
              expect(pillRect.right, lessThanOrEqualTo(390.0));

              // Release drag -> pill dismisses cleanly & audio seeks to target.
              await gesture.up();
              await tester.pump(const Duration(milliseconds: 60));
              await tester.pump(const Duration(milliseconds: 220));

              expect(lensBackdropFinder, findsNothing);
              expect(
                find.descendant(
                  of: scrubberFinder,
                  matching: find.text(expectedTotalLabel),
                ),
                findsNothing,
              );

              final finalPosMs =
                  harness.audioController.currentState.position.inMilliseconds;
              expect(
                finalPosMs,
                greaterThan((totalDuration.inMilliseconds * 0.55).round()),
              );
              expect(
                finalPosMs,
                lessThan((totalDuration.inMilliseconds * 0.90).round()),
              );
            },
          );
        },
      );
    });

    // =========================================================================
    // 5. Configurable Media Haptics + Short InkWell
    // =========================================================================
    group('v1.2 Configurable Media Haptics + Short InkWell ($themeName)', () {
      testWidgets(
        'PocketPodTransportButton wraps InkWell inside circular Material, respects hapticFeedbackEnabled toggle on media controls, and keeps Shuffle/Repeat non-haptic at 390×844',
        (tester) async {
          final hapticCalls = <Object?>[];
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            (call) async {
              if (call.method == 'HapticFeedback.vibrate') {
                hapticCalls.add(call.arguments);
              }
              return null;
            },
          );
          addTearDown(() {
            tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
              SystemChannels.platform,
              null,
            );
          });

          await runWithHarness(
            tester: tester,
            initialSettings: AppSettings(
              themePreference: themePref,
              demoLibraryEnabled: true,
              seekStepSeconds: 10,
              hapticFeedbackEnabled: true,
              hapticIntensity: HapticIntensity.high,
            ),
            initialLocation: '/now-playing',
            preloadPlayback: true,
            preloadPosition: const Duration(seconds: 60),
            settle: false,
            body: (harness) async {
              expect(find.byType(NowPlayingScreen), findsOneWidget);

              const mediaTooltips = <String>[
                'Previous track',
                'Next track',
                'Seek back 10s',
                'Pause',
                'Seek forward 10s',
              ];
              const nonMediaTooltips = <String>[
                'Shuffle Off',
                'Repeat Off',
              ];

              // Verify InkWell inside circular Material for EVERY transport button.
              for (final tooltip in <String>[
                ...mediaTooltips,
                ...nonMediaTooltips,
              ]) {
                final buttonFinder = findTransportButtonByTooltip(tooltip);
                expect(buttonFinder, findsOneWidget);
                final buttonWidget =
                    tester.widget<PocketPodTransportButton>(buttonFinder);

                final circularMaterialFinder = find.descendant(
                  of: buttonFinder,
                  matching: find.byWidgetPredicate(
                    (w) =>
                        w is Material &&
                        w.type == MaterialType.circle &&
                        w.clipBehavior == Clip.antiAlias,
                  ),
                );
                expect(
                  circularMaterialFinder,
                  findsOneWidget,
                  reason:
                      'PocketPodTransportButton("$tooltip") must render a circular anti-aliased Material',
                );

                final inkWellFinder = find.descendant(
                  of: circularMaterialFinder,
                  matching: find.byType(InkWell),
                );
                expect(
                  inkWellFinder,
                  findsOneWidget,
                  reason:
                      'PocketPodTransportButton("$tooltip") must place InkWell inside its circular Material',
                );

                final inkWell = tester.widget<InkWell>(inkWellFinder);
                expect(inkWell.customBorder, isA<CircleBorder>());
                expect(inkWell.splashFactory, InkRipple.splashFactory);
                expect(
                  inkWell.radius,
                  closeTo(buttonWidget.size * 0.56, 0.01),
                );
              }

              // With haptics ON (High): media buttons have enableHaptics & hapticEnabled == true;
              // Shuffle & Repeat always have enableHaptics == false.
              for (final tooltip in mediaTooltips) {
                final btn = tester.widget<PocketPodTransportButton>(
                  findTransportButtonByTooltip(tooltip),
                );
                expect(btn.enableHaptics, isTrue);
                expect(btn.hapticEnabled, isTrue);
                expect(btn.hapticIntensity, HapticIntensity.high);
              }
              for (final tooltip in nonMediaTooltips) {
                final btn = tester.widget<PocketPodTransportButton>(
                  findTransportButtonByTooltip(tooltip),
                );
                expect(btn.enableHaptics, isFalse);
              }

              // Tapping a media button fires heavyImpact; Shuffle/Repeat fire zero haptics.
              hapticCalls.clear();
              await tester.tap(findTransportButtonByTooltip('Seek forward 10s'));
              await tester.pump(const Duration(milliseconds: 120));
              expect(hapticCalls, const <Object?>[
                'HapticFeedbackType.heavyImpact',
              ]);

              hapticCalls.clear();
              await tester.tap(findTransportButtonByTooltip('Shuffle Off'));
              await tester.pump(const Duration(milliseconds: 120));
              await tester.tap(findTransportButtonByTooltip('Repeat Off'));
              await tester.pump(const Duration(milliseconds: 120));
              expect(hapticCalls, isEmpty);
            },
          );

          // Second pass: toggle Media Button Haptics OFF in Settings Hub and
          // verify both MiniPlayerBar & NowPlayingScreen reflect hapticEnabled == false.
          await runWithHarness(
            tester: tester,
            initialSettings: AppSettings(
              themePreference: themePref,
              demoLibraryEnabled: true,
              seekStepSeconds: 10,
              hapticFeedbackEnabled: true,
              hapticIntensity: HapticIntensity.high,
            ),
            initialLocation: '/settings',
            preloadPlayback: true,
            preloadPosition: const Duration(seconds: 60),
            settle: false,
            body: (harness) async {
              expect(find.byType(SettingsHubScreen), findsOneWidget);

              final miniPlayer = find.byType(MiniPlayerBar);
              expect(miniPlayer, findsOneWidget);
              expect(
                tester
                    .widget<PocketPodTransportButton>(
                      findTransportButtonByTooltip('Pause', within: miniPlayer),
                    )
                    .hapticEnabled,
                isTrue,
              );

              // Scroll to Media Button Haptics and turn it OFF.
              await tester.scrollUntilVisible(
                find.text('100% Local · No Account Required'),
                140,
                scrollable: find.byType(Scrollable).first,
              );
              await tester.pump(const Duration(milliseconds: 200));

              final hapticsSwitch =
                  findSwitchBySemanticLabel('Media Button Haptics');
              expect(hapticsSwitch, findsOneWidget);
              await tester.tap(hapticsSwitch);
              await tester.pump(const Duration(milliseconds: 250));

              // MiniPlayerBar immediately updates hapticEnabled to false.
              for (final tooltip in const <String>[
                'Previous track',
                'Pause',
                'Next track',
              ]) {
                final btn = tester.widget<PocketPodTransportButton>(
                  findTransportButtonByTooltip(tooltip, within: miniPlayer),
                );
                expect(btn.enableHaptics, isTrue);
                expect(btn.hapticEnabled, isFalse);
              }

              // Open Now Playing and verify every media button has hapticEnabled == false
              // (while Shuffle/Repeat remain enableHaptics == false) and fires zero haptics.
              await tester.tap(find.byTooltip('Open Now Playing'));
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 400));

              expect(find.byType(NowPlayingScreen), findsOneWidget);

              for (final tooltip in const <String>[
                'Previous track',
                'Next track',
                'Seek back 10s',
                'Pause',
                'Seek forward 10s',
              ]) {
                final btn = tester.widget<PocketPodTransportButton>(
                  findTransportButtonByTooltip(tooltip),
                );
                expect(btn.enableHaptics, isTrue);
                expect(btn.hapticEnabled, isFalse);
              }
              for (final tooltip in const <String>[
                'Shuffle Off',
                'Repeat Off',
              ]) {
                final btn = tester.widget<PocketPodTransportButton>(
                  findTransportButtonByTooltip(tooltip),
                );
                expect(btn.enableHaptics, isFalse);
              }

              hapticCalls.clear();
              await tester.tap(findTransportButtonByTooltip('Seek forward 10s'));
              await tester.pump(const Duration(milliseconds: 120));
              await tester.tap(findTransportButtonByTooltip('Pause'));
              await tester.pump(const Duration(milliseconds: 120));
              await tester.tap(findTransportButtonByTooltip('Next track'));
              await tester.pump(const Duration(milliseconds: 120));
              expect(hapticCalls, isEmpty);
            },
          );
        },
      );
    });
  }
}
