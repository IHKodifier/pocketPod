import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';
import '../providers/app_providers.dart';
import '../theme/theme.dart';
import 'album_artwork.dart';
import 'duration_formatter.dart';
import 'marquee_text.dart';
import 'transport_button.dart';

/// Frosted floating mini-player bar positioned directly above [PocketPodBottomNav].
class MiniPlayerBar extends StatelessWidget {
  const MiniPlayerBar({
    super.key,
    required this.track,
    required this.isPlaying,
    required this.position,
    required this.duration,
    required this.onTap,
    required this.onTogglePlayPause,
    required this.onSkipNext,
    this.onSkipPrevious,
    this.margin = const EdgeInsets.fromLTRB(14, 0, 14, 8),
  });

  /// Convenience constructor directly from a [PlaybackStateSnapshot].
  factory MiniPlayerBar.fromPlaybackState({
    Key? key,
    required PlaybackStateSnapshot playbackState,
    required VoidCallback onTap,
    required VoidCallback onTogglePlayPause,
    required VoidCallback onSkipNext,
    VoidCallback? onSkipPrevious,
    EdgeInsetsGeometry margin = const EdgeInsets.fromLTRB(14, 0, 14, 8),
  }) {
    final track = playbackState.currentTrack!;
    final effectiveDuration = playbackState.duration.inMilliseconds > 0
        ? playbackState.duration
        : track.duration;
    return MiniPlayerBar(
      key: key,
      track: track,
      isPlaying: playbackState.isPlaying,
      position: playbackState.position,
      duration: effectiveDuration,
      onTap: onTap,
      onTogglePlayPause: onTogglePlayPause,
      onSkipNext: onSkipNext,
      onSkipPrevious: onSkipPrevious,
      margin: margin,
    );
  }

  final Track track;
  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final VoidCallback onTap;
  final VoidCallback onTogglePlayPause;
  final VoidCallback onSkipNext;
  final VoidCallback? onSkipPrevious;
  final EdgeInsetsGeometry margin;

  bool _hasProviderScope(BuildContext context) {
    try {
      ProviderScope.containerOf(context, listen: false);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final radius = BorderRadius.circular(PocketPodRadii.cardLg);
    final hasScope = _hasProviderScope(context);

    return Padding(
      padding: margin,
      child: GestureDetector(
        onTap: onTap,
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity < -250) {
            onSkipNext();
          } else if (velocity > 250 && onSkipPrevious != null) {
            onSkipPrevious!();
          }
        },
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: colors.miniPlayerShadow,
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: RepaintBoundary(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: AnimatedContainer(
                  duration: PocketPodMotion.themeCrossfade,
                  curve: PocketPodMotion.standardCurve,
                  decoration: BoxDecoration(
                    color: colors.miniPlayerBg,
                    borderRadius: radius,
                    border: Border.all(
                      color: colors.hairlineBorder,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: PocketPodSpacing.space10,
                          vertical: PocketPodSpacing.space8,
                        ),
                        child: Row(
                          children: [
                            RepaintBoundary(
                              child: AlbumArtwork(
                                artworkPath: track.artworkPath,
                                artworkBytes: track.artworkBytes,
                                title: track.album,
                                artist: track.artist,
                                size: 40,
                                borderRadius: PocketPodRadii.md,
                                fallbackIcon: Icons.music_note_rounded,
                                gradientOverride: kPocketPodBlueGradient,
                              ),
                            ),
                            const SizedBox(width: PocketPodSpacing.space10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  MarqueeText(
                                    track.title,
                                    textAlign: TextAlign.start,
                                    style: PocketPodTypography.bodyMedium(
                                      color: colors.textPrimary,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  if (hasScope)
                                    _MiniPlayerLiveSubtitle(
                                      trackId: track.id,
                                      artist: track.artist,
                                      fallbackPosition: position,
                                      fallbackDuration: duration,
                                      trackDuration: track.duration,
                                    )
                                  else
                                    _MiniPlayerStaticSubtitle(
                                      artist: track.artist,
                                      position: position,
                                      duration: duration.inMilliseconds > 0
                                          ? duration
                                          : track.duration,
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: PocketPodSpacing.space8),
                            if (hasScope)
                              _MiniPlayerScopedControls(
                                isPlaying: isPlaying,
                                onTogglePlayPause: onTogglePlayPause,
                                onSkipNext: onSkipNext,
                                onSkipPrevious: onSkipPrevious,
                              )
                            else
                              _MiniPlayerControlButtons(
                                isPlaying: isPlaying,
                                hapticEnabled: true,
                                hapticIntensity: HapticIntensity.mid,
                                onTogglePlayPause: onTogglePlayPause,
                                onSkipNext: onSkipNext,
                                onSkipPrevious: onSkipPrevious,
                              ),
                          ],
                        ),
                      ),
                      // Isolated 2dp hairline bottom progress line
                      if (hasScope)
                        _MiniPlayerProgressLine(
                          trackId: track.id,
                          fallbackPosition: position,
                          fallbackDuration: duration,
                          trackDurationMs: track.durationMs,
                        )
                      else
                        _StaticProgressBar(
                          progress: _computeProgress(
                            position: position,
                            duration: duration,
                            trackDurationMs: track.durationMs,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

double _computeProgress({
  required Duration position,
  required Duration duration,
  required int trackDurationMs,
}) {
  final totalMs = duration.inMilliseconds > 0
      ? duration.inMilliseconds
      : trackDurationMs;
  if (totalMs <= 0) return 0.0;
  return (position.inMilliseconds / totalMs).clamp(0.0, 1.0);
}

class _MiniPlayerProgressLine extends ConsumerWidget {
  const _MiniPlayerProgressLine({
    required this.trackId,
    required this.fallbackPosition,
    required this.fallbackDuration,
    required this.trackDurationMs,
  });

  final String trackId;
  final Duration fallbackPosition;
  final Duration fallbackDuration;
  final int trackDurationMs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liveTick = ref.watch(
      playbackStateProvider.select((asyncState) {
        final state = asyncState.valueOrNull;
        if (state == null || state.currentTrack?.id != trackId) {
          return null;
        }
        return (state.position, state.duration);
      }),
    );

    final effectivePosition = liveTick?.$1 ?? fallbackPosition;
    final effectiveDuration = liveTick?.$2 ?? fallbackDuration;
    final progress = _computeProgress(
      position: effectivePosition,
      duration: effectiveDuration,
      trackDurationMs: trackDurationMs,
    );

    return RepaintBoundary(
      child: _StaticProgressBar(progress: progress),
    );
  }
}

class _StaticProgressBar extends StatelessWidget {
  const _StaticProgressBar({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    return SizedBox(
      height: 2,
      width: double.infinity,
      child: ColoredBox(
        color: colors.sliderTrackBg,
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: progress,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: kPocketPodScrubberGradient,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniPlayerLiveSubtitle extends ConsumerWidget {
  const _MiniPlayerLiveSubtitle({
    required this.trackId,
    required this.artist,
    required this.fallbackPosition,
    required this.fallbackDuration,
    required this.trackDuration,
  });

  final String trackId;
  final String artist;
  final Duration fallbackPosition;
  final Duration fallbackDuration;
  final Duration trackDuration;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liveTick = ref.watch(
      playbackStateProvider.select((asyncState) {
        final state = asyncState.valueOrNull;
        if (state == null || state.currentTrack?.id != trackId) {
          return null;
        }
        return (state.position, state.duration);
      }),
    );

    final effectivePosition = liveTick?.$1 ?? fallbackPosition;
    final candidateDuration = liveTick?.$2 ?? fallbackDuration;
    final total = candidateDuration.inMilliseconds > 0
        ? candidateDuration
        : trackDuration;

    return _MiniPlayerStaticSubtitle(
      artist: artist,
      position: effectivePosition,
      duration: total,
    );
  }
}

class _MiniPlayerStaticSubtitle extends StatelessWidget {
  const _MiniPlayerStaticSubtitle({
    required this.artist,
    required this.position,
    required this.duration,
  });

  final String artist;
  final Duration position;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final elapsedText = DurationFormatter.format(position);
    final totalText = DurationFormatter.format(duration);
    return Text(
      '$artist · $elapsedText / $totalText',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: PocketPodTypography.microLabel(
        color: colors.textSecondary,
        weight: FontWeight.w400,
        tabular: true,
      ),
    );
  }
}

/// Alias matching DESIGN_SYSTEM.md §5.3.
typedef PocketPodMiniPlayer = MiniPlayerBar;

class _MiniPlayerScopedControls extends ConsumerWidget {
  const _MiniPlayerScopedControls({
    required this.isPlaying,
    required this.onTogglePlayPause,
    required this.onSkipNext,
    this.onSkipPrevious,
  });

  final bool isPlaying;
  final VoidCallback onTogglePlayPause;
  final VoidCallback onSkipNext;
  final VoidCallback? onSkipPrevious;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (hapticEnabled, hapticIntensity) = ref.watch(
      settingsControllerProvider.select(
        (s) => (s.hapticFeedbackEnabled, s.hapticIntensity),
      ),
    );

    return _MiniPlayerControlButtons(
      isPlaying: isPlaying,
      hapticEnabled: hapticEnabled,
      hapticIntensity: hapticIntensity,
      onTogglePlayPause: onTogglePlayPause,
      onSkipNext: onSkipNext,
      onSkipPrevious: onSkipPrevious,
    );
  }
}

class _MiniPlayerControlButtons extends StatelessWidget {
  const _MiniPlayerControlButtons({
    required this.isPlaying,
    required this.hapticEnabled,
    required this.hapticIntensity,
    required this.onTogglePlayPause,
    required this.onSkipNext,
    this.onSkipPrevious,
  });

  final bool isPlaying;
  final bool hapticEnabled;
  final HapticIntensity hapticIntensity;
  final VoidCallback onTogglePlayPause;
  final VoidCallback onSkipNext;
  final VoidCallback? onSkipPrevious;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onSkipPrevious != null) ...[
          PocketPodTransportButton(
            icon: Icons.skip_previous_rounded,
            size: 34,
            iconSize: 18,
            motion: TransportButtonMotion.skipPrevious,
            tooltip: 'Previous track',
            enableHaptics: true,
            hapticEnabled: hapticEnabled,
            hapticIntensity: hapticIntensity,
            onTap: onSkipPrevious,
          ),
          const SizedBox(width: PocketPodSpacing.space4),
        ],
        PocketPodTransportButton(
          icon: isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
          size: 36,
          iconSize: 20,
          heroPrimary: true,
          tooltip: isPlaying ? 'Pause' : 'Play',
          enableHaptics: true,
          hapticEnabled: hapticEnabled,
          hapticIntensity: hapticIntensity,
          onTap: onTogglePlayPause,
        ),
        const SizedBox(width: PocketPodSpacing.space4),
        PocketPodTransportButton(
          icon: Icons.skip_next_rounded,
          size: 34,
          iconSize: 18,
          motion: TransportButtonMotion.skipNext,
          tooltip: 'Next track',
          enableHaptics: true,
          hapticEnabled: hapticEnabled,
          hapticIntensity: hapticIntensity,
          onTap: onSkipNext,
        ),
      ],
    );
  }
}
