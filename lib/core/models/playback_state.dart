import 'package:flutter/foundation.dart';

import 'track.dart';

const _unset = Object();

/// Repeat mode for audio playback.
enum PlaybackRepeatMode {
  off,
  all,
  one,
}

/// Immutable snapshot of the active audio playback session.
@immutable
class PlaybackStateSnapshot {
  const PlaybackStateSnapshot({
    this.currentTrack,
    this.queue = const [],
    this.currentIndex = -1,
    this.isPlaying = false,
    this.position = Duration.zero,
    this.bufferedPosition = Duration.zero,
    this.duration = Duration.zero,
    this.shuffleEnabled = false,
    this.repeatMode = PlaybackRepeatMode.off,
    this.volume = 1.0,
    this.outputDeviceLabel = 'Phone Speaker',
    this.isLoading = false,
  });

  const PlaybackStateSnapshot.idle() : this();

  final Track? currentTrack;
  final List<Track> queue;
  final int currentIndex;
  final bool isPlaying;
  final Duration position;
  final Duration bufferedPosition;
  final Duration duration;
  final bool shuffleEnabled;
  final PlaybackRepeatMode repeatMode;
  final double volume;
  final String outputDeviceLabel;
  final bool isLoading;

  bool get hasTrack => currentTrack != null;

  bool get hasNext {
    if (queue.isEmpty) return false;
    if (repeatMode == PlaybackRepeatMode.all) return true;
    return currentIndex >= 0 && currentIndex < queue.length - 1;
  }

  bool get hasPrevious {
    if (queue.isEmpty) return false;
    if (repeatMode == PlaybackRepeatMode.all) return true;
    return currentIndex > 0;
  }

  double get progress {
    if (duration.inMilliseconds <= 0) return 0.0;
    return (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
  }

  PlaybackStateSnapshot copyWith({
    Object? currentTrack = _unset,
    List<Track>? queue,
    int? currentIndex,
    bool? isPlaying,
    Duration? position,
    Duration? bufferedPosition,
    Duration? duration,
    bool? shuffleEnabled,
    PlaybackRepeatMode? repeatMode,
    double? volume,
    String? outputDeviceLabel,
    bool? isLoading,
  }) {
    return PlaybackStateSnapshot(
      currentTrack: identical(currentTrack, _unset)
          ? this.currentTrack
          : currentTrack as Track?,
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      isPlaying: isPlaying ?? this.isPlaying,
      position: position ?? this.position,
      bufferedPosition: bufferedPosition ?? this.bufferedPosition,
      duration: duration ?? this.duration,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      repeatMode: repeatMode ?? this.repeatMode,
      volume: volume ?? this.volume,
      outputDeviceLabel: outputDeviceLabel ?? this.outputDeviceLabel,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PlaybackStateSnapshot &&
        other.currentTrack == currentTrack &&
        listEquals(other.queue, queue) &&
        other.currentIndex == currentIndex &&
        other.isPlaying == isPlaying &&
        other.position == position &&
        other.bufferedPosition == bufferedPosition &&
        other.duration == duration &&
        other.shuffleEnabled == shuffleEnabled &&
        other.repeatMode == repeatMode &&
        other.volume == volume &&
        other.outputDeviceLabel == outputDeviceLabel &&
        other.isLoading == isLoading;
  }

  @override
  int get hashCode => Object.hash(
        currentTrack,
        Object.hashAll(queue),
        currentIndex,
        isPlaying,
        position,
        bufferedPosition,
        duration,
        shuffleEnabled,
        repeatMode,
        volume,
        outputDeviceLabel,
        isLoading,
      );

  @override
  String toString() =>
      'PlaybackStateSnapshot(track: ${currentTrack?.title}, index: $currentIndex/${queue.length}, playing: $isPlaying)';
}
