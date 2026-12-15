import 'dart:ui';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/theme.dart';
import 'album_artwork.dart';
import 'duration_formatter.dart';
import 'pocket_pod_controls.dart';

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

  double get _progress {
    final totalMs = duration.inMilliseconds > 0
        ? duration.inMilliseconds
        : track.durationMs;
    if (totalMs <= 0) return 0.0;
    return (position.inMilliseconds / totalMs).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final total =
        duration.inMilliseconds > 0 ? duration : track.duration;
    final elapsedText = DurationFormatter.format(position);
    final totalText = DurationFormatter.format(total);
    final radius = BorderRadius.circular(PocketPodRadii.cardLg);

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
                        horizontal: PocketPodSpacing.space12,
                        vertical: PocketPodSpacing.space8,
                      ),
                      child: Row(
                        children: [
                          AlbumArtwork(
                            artworkPath: track.artworkPath,
                            artworkBytes: track.artworkBytes,
                            title: track.album,
                            artist: track.artist,
                            size: 40,
                            borderRadius: PocketPodRadii.md,
                            fallbackIcon: Icons.music_note_rounded,
                            gradientOverride: kPocketPodBlueGradient,
                          ),
                          const SizedBox(width: PocketPodSpacing.space10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: PocketPodTypography.bodyMedium(
                                    color: colors.textPrimary,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  '${track.artist} · $elapsedText / $totalText',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: PocketPodTypography.microLabel(
                                    color: colors.textSecondary,
                                    weight: FontWeight.w400,
                                    tabular: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: PocketPodSpacing.space8),
                          PocketPodChip.icon(
                            icon: isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 36,
                            iconSize: 20,
                            tooltip: isPlaying ? 'Pause' : 'Play',
                            onTap: onTogglePlayPause,
                          ),
                          const SizedBox(width: PocketPodSpacing.space6),
                          PocketPodChip.icon(
                            icon: Icons.skip_next_rounded,
                            size: 36,
                            iconSize: 20,
                            tooltip: 'Next track',
                            onTap: onSkipNext,
                          ),
                        ],
                      ),
                    ),
                    // Hairline 2dp bottom progress bar
                    SizedBox(
                      height: 2,
                      width: double.infinity,
                      child: ColoredBox(
                        color: colors.sliderTrackBg,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: _progress,
                            child: const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: kPocketPodScrubberGradient,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Alias matching DESIGN_SYSTEM.md §5.3.
typedef PocketPodMiniPlayer = MiniPlayerBar;
