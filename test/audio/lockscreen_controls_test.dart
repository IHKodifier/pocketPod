import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/data/audio/fake_audio_controller.dart';
import 'package:pocket_pod/data/audio/pocket_pod_audio_handler.dart';

void main() {
  group('PocketPodAudioHandler.buildLockScreenControls', () {
    test(
      'returns exact 5-button 1:1 Now Playing sequence when playing',
      () {
        final controls = PocketPodAudioHandler.buildLockScreenControls(
          playing: true,
          seekStepSeconds: 10,
        );

        expect(controls, hasLength(5));

        expect(controls[0].action, MediaAction.skipToPrevious);
        expect(controls[0].androidIcon, 'drawable/ic_pp_skip_previous');
        expect(controls[0].label, 'Previous');

        expect(controls[1].action, MediaAction.custom);
        expect(
          controls[1].customAction?.name,
          PocketPodAudioHandler.customActionSeekBackward,
        );
        expect(controls[1].androidIcon, 'drawable/ic_pp_replay_10');
        expect(controls[1].label, 'Seek back 10s');

        expect(controls[2].action, MediaAction.pause);
        expect(controls[2].androidIcon, 'drawable/ic_pp_pause');
        expect(controls[2].label, 'Pause');

        expect(controls[3].action, MediaAction.custom);
        expect(
          controls[3].customAction?.name,
          PocketPodAudioHandler.customActionSeekForward,
        );
        expect(controls[3].androidIcon, 'drawable/ic_pp_forward_10');
        expect(controls[3].label, 'Seek forward 10s');

        expect(controls[4].action, MediaAction.skipToNext);
        expect(controls[4].androidIcon, 'drawable/ic_pp_skip_next');
        expect(controls[4].label, 'Next');
      },
    );

    test('switches center button cleanly between Play and Pause', () {
      final pausedControls = PocketPodAudioHandler.buildLockScreenControls(
        playing: false,
        seekStepSeconds: 10,
      );
      final playingControls = PocketPodAudioHandler.buildLockScreenControls(
        playing: true,
        seekStepSeconds: 10,
      );

      expect(pausedControls[2].action, MediaAction.play);
      expect(pausedControls[2].androidIcon, 'drawable/ic_pp_play');
      expect(pausedControls[2].label, 'Play');

      expect(playingControls[2].action, MediaAction.pause);
      expect(playingControls[2].androidIcon, 'drawable/ic_pp_pause');
      expect(playingControls[2].label, 'Pause');
    });

    test('matches ic_pp_replay_N and ic_pp_forward_N for every allowed step',
        () {
      for (final step in AppSettings.allowedSeekSteps) {
        final controls = PocketPodAudioHandler.buildLockScreenControls(
          playing: true,
          seekStepSeconds: step,
        );

        expect(controls, hasLength(5));
        expect(controls[0].action, MediaAction.skipToPrevious);
        expect(controls[0].androidIcon, 'drawable/ic_pp_skip_previous');
        expect(controls[1].action, MediaAction.custom);
        expect(controls[1].customAction?.name, 'seek_backward');
        expect(controls[1].androidIcon, 'drawable/ic_pp_replay_$step');
        expect(controls[1].label, 'Seek back ${step}s');

        expect(controls[2].action, MediaAction.pause);

        expect(controls[3].action, MediaAction.custom);
        expect(controls[3].customAction?.name, 'seek_forward');
        expect(controls[3].androidIcon, 'drawable/ic_pp_forward_$step');
        expect(controls[3].label, 'Seek forward ${step}s');

        expect(controls[4].action, MediaAction.skipToNext);
        expect(controls[4].androidIcon, 'drawable/ic_pp_skip_next');
      }
    });

    test('falls back safely to 10s icons when given an unsupported seek step',
        () {
      for (final invalidStep in <int>[-10, 0, 7, 20, 60]) {
        final controls = PocketPodAudioHandler.buildLockScreenControls(
          playing: false,
          seekStepSeconds: invalidStep,
        );

        expect(controls[1].action, MediaAction.custom);
        expect(controls[1].customAction?.name, 'seek_backward');
        expect(controls[1].androidIcon, 'drawable/ic_pp_replay_10');
        expect(controls[1].label, 'Seek back 10s');
        expect(controls[3].action, MediaAction.custom);
        expect(controls[3].customAction?.name, 'seek_forward');
        expect(controls[3].androidIcon, 'drawable/ic_pp_forward_10');
        expect(controls[3].label, 'Seek forward 10s');
      }
    });
  });

  group('AudioController.refreshTrackMetadata', () {
    test('updates active track metadata in-place without stopping playback',
        () async {
      final controller = FakeAudioController();
      await controller.initialize();

      const original = Track(
        id: 'track-1',
        title: 'Digital Love',
        artist: 'Daft Punk',
        album: 'Discovery',
        durationMs: 298000,
        assetPath: 'assets/demo_audio/track_01.wav',
        formatLabel: 'FLAC',
        dateAddedMs: 1700000000000,
        isDemo: true,
      );

      await controller.setQueueAndPlay(const <Track>[original]);
      await controller.seek(const Duration(seconds: 45));

      final edited = original.copyWith(
        title: 'Digital Love (Remastered)',
        album: 'Discovery (2026)',
      );
      await controller.refreshTrackMetadata(edited);

      expect(controller.currentState.currentTrack?.title,
          'Digital Love (Remastered)');
      expect(controller.currentState.currentTrack?.album, 'Discovery (2026)');
      expect(controller.currentState.queue.first.title,
          'Digital Love (Remastered)');
      expect(controller.currentState.isPlaying, isTrue);
      expect(controller.currentState.position, const Duration(seconds: 45));

      await controller.dispose();
    });
  });
}
