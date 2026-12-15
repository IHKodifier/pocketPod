import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/data/audio/fake_audio_controller.dart';
import 'package:pocket_pod/data/audio/replay_gain_calculator.dart';

Track _buildTrack(
  String id, {
  String? title,
  int durationMs = 180000,
  double? replayGainTrackDb,
  bool isDemo = true,
}) {
  return Track(
    id: id,
    title: title ?? 'Track $id',
    artist: 'PocketPod Artist',
    album: 'PocketPod Album',
    durationMs: durationMs,
    assetPath: isDemo ? 'assets/demo_audio/$id.wav' : null,
    filePath: isDemo ? null : '/storage/music/$id.flac',
    formatLabel: isDemo ? 'WAV' : 'FLAC',
    replayGainTrackDb: replayGainTrackDb,
    dateAddedMs: 1700000000000,
    isDemo: isDemo,
  );
}

void main() {
  group('FakeAudioController playback & queue operations', () {
    late FakeAudioController controller;
    late List<Track> sampleTracks;

    setUp(() async {
      controller = FakeAudioController(random: math.Random(7));
      await controller.initialize();
      sampleTracks = <Track>[
        _buildTrack('t1', title: 'One More Time', replayGainTrackDb: -6.0),
        _buildTrack('t2', title: 'Aerodynamic', replayGainTrackDb: -3.0),
        _buildTrack('t3', title: 'Digital Love', replayGainTrackDb: 2.0),
        _buildTrack('t4', title: 'Harder Better', replayGainTrackDb: null),
      ];
    });

    tearDown(() async {
      await controller.dispose();
    });

    test('setQueueAndPlay loads tracks, sets active index, and emits state',
        () async {
      final emitted = <PlaybackStateSnapshot>[];
      final sub = controller.playbackStateStream.listen(emitted.add);

      await controller.setQueueAndPlay(sampleTracks, initialIndex: 1);
      await Future<void>.delayed(Duration.zero);

      expect(controller.currentState.queue.length, 4);
      expect(controller.currentState.currentIndex, 1);
      expect(controller.currentState.currentTrack?.id, 't2');
      expect(controller.currentState.isPlaying, isTrue);
      expect(controller.currentState.duration, const Duration(minutes: 3));
      expect(emitted, isNotEmpty);

      await sub.cancel();
    });

    test('play, pause, togglePlayPause, and stop update playback state',
        () async {
      await controller.setQueueAndPlay(sampleTracks, autoPlay: false);
      expect(controller.currentState.isPlaying, isFalse);

      await controller.play();
      expect(controller.currentState.isPlaying, isTrue);

      await controller.togglePlayPause();
      expect(controller.currentState.isPlaying, isFalse);

      await controller.togglePlayPause();
      expect(controller.currentState.isPlaying, isTrue);

      await controller.seek(const Duration(seconds: 42));
      expect(controller.currentState.position, const Duration(seconds: 42));

      await controller.stop();
      expect(controller.currentState.isPlaying, isFalse);
      expect(controller.currentState.position, Duration.zero);
    });

    test('addToQueueNext inserts immediately after active track', () async {
      await controller.setQueueAndPlay(sampleTracks, initialIndex: 1);
      final inserted = _buildTrack('t_next', title: 'Play Next Track');

      await controller.addToQueueNext(inserted);

      expect(controller.currentState.queue.length, 5);
      expect(controller.currentState.queue[2].id, 't_next');
      expect(controller.currentState.currentIndex, 1);
      expect(controller.currentState.currentTrack?.id, 't2');
    });

    test('appendToQueue adds to end without interrupting active track',
        () async {
      await controller.setQueueAndPlay(sampleTracks, initialIndex: 0);
      final appended = _buildTrack('t_end', title: 'Appended Track');

      await controller.appendToQueue(appended);

      expect(controller.currentState.queue.last.id, 't_end');
      expect(controller.currentState.currentIndex, 0);
      expect(controller.currentState.currentTrack?.id, 't1');
    });

    test('removeFromQueue shifts currentIndex accurately across positions',
        () async {
      await controller.setQueueAndPlay(sampleTracks, initialIndex: 2);

      // Removing before active index shifts currentIndex down by 1.
      await controller.removeFromQueue(0);
      expect(controller.currentState.queue.map((t) => t.id), ['t2', 't3', 't4']);
      expect(controller.currentState.currentIndex, 1);
      expect(controller.currentState.currentTrack?.id, 't3');

      // Removing after active index keeps currentIndex unchanged.
      await controller.removeFromQueue(2);
      expect(controller.currentState.queue.map((t) => t.id), ['t2', 't3']);
      expect(controller.currentState.currentIndex, 1);

      // Removing active index falls back safely within queue bounds.
      await controller.removeFromQueue(1);
      expect(controller.currentState.queue.map((t) => t.id), ['t2']);
      expect(controller.currentState.currentIndex, 0);
      expect(controller.currentState.currentTrack?.id, 't2');

      // Removing last remaining track clears queue cleanly.
      await controller.removeFromQueue(0);
      expect(controller.currentState.queue, isEmpty);
      expect(controller.currentState.currentIndex, -1);
      expect(controller.currentState.currentTrack, isNull);
      expect(controller.currentState.isPlaying, isFalse);
    });

    test('reorderQueue preserves active track identity when moving items',
        () async {
      await controller.setQueueAndPlay(sampleTracks, initialIndex: 1);

      // Move active track (t2) from index 1 to index 3.
      await controller.reorderQueue(1, 3);
      expect(
        controller.currentState.queue.map((t) => t.id),
        ['t1', 't3', 't4', 't2'],
      );
      expect(controller.currentState.currentIndex, 3);
      expect(controller.currentState.currentTrack?.id, 't2');

      // Move item before active track to index 0 -> active index unchanged.
      await controller.reorderQueue(2, 0);
      expect(
        controller.currentState.queue.map((t) => t.id),
        ['t4', 't1', 't3', 't2'],
      );
      expect(controller.currentState.currentIndex, 3);
      expect(controller.currentState.currentTrack?.id, 't2');

      // Move item from before active track to end (past active) -> active shifts left.
      await controller.reorderQueue(0, 3);
      expect(
        controller.currentState.queue.map((t) => t.id),
        ['t1', 't3', 't2', 't4'],
      );
      expect(controller.currentState.currentIndex, 2);
      expect(controller.currentState.currentTrack?.id, 't2');
    });

    test('clearUpNext preserves active track and removes upcoming items',
        () async {
      await controller.setQueueAndPlay(sampleTracks, initialIndex: 1);

      await controller.clearUpNext();

      expect(controller.currentState.queue.map((t) => t.id), ['t1', 't2']);
      expect(controller.currentState.currentIndex, 1);
      expect(controller.currentState.isPlaying, isTrue);
    });

    test('clearQueue empties entire queue and resets playback to idle',
        () async {
      await controller.setQueueAndPlay(sampleTracks, initialIndex: 2);

      await controller.clearQueue();

      expect(controller.currentState.queue, isEmpty);
      expect(controller.currentState.currentIndex, -1);
      expect(controller.currentState.currentTrack, isNull);
      expect(controller.currentState.isPlaying, isFalse);
      expect(controller.currentState.position, Duration.zero);
    });

    test('skipToPrevious restarts track when position > 3s, else goes previous',
        () async {
      await controller.setQueueAndPlay(sampleTracks, initialIndex: 2);

      // Past 3 seconds: restart current track instead of skipping backward.
      await controller.seek(const Duration(seconds: 5));
      await controller.skipToPrevious();
      expect(controller.currentState.currentIndex, 2);
      expect(controller.currentState.position, Duration.zero);

      // At <= 3 seconds: go to previous track.
      await controller.seek(const Duration(seconds: 2));
      await controller.skipToPrevious();
      expect(controller.currentState.currentIndex, 1);
      expect(controller.currentState.currentTrack?.id, 't2');
    });

    test('repeat mode cycles off -> all -> one -> off and handles completion',
        () async {
      await controller.setQueueAndPlay(sampleTracks, initialIndex: 3);
      expect(controller.currentState.repeatMode, PlaybackRepeatMode.off);

      // At end of queue with repeat off, completion stops playback.
      await controller.simulateTrackCompletion();
      expect(controller.currentState.isPlaying, isFalse);
      expect(controller.currentState.currentIndex, 3);

      // Cycle to Repeat All -> wraps back to index 0 on skipToNext & completion.
      await controller.cycleRepeatMode();
      expect(controller.currentState.repeatMode, PlaybackRepeatMode.all);
      await controller.play();
      await controller.skipToNext();
      expect(controller.currentState.currentIndex, 0);

      // Cycle to Repeat One -> completion replays same track.
      await controller.cycleRepeatMode();
      expect(controller.currentState.repeatMode, PlaybackRepeatMode.one);
      await controller.seek(const Duration(seconds: 30));
      await controller.simulateTrackCompletion();
      expect(controller.currentState.currentIndex, 0);
      expect(controller.currentState.position, Duration.zero);
      expect(controller.currentState.isPlaying, isTrue);

      // Cycle back to Repeat Off.
      await controller.cycleRepeatMode();
      expect(controller.currentState.repeatMode, PlaybackRepeatMode.off);
    });

    test('shuffle toggle traverses all tracks without duplicates', () async {
      await controller.setQueueAndPlay(sampleTracks, initialIndex: 0);
      await controller.toggleShuffle();
      expect(controller.currentState.shuffleEnabled, isTrue);

      final visited = <String>{controller.currentState.currentTrack!.id};
      for (var i = 0; i < sampleTracks.length - 1; i++) {
        await controller.skipToNext();
        visited.add(controller.currentState.currentTrack!.id);
      }

      expect(visited, {'t1', 't2', 't3', 't4'});

      await controller.toggleShuffle();
      expect(controller.currentState.shuffleEnabled, isFalse);
    });

    test('seekForward and seekBackward honor 5s / 10s / 15s / 30s intervals',
        () async {
      await controller.setQueueAndPlay(sampleTracks, initialIndex: 0);

      for (final step in AppSettings.allowedSeekSteps) {
        await controller.applySettings(AppSettings(seekStepSeconds: step));
        await controller.seek(const Duration(seconds: 60));

        await controller.seekForward();
        expect(
          controller.currentState.position,
          Duration(seconds: 60 + step),
        );

        await controller.seekBackward();
        expect(controller.currentState.position, const Duration(seconds: 60));
      }

      // Clamps safely at start (0s) and end (duration).
      await controller.applySettings(const AppSettings(seekStepSeconds: 30));
      await controller.seek(const Duration(seconds: 10));
      await controller.seekBackward();
      expect(controller.currentState.position, Duration.zero);

      await controller.seek(const Duration(seconds: 170));
      await controller.seekForward();
      expect(controller.currentState.position, const Duration(seconds: 180));
    });

    test('volume & ReplayGain setting update effectiveOutputVolume immediately',
        () async {
      await controller.setQueueAndPlay(sampleTracks, initialIndex: 0);
      await controller.setVolume(0.8);
      expect(controller.currentState.volume, 0.8);

      // Track t1 has -6.0 dB ReplayGain and ReplayGain defaults to enabled.
      final expectedWithRg = ReplayGainCalculator.computeEffectiveVolume(
        masterVolume: 0.8,
        replayGainTrackDb: -6.0,
        replayGainEnabled: true,
      );
      expect(controller.effectiveOutputVolume, closeTo(expectedWithRg, 1e-6));

      // Disabling Sound Check immediately restores unity multiplier.
      await controller.applySettings(const AppSettings(replayGainEnabled: false));
      expect(controller.effectiveOutputVolume, closeTo(0.8, 1e-6));

      // Out-of-bounds volume clamps to [0.0, 1.0].
      await controller.setVolume(1.5);
      expect(controller.currentState.volume, 1.0);
      await controller.setVolume(-0.2);
      expect(controller.currentState.volume, 0.0);
    });

    test('onTrackPlayed fires once per play session after passing 5 seconds',
        () async {
      final playedTrackIds = <String>[];
      final trackingController = FakeAudioController(
        onTrackPlayed: (track) => playedTrackIds.add(track.id),
      );
      await trackingController.initialize();
      await trackingController.setQueueAndPlay(sampleTracks, initialIndex: 0);

      // Before 5s threshold: no play recorded.
      trackingController.simulatePosition(const Duration(seconds: 4));
      expect(playedTrackIds, isEmpty);

      // Crosses 5s threshold: recorded once.
      trackingController.simulatePosition(const Duration(seconds: 5));
      trackingController.simulatePosition(const Duration(seconds: 20));
      expect(playedTrackIds, ['t1']);

      // Switching to next track starts a new play session.
      await trackingController.skipToNext();
      trackingController.simulatePosition(const Duration(seconds: 6));
      expect(playedTrackIds, ['t1', 't2']);

      // Repeat One completion starts a fresh play session for the same track.
      await trackingController.setRepeatMode(PlaybackRepeatMode.one);
      await trackingController.simulateTrackCompletion();
      trackingController.simulatePosition(const Duration(seconds: 5));
      expect(playedTrackIds, ['t1', 't2', 't2']);

      await trackingController.dispose();
    });

    test('simulateOutputDevice updates Now Playing outputDeviceLabel', () {
      expect(controller.currentState.outputDeviceLabel, 'Phone Speaker');
      controller.simulateOutputDevice('Pixel Buds Pro 2');
      expect(controller.currentState.outputDeviceLabel, 'Pixel Buds Pro 2');
    });
  });
}
