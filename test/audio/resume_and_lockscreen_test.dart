import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/core/services/platform_bridge.dart';
import 'package:pocket_pod/data/audio/fake_audio_controller.dart';
import 'package:pocket_pod/data/audio/just_audio_controller.dart';
import 'package:pocket_pod/data/audio/pocket_pod_audio_handler.dart';

Track _track(
  String id, {
  String? title,
  int durationMs = 240000,
  int lastPositionMs = 0,
}) {
  return Track(
    id: id,
    title: title ?? 'Track $id',
    artist: 'Daft Punk',
    album: 'Discovery',
    durationMs: durationMs,
    assetPath: 'assets/demo_audio/$id.wav',
    formatLabel: 'FLAC',
    dateAddedMs: 1700000000000,
    isDemo: true,
    lastPositionMs: lastPositionMs,
  );
}

/// Lightweight in-memory [AudioPlayer] stub for testing [PocketPodAudioHandler]
/// and [JustAudioController] end-to-end without Android platform channels.
class _StubAudioPlayer implements AudioPlayer {
  final StreamController<PlaybackEvent> _playbackEventController =
      StreamController<PlaybackEvent>.broadcast();
  final StreamController<bool> _playingController =
      StreamController<bool>.broadcast();
  final StreamController<int?> _currentIndexController =
      StreamController<int?>.broadcast();
  final StreamController<Duration?> _durationController =
      StreamController<Duration?>.broadcast();
  final StreamController<ProcessingState> _processingStateController =
      StreamController<ProcessingState>.broadcast();
  final StreamController<SequenceState> _sequenceStateController =
      StreamController<SequenceState>.broadcast();
  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();
  final StreamController<PositionDiscontinuity> _discontinuityController =
      StreamController<PositionDiscontinuity>.broadcast();

  List<AudioSource> _sources = <AudioSource>[];
  int? _currentIndex;
  Duration _position = Duration.zero;
  Duration? _duration;
  bool _playing = false;
  LoopMode _loopMode = LoopMode.off;
  bool _shuffleModeEnabled = false;
  ProcessingState _processingState = ProcessingState.idle;
  double _volume = 1.0;

  Duration? lastInitialPositionPassed;
  final List<(Duration?, int?)> seekCalls = <(Duration?, int?)>[];

  @override
  Stream<PlaybackEvent> get playbackEventStream =>
      _playbackEventController.stream;

  @override
  Stream<bool> get playingStream => _playingController.stream;

  @override
  Stream<int?> get currentIndexStream => _currentIndexController.stream;

  @override
  Stream<Duration?> get durationStream => _durationController.stream;

  @override
  Stream<ProcessingState> get processingStateStream =>
      _processingStateController.stream;

  @override
  Stream<SequenceState> get sequenceStateStream =>
      _sequenceStateController.stream;

  @override
  Stream<Duration> get positionStream => _positionController.stream;

  @override
  Stream<PositionDiscontinuity> get positionDiscontinuityStream =>
      _discontinuityController.stream;

  @override
  PlaybackEvent get playbackEvent => PlaybackEvent(
        processingState: _processingState,
        updatePosition: _position,
        bufferedPosition: _duration ?? Duration.zero,
        duration: _duration,
        currentIndex: _currentIndex,
      );

  @override
  bool get playing => _playing;

  @override
  int? get currentIndex => _currentIndex;

  @override
  Duration get position => _position;

  @override
  Duration get bufferedPosition => _duration ?? Duration.zero;

  @override
  Duration? get duration => _duration;

  @override
  double get speed => 1.0;

  @override
  double get volume => _volume;

  @override
  LoopMode get loopMode => _loopMode;

  @override
  bool get shuffleModeEnabled => _shuffleModeEnabled;

  @override
  ProcessingState get processingState => _processingState;

  @override
  List<int> get effectiveIndices =>
      List<int>.generate(_sources.length, (i) => i);

  @override
  int? get nextIndex {
    final idx = _currentIndex;
    if (idx == null || _sources.isEmpty) return null;
    if (_loopMode == LoopMode.one) return idx;
    if (idx + 1 < _sources.length) return idx + 1;
    if (_loopMode == LoopMode.all) return 0;
    return null;
  }

  @override
  int? get previousIndex {
    final idx = _currentIndex;
    if (idx == null || _sources.isEmpty) return null;
    if (_loopMode == LoopMode.one) return idx;
    if (idx - 1 >= 0) return idx - 1;
    if (_loopMode == LoopMode.all) return _sources.length - 1;
    return null;
  }

  @override
  bool get hasNext => nextIndex != null;

  @override
  bool get hasPrevious => previousIndex != null;

  @override
  Future<Duration?> setAudioSources(
    List<AudioSource> audioSources, {
    bool preload = true,
    int? initialIndex,
    Duration? initialPosition,
    ShuffleOrder? shuffleOrder,
  }) async {
    _sources = List<AudioSource>.from(audioSources);
    _currentIndex =
        audioSources.isEmpty ? null : (initialIndex ?? 0).clamp(0, audioSources.length - 1);
    _position = initialPosition ?? Duration.zero;
    lastInitialPositionPassed = initialPosition;
    _duration = _extractDurationForIndex(_currentIndex);
    _processingState =
        audioSources.isEmpty ? ProcessingState.idle : ProcessingState.ready;
    _emitAll();
    return _duration;
  }

  @override
  Future<void> clearAudioSources() async {
    _sources = <AudioSource>[];
    _currentIndex = null;
    _position = Duration.zero;
    _duration = null;
    _processingState = ProcessingState.idle;
    _emitAll();
  }

  @override
  Future<void> play() async {
    _playing = true;
    _processingState = ProcessingState.ready;
    _playingController.add(true);
    _playbackEventController.add(playbackEvent);
  }

  @override
  Future<void> pause() async {
    _playing = false;
    _playingController.add(false);
    _playbackEventController.add(playbackEvent);
  }

  @override
  Future<void> stop() async {
    _playing = false;
    _position = Duration.zero;
    _processingState = ProcessingState.idle;
    _emitAll();
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    seekCalls.add((position, index));
    if (index != null && index >= 0 && index < _sources.length) {
      _currentIndex = index;
      _duration = _extractDurationForIndex(index);
      _currentIndexController.add(_currentIndex);
      _durationController.add(_duration);
    }
    if (position != null) {
      _position = position;
      _positionController.add(_position);
    }
    _playbackEventController.add(playbackEvent);
  }

  @override
  Future<void> setVolume(double volume) async {
    _volume = volume;
  }

  @override
  Future<void> setLoopMode(LoopMode mode) async {
    _loopMode = mode;
  }

  @override
  Future<void> setShuffleModeEnabled(bool enabled) async {
    _shuffleModeEnabled = enabled;
  }

  @override
  Future<void> shuffle() async {}

  @override
  Future<void> dispose() async {
    await _playbackEventController.close();
    await _playingController.close();
    await _currentIndexController.close();
    await _durationController.close();
    await _processingStateController.close();
    await _sequenceStateController.close();
    await _positionController.close();
    await _discontinuityController.close();
  }

  void simulatePositionTick(Duration position) {
    _position = position;
    _positionController.add(position);
    _playbackEventController.add(playbackEvent);
  }

  void simulateAutoAdvance({required int fromIndex, required int toIndex}) {
    final prevEvent = PlaybackEvent(
      processingState: ProcessingState.ready,
      updatePosition: _extractDurationForIndex(fromIndex) ?? Duration.zero,
      duration: _extractDurationForIndex(fromIndex),
      currentIndex: fromIndex,
    );
    _currentIndex = toIndex;
    _position = Duration.zero;
    _duration = _extractDurationForIndex(toIndex);
    final nextEvent = PlaybackEvent(
      processingState: ProcessingState.ready,
      updatePosition: Duration.zero,
      duration: _duration,
      currentIndex: toIndex,
    );
    _currentIndexController.add(toIndex);
    _discontinuityController.add(
      PositionDiscontinuity(
        PositionDiscontinuityReason.autoAdvance,
        prevEvent,
        nextEvent,
      ),
    );
    _playbackEventController.add(nextEvent);
  }

  void simulateQueueCompleted() {
    _processingState = ProcessingState.completed;
    _processingStateController.add(ProcessingState.completed);
    _playbackEventController.add(playbackEvent);
  }

  Duration? _extractDurationForIndex(int? index) {
    if (index == null || index < 0 || index >= _sources.length) return null;
    final source = _sources[index];
    if (source is UriAudioSource && source.tag is MediaItem) {
      return (source.tag as MediaItem).duration;
    }
    return const Duration(minutes: 4);
  }

  void _emitAll() {
    _playingController.add(_playing);
    _currentIndexController.add(_currentIndex);
    _durationController.add(_duration);
    _processingStateController.add(_processingState);
    _playbackEventController.add(playbackEvent);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Per-track playback position resume (FakeAudioController)', () {
    late Map<String, int> savedPositions;
    late DateTime fakeNow;
    late FakeAudioController controller;
    late List<Track> tracks;

    setUp(() async {
      savedPositions = <String, int>{};
      fakeNow = DateTime(2026, 12, 16, 10, 0, 0);
      controller = FakeAudioController(
        onSaveTrackPosition: (trackId, positionMs) async {
          savedPositions[trackId] = positionMs;
        },
        loadTrackPosition: (trackId) async => savedPositions[trackId] ?? 0,
        clock: () => fakeNow,
      );
      await controller.initialize();
      tracks = <Track>[
        _track('t1', title: 'One More Time', durationMs: 240000),
        _track('t2', title: 'Aerodynamic', durationMs: 210000),
        _track('t3', title: 'Digital Love', durationMs: 298000),
      ];
    });

    tearDown(() async {
      await controller.dispose();
    });

    test('first-time track starts at 0:00', () async {
      await controller.setQueueAndPlay(tracks, initialIndex: 0);

      expect(controller.currentState.currentTrack?.id, 't1');
      expect(controller.currentState.position, Duration.zero);
    });

    test(
      'pausing and switching away saves position; returning resumes at saved position',
      () async {
        await controller.setQueueAndPlay(tracks, initialIndex: 0);
        await controller.seek(const Duration(seconds: 74));
        await controller.pause();

        expect(savedPositions['t1'], 74000);

        // Switch to t2 and advance it to 41s.
        await controller.skipToNext();
        expect(controller.currentState.currentTrack?.id, 't2');
        expect(controller.currentState.position, Duration.zero);

        await controller.play();
        controller.simulatePosition(const Duration(seconds: 41));

        // Switch back to t1 via skipToIndex -> t2's 41s is saved, t1 resumes at 74s!
        await controller.skipToIndex(0);
        expect(savedPositions['t2'], 41000);
        expect(controller.currentState.currentTrack?.id, 't1');
        expect(
          controller.currentState.position,
          const Duration(seconds: 74),
        );

        // Reload queue starting at t2 -> resumes t2 at 41s!
        await controller.setQueueAndPlay(tracks, initialIndex: 1);
        expect(controller.currentState.currentTrack?.id, 't2');
        expect(
          controller.currentState.position,
          const Duration(seconds: 41),
        );
      },
    );

    test(
      'natural completion resets saved position to 0 so next play starts at 0:00',
      () async {
        savedPositions['t2'] = 52000;

        await controller.setQueueAndPlay(tracks, initialIndex: 0);
        await controller.seek(const Duration(seconds: 120));
        expect(savedPositions['t1'], 120000);

        // t1 naturally completes and auto-advances to t2.
        await controller.simulateTrackCompletion();

        // Finished track t1 was reset to 0 (and not overwritten with end position).
        expect(savedPositions['t1'], 0);
        // Auto-advanced next track t2 resumed at its saved 52s!
        expect(controller.currentState.currentTrack?.id, 't2');
        expect(
          controller.currentState.position,
          const Duration(seconds: 52),
        );

        // Going back to t1 starts cleanly at 0:00.
        await controller.skipToIndex(0);
        expect(controller.currentState.currentTrack?.id, 't1');
        expect(controller.currentState.position, Duration.zero);

        // Final track completion with Repeat Off also resets saved position to 0.
        await controller.skipToIndex(2);
        await controller.seek(const Duration(seconds: 180));
        expect(savedPositions['t3'], 180000);

        await controller.simulateTrackCompletion();
        expect(savedPositions['t3'], 0);
        expect(controller.currentState.isPlaying, isFalse);
        expect(controller.currentState.position, Duration.zero);
      },
    );

    test(
      'turning rememberTrackPosition false always starts tracks at 0:00',
      () async {
        savedPositions['t1'] = 95000;
        savedPositions['t2'] = 63000;

        await controller.applySettings(
          const AppSettings(rememberTrackPosition: false),
        );
        expect(controller.rememberTrackPosition, isFalse);

        await controller.setQueueAndPlay(tracks, initialIndex: 0);
        expect(controller.currentState.position, Duration.zero);

        await controller.skipToNext();
        expect(controller.currentState.currentTrack?.id, 't2');
        expect(controller.currentState.position, Duration.zero);

        await controller.skipToIndex(0);
        expect(controller.currentState.currentTrack?.id, 't1');
        expect(controller.currentState.position, Duration.zero);
      },
    );

    test(
      'ignores saved position within final 2 seconds of track duration',
      () async {
        // t1 duration is 240000ms -> 238500ms is within 2000ms of the end.
        savedPositions['t1'] = 238500;

        await controller.setQueueAndPlay(tracks, initialIndex: 0);
        expect(controller.currentState.position, Duration.zero);
      },
    );

    test(
      'falls back to Track.lastPositionMs when loadTrackPosition is omitted',
      () async {
        final fallbackController = FakeAudioController();
        await fallbackController.initialize();

        final trackWithSaved = _track('t_saved', lastPositionMs: 88000);
        await fallbackController.setQueueAndPlay(<Track>[trackWithSaved]);

        expect(
          fallbackController.currentState.position,
          const Duration(milliseconds: 88000),
        );
        await fallbackController.dispose();
      },
    );

    test(
      'throttles periodic position saves to ~3 seconds while playing',
      () async {
        final saveLog = <(String, int)>[];
        final throttledController = FakeAudioController(
          onSaveTrackPosition: (id, ms) async => saveLog.add((id, ms)),
          clock: () => fakeNow,
        );
        await throttledController.initialize();
        await throttledController.setQueueAndPlay(tracks, initialIndex: 0);

        // 1s and 2s ticks should not save yet.
        fakeNow = fakeNow.add(const Duration(seconds: 1));
        throttledController.simulatePosition(const Duration(seconds: 1));
        fakeNow = fakeNow.add(const Duration(seconds: 1));
        throttledController.simulatePosition(const Duration(seconds: 2));
        await Future<void>.delayed(Duration.zero);
        expect(saveLog, isEmpty);

        // Reaching 3s triggers periodic save.
        fakeNow = fakeNow.add(const Duration(seconds: 1));
        throttledController.simulatePosition(const Duration(seconds: 3));
        await Future<void>.delayed(Duration.zero);
        expect(saveLog, [('t1', 3000)]);

        // 2s later: still throttled.
        fakeNow = fakeNow.add(const Duration(seconds: 2));
        throttledController.simulatePosition(const Duration(seconds: 5));
        await Future<void>.delayed(Duration.zero);
        expect(saveLog, [('t1', 3000)]);

        // 1s later (3s since last save): triggers next periodic save.
        fakeNow = fakeNow.add(const Duration(seconds: 1));
        throttledController.simulatePosition(const Duration(seconds: 6));
        await Future<void>.delayed(Duration.zero);
        expect(saveLog, [('t1', 3000), ('t1', 6000)]);

        await throttledController.dispose();
      },
    );
  });

  group('Android 13+ lock screen CustomActions & PocketPodAudioHandler resume',
      () {
    late _StubAudioPlayer stubPlayer;
    late Map<String, int> savedPositions;
    late DateTime fakeNow;
    late PocketPodAudioHandler handler;
    late JustAudioController controller;
    late List<Track> tracks;

    setUp(() async {
      stubPlayer = _StubAudioPlayer();
      savedPositions = <String, int>{};
      fakeNow = DateTime(2026, 12, 16, 12, 0, 0);
      handler = PocketPodAudioHandler(
        player: stubPlayer,
        clock: () => fakeNow,
      );
      controller = JustAudioController(
        audioHandler: handler,
        onSaveTrackPosition: (trackId, positionMs) async {
          savedPositions[trackId] = positionMs;
        },
        loadTrackPosition: (trackId) async => savedPositions[trackId] ?? 0,
        useAudioService: false,
      );
      await controller.initialize();
      tracks = <Track>[
        _track('h1', title: 'Veridis Quo', durationMs: 345000),
        _track('h2', title: 'Voyager', durationMs: 227000),
      ];
    });

    tearDown(() async {
      await controller.dispose();
      await handler.dispose();
    });

    test(
      'broadcasts Android 13+ CustomAction lock screen controls and routes customAction to rewind/fastForward',
      () async {
        await controller.applySettings(const AppSettings(seekStepSeconds: 15));
        await controller.setQueueAndPlay(tracks, initialIndex: 0);
        await controller.seek(const Duration(seconds: 60));

        final state = handler.playbackState.value;
        expect(state.controls, hasLength(5));
        expect(state.controls[0].action, MediaAction.skipToPrevious);
        expect(state.controls[0].androidIcon, 'drawable/ic_pp_skip_previous');

        expect(state.controls[1].action, MediaAction.custom);
        expect(state.controls[1].customAction?.name, 'seek_backward');
        expect(state.controls[1].androidIcon, 'drawable/ic_pp_replay_15');

        expect(state.controls[2].action, MediaAction.pause);
        expect(state.controls[2].androidIcon, 'drawable/ic_pp_pause');

        expect(state.controls[3].action, MediaAction.custom);
        expect(state.controls[3].customAction?.name, 'seek_forward');
        expect(state.controls[3].androidIcon, 'drawable/ic_pp_forward_15');

        expect(state.controls[4].action, MediaAction.skipToNext);
        expect(state.controls[4].androidIcon, 'drawable/ic_pp_skip_next');

        expect(state.androidCompactActionIndices, const <int>[0, 2, 4]);
        expect(
          state.systemActions,
          containsAll(<MediaAction>{
            MediaAction.seek,
            MediaAction.rewind,
            MediaAction.fastForward,
          }),
        );

        // CustomAction 'seek_forward' advances by configured 15s and saves position.
        await handler.customAction('seek_forward');
        expect(stubPlayer.position, const Duration(seconds: 75));
        expect(savedPositions['h1'], 75000);

        // CustomAction 'seek_backward' rewinds by configured 15s and saves position.
        await handler.customAction('seek_backward');
        expect(stubPlayer.position, const Duration(seconds: 60));
        expect(savedPositions['h1'], 60000);
      },
    );

    test(
      'resumes saved position on load, switch, auto-advance, and resets to 0 on completion',
      () async {
        savedPositions['h1'] = 48000;
        savedPositions['h2'] = 91000;

        // setQueueAndPlay passes h1's saved 48s directly to setAudioSources.
        await controller.setQueueAndPlay(tracks, initialIndex: 0);
        expect(
          stubPlayer.lastInitialPositionPassed,
          const Duration(milliseconds: 48000),
        );
        expect(stubPlayer.position, const Duration(milliseconds: 48000));

        // Advance and pause saves updated position.
        stubPlayer.simulatePositionTick(const Duration(seconds: 65));
        await controller.pause();
        expect(savedPositions['h1'], 65000);

        // skipToNext saves h1 and seeks directly to h2's saved 91s.
        await controller.skipToNext();
        expect(stubPlayer.currentIndex, 1);
        expect(stubPlayer.position, const Duration(milliseconds: 91000));

        // Queue completion resets h2's saved position to 0.
        stubPlayer.simulateQueueCompleted();
        await Future<void>.delayed(Duration.zero);
        expect(savedPositions['h2'], 0);

        // Natural auto-advance from h1 -> h2 resets h1 to 0 and seeks h2 to saved position.
        await controller.setQueueAndPlay(tracks, initialIndex: 0);
        savedPositions['h2'] = 33000;
        stubPlayer.simulateAutoAdvance(fromIndex: 0, toIndex: 1);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(savedPositions['h1'], 0);
        expect(stubPlayer.position, const Duration(milliseconds: 33000));

        // Disabling rememberTrackPosition always loads at Duration.zero.
        await controller.applySettings(
          const AppSettings(rememberTrackPosition: false),
        );
        await controller.setQueueAndPlay(tracks, initialIndex: 1);
        expect(stubPlayer.lastInitialPositionPassed, Duration.zero);
        expect(stubPlayer.position, Duration.zero);
      },
    );

    test(
      'triggers native background haptics for lock screen widget actions and suppresses double haptics for in-app calls',
      () async {
        final triggeredHaptics = <HapticIntensity>[];
        PocketPodPlatformBridge.debugBackgroundHapticHandler = (
          intensity,
        ) async {
          triggeredHaptics.add(intensity);
          return true;
        };
        addTearDown(() {
          PocketPodPlatformBridge.debugBackgroundHapticHandler = null;
        });

        await controller.applySettings(
          const AppSettings(
            hapticFeedbackEnabled: true,
            hapticIntensity: HapticIntensity.high,
            seekStepSeconds: 10,
          ),
        );
        await controller.setQueueAndPlay(tracks, initialIndex: 0);
        // setQueueAndPlay autoPlay must not trigger a lock-screen haptic.
        expect(triggeredHaptics, isEmpty);

        // In-app transport calls via JustAudioController must NOT trigger
        // background lock-screen haptics (in-app buttons fire their own).
        await controller.pause();
        await controller.play();
        await controller.seekForward();
        await controller.seekBackward();
        await controller.skipToNext();
        await controller.skipToPrevious();
        expect(triggeredHaptics, isEmpty);

        // Direct MediaSession / lock screen widget calls on PocketPodAudioHandler
        // MUST trigger native background haptics with configured intensity.
        await handler.pause();
        await handler.play();
        await handler.customAction('seek_forward');
        await handler.customAction('seek_backward');
        await handler.skipToNext();
        await handler.skipToPrevious();

        expect(triggeredHaptics, const <HapticIntensity>[
          HapticIntensity.high,
          HapticIntensity.high,
          HapticIntensity.high,
          HapticIntensity.high,
          HapticIntensity.high,
          HapticIntensity.high,
        ]);

        // Switching intensity to Low immediately updates subsequent lock-screen haptics.
        triggeredHaptics.clear();
        await controller.applySettings(
          const AppSettings(
            hapticFeedbackEnabled: true,
            hapticIntensity: HapticIntensity.low,
          ),
        );
        await handler.customAction('seek_forward');
        expect(triggeredHaptics, const <HapticIntensity>[HapticIntensity.low]);

        // Turning haptics OFF suppresses all lock-screen haptics (zero calls).
        triggeredHaptics.clear();
        await controller.applySettings(
          const AppSettings(
            hapticFeedbackEnabled: false,
            hapticIntensity: HapticIntensity.high,
          ),
        );
        await handler.pause();
        await handler.play();
        await handler.customAction('seek_forward');
        await handler.customAction('seek_backward');
        await handler.skipToNext();
        await handler.skipToPrevious();
        expect(triggeredHaptics, isEmpty);
      },
    );
  });
}
