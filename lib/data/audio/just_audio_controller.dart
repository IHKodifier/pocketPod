import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/contracts/audio_controller.dart';
import '../../core/models/models.dart';
import 'pocket_pod_audio_handler.dart';

/// Callback fired once per playback session after a track plays past the
/// configured threshold (default: 5 seconds) so SQLite play counts update.
typedef OnTrackPlayedCallback = FutureOr<void> Function(Track track);

/// Production [AudioController] backed by [PocketPodAudioHandler], `just_audio`,
/// `audio_service`, `audio_session`, and Android's 5-band `AndroidEqualizer`.
class JustAudioController implements AudioController {
  /// Guard ensuring `AudioService.init` is only invoked once per process.
  static bool _audioServiceInitialized = false;

  JustAudioController({
    PocketPodAudioHandler? audioHandler,
    this._onTrackPlayed,
    this._onEqualizerChanged,
    this._onSaveTrackPosition,
    this._loadTrackPosition,
    this._playCountThreshold = const Duration(seconds: 5),
    this._useAudioService = true,
  }) : _injectedHandler = audioHandler;

  final PocketPodAudioHandler? _injectedHandler;
  final OnTrackPlayedCallback? _onTrackPlayed;
  final EqualizerChangedCallback? _onEqualizerChanged;
  final SaveTrackPositionCallback? _onSaveTrackPosition;
  final LoadTrackPositionCallback? _loadTrackPosition;
  final Duration _playCountThreshold;
  final bool _useAudioService;

  final StreamController<PlaybackStateSnapshot> _playbackStateController =
      StreamController<PlaybackStateSnapshot>.broadcast();
  final StreamController<EqualizerState> _equalizerStateController =
      StreamController<EqualizerState>.broadcast();

  PocketPodAudioHandler? _handler;
  AppSettings? _pendingSettings;

  PlaybackStateSnapshot _currentState = const PlaybackStateSnapshot.idle();
  EqualizerState _currentEqualizerState = EqualizerState.defaultFiveBand();

  bool _initialized = false;
  bool _disposed = false;
  bool _rememberTrackPosition = true;
  Future<void>? _initializingFuture;

  // Play-count tracking state
  int _activePlaySessionId = 0;
  int _countedPlaySessionId = -1;
  String? _lastTrackedKey;

  StreamSubscription<PlaybackEvent>? _playbackEventSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<SequenceState>? _sequenceStateSub;
  StreamSubscription<PositionDiscontinuity>? _discontinuitySub;
  StreamSubscription<void>? _handlerStateSub;
  StreamSubscription<EqualizerState>? _equalizerSub;

  /// Active audio handler after [initialize] completes.
  PocketPodAudioHandler? get audioHandler => _handler;

  /// Whether per-track playback position resume is currently enabled.
  bool get rememberTrackPosition =>
      _handler?.rememberTrackPosition ?? _rememberTrackPosition;

  @override
  Stream<PlaybackStateSnapshot> get playbackStateStream =>
      _playbackStateController.stream;

  @override
  PlaybackStateSnapshot get currentState => _currentState;

  @override
  Stream<EqualizerState> get equalizerStateStream =>
      _equalizerStateController.stream;

  @override
  EqualizerState get currentEqualizerState => _currentEqualizerState;

  @override
  Future<void> initialize() {
    if (_initialized || _disposed) return Future<void>.value();
    return _initializingFuture ??= _initializeInternal();
  }

  Future<void> _initializeInternal() async {
    try {
      final handler = await _createOrInitHandler();
      if (_disposed) {
        if (_injectedHandler == null) {
          await handler.dispose();
        }
        return;
      }

      _handler = handler;
      await handler.initialize();

      _currentEqualizerState = handler.currentEqualizerState;
      _subscribeToHandler(handler);
      _initialized = true;

      if (_pendingSettings != null) {
        final settings = _pendingSettings!;
        _pendingSettings = null;
        await handler.applySettings(settings);
      }

      _syncAndEmitSnapshot();
    } finally {
      _initializingFuture = null;
    }
  }

  Future<PocketPodAudioHandler> _createOrInitHandler() async {
    if (_injectedHandler != null) {
      _injectedHandler.configurePositionPersistence(
        onSaveTrackPosition: _onSaveTrackPosition,
        loadTrackPosition: _loadTrackPosition,
      );
      return _injectedHandler;
    }

    final shouldUseAudioService = _useAudioService &&
        !_audioServiceInitialized &&
        !kIsWeb &&
        (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);

    if (shouldUseAudioService) {
      try {
        final handler = await AudioService.init<PocketPodAudioHandler>(
          builder: () => PocketPodAudioHandler(
            onEqualizerChanged: _onEqualizerChanged,
            onSaveTrackPosition: _onSaveTrackPosition,
            loadTrackPosition: _loadTrackPosition,
          ),
          config: const AudioServiceConfig(
            androidNotificationChannelId: 'com.pocketpod.audio.channel',
            androidNotificationChannelName: 'PocketPod Playback',
            androidNotificationChannelDescription:
                'Local audio playback controls for PocketPod',
            androidNotificationIcon: 'drawable/ic_stat_pocketpod',
            notificationColor: Color(0xFF058CF5),
            androidNotificationOngoing: true,
            androidStopForegroundOnPause: true,
            fastForwardInterval: Duration(seconds: 10),
            rewindInterval: Duration(seconds: 10),
          ),
        );
        _audioServiceInitialized = true;
        return handler;
      } catch (_) {
        // Fallback cleanly when AudioService cannot initialize (e.g. headless/test).
      }
    }

    return PocketPodAudioHandler(
      onEqualizerChanged: _onEqualizerChanged,
      onSaveTrackPosition: _onSaveTrackPosition,
      loadTrackPosition: _loadTrackPosition,
    );
  }

  void _subscribeToHandler(PocketPodAudioHandler handler) {
    final player = handler.player;

    _playbackEventSub = player.playbackEventStream.listen(
      (_) => _syncAndEmitSnapshot(),
      onError: (_) {},
    );

    _playingSub = player.playingStream.listen(
      (_) => _syncAndEmitSnapshot(),
      onError: (_) {},
    );

    _sequenceStateSub = player.sequenceStateStream.listen(
      (_) => _syncAndEmitSnapshot(),
      onError: (_) {},
    );

    _discontinuitySub = player.positionDiscontinuityStream.listen(
      (discontinuity) {
        if (discontinuity.reason == PositionDiscontinuityReason.autoAdvance) {
          _resetPlayCountSession();
        }
      },
      onError: (_) {},
    );

    _positionSub = player.positionStream.listen(
      (position) {
        _syncAndEmitSnapshot(positionOverride: position);
        _maybeRecordTrackPlay(position);
      },
      onError: (_) {},
    );

    _handlerStateSub = handler.stateChangedStream.listen(
      (_) => _syncAndEmitSnapshot(),
      onError: (_) {},
    );

    _equalizerSub = handler.equalizerStateStream.listen(
      (eqState) {
        _currentEqualizerState = eqState;
        if (!_disposed && !_equalizerStateController.isClosed) {
          _equalizerStateController.add(eqState);
        }
      },
      onError: (_) {},
    );
  }

  Future<PocketPodAudioHandler?> _requireHandler() async {
    if (_disposed) return null;
    if (!_initialized) {
      await initialize();
    }
    return _disposed ? null : _handler;
  }

  void _syncAndEmitSnapshot({Duration? positionOverride}) {
    final handler = _handler;
    if (handler == null || _disposed) return;

    final player = handler.player;
    final tracks = handler.tracks;
    final rawIndex = player.currentIndex;
    final hasValidIndex =
        rawIndex != null && rawIndex >= 0 && rawIndex < tracks.length;
    final currentIndex = hasValidIndex ? rawIndex : -1;
    final currentTrack = hasValidIndex ? tracks[currentIndex] : null;

    final trackKey = currentTrack == null
        ? null
        : '${currentTrack.id}@$currentIndex';
    if (trackKey != _lastTrackedKey) {
      _lastTrackedKey = trackKey;
      _resetPlayCountSession();
    }

    final resolvedDuration = player.duration ??
        (currentTrack != null ? currentTrack.duration : Duration.zero);
    final rawPosition = positionOverride ?? player.position;
    final clampedPosition = _clampDuration(rawPosition, resolvedDuration);
    final clampedBuffered = _clampDuration(
      player.bufferedPosition,
      resolvedDuration,
    );

    final nextState = PlaybackStateSnapshot(
      currentTrack: currentTrack,
      queue: tracks,
      currentIndex: currentIndex,
      isPlaying: player.playing,
      position: clampedPosition,
      bufferedPosition: clampedBuffered,
      duration: resolvedDuration,
      shuffleEnabled: player.shuffleModeEnabled,
      repeatMode: _mapLoopMode(player.loopMode),
      volume: handler.masterVolume,
      outputDeviceLabel: handler.outputDeviceLabel,
      isLoading: player.processingState == ProcessingState.loading ||
          player.processingState == ProcessingState.buffering,
    );

    if (nextState != _currentState) {
      _currentState = nextState;
      if (!_playbackStateController.isClosed) {
        _playbackStateController.add(nextState);
      }
    }
  }

  void _resetPlayCountSession() {
    _activePlaySessionId++;
    _countedPlaySessionId = -1;
  }

  void _maybeRecordTrackPlay(Duration position) {
    final callback = _onTrackPlayed;
    if (callback == null || _disposed) return;
    if (!_currentState.isPlaying) return;

    final track = _currentState.currentTrack;
    if (track == null) return;
    if (_countedPlaySessionId == _activePlaySessionId) return;

    final duration = _currentState.duration;
    Duration threshold = _playCountThreshold;
    if (duration > Duration.zero && duration <= _playCountThreshold) {
      final halfMs = math.max(1000, duration.inMilliseconds ~/ 2);
      threshold = Duration(
        milliseconds: math.min(halfMs, duration.inMilliseconds),
      );
    }

    if (position >= threshold) {
      _countedPlaySessionId = _activePlaySessionId;
      try {
        final result = callback(track);
        if (result is Future<void>) {
          unawaited(result.catchError((Object _) {}));
        }
      } catch (_) {
        // Never allow persistence errors to interrupt audio playback.
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Playback & queue controls
  // ---------------------------------------------------------------------------

  @override
  Future<void> setQueueAndPlay(
    List<Track> tracks, {
    int initialIndex = 0,
    bool autoPlay = true,
  }) async {
    final handler = await _requireHandler();
    if (handler == null) return;
    _resetPlayCountSession();
    await handler.setTrackQueue(
      tracks,
      initialIndex: initialIndex,
      autoPlay: autoPlay,
    );
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> play() async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.runWithoutExternalHaptic(handler.play);
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> pause() async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.runWithoutExternalHaptic(handler.pause);
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> togglePlayPause() async {
    if (_currentState.isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  @override
  Future<void> stop() async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.stop();
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> seek(Duration position) async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.seek(position);
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> seekForward() async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.runWithoutExternalHaptic(handler.fastForward);
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> seekBackward() async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.runWithoutExternalHaptic(handler.rewind);
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> skipToNext() async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.runWithoutExternalHaptic(handler.skipToNext);
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> skipToPrevious() async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.runWithoutExternalHaptic(handler.skipToPrevious);
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> skipToIndex(int index) async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.skipToQueueItem(index);
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> setShuffleEnabled(bool enabled) async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.setShuffleMode(
      enabled ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none,
    );
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> toggleShuffle() async {
    await setShuffleEnabled(!_currentState.shuffleEnabled);
  }

  @override
  Future<void> setRepeatMode(PlaybackRepeatMode mode) async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.setRepeatMode(_mapRepeatModeToAudioService(mode));
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> cycleRepeatMode() async {
    final nextMode = switch (_currentState.repeatMode) {
      PlaybackRepeatMode.off => PlaybackRepeatMode.all,
      PlaybackRepeatMode.all => PlaybackRepeatMode.one,
      PlaybackRepeatMode.one => PlaybackRepeatMode.off,
    };
    await setRepeatMode(nextMode);
  }

  @override
  Future<void> setVolume(double volume) async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.setMasterVolume(volume);
    _syncAndEmitSnapshot();
  }

  // ---------------------------------------------------------------------------
  // Queue editing
  // ---------------------------------------------------------------------------

  @override
  Future<void> addToQueueNext(Track track) async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.insertTrackNext(track);
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> appendToQueue(Track track) async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.appendTrack(track);
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> removeFromQueue(int index) async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.removeTrackAt(index);
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.reorderTrackQueue(oldIndex, newIndex);
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> clearQueue() async {
    final handler = await _requireHandler();
    if (handler == null) return;
    _resetPlayCountSession();
    await handler.clearTrackQueue();
    _syncAndEmitSnapshot();
  }

  /// Removes all tracks queued after the currently playing track without
  /// interrupting the active track.
  Future<void> clearUpNext() async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.clearUpcomingTracks();
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> refreshTrackMetadata(Track updatedTrack) async {
    if (_disposed) return;
    final handler = _handler;
    if (handler == null) return;
    handler.refreshTrackMetadata(updatedTrack);
    _syncAndEmitSnapshot();
  }

  // ---------------------------------------------------------------------------
  // Settings & 5-band hardware equalizer
  // ---------------------------------------------------------------------------

  @override
  Future<void> applySettings(AppSettings settings) async {
    if (_disposed) return;
    _rememberTrackPosition = settings.rememberTrackPosition;
    if (!_initialized) {
      _pendingSettings = settings;
      _currentEqualizerState = EqualizerState.defaultFiveBand(
        enabled: settings.eqEnabled,
        presetName: settings.eqPresetName,
        gains: settings.eqBandGains,
      );
      if (!_equalizerStateController.isClosed) {
        _equalizerStateController.add(_currentEqualizerState);
      }
      return;
    }

    final handler = _handler;
    if (handler == null) return;
    await handler.applySettings(settings);
    _syncAndEmitSnapshot();
  }

  @override
  Future<void> setEqualizerEnabled(bool enabled) async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.setEqualizerEnabled(enabled);
  }

  @override
  Future<void> setEqualizerBandGain(int bandIndex, double gainDecibels) async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.setEqualizerBandGain(bandIndex, gainDecibels);
  }

  @override
  Future<void> applyEqualizerPreset(
    String presetName,
    List<double> bandGains,
  ) async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.applyEqualizerPreset(presetName, bandGains);
  }

  @override
  Future<void> resetEqualizer() async {
    final handler = await _requireHandler();
    if (handler == null) return;
    await handler.resetEqualizer();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;

    await _playbackEventSub?.cancel();
    await _positionSub?.cancel();
    await _playingSub?.cancel();
    await _sequenceStateSub?.cancel();
    await _discontinuitySub?.cancel();
    await _handlerStateSub?.cancel();
    await _equalizerSub?.cancel();

    final handler = _handler;
    _handler = null;
    if (handler != null && _injectedHandler == null) {
      await handler.dispose();
    }

    await _playbackStateController.close();
    await _equalizerStateController.close();
  }

  // ---------------------------------------------------------------------------
  // Mapping helpers
  // ---------------------------------------------------------------------------

  static Duration _clampDuration(Duration value, Duration maxDuration) {
    if (value < Duration.zero) return Duration.zero;
    if (maxDuration > Duration.zero && value > maxDuration) {
      return maxDuration;
    }
    return value;
  }

  static PlaybackRepeatMode _mapLoopMode(LoopMode mode) {
    return switch (mode) {
      LoopMode.off => PlaybackRepeatMode.off,
      LoopMode.all => PlaybackRepeatMode.all,
      LoopMode.one => PlaybackRepeatMode.one,
    };
  }

  static AudioServiceRepeatMode _mapRepeatModeToAudioService(
    PlaybackRepeatMode mode,
  ) {
    return switch (mode) {
      PlaybackRepeatMode.off => AudioServiceRepeatMode.none,
      PlaybackRepeatMode.all => AudioServiceRepeatMode.all,
      PlaybackRepeatMode.one => AudioServiceRepeatMode.one,
    };
  }
}
