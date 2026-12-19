import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/core/services/external_audio_service.dart';
import 'package:pocket_pod/core/services/platform_bridge.dart';

import 'test_harness.dart';

void main() {
  ensurePocketPodTestEnvironment();

  tearDown(() {
    PocketPodPlatformBridge.debugInitialAudioIntentLoader = null;
    PocketPodPlatformBridge.debugShareAudioFileHandler = null;
  });

  group('IncomingAudioFile & ExternalAudioService', () {
    test('IncomingAudioFile.fromMap validates path and parses fields', () {
      expect(IncomingAudioFile.fromMap(null), isNull);
      expect(IncomingAudioFile.fromMap({'filePath': '   '}), isNull);

      final parsed = IncomingAudioFile.fromMap({
        'filePath': '/storage/emulated/0/Music/test_song.mp3',
        'displayName': 'test_song.mp3',
        'mimeType': 'audio/mpeg',
        'sizeBytes': 123456,
      });

      expect(parsed, isNotNull);
      expect(parsed!.filePath, '/storage/emulated/0/Music/test_song.mp3');
      expect(parsed.displayName, 'test_song.mp3');
      expect(parsed.mimeType, 'audio/mpeg');
      expect(parsed.sizeBytes, 123456);
    });

    test('buildTrackFromIncomingFile falls back cleanly to filename', () async {
      final track = await ExternalAudioService.buildTrackFromIncomingFile(
        const IncomingAudioFile(
          filePath: '/nonexistent/my_demo_track.mp3',
          displayName: 'my_demo_track.mp3',
          mimeType: 'audio/mpeg',
          sizeBytes: 4200,
        ),
      );

      expect(track.title, 'my demo track');
      expect(track.artist, 'Unknown Artist');
      expect(track.album, 'External File');
      expect(track.formatLabel, 'MP3');
      expect(track.mimeType, 'audio/mpeg');
      expect(track.fileSizeBytes, 4200);
    });

    test('shareTrack delegates local file to platform bridge', () async {
      String? sharedPath;
      String? sharedMime;
      String? sharedTitle;

      PocketPodPlatformBridge.debugShareAudioFileHandler = ({
        required String filePath,
        String? mimeType,
        String? title,
        String? text,
      }) async {
        sharedPath = filePath;
        sharedMime = mimeType;
        sharedTitle = title;
        return true;
      };

      const track = Track(
        id: 't1',
        title: 'Midnight Signal',
        artist: 'Pocket Artists',
        album: 'Night Tapes',
        durationMs: 180000,
        filePath: '/storage/emulated/0/Music/midnight.mp3',
        mimeType: 'audio/mpeg',
        formatLabel: 'MP3',
        dateAddedMs: 0,
      );

      final ok = await ExternalAudioService.shareTrack(track);
      expect(ok, isTrue);
      expect(sharedPath, '/storage/emulated/0/Music/midnight.mp3');
      expect(sharedMime, 'audio/mpeg');
      expect(sharedTitle, 'Midnight Signal — Pocket Artists');
    });
  });

  group('NowPlayingScreen share button & incoming intent', () {
    testWidgets('tapping Share Track button invokes share bridge', (
      tester,
    ) async {
      configureMobileViewport(tester);

      String? sharedTitle;
      PocketPodPlatformBridge.debugShareAudioFileHandler = ({
        required String filePath,
        String? mimeType,
        String? title,
        String? text,
      }) async {
        sharedTitle = title;
        return true;
      };

      PocketPodTestHarness? harness;
      try {
        harness = await tester.runAsync(
          () => PocketPodTestHarness.create(seedDemo: true),
        );
        final activeHarness = harness!;

        const sampleTrack = Track(
          id: 'share_test_1',
          title: 'Daybreak',
          artist: 'Signal Band',
          album: 'Dawn EP',
          durationMs: 195000,
          filePath: '/storage/emulated/0/Music/daybreak.mp3',
          mimeType: 'audio/mpeg',
          formatLabel: 'MP3',
          dateAddedMs: 0,
        );

        await activeHarness.audioController.setQueueAndPlay(
          [sampleTrack],
          initialIndex: 0,
          autoPlay: false,
        );

        await tester.pumpWidget(
          activeHarness.buildApp(initialLocation: '/now-playing'),
        );
        await pumpWithSql(tester, settle: false);

        final shareFinder = find.byTooltip('Share Track');
        expect(shareFinder, findsOneWidget);

        await tester.tap(shareFinder);
        await tester.pump();

        expect(sharedTitle, 'Daybreak — Signal Band');
      } finally {
        if (harness != null) {
          await tester.runAsync(harness.dispose);
        }
      }
    });

    testWidgets('initial incoming audio intent plays and opens Now Playing', (
      tester,
    ) async {
      configureMobileViewport(tester);

      PocketPodPlatformBridge.debugInitialAudioIntentLoader = () async {
        return const IncomingAudioFile(
          filePath: '/storage/emulated/0/Download/voice_memo.mp3',
          displayName: 'voice_memo.mp3',
          mimeType: 'audio/mpeg',
        );
      };

      PocketPodTestHarness? harness;
      try {
        harness = await tester.runAsync(
          () => PocketPodTestHarness.create(seedDemo: true),
        );
        final activeHarness = harness!;

        await tester.pumpWidget(
          activeHarness.buildApp(initialLocation: '/songs'),
        );
        await pumpWithSql(tester, settle: false);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          activeHarness.audioController.currentState.currentTrack?.title,
          'voice memo',
        );
        expect(find.byTooltip('Share Track'), findsOneWidget);
        expect(find.byIcon(Icons.share_rounded), findsOneWidget);
      } finally {
        if (harness != null) {
          await tester.runAsync(harness.dispose);
        }
      }
    });
  });
}