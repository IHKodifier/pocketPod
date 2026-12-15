import 'dart:async';
import 'dart:math' as math;

import '../../core/contracts/audio_controller.dart';
import '../../core/models/models.dart';
import 'replay_gain_calculator.dart';

/// Deterministic, zero-platform-channel in-memory [AudioController] for fast
/// Flutter widget tests and audio engine unit tests.
class FakeAudioController implements AudioController {
  static const Duration _previousTrackRestartThreshold = Duration(seconds: 3);

  FakeAudioController({
    this._onTrackPlayed,
    this._onEqualizerChanged,
    this._playCountThreshold = const Duration(seconds: 5),
    math.Random? random,
  }) : _random = random ?? math.Random(42);

  final FutureOr<void> Function(Track track)? _onTrackPlayed;
  final FutureOr<void> Function(EqualizerState state)? _onEqualizerChanged;
  final Duration _playCountThreshold;
  final math.Random _random;

  final StreamController<PlaybackStateSnapshot> _playbackController =
      StreamController<PlaybackStateSnapshot>.broadcast();
  final StreamController<EqualizerState> _equalizerController =
      StreamController<EqualizerState>.broadcast();

  final List<Track> _queue = <Track>[];
  List<int> _shuffleOrder = <int>[];

  PlaybackStateSnapshot _currentState = const PlaybackStateSnapshot.idle();
  EqualizerState _currentEqualizerState = EqualizerState.defaultFiveBand();

  int _seekStepSeconds = 10;
  bool _gaplessPlayback = true;
  bool _replayGainEnabled = true;
  bool _initialized = false;
  bool _disposed = false;

  int _activePlaySessionId = 0;
  int _countedPlaySessionId = -1;

  /// Current configured seek step interval in seconds.
  int get seekStepSeconds => _seekStepSeconds;

  /// Current gapless playback setting.
  bool get gaplessPlayback => _gaplessPlayback;

  /// Current ReplayGain (Sound Check) enabled flag.
  bool get replayGainEnabled => _replayGainEnabled;

  /// Whether [initialize] has been called.
  bool get isInitialized => _initialized;

  /// Whether [dispose] has been called.
  bool get isDisposed => _disposed;

  /// Effective linear output volume combining master volume and ReplayGain.
  double get effectiveOutputVolume =>
      ReplayGainCalculator.computeEffectiveVolume(
        masterVolume: _currentState.volume,
        replayGainTrackDb: _currentState.currentTrack?.replayGainTrackDb,
        replayGainEnabled: _replayGainEnabled,
      );

  @override
  Stream<PlaybackStateSnapshot> get playbackStateStream =>
      _playbackController.stream;

  @override
  PlaybackStateSnapshot get currentState => _currentState;

  @override
  Stream<EqualizerState> get equalizerStateStream =>
      _equalizerController.stream;

  @override
  EqualizerState get currentEqualizerState => _currentEqualizerState;

  @override
  Future<void> initialize() async {
    if (_disposed) return;
    _initialized = true;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _playbackController.close();
    await _equalizerController.close();
  }

  @override
  Future<void> setQueueAndPlay(
    List<Track> tracks, {
    int initialIndex = 0,
    bool autoPlay = true,
  }) async {
    if (_disposed) return;

    if (tracks.isEmpty) {
      await clearQueue();
      return;
    }

    final clampedIndex = initialIndex.clamp(0, tracks.length - 1);
    _queue
      ..clear()
      ..addAll(tracks);
    _rebuildShuffleOrder(anchorIndex: clampedIndex);
    _resetPlayCountSession();

    final activeTrack = _queue[clampedIndex];
    _emitPlayback(
      _currentState.copyWith(
        currentTrack: activeTrack,
        queue: List<Track>.unmodifiable(_queue),
        currentIndex: clampedIndex,
        isPlaying: autoPlay,
        position: Duration.zero,
        bufferedPosition: activeTrack.duration,
        duration: activeTrack.duration,
        isLoading: false,
      ),
    );
  }

  @override
  Future<void> play() async {
    if (_disposed || _queue.isEmpty) return;
    if (_currentState.currentIndex < 0) {
      await skipToIndex(0);
    }
    _emitPlayback(_currentState.copyWith(isPlaying: true));
    _maybeRecordTrackPlay(_currentState.position);
  }

  @override
  Future<void> pause() async {
    if (_disposed) return;
    _emitPlayback(_currentState.copyWith(isPlaying: false));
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
    if (_disposed) return;
    _emitPlayback(
      _currentState.copyWith(
        isPlaying: false,
        position: Duration.zero,
      ),
    );
  }

  @override
  Future<void> seek(Duration position) async {
    if (_disposed || !_currentState.hasTrack) return;
    final clamped = _clampPosition(position, _currentState.duration);
    _emitPlayback(_currentState.copyWith(position: clamped));
    _maybeRecordTrackPlay(clamped);
  }

  @override
  Future<void> seekForward() async {
    if (_disposed || !_currentState.hasTrack) return;
    await seek(_currentState.position + Duration(seconds: _seekStepSeconds));
  }

  @override
  Future<void> seekBackward() async {
    if (_disposed || !_currentState.hasTrack) return;
    await seek(_currentState.position - Duration(seconds: _seekStepSeconds));
  }

  @override
  Future<void> skipToNext() async {
    if (_disposed || _queue.isEmpty) return;
    final target = _resolveNextIndex(allowWrap: _currentState.repeatMode == PlaybackRepeatMode.all);
    if (target == null) return;
    await _jumpToIndex(target, preservePlaying: true);
  }

  @override
  Future<void> skipToPrevious() async {
    if (_disposed || _queue.isEmpty) return;

    if (_currentState.position > _previousTrackRestartThreshold) {
      await seek(Duration.zero);
      return;
    }

    final target = _resolvePreviousIndex(
      allowWrap: _currentState.repeatMode == PlaybackRepeatMode.all,
    );
    if (target == null) {
      await seek(Duration.zero);
      return;
    }
    await _jumpToIndex(target, preservePlaying: true);
  }

  @override
  Future<void> skipToIndex(int index) async {
    if (_disposed || index < 0 || index >= _queue.length) return;
    await _jumpToIndex(index, preservePlaying: true);
  }

  @override
  Future<void> setShuffleEnabled(bool enabled) async {
    if (_disposed) return;
    if (enabled) {
      _rebuildShuffleOrder(
        anchorIndex: _currentState.currentIndex >= 0
            ? _currentState.currentIndex
            : null,
      );
    }
    _emitPlayback(_currentState.copyWith(shuffleEnabled: enabled));
  }

  @override
  Future<void> toggleShuffle() async {
    await setShuffleEnabled(!_currentState.shuffleEnabled);
  }

  @override
  Future<void> setRepeatMode(PlaybackRepeatMode mode) async {
    if (_disposed) return;
    _emitPlayback(_currentState.copyWith(repeatMode: mode));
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
    if (_disposed) return;
    final clamped = volume.isFinite ? volume.clamp(0.0, 1.0) : 1.0;
    _emitPlayback(_currentState.copyWith(volume: clamped));
  }

  @override
  Future<void> addToQueueNext(Track track) async {
    if (_disposed) return;
    if (_queue.isEmpty) {
      await setQueueAndPlay(<Track>[track], initialIndex: 0, autoPlay: false);
      return;
    }

    final insertIndex = (_currentState.currentIndex + 1).clamp(0, _queue.length);
    _queue.insert(insertIndex, track);
    _rebuildShuffleOrder(anchorIndex: _currentState.currentIndex);
    _emitPlayback(
      _currentState.copyWith(
        queue: List<Track>.unmodifiable(_queue),
      ),
    );
  }

  @override
  Future<void> appendToQueue(Track track) async {
    if (_disposed) return;
    if (_queue.isEmpty) {
      await setQueueAndPlay(<Track>[track], initialIndex: 0, autoPlay: false);
      return;
    }

    _queue.add(track);
    _rebuildShuffleOrder(anchorIndex: _currentState.currentIndex);
    _emitPlayback(
      _currentState.copyWith(
        queue: List<Track>.unmodifiable(_queue),
      ),
    );
  }

  @override
  Future<void> removeFromQueue(int index) async {
    if (_disposed || index < 0 || index >= _queue.length) return;

    if (_queue.length == 1) {
      await clearQueue();
      return;
    }

    final current = _currentState.currentIndex;
    _queue.removeAt(index);

    var nextIndex = current;
    var resetPosition = false;
    if (index < current) {
      nextIndex = current - 1;
    } else if (index == current) {
      nextIndex = current.clamp(0, _queue.length - 1);
      resetPosition = true;
      _resetPlayCountSession();
    }

    _rebuildShuffleOrder(anchorIndex: nextIndex);
    final nextTrack = nextIndex >= 0 ? _queue[nextIndex] : null;

    _emitPlayback(
      _currentState.copyWith(
        currentTrack: nextTrack,
        queue: List<Track>.unmodifiable(_queue),
        currentIndex: nextIndex,
        position: resetPosition ? Duration.zero : _currentState.position,
        duration: nextTrack?.duration ?? Duration.zero,
        bufferedPosition: nextTrack?.duration ?? Duration.zero,
      ),
    );
  }

  @override
  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    if (_disposed || _queue.isEmpty) return;
    if (oldIndex < 0 || oldIndex >= _queue.length) return;

    final targetIndex = newIndex.clamp(0, _queue.length - 1);
    if (oldIndex == targetIndex) return;

    final moved = _queue.removeAt(oldIndex);
    _queue.insert(targetIndex, moved);

    var nextIndex = _currentState.currentIndex;
    if (nextIndex == oldIndex) {
      nextIndex = targetIndex;
    } else if (oldIndex < nextIndex && targetIndex >= nextIndex) {
      nextIndex -= 1;
    } else if (oldIndex > nextIndex && targetIndex <= nextIndex) {
      nextIndex += 1;
    }

    _rebuildShuffleOrder(anchorIndex: nextIndex >= 0 ? nextIndex : null);

    _emitPlayback(
      _currentState.copyWith(
        currentTrack: nextIndex >= 0 ? _queue[nextIndex] : null,
        queue: List<Track>.unmodifiable(_queue),
        currentIndex: nextIndex,
      ),
    );
  }

  @override
  Future<void> clearQueue() async {
    if (_disposed) return;
    _queue.clear();
    _shuffleOrder = <int>[];
    _resetPlayCountSession();
    _emitPlayback(
      _currentState.copyWith(
        currentTrack: null,
        queue: const <Track>[],
        currentIndex: -1,
        isPlaying: false,
        position: Duration.zero,
        bufferedPosition: Duration.zero,
        duration: Duration.zero,
        isLoading: false,
      ),
    );
  }

  /// Removes all tracks queued after the active track while keeping the
  /// currently playing track intact.
  Future<void> clearUpNext() async {
    if (_disposed || _queue.isEmpty) return;
    final current = _currentState.currentIndex;
    if (current < 0 || current >= _queue.length - 1) return;

    _queue.removeRange(current + 1, _queue.length);
    _rebuildShuffleOrder(anchorIndex: current);
    _emitPlayback(
      _currentState.copyWith(
        queue: List<Track>.unmodifiable(_queue),
      ),
    );
  }

  @override
  Future<void> refreshTrackMetadata(Track updatedTrack) async {
    if (_disposed || _queue.isEmpty) return;
    var changed = false;
    for (var i = 0; i < _queue.length; i++) {
      if (_queue[i].id == updatedTrack.id) {
        _queue[i] = updatedTrack;
        changed = true;
      }
    }
    if (!changed) return;

    final current = _currentState.currentIndex;
    final nextCurrentTrack =
        (current >= 0 && current < _queue.length) ? _queue[current] : null;
    _emitPlayback(
      _currentState.copyWith(
        currentTrack: nextCurrentTrack,
        queue: List<Track>.unmodifiable(_queue),
      ),
    );
  }

  @override
  Future<void> applySettings(AppSettings settings) async {
    if (_disposed) return;

    _seekStepSeconds =
        AppSettings.allowedSeekSteps.contains(settings.seekStepSeconds)
            ? settings.seekStepSeconds
            : 10;
    _gaplessPlayback = settings.gaplessPlayback;
    _replayGainEnabled = settings.replayGainEnabled;

    _updateEqualizer(
      enabled: settings.eqEnabled,
      presetName: settings.eqPresetName,
      bandGains: settings.eqBandGains,
      notifyCallback: false,
    );
  }

  @override
  Future<void> setEqualizerEnabled(bool enabled) async {
    if (_disposed) return;
    _updateEqualizer(enabled: enabled, notifyCallback: true);
  }

  @override
  Future<void> setEqualizerBandGain(int bandIndex, double gainDecibels) async {
    if (_disposed) return;
    if (bandIndex < 0 || bandIndex >= _currentEqualizerState.bands.length) {
      return;
    }

    final bands = List<EqualizerBand>.from(_currentEqualizerState.bands);
    final band = bands[bandIndex];
    final clamped = gainDecibels.isFinite
        ? gainDecibels.clamp(band.minDecibels, band.maxDecibels)
        : 0.0;
    bands[bandIndex] = band.copyWith(gainDecibels: clamped);

    _currentEqualizerState = _currentEqualizerState.copyWith(
      presetName: 'Custom',
      bands: List<EqualizerBand>.unmodifiable(bands),
    );
    _emitEqualizer();
    _notifyEqualizerChanged();
  }

  @override
  Future<void> applyEqualizerPreset(
    String presetName,
    List<double> bandGains,
  ) async {
    if (_disposed) return;
    _updateEqualizer(
      presetName: presetName,
      bandGains: bandGains,
      notifyCallback: true,
    );
  }

  @override
  Future<void> resetEqualizer() async {
    if (_disposed) return;
    _updateEqualizer(
      presetName: 'Flat',
      bandGains: List<double>.filled(_currentEqualizerState.bands.length, 0.0),
      notifyCallback: true,
    );
  }

  // ---------------------------------------------------------------------------
  // Test simulation helpers
  // ---------------------------------------------------------------------------

  /// Advances playback position in tests and evaluates the play-count threshold.
  void simulatePosition(Duration position) {
    if (_disposed || !_currentState.hasTrack) return;
    final clamped = _clampPosition(position, _currentState.duration);
    _emitPlayback(_currentState.copyWith(position: clamped));
    _maybeRecordTrackPlay(clamped);
  }

  /// Simulates the current track reaching its end, applying repeat/queue rules.
  Future<void> simulateTrackCompletion() async {
    if (_disposed || !_currentState.hasTrack) return;

    switch (_currentState.repeatMode) {
      case PlaybackRepeatMode.one:
        _resetPlayCountSession();
        _emitPlayback(
          _currentState.copyWith(position: Duration.zero, isPlaying: true),
        );
        return;
      case PlaybackRepeatMode.all:
        final nextIndex = _resolveNextIndex(allowWrap: true);
        if (nextIndex != null) {
          await _jumpToIndex(nextIndex, preservePlaying: true);
        }
        return;
      case PlaybackRepeatMode.off:
        final nextIndex = _resolveNextIndex(allowWrap: false);
        if (nextIndex != null) {
          await _jumpToIndex(nextIndex, preservePlaying: true);
        } else {
          _emitPlayback(
            _currentState.copyWith(isPlaying: false, position: Duration.zero),
          );
        }
        return;
    }
  }

  /// Updates the active audio output route label for widget tests.
  void simulateOutputDevice(String label) {
    if (_disposed) return;
    _emitPlayback(_currentState.copyWith(outputDeviceLabel: label));
  }

  // ---------------------------------------------------------------------------
  // Internal helpers
  // ---------------------------------------------------------------------------

  Future<void> _jumpToIndex(
    int index, {
    required bool preservePlaying,
  }) async {
    if (index < 0 || index >= _queue.length) return;
    _resetPlayCountSession();
    final track = _queue[index];
    _emitPlayback(
      _currentState.copyWith(
        currentTrack: track,
        currentIndex: index,
        position: Duration.zero,
        bufferedPosition: track.duration,
        duration: track.duration,
        isPlaying: preservePlaying ? _currentState.isPlaying : false,
      ),
    );
  }

  List<int> _effectiveIndices() {
    if (_currentState.shuffleEnabled && _shuffleOrder.length == _queue.length) {
      return _shuffleOrder;
    }
    return List<int>.generate(_queue.length, (i) => i);
  }

  int? _resolveNextIndex({required bool allowWrap}) {
    if (_queue.isEmpty || _currentState.currentIndex < 0) return null;
    final order = _effectiveIndices();
    final pos = order.indexOf(_currentState.currentIndex);
    if (pos < 0) return null;
    if (pos + 1 < order.length) return order[pos + 1];
    return allowWrap ? order.first : null;
  }

  int? _resolvePreviousIndex({required bool allowWrap}) {
    if (_queue.isEmpty || _currentState.currentIndex < 0) return null;
    final order = _effectiveIndices();
    final pos = order.indexOf(_currentState.currentIndex);
    if (pos < 0) return null;
    if (pos - 1 >= 0) return order[pos - 1];
    return allowWrap ? order.last : null;
  }

  void _rebuildShuffleOrder({int? anchorIndex}) {
    _shuffleOrder = List<int>.generate(_queue.length, (i) => i);
    if (_shuffleOrder.length <= 1) return;
    _shuffleOrder.shuffle(_random);
    if (anchorIndex != null &&
        anchorIndex >= 0 &&
        anchorIndex < _shuffleOrder.length) {
      final pos = _shuffleOrder.indexOf(anchorIndex);
      if (pos > 0) {
        final first = _shuffleOrder[0];
        _shuffleOrder[0] = anchorIndex;
        _shuffleOrder[pos] = first;
      }
    }
  }

  void _updateEqualizer({
    bool? enabled,
    String? presetName,
    List<double>? bandGains,
    required bool notifyCallback,
  }) {
    var nextBands = _currentEqualizerState.bands;
    if (bandGains != null) {
      nextBands = List<EqualizerBand>.unmodifiable(
        List<EqualizerBand>.generate(_currentEqualizerState.bands.length, (i) {
          final band = _currentEqualizerState.bands[i];
          final rawGain = i < bandGains.length ? bandGains[i] : 0.0;
          final clampedGain = rawGain.isFinite
              ? rawGain.clamp(band.minDecibels, band.maxDecibels)
              : 0.0;
          return band.copyWith(gainDecibels: clampedGain);
        }),
      );
    }

    _currentEqualizerState = _currentEqualizerState.copyWith(
      enabled: enabled ?? _currentEqualizerState.enabled,
      presetName: presetName ?? _currentEqualizerState.presetName,
      bands: nextBands,
    );
    _emitEqualizer();

    if (notifyCallback) {
      _notifyEqualizerChanged();
    }
  }

  void _resetPlayCountSession() {
    _activePlaySessionId++;
    _countedPlaySessionId = -1;
  }

  void _maybeRecordTrackPlay(Duration position) {
    final callback = _onTrackPlayed;
    if (callback == null || _disposed || !_currentState.isPlaying) return;
    final track = _currentState.currentTrack;
    if (track == null || _countedPlaySessionId == _activePlaySessionId) return;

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
        // Ignore callback exceptions in fake controller.
      }
    }
  }

  void _emitPlayback(PlaybackStateSnapshot next) {
    if (_disposed) return;
    _currentState = next;
    if (!_playbackController.isClosed) {
      _playbackController.add(next);
    }
  }

  void _emitEqualizer() {
    if (_disposed) return;
    if (!_equalizerController.isClosed) {
      _equalizerController.add(_currentEqualizerState);
    }
  }

  void _notifyEqualizerChanged() {
    final callback = _onEqualizerChanged;
    if (callback == null) return;
    try {
      final result = callback(_currentEqualizerState);
      if (result is Future<void>) {
        unawaited(result.catchError((Object _) {}));
      }
    } catch (_) {
      // Ignore callback errors.
    }
  }

  static Duration _clampPosition(Duration position, Duration maxDuration) {
    if (position < Duration.zero) return Duration.zero;
    if (maxDuration > Duration.zero && position > maxDuration) {
      return maxDuration;
    }
    return position;
  }
}
