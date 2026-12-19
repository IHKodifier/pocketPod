import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_pod/core/app_info.dart';
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/core/services/platform_bridge.dart';
import 'package:pocket_pod/features/settings/settings.dart';

import 'test_harness.dart';

void main() {
  setUpAll(ensurePocketPodTestEnvironment);

  tearDown(() {
    PocketPodPlatformBridge.debugExternalUrlLauncher = null;
    PocketPodPlatformBridge.debugBackgroundHapticHandler = null;
  });

  group('AboutScreen & Settings Hub entry point (v1.3.0)', () {
    for (final themePref in const [
      AppThemePreference.light,
      AppThemePreference.charcoal,
    ]) {
      testWidgets(
        'renders AboutScreen cleanly in ${themePref.name} mode with v1.3.0 & GPL v3.0',
        (tester) async {
          configureMobileViewport(tester);
          late PocketPodTestHarness harness;
          await tester.runAsync(() async {
            harness = await PocketPodTestHarness.create(
              initialSettings: AppSettings(themePreference: themePref),
            );
          });
          addTearDown(() async {
            await tester.runAsync(harness.dispose);
          });

          await tester.pumpWidget(
            harness.buildApp(initialLocation: '/settings/about'),
          );
          await pumpWithSql(tester);

          expect(find.byType(AboutScreen), findsOneWidget);
          expect(find.text('About'), findsOneWidget);
          expect(find.text('Settings'), findsOneWidget);
          expect(find.text(PocketPodAppInfo.appName), findsOneWidget);
          expect(find.text('v1.3.0'), findsOneWidget);
          expect(find.text(PocketPodAppInfo.authorName), findsOneWidget);
          expect(find.text(PocketPodAppInfo.authorEmail), findsOneWidget);
          expect(
            find.text(PocketPodAppInfo.githubProfileDisplay),
            findsOneWidget,
          );
          expect(find.text(PocketPodAppInfo.repoDisplay), findsOneWidget);
          expect(find.text('GNU GPL v3.0'), findsOneWidget);
          expect(find.text('GPLv3'), findsOneWidget);
          expect(find.text('Offline & Private'), findsOneWidget);

          await tester.scrollUntilVisible(
            find.text(PocketPodAppInfo.copyright),
            120,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(find.text(PocketPodAppInfo.copyright), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'navigates from SettingsHubScreen About PocketPod tile to AboutScreen and back',
      (tester) async {
        configureMobileViewport(tester);
        late PocketPodTestHarness harness;
        await tester.runAsync(() async {
          harness = await PocketPodTestHarness.create();
        });
        addTearDown(() async {
          await tester.runAsync(harness.dispose);
        });

        await tester.pumpWidget(
          harness.buildApp(initialLocation: '/settings'),
        );
        await pumpWithSql(tester);

        expect(find.byType(SettingsHubScreen), findsOneWidget);
        expect(find.text('PocketPod · v1.3.0'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('About PocketPod'),
          160,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('About PocketPod'));
        await tester.pumpAndSettle();

        expect(find.byType(AboutScreen), findsOneWidget);
        expect(find.text('Ihtiram Khattak'), findsOneWidget);

        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();

        expect(find.byType(SettingsHubScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'launches Email, GitHub Profile, and App Repository links via platform bridge',
      (tester) async {
        final launchedUrls = <String>[];
        PocketPodPlatformBridge.debugExternalUrlLauncher = (url) async {
          launchedUrls.add(url);
          return true;
        };

        configureMobileViewport(tester);
        late PocketPodTestHarness harness;
        await tester.runAsync(() async {
          harness = await PocketPodTestHarness.create();
        });
        addTearDown(() async {
          await tester.runAsync(harness.dispose);
        });

        await tester.pumpWidget(
          harness.buildApp(initialLocation: '/settings/about'),
        );
        await pumpWithSql(tester);

        await tester.tap(find.text(PocketPodAppInfo.authorEmail));
        await tester.pumpAndSettle();

        await tester.tap(find.text(PocketPodAppInfo.githubProfileDisplay));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text(PocketPodAppInfo.repoDisplay),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text(PocketPodAppInfo.repoDisplay));
        await tester.pumpAndSettle();

        expect(launchedUrls, const <String>[
          PocketPodAppInfo.authorEmailUri,
          PocketPodAppInfo.githubProfileUrl,
          PocketPodAppInfo.repoUrl,
        ]);
      },
    );

    testWidgets(
      'opens GNU GPL v3.0 license sheet and Offline & Private sheet',
      (tester) async {
        configureMobileViewport(tester);
        late PocketPodTestHarness harness;
        await tester.runAsync(() async {
          harness = await PocketPodTestHarness.create();
        });
        addTearDown(() async {
          await tester.runAsync(harness.dispose);
        });

        await tester.pumpWidget(
          harness.buildApp(initialLocation: '/settings/about'),
        );
        await pumpWithSql(tester);

        await tester.scrollUntilVisible(
          find.text('Offline & Private'),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('GNU GPL v3.0'));
        await tester.pumpAndSettle();
        expect(find.text('Copyleft Free Software License'), findsOneWidget);
        expect(find.text('View Full GPL v3.0 License'), findsOneWidget);
        expect(find.text('Third-Party Open-Source Notices'), findsOneWidget);

        Navigator.of(tester.element(find.text('Copyleft Free Software License')))
            .pop();
        await tester.pumpAndSettle();

        await tester.tap(find.text('Offline & Private'));
        await tester.pumpAndSettle();
        expect(find.text('Offline & Private by Design'), findsOneWidget);
        expect(find.text('No Internet Access Required'), findsOneWidget);
        expect(find.text('100% On-Device Library'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
