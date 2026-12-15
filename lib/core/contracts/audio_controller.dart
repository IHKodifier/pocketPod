import '../models/models.dart';

/// Abstraction over PocketPod's local audio engine (just_audio + audio_service).
abstract interface class AudioController {
  Stream<PlaybackStateSnapshot> get playbackStateStream;
  PlaybackStateSnapshot get currentState;

  Stream<EqualizerState> get equalizerStateStream;
  EqualizerState get currentEqualizerState;

  Future<void> initialize();
  Future<void> dispose();

  // Playback & queue controls
  Future<void> setQueueAndPlay(
    List<Track> tracks, {
    int initialIndex = 0,
    bool autoPlay = true,
  });
  Future<void> play();
  Future<void> pause();
  Future<void> togglePlayPause();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> seekForward();
  Future<void> seekBackward();
  Future<void> skipToNext();
  Future<void> skipToPrevious();
  Future<void> skipToIndex(int index);
  Future<void> setShuffleEnabled(bool enabled);
  Future<void> toggleShuffle();
  Future<void> setRepeatMode(PlaybackRepeatMode mode);
  Future<void> cycleRepeatMode();
  Future<void> setVolume(double volume);

  // Queue editing
  Future<void> addToQueueNext(Track track);
  Future<void> appendToQueue(Track track);
  Future<void> removeFromQueue(int index);
  Future<void> reorderQueue(int oldIndex, int newIndex);
  Future<void> clearQueue();

  /// Refreshes metadata for any queued/active copy of [updatedTrack] without
  /// interrupting playback.
  Future<void> refreshTrackMetadata(Track updatedTrack);

  // Settings & 5-band hardware equalizer
  Future<void> applySettings(AppSettings settings);
  Future<void> setEqualizerEnabled(bool enabled);
  Future<void> setEqualizerBandGain(int bandIndex, double gainDecibels);
  Future<void> applyEqualizerPreset(
    String presetName,
    List<double> bandGains,
  );
  Future<void> resetEqualizer();
}
