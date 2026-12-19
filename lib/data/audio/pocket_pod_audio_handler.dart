// audio_session 0.2.4 marks AudioDeviceType as @experimental.
// ignore_for_file: experimental_member_use

import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/models/models.dart';
import '../../core/services/platform_bridge.dart';
import 'replay_gain_calculator.dart';

/// Callback notified whenever the user modifies equalizer settings via direct
/// equalizer controls.
typedef EqualizerChangedCallback = FutureOr<void> Function(
  EqualizerState state,
);

/// Callback invoked to persist a track's playback position in milliseconds.
typedef SaveTrackPositionCallback = Future<void> Function(
  String trackId,
  int positionMs,
);

/// Callback invoked to load a track's last saved playback position in ms.
typedef LoadTrackPositionCallback = Future<int> Function(String trackId);

/// Background-capable audio handler bridging `just_audio`, `audio_service`,
/// `audio_session`, and Android's 5-band hardware `AndroidEqualizer`.
///
/// Supports seamless gapless queues mixing local filesystem tracks
/// (`AudioSource.file`) and bundled demo assets (`AudioSource.asset`), OS media
/// controls (lockscreen, notification shade, Bluetooth), audio focus
/// interruptions / becoming-noisy handling, ReplayGain normalization, per-track
/// playback position resume, and live 5-band hardware EQ on Android with
/// virtual state mirroring elsewhere.
class PocketPodAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  static const double _duckedVolumeFactor = 0.3;
  static const Duration _previousTrackRestartThreshold = Duration(seconds: 3);
  static const Duration _periodicSaveInterval = Duration(seconds: 3);
  static const int _resumeEndMarginMs = 2000;

  /// Explicit Android 13+ `PlaybackStateCompat.CustomAction` identifier for
  /// seeking backward by the configured seek step interval.
  static const String customActionSeekBackward = 'seek_backward';

  /// Explicit Android 13+ `PlaybackStateCompat.CustomAction` identifier for
  /// seeking forward by the configured seek step interval.
  static const String customActionSeekForward = 'seek_forward';

  PocketPodAudioHandler({
    AudioPlayer? player,
    AndroidEqualizer? androidEqualizer,
    this._onEqualizerChanged,
    this._onSaveTrackPosition,
    this._loadTrackPosition,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    final isAndroid = !kIsWeb && Platform.isAndroid;
    if (player != null) {
      _player = player;
      _androidEqualizer = androidEqualizer;
    } else if (isAndroid) {
      final eq = androidEqualizer ?? AndroidEqualizer();
      _androidEqualizer = eq;
      _player = AudioPlayer(
        audioPipeline: AudioPipeline(androidAudioEffects: [eq]),
        handleInterruptions: false,
      );
    } else {
      _androidEqualizer = null;
      _player = AudioPlayer(handleInterruptions: false);
    }
  }

  late final AudioPlayer _player;
  late final AndroidEqualizer? _androidEqualizer;
  final EqualizerChangedCallback? _onEqualizerChanged;
  SaveTrackPositionCallback? _onSaveTrackPosition;
  LoadTrackPositionCallback? _loadTrackPosition;
  final DateTime Function() _clock;

  final List<Track> _tracks = <Track>[];
  final StreamController<EqualizerState> _equalizerController =
      StreamController<EqualizerState>.broadcast();
  final StreamController<String> _outputDeviceController =
      StreamController<String>.broadcast();
  final StreamController<void> _stateChangedController =
      StreamController<void>.broadcast();

  EqualizerState _equalizerState = EqualizerState.defaultFiveBand();
  AndroidEqualizerParameters? _hardwareEqParameters;

  bool _initialized = false;
  bool _disposed = false;
  bool _isDucked = false;
  bool _resumeAfterInterruption = false;

  double _masterVolume = 1.0;
  bool _replayGainEnabled = true;
  bool _gaplessPlayback = true;
  bool _rememberTrackPosition = true;
  int _seekStepSeconds = 10;
  bool _hapticFeedbackEnabled = true;
  HapticIntensity _hapticIntensity = HapticIntensity.mid;
  int _suppressExternalHapticDepth = 0;
  String _outputDeviceLabel = 'Phone Speaker';
  DateTime? _lastPeriodicSaveAt;

  StreamSubscription<PlaybackEvent>? _playbackEventSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<int?>? _currentIndexSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<PositionDiscontinuity>? _discontinuitySub;
  StreamSubscription<ProcessingState>? _processingStateSub;
  StreamSubscription<SequenceState>? _sequenceStateSub;
  StreamSubscription<void>? _becomingNoisySub;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  StreamSubscription<Set<AudioDevice>>? _devicesSub;

  /// Underlying `just_audio` player exposed for reactive stream wiring.
  AudioPlayer get player => _player;

  /// Current ordered list of tracks in the active queue.
  List<Track> get tracks => List<Track>.unmodifiable(_tracks);

  /// Whether Android hardware equalizer is attached on this platform.
  bool get hasHardwareEqualizer => _androidEqualizer != null;

  /// Whether gapless playback preference is currently enabled.
  bool get gaplessPlayback => _gaplessPlayback;

  /// Whether ReplayGain (Sound Check) is currently enabled.
  bool get replayGainEnabled => _replayGainEnabled;

  /// Whether per-track playback position resume is currently enabled.
  bool get rememberTrackPosition => _rememberTrackPosition;

  /// Configured seek step interval in seconds (`5`, `10`, `15`, or `30`).
  int get seekStepSeconds => _seekStepSeconds;

  /// Whether lock-screen / notification media button haptics are enabled.
  bool get hapticFeedbackEnabled => _hapticFeedbackEnabled;

  /// Configured haptic intensity for lock-screen / notification media controls.
  HapticIntensity get hapticIntensity => _hapticIntensity;

  /// Executes [action] without firing external/lock-screen haptic feedback
  /// (used for in-app Flutter button taps that already fire their own haptic,
  /// and internal audio-session interruption events).
  Future<T> runWithoutExternalHaptic<T>(Future<T> Function() action) async {
    _suppressExternalHapticDepth++;
    try {
      return await action();
    } finally {
      _suppressExternalHapticDepth--;
    }
  }

  bool get _canTriggerExternalHaptic =>
      !_disposed &&
      _hapticFeedbackEnabled &&
      _suppressExternalHapticDepth == 0;

  void _fireExternalMediaHaptic() {
    if (_disposed || !_hapticFeedbackEnabled) return;
    unawaited(
      PocketPodPlatformBridge.triggerBackgroundHaptic(
        enabled: _hapticFeedbackEnabled,
        intensity: _hapticIntensity,
      ),
    );
  }

  /// Attaches or updates per-track position persistence callbacks on an
  /// existing handler instance.
  void configurePositionPersistence({
    SaveTrackPositionCallback? onSaveTrackPosition,
    LoadTrackPositionCallback? loadTrackPosition,
  }) {
    if (onSaveTrackPosition != null) {
      _onSaveTrackPosition = onSaveTrackPosition;
    }
    if (loadTrackPosition != null) {
      _loadTrackPosition = loadTrackPosition;
    }
  }

  /// User-selected master volume (`0.0..1.0`, independent of ReplayGain/ducking).
  double get masterVolume => _masterVolume;

  /// Human-readable active audio output route label for the Now Playing pill.
  String get outputDeviceLabel => _outputDeviceLabel;

  /// Stream of active audio output route label updates.
  Stream<String> get outputDeviceStream => _outputDeviceController.stream;

  /// Broadcast stream of 5-band equalizer state snapshots.
  Stream<EqualizerState> get equalizerStateStream =>
      _equalizerController.stream;

  /// Latest 5-band equalizer state snapshot.
  EqualizerState get currentEqualizerState => _equalizerState;

  /// Internal notification stream triggered on queue/volume/settings updates.
  Stream<void> get stateChangedStream => _stateChangedController.stream;

  /// Configures `AudioSession`, hooks player streams to OS media controls, and
  /// binds Android hardware equalizer parameter discovery.
  Future<void> initialize() async {
    if (_initialized || _disposed) return;
    _initialized = true;

    _attachPlayerListeners();
    _attachHardwareEqualizerDiscovery();
    await _configureAudioSession();
  }

  Future<void> _configureAudioSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());

      _becomingNoisySub = session.becomingNoisyEventStream.listen((_) {
        if (!_disposed && _player.playing) {
          unawaited(runWithoutExternalHaptic(pause));
        }
      });

      _interruptionSub = session.interruptionEventStream.listen((event) {
        if (_disposed) return;
        _handleAudioInterruption(event);
      });

      _devicesSub = session.devicesStream.listen(
        _updateOutputDeviceLabel,
        onError: (_) {},
      );

      final initialDevices = await session.getDevices(
        includeInputs: false,
        includeOutputs: true,
      );
      _updateOutputDeviceLabel(initialDevices);
    } catch (_) {
      // Safe fallback in headless/unit-test environments without platform channels.
    }
  }

  void _handleAudioInterruption(AudioInterruptionEvent event) {
    if (event.begin) {
      switch (event.type) {
        case AudioInterruptionType.duck:
          _isDucked = true;
          unawaited(_applyEffectiveVolume());
          break;
        case AudioInterruptionType.pause:
          if (_player.playing) {
            _resumeAfterInterruption = true;
            unawaited(runWithoutExternalHaptic(pause));
          }
          break;
        case AudioInterruptionType.unknown:
          _resumeAfterInterruption = false;
          if (_player.playing) {
            unawaited(runWithoutExternalHaptic(pause));
          }
          break;
      }
    } else {
      switch (event.type) {
        case AudioInterruptionType.duck:
          _isDucked = false;
          unawaited(_applyEffectiveVolume());
          break;
        case AudioInterruptionType.pause:
          if (_resumeAfterInterruption) {
            _resumeAfterInterruption = false;
            unawaited(runWithoutExternalHaptic(play));
          }
          break;
        case AudioInterruptionType.unknown:
          _resumeAfterInterruption = false;
          break;
      }
    }
  }

  void _updateOutputDeviceLabel(Set<AudioDevice> devices) {
    final outputs = devices.where((d) => d.isOutput).toList();
    if (outputs.isEmpty) {
      _setOutputDeviceLabel('Phone Speaker');
      return;
    }

    // Prefer external / personal audio routes over built-in speakers.
    AudioDevice? preferred;
    for (final device in outputs) {
      if (_isBluetoothDevice(device.type)) {
        preferred = device;
        break;
      }
    }
    preferred ??= outputs.cast<AudioDevice?>().firstWhere(
          (d) =>
              d!.type == AudioDeviceType.wiredHeadphones ||
              d.type == AudioDeviceType.wiredHeadset ||
              d.type == AudioDeviceType.usbAudio ||
              d.type == AudioDeviceType.airPlay ||
              d.type == AudioDeviceType.carAudio,
          orElse: () => null,
        );
    preferred ??= outputs.first;

    _setOutputDeviceLabel(_formatAudioDeviceLabel(preferred));
  }

  bool _isBluetoothDevice(AudioDeviceType type) {
    return type == AudioDeviceType.bluetoothA2dp ||
        type == AudioDeviceType.bluetoothLe ||
        type == AudioDeviceType.bluetoothSco;
  }

  String _formatAudioDeviceLabel(AudioDevice device) {
    final trimmedName = device.name.trim();
    switch (device.type) {
      case AudioDeviceType.bluetoothA2dp:
      case AudioDeviceType.bluetoothLe:
      case AudioDeviceType.bluetoothSco:
        return trimmedName.isNotEmpty ? trimmedName : 'Bluetooth Audio';
      case AudioDeviceType.wiredHeadphones:
      case AudioDeviceType.wiredHeadset:
        return 'Wired Headphones';
      case AudioDeviceType.usbAudio:
        return trimmedName.isNotEmpty ? trimmedName : 'USB Audio';
      case AudioDeviceType.airPlay:
        return trimmedName.isNotEmpty ? trimmedName : 'AirPlay';
      case AudioDeviceType.carAudio:
        return trimmedName.isNotEmpty ? trimmedName : 'Car Audio';
      case AudioDeviceType.hdmi:
      case AudioDeviceType.hdmiArc:
      case AudioDeviceType.displayPort:
        return 'HDMI Audio';
      case AudioDeviceType.builtInSpeaker:
      case AudioDeviceType.builtInSpeakerSafe:
      case AudioDeviceType.builtInEarpiece:
        return 'Phone Speaker';
      default:
        return trimmedName.isNotEmpty ? trimmedName : 'Phone Speaker';
    }
  }

  void _setOutputDeviceLabel(String label) {
    if (_outputDeviceLabel == label || _disposed) return;
    _outputDeviceLabel = label;
    if (!_outputDeviceController.isClosed) {
      _outputDeviceController.add(label);
    }
    _notifyStateChanged();
  }

  void _attachPlayerListeners() {
    _playbackEventSub = _player.playbackEventStream.listen(
      _broadcastPlaybackState,
      onError: (_) {},
    );

    _playingSub = _player.playingStream.listen(
      (_) => _broadcastPlaybackState(_player.playbackEvent),
      onError: (_) {},
    );

    _sequenceStateSub = _player.sequenceStateStream.listen(
      (_) => _broadcastPlaybackState(_player.playbackEvent),
      onError: (_) {},
    );

    _currentIndexSub = _player.currentIndexStream.listen(
      (index) {
        _syncActiveMediaItem(index);
        unawaited(_applyEffectiveVolume());
        _broadcastPlaybackState(_player.playbackEvent);
      },
      onError: (_) {},
    );

    _durationSub = _player.durationStream.listen(
      (duration) {
        if (duration == null) return;
        final current = mediaItem.valueOrNull;
        if (current != null && current.duration != duration) {
          mediaItem.add(current.copyWith(duration: duration));
        }
      },
      onError: (_) {},
    );

    _processingStateSub = _player.processingStateStream.listen(
      (state) {
        if (state == ProcessingState.completed &&
            _player.loopMode == LoopMode.off) {
          unawaited(_handleQueueCompleted());
        }
      },
      onError: (_) {},
    );

    _positionSub = _player.positionStream.listen(
      _handlePositionUpdate,
      onError: (_) {},
    );

    _discontinuitySub = _player.positionDiscontinuityStream.listen(
      _handlePositionDiscontinuity,
      onError: (_) {},
    );
  }

  void _handlePositionUpdate(Duration position) {
    if (_disposed || !_rememberTrackPosition || !_player.playing) return;
    if (_player.processingState != ProcessingState.ready) return;
    final track = _currentTrack;
    if (track == null) return;

    final now = _clock();
    if (_lastPeriodicSaveAt != null &&
        now.difference(_lastPeriodicSaveAt!) < _periodicSaveInterval) {
      return;
    }
    _lastPeriodicSaveAt = now;
    unawaited(_saveTrackPosition(track.id, position.inMilliseconds));
  }

  void _handlePositionDiscontinuity(PositionDiscontinuity discontinuity) {
    if (_disposed) return;
    if (discontinuity.reason != PositionDiscontinuityReason.autoAdvance) {
      return;
    }
    unawaited(_onAutoAdvance(discontinuity));
  }

  Future<void> _onAutoAdvance(PositionDiscontinuity discontinuity) async {
    if (_disposed) return;

    final prevIndex = discontinuity.previousEvent.currentIndex;
    final nextIndex = discontinuity.event.currentIndex;

    if (prevIndex != null && prevIndex >= 0 && prevIndex < _tracks.length) {
      await _saveTrackPosition(_tracks[prevIndex].id, 0, force: true);
    }

    if (_disposed ||
        nextIndex == null ||
        nextIndex < 0 ||
        nextIndex >= _tracks.length ||
        nextIndex == prevIndex) {
      return;
    }

    final nextTrack = _tracks[nextIndex];
    final resumePosition = await _resolveResumePosition(nextTrack);
    if (_disposed || _player.currentIndex != nextIndex) return;

    _lastPeriodicSaveAt = _clock();
    if (resumePosition > Duration.zero) {
      try {
        await _player.seek(_clampPosition(resumePosition));
      } catch (_) {
        // Ignore transient seek failures during natural track auto-advance.
      }
    }
  }

  Future<void> _handleQueueCompleted() async {
    if (_disposed) return;
    final finishedTrack = _currentTrack;
    if (finishedTrack != null) {
      await _saveTrackPosition(finishedTrack.id, 0, force: true);
    }
    _lastPeriodicSaveAt = null;
    try {
      await _player.pause();
      await _player.seek(Duration.zero);
    } catch (_) {
      // Ignore transient player state errors during completion reset.
    }
  }

  void _attachHardwareEqualizerDiscovery() {
    final eq = _androidEqualizer;
    if (eq == null) return;

    eq.parameters.then((params) async {
      if (_disposed) return;
      _hardwareEqParameters = params;
      await _syncHardwareEqualizerFromParameters(params);
    }).catchError((Object _) {
      // Hardware EQ unavailable on this device; virtual EqualizerState remains active.
    });
  }

  Future<void> _syncHardwareEqualizerFromParameters(
    AndroidEqualizerParameters params,
  ) async {
    if (params.bands.isEmpty) return;

    final previousGains = _equalizerState.bandGains;
    final minDb = params.minDecibels;
    final maxDb = params.maxDecibels;

    final syncedBands = List<EqualizerBand>.generate(params.bands.length, (i) {
      final hwBand = params.bands[i];
      final desiredGain = i < previousGains.length
          ? previousGains[i]
          : hwBand.gain;
      final clampedGain = desiredGain.clamp(minDb, maxDb);
      return EqualizerBand(
        index: hwBand.index,
        centerFreqHz: hwBand.centerFrequency.round(),
        label: _formatFrequencyLabel(hwBand.centerFrequency),
        minDecibels: minDb,
        maxDecibels: maxDb,
        gainDecibels: clampedGain,
      );
    });

    _equalizerState = _equalizerState.copyWith(
      bands: List<EqualizerBand>.unmodifiable(syncedBands),
    );
    _emitEqualizerState();

    await _pushStateToHardwareEqualizer();
  }

  Future<void> _pushStateToHardwareEqualizer() async {
    final eq = _androidEqualizer;
    if (eq == null || _disposed) return;

    try {
      await eq.setEnabled(_equalizerState.enabled);
      final params = _hardwareEqParameters;
      if (params == null) return;

      final count = params.bands.length < _equalizerState.bands.length
          ? params.bands.length
          : _equalizerState.bands.length;
      for (var i = 0; i < count; i++) {
        final targetGain = _equalizerState.bands[i].gainDecibels.clamp(
          params.minDecibels,
          params.maxDecibels,
        );
        await params.bands[i].setGain(targetGain);
      }
    } catch (_) {
      // Do not crash playback if a device DSP rejects an EQ call.
    }
  }

  void _syncActiveMediaItem(int? index) {
    if (index == null || index < 0 || index >= _tracks.length) {
      mediaItem.add(null);
      return;
    }
    final track = _tracks[index];
    final item = trackToMediaItem(track);
    final playerDuration = _player.duration;
    mediaItem.add(
      playerDuration != null && playerDuration > Duration.zero
          ? item.copyWith(duration: playerDuration)
          : item,
    );
  }

  void _broadcastPlaybackState(PlaybackEvent event) {
    if (_disposed) return;

    final playing = _player.playing;
    final processingState = _mapProcessingState(_player.processingState);
    final queueIndex = _player.currentIndex;

    playbackState.add(
      PlaybackState(
        controls: buildLockScreenControls(
          playing: playing,
          seekStepSeconds: _seekStepSeconds,
        ),
        systemActions: const <MediaAction>{
          MediaAction.seek,
          MediaAction.rewind,
          MediaAction.fastForward,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.setRepeatMode,
          MediaAction.setShuffleMode,
          MediaAction.skipToQueueItem,
        },
        androidCompactActionIndices: const <int>[0, 2, 4],
        processingState: processingState,
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        repeatMode: _mapLoopModeToAudioService(_player.loopMode),
        shuffleMode: _player.shuffleModeEnabled
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
        queueIndex: (queueIndex != null &&
                queueIndex >= 0 &&
                queueIndex < _tracks.length)
            ? queueIndex
            : null,
      ),
    );
  }

  /// Builds the exact 5-button Android 13+ lock screen / notification transport
  /// controls matching Stitch `Lock Screen Widget 2026` from left to right:
  /// `[Previous, Seek back Ns, Play/Pause, Seek forward Ns, Next]`.
  ///
  /// Uses explicit [MediaControl.custom] (`PlaybackStateCompat.CustomAction`)
  /// entries for `seek_backward` and `seek_forward` so Android 13+ SystemUI
  /// renders both seek buttons with PocketPod's exact custom icons.
  static List<MediaControl> buildLockScreenControls({
    required bool playing,
    required int seekStepSeconds,
  }) {
    final step = AppSettings.allowedSeekSteps.contains(seekStepSeconds)
        ? seekStepSeconds
        : 10;
    return <MediaControl>[
      const MediaControl(
        androidIcon: 'drawable/ic_pp_skip_previous',
        label: 'Previous',
        action: MediaAction.skipToPrevious,
      ),
      MediaControl.custom(
        androidIcon: 'drawable/ic_pp_replay_$step',
        label: 'Seek back ${step}s',
        name: customActionSeekBackward,
      ),
      if (playing)
        const MediaControl(
          androidIcon: 'drawable/ic_pp_pause',
          label: 'Pause',
          action: MediaAction.pause,
        )
      else
        const MediaControl(
          androidIcon: 'drawable/ic_pp_play',
          label: 'Play',
          action: MediaAction.play,
        ),
      MediaControl.custom(
        androidIcon: 'drawable/ic_pp_forward_$step',
        label: 'Seek forward ${step}s',
        name: customActionSeekForward,
      ),
      const MediaControl(
        androidIcon: 'drawable/ic_pp_skip_next',
        label: 'Next',
        action: MediaAction.skipToNext,
      ),
    ];
  }

  /// Replaces the entire playback queue with [tracks], mixing local files and
  /// bundled demo assets seamlessly via `just_audio`'s `setAudioSources`.
  Future<void> setTrackQueue(
    List<Track> tracks, {
    int initialIndex = 0,
    bool autoPlay = true,
  }) async {
    if (_disposed) return;

    await _saveCurrentTrackPosition();

    final playableTracks = <Track>[];
    final sources = <AudioSource>[];
    final mediaItems = <MediaItem>[];

    for (final track in tracks) {
      final source = _buildAudioSource(track);
      if (source == null) continue;
      playableTracks.add(track);
      sources.add(source);
      mediaItems.add(trackToMediaItem(track));
    }

    if (playableTracks.isEmpty) {
      await clearTrackQueue(saveCurrentPosition: false);
      return;
    }

    final clampedIndex = initialIndex.clamp(0, playableTracks.length - 1);
    final initialTrack = playableTracks[clampedIndex];
    final resumePosition = await _resolveResumePosition(initialTrack);
    if (_disposed) return;

    final initialPosition = initialTrack.durationMs > 0 &&
            resumePosition > initialTrack.duration
        ? initialTrack.duration
        : resumePosition;

    _tracks
      ..clear()
      ..addAll(playableTracks);
    queue.add(List<MediaItem>.unmodifiable(mediaItems));
    mediaItem.add(mediaItems[clampedIndex]);

    if (!autoPlay && _player.playing) {
      await _player.pause();
    }

    await _player.setAudioSources(
      sources,
      initialIndex: clampedIndex,
      initialPosition: initialPosition,
      preload: true,
    );

    if (_player.shuffleModeEnabled) {
      await _player.shuffle();
    }

    _lastPeriodicSaveAt = _clock();
    await _applyEffectiveVolume();
    _broadcastPlaybackState(_player.playbackEvent);
    _notifyStateChanged();

    if (autoPlay) {
      await runWithoutExternalHaptic(play);
    }
  }

  /// Inserts [track] immediately after the currently playing track without
  /// interrupting active playback.
  Future<void> insertTrackNext(Track track) async {
    if (_disposed) return;
    if (_tracks.isEmpty) {
      await setTrackQueue(<Track>[track], initialIndex: 0, autoPlay: false);
      return;
    }

    final source = _buildAudioSource(track);
    if (source == null) return;

    final current = _player.currentIndex ?? 0;
    final insertIndex = (current + 1).clamp(0, _tracks.length);

    _tracks.insert(insertIndex, track);
    queue.add(
      List<MediaItem>.unmodifiable(_tracks.map(trackToMediaItem)),
    );
    await _player.insertAudioSource(insertIndex, source);
    _notifyStateChanged();
  }

  /// Appends [track] to the end of the queue without interrupting playback.
  Future<void> appendTrack(Track track) async {
    if (_disposed) return;
    if (_tracks.isEmpty) {
      await setTrackQueue(<Track>[track], initialIndex: 0, autoPlay: false);
      return;
    }

    final source = _buildAudioSource(track);
    if (source == null) return;

    _tracks.add(track);
    queue.add(
      List<MediaItem>.unmodifiable(_tracks.map(trackToMediaItem)),
    );
    await _player.addAudioSource(source);
    _notifyStateChanged();
  }

  /// Removes the track at [index] from the queue.
  Future<void> removeTrackAt(int index) async {
    if (_disposed || index < 0 || index >= _tracks.length) return;

    if (_tracks.length == 1) {
      await clearTrackQueue();
      return;
    }

    _tracks.removeAt(index);
    queue.add(
      List<MediaItem>.unmodifiable(_tracks.map(trackToMediaItem)),
    );
    await _player.removeAudioSourceAt(index);
    _syncActiveMediaItem(_player.currentIndex);
    await _applyEffectiveVolume();
    _broadcastPlaybackState(_player.playbackEvent);
    _notifyStateChanged();
  }

  /// Moves a track from [oldIndex] to post-removal index [newIndex].
  Future<void> reorderTrackQueue(int oldIndex, int newIndex) async {
    if (_disposed || _tracks.isEmpty) return;
    if (oldIndex < 0 || oldIndex >= _tracks.length) return;

    final targetIndex = newIndex.clamp(0, _tracks.length - 1);
    if (oldIndex == targetIndex) return;

    final moved = _tracks.removeAt(oldIndex);
    _tracks.insert(targetIndex, moved);
    queue.add(
      List<MediaItem>.unmodifiable(_tracks.map(trackToMediaItem)),
    );
    await _player.moveAudioSource(oldIndex, targetIndex);
    _syncActiveMediaItem(_player.currentIndex);
    _broadcastPlaybackState(_player.playbackEvent);
    _notifyStateChanged();
  }

  /// Clears all tracks from the queue and stops playback.
  Future<void> clearTrackQueue({bool saveCurrentPosition = true}) async {
    if (_disposed) return;

    if (saveCurrentPosition) {
      await _saveCurrentTrackPosition();
    }
    _lastPeriodicSaveAt = null;
    await _player.stop();
    await _player.clearAudioSources();
    _tracks.clear();
    queue.add(const <MediaItem>[]);
    mediaItem.add(null);
    _broadcastPlaybackState(_player.playbackEvent);
    _notifyStateChanged();
  }

  /// Removes all upcoming tracks after the currently active track while
  /// keeping the current track playing uninterrupted.
  Future<void> clearUpcomingTracks() async {
    if (_disposed || _tracks.isEmpty) return;
    final current = _player.currentIndex ?? -1;
    if (current < 0 || current >= _tracks.length - 1) return;

    final start = current + 1;
    final end = _tracks.length;
    _tracks.removeRange(start, end);
    queue.add(
      List<MediaItem>.unmodifiable(_tracks.map(trackToMediaItem)),
    );
    await _player.removeAudioSourceRange(start, end);
    _broadcastPlaybackState(_player.playbackEvent);
    _notifyStateChanged();
  }

  /// Sets the user master volume (`0.0..1.0`) and applies ReplayGain + ducking.
  Future<void> setMasterVolume(double volume) async {
    if (_disposed) return;
    _masterVolume = volume.isFinite ? volume.clamp(0.0, 1.0) : 1.0;
    await _applyEffectiveVolume();
    _notifyStateChanged();
  }

  /// Updates the configured seek step interval (`5`, `10`, `15`, or `30`s) and
  /// immediately re-broadcasts [playbackState] so Android lock screen &
  /// notification icons refresh live.
  void updateSeekStepSeconds(int seconds) {
    if (_disposed) return;
    _seekStepSeconds = AppSettings.allowedSeekSteps.contains(seconds)
        ? seconds
        : 10;
    _broadcastPlaybackState(_player.playbackEvent);
    _notifyStateChanged();
  }

  /// Refreshes metadata for any queued/active copy of [updatedTrack] in place
  /// without interrupting playback, updating the OS media notification item.
  void refreshTrackMetadata(Track updatedTrack) {
    if (_disposed || _tracks.isEmpty) return;

    var changed = false;
    for (var i = 0; i < _tracks.length; i++) {
      if (_tracks[i].id == updatedTrack.id) {
        _tracks[i] = updatedTrack;
        changed = true;
      }
    }
    if (!changed) return;

    queue.add(
      List<MediaItem>.unmodifiable(_tracks.map(trackToMediaItem)),
    );
    _syncActiveMediaItem(_player.currentIndex);
    _notifyStateChanged();
  }

  /// Applies persisted/updated [AppSettings] to the audio engine without
  /// triggering a circular settings-save callback.
  Future<void> applySettings(AppSettings settings) async {
    if (_disposed) return;

    final nextStep =
        AppSettings.allowedSeekSteps.contains(settings.seekStepSeconds)
            ? settings.seekStepSeconds
            : 10;
    final seekStepChanged = _seekStepSeconds != nextStep;
    _seekStepSeconds = nextStep;
    _gaplessPlayback = settings.gaplessPlayback;
    _replayGainEnabled = settings.replayGainEnabled;
    _rememberTrackPosition = settings.rememberTrackPosition;
    _hapticFeedbackEnabled = settings.hapticFeedbackEnabled;
    _hapticIntensity = settings.hapticIntensity;

    await _applyEffectiveVolume();
    await _updateEqualizerInternal(
      enabled: settings.eqEnabled,
      presetName: settings.eqPresetName,
      bandGains: settings.eqBandGains,
      notifySettingsCallback: false,
    );
    if (seekStepChanged) {
      _broadcastPlaybackState(_player.playbackEvent);
    }
    _notifyStateChanged();
  }

  /// Enables or bypasses the 5-band equalizer.
  Future<void> setEqualizerEnabled(bool enabled) async {
    if (_disposed) return;
    await _updateEqualizerInternal(
      enabled: enabled,
      notifySettingsCallback: true,
    );
  }

  /// Adjusts a single frequency band gain (in dB) and marks preset as `Custom`.
  Future<void> setEqualizerBandGain(int bandIndex, double gainDecibels) async {
    if (_disposed) return;
    if (bandIndex < 0 || bandIndex >= _equalizerState.bands.length) return;

    final updatedBands = List<EqualizerBand>.from(_equalizerState.bands);
    final band = updatedBands[bandIndex];
    final clamped = gainDecibels.isFinite
        ? gainDecibels.clamp(band.minDecibels, band.maxDecibels)
        : 0.0;
    updatedBands[bandIndex] = band.copyWith(gainDecibels: clamped);

    _equalizerState = _equalizerState.copyWith(
      presetName: 'Custom',
      bands: List<EqualizerBand>.unmodifiable(updatedBands),
    );
    _emitEqualizerState();
    await _pushStateToHardwareEqualizer();
    _notifyEqualizerChanged();
  }

  /// Applies a named preset and its 5 band gains (clamped to hardware range).
  Future<void> applyEqualizerPreset(
    String presetName,
    List<double> bandGains,
  ) async {
    if (_disposed) return;
    await _updateEqualizerInternal(
      presetName: presetName,
      bandGains: bandGains,
      notifySettingsCallback: true,
    );
  }

  /// Resets all equalizer bands to `0.0 dB` (`Flat`) while preserving enabled state.
  Future<void> resetEqualizer() async {
    if (_disposed) return;
    final flatGains = List<double>.filled(_equalizerState.bands.length, 0.0);
    await _updateEqualizerInternal(
      presetName: 'Flat',
      bandGains: flatGains,
      notifySettingsCallback: true,
    );
  }

  Future<void> _updateEqualizerInternal({
    bool? enabled,
    String? presetName,
    List<double>? bandGains,
    required bool notifySettingsCallback,
  }) async {
    var nextBands = _equalizerState.bands;
    if (bandGains != null) {
      nextBands = List<EqualizerBand>.unmodifiable(
        List<EqualizerBand>.generate(_equalizerState.bands.length, (i) {
          final band = _equalizerState.bands[i];
          final rawGain = i < bandGains.length ? bandGains[i] : 0.0;
          final clampedGain = rawGain.isFinite
              ? rawGain.clamp(band.minDecibels, band.maxDecibels)
              : 0.0;
          return band.copyWith(gainDecibels: clampedGain);
        }),
      );
    }

    _equalizerState = _equalizerState.copyWith(
      enabled: enabled ?? _equalizerState.enabled,
      presetName: presetName ?? _equalizerState.presetName,
      bands: nextBands,
    );
    _emitEqualizerState();
    await _pushStateToHardwareEqualizer();

    if (notifySettingsCallback) {
      _notifyEqualizerChanged();
    }
  }

  void _emitEqualizerState() {
    if (!_disposed && !_equalizerController.isClosed) {
      _equalizerController.add(_equalizerState);
    }
  }

  void _notifyEqualizerChanged() {
    final callback = _onEqualizerChanged;
    if (callback == null) return;
    try {
      final result = callback(_equalizerState);
      if (result is Future<void>) {
        unawaited(result.catchError((Object _) {}));
      }
    } catch (_) {
      // Never fail audio engine operations if persistence callback throws.
    }
  }

  void _notifyStateChanged() {
    if (!_disposed && !_stateChangedController.isClosed) {
      _stateChangedController.add(null);
    }
  }

  Future<void> _applyEffectiveVolume() async {
    if (_disposed) return;
    final index = _player.currentIndex;
    final activeTrack =
        (index != null && index >= 0 && index < _tracks.length)
            ? _tracks[index]
            : null;
    final effectiveVolume = ReplayGainCalculator.computeEffectiveVolume(
      masterVolume: _masterVolume,
      replayGainTrackDb: activeTrack?.replayGainTrackDb,
      replayGainEnabled: _replayGainEnabled,
      duckMultiplier: _isDucked ? _duckedVolumeFactor : 1.0,
    );
    try {
      await _player.setVolume(effectiveVolume);
    } catch (_) {
      // Ignore volume errors when player is unattached in headless tests.
    }
  }

  // ---------------------------------------------------------------------------
  // BaseAudioHandler / QueueHandler / SeekHandler overrides
  // ---------------------------------------------------------------------------

  @override
  Future<void> play() async {
    if (_disposed || _tracks.isEmpty) return;
    final shouldHaptic = _canTriggerExternalHaptic;
    _resumeAfterInterruption = false;
    try {
      final session = await AudioSession.instance;
      await session.setActive(true);
    } catch (_) {
      // Continue safely on platforms without AudioSession.
    }
    await _applyEffectiveVolume();
    _lastPeriodicSaveAt = _clock();
    // just_audio's play() Future does not complete until playback pauses/ends,
    // so launch it unawaited after activating session and applying ReplayGain.
    unawaited(_player.play().catchError((Object _) {}));
    if (shouldHaptic) {
      _fireExternalMediaHaptic();
    }
  }

  @override
  Future<void> pause() async {
    if (_disposed) return;
    final shouldHaptic = _canTriggerExternalHaptic;
    if (shouldHaptic) {
      // Fire before pausing so Android 13+ foreground service is still active.
      _fireExternalMediaHaptic();
    }
    await _player.pause();
    await _saveCurrentTrackPosition();
  }

  @override
  Future<void> stop() async {
    if (_disposed) return;
    _resumeAfterInterruption = false;
    await _saveCurrentTrackPosition();
    _lastPeriodicSaveAt = null;
    await _player.stop();
    try {
      final session = await AudioSession.instance;
      await session.setActive(false);
    } catch (_) {
      // Ignore session deactivation failures on unsupported platforms.
    }
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) async {
    if (_disposed) return;
    final clamped = _clampPosition(position);
    await _player.seek(clamped);
    final active = _currentTrack;
    if (active != null) {
      await _saveTrackPosition(active.id, clamped.inMilliseconds);
    }
  }

  @override
  Future<void> fastForward() async {
    if (_disposed || _tracks.isEmpty) return;
    if (_canTriggerExternalHaptic) {
      _fireExternalMediaHaptic();
    }
    final step = Duration(seconds: _seekStepSeconds);
    await seek(_player.position + step);
  }

  @override
  Future<void> rewind() async {
    if (_disposed || _tracks.isEmpty) return;
    if (_canTriggerExternalHaptic) {
      _fireExternalMediaHaptic();
    }
    final step = Duration(seconds: _seekStepSeconds);
    await seek(_player.position - step);
  }

  @override
  Future<dynamic> customAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {
    if (_disposed) return null;
    switch (name) {
      case customActionSeekBackward:
        await rewind();
        return null;
      case customActionSeekForward:
        await fastForward();
        return null;
      default:
        return super.customAction(name, extras);
    }
  }

  @override
  Future<void> onTaskRemoved() async {
    await _saveCurrentTrackPosition();
    await super.onTaskRemoved();
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (_disposed || index < 0 || index >= _tracks.length) return;
    await _saveCurrentTrackPosition();
    final targetTrack = _tracks[index];
    final resumePosition = await _resolveResumePosition(targetTrack);
    if (_disposed || index >= _tracks.length) return;

    final clampedResume = targetTrack.durationMs > 0 &&
            resumePosition > targetTrack.duration
        ? targetTrack.duration
        : resumePosition;
    await _player.seek(clampedResume, index: index);
    _lastPeriodicSaveAt = _clock();
    _syncActiveMediaItem(index);
    await _applyEffectiveVolume();
  }

  @override
  Future<void> skipToNext() async {
    if (_disposed || _tracks.isEmpty) return;
    if (_canTriggerExternalHaptic) {
      _fireExternalMediaHaptic();
    }

    if (_player.loopMode == LoopMode.one) {
      final target = _computeManualNextIndex();
      if (target != null) {
        await skipToQueueItem(target);
      }
      return;
    }

    final nextIndex = _player.nextIndex;
    if (nextIndex != null && nextIndex >= 0 && nextIndex < _tracks.length) {
      await skipToQueueItem(nextIndex);
      return;
    }

    if (_player.hasNext) {
      await _saveCurrentTrackPosition();
      await _player.seekToNext();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_disposed || _tracks.isEmpty) return;
    if (_canTriggerExternalHaptic) {
      _fireExternalMediaHaptic();
    }

    if (_player.position > _previousTrackRestartThreshold) {
      await seek(Duration.zero);
      return;
    }

    if (_player.loopMode == LoopMode.one) {
      final target = _computeManualPreviousIndex();
      if (target != null) {
        await skipToQueueItem(target);
      } else {
        await seek(Duration.zero);
      }
      return;
    }

    final previousIndex = _player.previousIndex;
    if (previousIndex != null &&
        previousIndex >= 0 &&
        previousIndex < _tracks.length) {
      await skipToQueueItem(previousIndex);
      return;
    }

    if (_player.hasPrevious) {
      await _saveCurrentTrackPosition();
      await _player.seekToPrevious();
    } else {
      await seek(Duration.zero);
    }
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    if (_disposed) return;
    final loopMode = switch (repeatMode) {
      AudioServiceRepeatMode.none => LoopMode.off,
      AudioServiceRepeatMode.one => LoopMode.one,
      AudioServiceRepeatMode.all || AudioServiceRepeatMode.group => LoopMode.all,
    };
    await _player.setLoopMode(loopMode);
    _broadcastPlaybackState(_player.playbackEvent);
    _notifyStateChanged();
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    if (_disposed) return;
    final enabled = shuffleMode != AudioServiceShuffleMode.none;
    if (enabled && _tracks.isNotEmpty) {
      await _player.shuffle();
    }
    await _player.setShuffleModeEnabled(enabled);
    _broadcastPlaybackState(_player.playbackEvent);
    _notifyStateChanged();
  }

  /// Releases all player, session, and stream resources.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;

    await _playbackEventSub?.cancel();
    await _playingSub?.cancel();
    await _currentIndexSub?.cancel();
    await _durationSub?.cancel();
    await _positionSub?.cancel();
    await _discontinuitySub?.cancel();
    await _processingStateSub?.cancel();
    await _sequenceStateSub?.cancel();
    await _becomingNoisySub?.cancel();
    await _interruptionSub?.cancel();
    await _devicesSub?.cancel();

    await _player.dispose();
    await _equalizerController.close();
    await _outputDeviceController.close();
    await _stateChangedController.close();
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  Track? get _currentTrack {
    final index = _player.currentIndex;
    if (index == null || index < 0 || index >= _tracks.length) return null;
    return _tracks[index];
  }

  Future<Duration> _resolveResumePosition(Track track) async {
    if (!_rememberTrackPosition) {
      return Duration.zero;
    }

    int savedMs;
    final loader = _loadTrackPosition;
    if (loader != null) {
      try {
        savedMs = await loader(track.id);
      } catch (_) {
        savedMs = track.lastPositionMs;
      }
    } else {
      savedMs = track.lastPositionMs;
    }

    if (savedMs <= 0) {
      return Duration.zero;
    }
    if (track.durationMs > 0 &&
        savedMs >= track.durationMs - _resumeEndMarginMs) {
      return Duration.zero;
    }
    return Duration(milliseconds: savedMs);
  }

  Future<void> _saveCurrentTrackPosition() async {
    if (_disposed || !_rememberTrackPosition) return;
    final track = _currentTrack;
    if (track == null) return;
    final positionMs = _player.processingState == ProcessingState.completed
        ? 0
        : _player.position.inMilliseconds;
    await _saveTrackPosition(track.id, positionMs);
  }

  Future<void> _saveTrackPosition(
    String trackId,
    int positionMs, {
    bool force = false,
  }) async {
    if (_disposed) return;
    if (!force && !_rememberTrackPosition) return;
    final callback = _onSaveTrackPosition;
    if (callback == null) return;
    final safeMs = positionMs < 0 ? 0 : positionMs;
    _lastPeriodicSaveAt = _clock();
    try {
      await callback(trackId, safeMs);
    } catch (_) {
      // Never allow persistence errors to interrupt audio playback.
    }
  }

  Duration _clampPosition(Duration position) {
    if (position < Duration.zero) return Duration.zero;
    final activeIndex = _player.currentIndex;
    final fallbackDuration = (activeIndex != null &&
            activeIndex >= 0 &&
            activeIndex < _tracks.length)
        ? _tracks[activeIndex].duration
        : Duration.zero;
    final maxDuration = _player.duration ?? fallbackDuration;
    if (maxDuration > Duration.zero && position > maxDuration) {
      return maxDuration;
    }
    return position;
  }

  int? _computeManualNextIndex() {
    final current = _player.currentIndex;
    if (current == null || _tracks.isEmpty) return null;
    final order = _player.effectiveIndices;
    if (order.isEmpty) return null;
    final pos = order.indexOf(current);
    if (pos < 0) return null;
    final nextPos = pos + 1;
    if (nextPos < order.length) {
      return order[nextPos];
    }
    return null;
  }

  int? _computeManualPreviousIndex() {
    final current = _player.currentIndex;
    if (current == null || _tracks.isEmpty) return null;
    final order = _player.effectiveIndices;
    if (order.isEmpty) return null;
    final pos = order.indexOf(current);
    if (pos < 0) return null;
    final prevPos = pos - 1;
    if (prevPos >= 0) {
      return order[prevPos];
    }
    return null;
  }

  static AudioSource? _buildAudioSource(Track track) {
    final item = trackToMediaItem(track);
    if (track.filePath != null && track.filePath!.isNotEmpty) {
      return AudioSource.file(track.filePath!, tag: item);
    }
    if (track.assetPath != null && track.assetPath!.isNotEmpty) {
      return AudioSource.asset(track.assetPath!, tag: item);
    }
    return null;
  }

  /// Converts a PocketPod [Track] into an OS-ready `audio_service` [MediaItem].
  static MediaItem trackToMediaItem(Track track) {
    Uri? artUri;
    if (track.artworkPath != null && track.artworkPath!.isNotEmpty) {
      artUri = Uri.file(track.artworkPath!);
    }
    return MediaItem(
      id: track.id,
      title: track.title,
      artist: track.artist,
      album: track.album,
      duration: track.durationMs > 0 ? track.duration : null,
      artUri: artUri,
      extras: <String, dynamic>{
        'trackId': track.id,
        'formatLabel': track.formatLabel,
        if (track.filePath != null) 'filePath': track.filePath,
        if (track.assetPath != null) 'assetPath': track.assetPath,
        if (track.replayGainTrackDb != null)
          'replayGainTrackDb': track.replayGainTrackDb,
        'isDemo': track.isDemo,
      },
    );
  }

  static AudioProcessingState _mapProcessingState(ProcessingState state) {
    return switch (state) {
      ProcessingState.idle => AudioProcessingState.idle,
      ProcessingState.loading => AudioProcessingState.loading,
      ProcessingState.buffering => AudioProcessingState.buffering,
      ProcessingState.ready => AudioProcessingState.ready,
      ProcessingState.completed => AudioProcessingState.completed,
    };
  }

  static AudioServiceRepeatMode _mapLoopModeToAudioService(LoopMode mode) {
    return switch (mode) {
      LoopMode.off => AudioServiceRepeatMode.none,
      LoopMode.one => AudioServiceRepeatMode.one,
      LoopMode.all => AudioServiceRepeatMode.all,
    };
  }

  static String _formatFrequencyLabel(double hz) {
    if (hz >= 1000.0) {
      final khz = hz / 1000.0;
      if ((khz - khz.roundToDouble()).abs() < 0.05) {
        return '${khz.round()}kHz';
      }
      return '${khz.toStringAsFixed(1)}kHz';
    }
    return '${hz.round()}Hz';
  }
}
