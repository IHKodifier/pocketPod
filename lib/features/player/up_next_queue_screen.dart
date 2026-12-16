import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';

/// Up Next Queue screen matching Stitch `Up Next Queue 2026` in both
/// Daylight and immersive Smoked Charcoal (`#0E0F13`) themes.
class UpNextQueueScreen extends ConsumerWidget {
  const UpNextQueueScreen({super.key});

  void _handleBack(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/now-playing');
    }
  }

  void _openNowPlaying(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      final matches = router.routerDelegate.currentConfiguration.matches;
      final cameFromNowPlaying = matches.length >= 2 &&
          matches[matches.length - 2].matchedLocation == '/now-playing';
      if (cameFromNowPlaying && context.canPop()) {
        context.pop();
        return;
      }
      context.push('/now-playing');
      return;
    }
    _handleBack(context);
  }

  Future<void> _clearUpcoming(
    BuildContext context,
    WidgetRef ref,
    PlaybackStateSnapshot playback,
  ) async {
    final audio = ref.read(audioControllerProvider);
    final queue = playback.queue;
    if (queue.isEmpty) return;

    if (playback.currentIndex < 0) {
      await audio.clearQueue();
    } else {
      for (var i = queue.length - 1; i > playback.currentIndex; i--) {
        await audio.removeFromQueue(i);
      }
    }

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Cleared upcoming tracks from Up Next')),
    );
  }

  Future<void> _saveQueueAsPlaylist(
    BuildContext context,
    WidgetRef ref,
    List<Track> tracks,
  ) async {
    if (tracks.isEmpty) return;

    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _QueueNameDialog(
        title: 'Save Queue as Playlist',
        confirmLabel: 'Save',
      ),
    );

    if (name == null || name.isEmpty || !context.mounted) return;

    final repo = ref.read(libraryRepositoryProvider);
    final playlist = await repo.createPlaylist(
      name: name,
      kind: PlaylistKind.custom,
    );
    await repo.addTracksToPlaylist(
      playlist.id,
      tracks.map((t) => t.id).toList(growable: false),
    );
    ref.read(libraryRevisionProvider.notifier).state++;

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Saved "${playlist.name}" (${tracks.length} ${tracks.length == 1 ? 'track' : 'tracks'})',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.pocketPodColors;
    final playback = ref.watch(currentPlaybackStateProvider);
    final (hapticEnabled, hapticIntensity) = ref.watch(
      settingsControllerProvider.select(
        (s) => (s.hapticFeedbackEnabled, s.hapticIntensity),
      ),
    );
    final audio = ref.read(audioControllerProvider);

    final currentTrack = playback.currentTrack;
    final queue = playback.queue;
    final currentIndex = playback.currentIndex;
    final upcomingStartIndex = currentIndex >= 0 ? currentIndex + 1 : 0;
    final upcomingTracks = upcomingStartIndex < queue.length
        ? queue.sublist(upcomingStartIndex)
        : const <Track>[];

    final upcomingDurationMs = upcomingTracks.fold<int>(
      0,
      (sum, track) => sum + track.durationMs,
    );
    final upcomingCountText = upcomingTracks.isEmpty
        ? 'No upcoming tracks'
        : '${upcomingTracks.length} Queued · ${DurationFormatter.formatSummary(Duration(milliseconds: upcomingDurationMs))}';

    final saveableTracks = <Track>[
      ?currentTrack,
      ...upcomingTracks,
    ];

    return PocketPodScaffold(
      immersive: true,
      topBar: PocketPodTopBar(
        immersive: true,
        title: 'Up Next',
        backLabel: 'Now Playing',
        onBack: () => _handleBack(context),
        trailingTitleText: upcomingCountText,
        showThemeToggle: true,
        trailingAction: PocketPodChip(
          label: 'Clear',
          leadingIcon: Icons.clear_all_rounded,
          immersive: true,
          height: 30,
          horizontalPadding: 11,
          iconSize: 15,
          fontSize: 11,
          tooltip: 'Clear upcoming queue',
          onTap: upcomingTracks.isEmpty
              ? null
              : () => _clearUpcoming(context, ref, playback),
        ),
      ),
      bottomNavigationBar: _QueueBottomDock(
        playback: playback,
        canSave: saveableTracks.isNotEmpty,
        hapticEnabled: hapticEnabled,
        hapticIntensity: hapticIntensity,
        onSavePlaylist: () =>
            _saveQueueAsPlaylist(context, ref, saveableTracks),
        onTogglePlayPause: () => audio.togglePlayPause(),
        onSkipNext: () => audio.skipToNext(),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (currentTrack != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: _ActiveNowPlayingCard(
                track: currentTrack,
                playback: playback,
                hapticEnabled: hapticEnabled,
                hapticIntensity: hapticIntensity,
                onTap: () => _openNowPlaying(context),
                onTogglePlayPause: () => audio.togglePlayPause(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: SectionLabel(
              title: 'Playing Next',
              trailingText: upcomingTracks.isEmpty
                  ? null
                  : 'Drag to reorder · Tap to play',
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
          ),
          Expanded(
            child: upcomingTracks.isEmpty
                ? SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                    child: PocketPodCard(
                      borderRadius: PocketPodRadii.cardLg,
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.queue_music_rounded,
                            size: 32,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            currentTrack == null
                                ? 'Your Queue is Empty'
                                : 'Nothing Queued After This Track',
                            style: PocketPodTypography.cardTitleLarge(
                              color: colors.textPrimary,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Play an album, playlist, or add songs from your library to build an Up Next queue.',
                            style: PocketPodTypography.captionMeta(
                              color: colors.textSecondary,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 14),
                          PocketPodChip(
                            label: 'Browse Songs',
                            leadingIcon: Icons.music_note_rounded,
                            primary: true,
                            height: 32,
                            horizontalPadding: 14,
                            onTap: () => context.go('/songs'),
                          ),
                        ],
                      ),
                    ),
                  )
                : ReorderableListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                    buildDefaultDragHandles: false,
                    itemCount: upcomingTracks.length,
                    onReorderItem: (oldLocal, newLocal) {
                      final oldQueueIndex = upcomingStartIndex + oldLocal;
                      final newQueueIndex = upcomingStartIndex + newLocal;
                      audio.reorderQueue(oldQueueIndex, newQueueIndex);
                    },
                    proxyDecorator: (child, index, animation) {
                      return AnimatedBuilder(
                        animation: animation,
                        builder: (context, childWidget) {
                          final elevation =
                              Curves.easeOut.transform(animation.value);
                          return Transform.scale(
                            scale: 1.0 + (0.02 * elevation),
                            child: Material(
                              color: Colors.transparent,
                              elevation: 8 * elevation,
                              borderRadius:
                                  BorderRadius.circular(PocketPodRadii.cardMd),
                              child: childWidget,
                            ),
                          );
                        },
                        child: child,
                      );
                    },
                    itemBuilder: (context, localIndex) {
                      final track = upcomingTracks[localIndex];
                      final queueIndex = upcomingStartIndex + localIndex;
                      return Padding(
                        key: ValueKey('queue_${track.id}_$queueIndex'),
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Dismissible(
                          key: ValueKey('dismiss_${track.id}_$queueIndex'),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) => audio.removeFromQueue(queueIndex),
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            decoration: BoxDecoration(
                              color: colors.statusDanger.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(
                                PocketPodRadii.cardMd,
                              ),
                              border: Border.all(
                                color:
                                    colors.statusDanger.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Icon(
                              Icons.delete_outline_rounded,
                              color: colors.statusDanger,
                              size: 20,
                            ),
                          ),
                          child: PocketPodCard(
                            borderRadius: PocketPodRadii.cardMd,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            onTap: () => audio.skipToIndex(queueIndex),
                            child: Row(
                              children: [
                                ArtistAvatar(
                                  artistName: track.artist,
                                  size: 40,
                                  borderRadius: PocketPodRadii.md,
                                  imagePath: track.artworkPath,
                                  imageBytes: track.artworkBytes,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        track.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: PocketPodTypography.bodyMedium(
                                          color: colors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${track.artist} · ${DurationFormatter.formatMs(track.durationMs)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: PocketPodTypography.captionMeta(
                                          color: colors.textSecondary,
                                          tabular: true,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 4),
                                IconButton(
                                  onPressed: () =>
                                      audio.removeFromQueue(queueIndex),
                                  icon: Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: colors.textSecondary,
                                  ),
                                  tooltip: 'Remove from queue',
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                ),
                                ReorderableDragStartListener(
                                  index: localIndex,
                                  child: Padding(
                                    padding: const EdgeInsets.only(
                                      left: 2,
                                      right: 2,
                                      top: 6,
                                      bottom: 6,
                                    ),
                                    child: Icon(
                                      Icons.drag_handle_rounded,
                                      size: 20,
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ActiveNowPlayingCard extends StatelessWidget {
  const _ActiveNowPlayingCard({
    required this.track,
    required this.playback,
    required this.hapticEnabled,
    required this.hapticIntensity,
    required this.onTap,
    required this.onTogglePlayPause,
  });

  final Track track;
  final PlaybackStateSnapshot playback;
  final bool hapticEnabled;
  final HapticIntensity hapticIntensity;
  final VoidCallback onTap;
  final VoidCallback onTogglePlayPause;

  @override
  Widget build(BuildContext context) {
    final total = playback.duration.inMilliseconds > 0
        ? playback.duration
        : track.duration;
    final elapsedText = DurationFormatter.format(playback.position);
    final totalText = DurationFormatter.format(total);

    return PocketPodCard(
      selected: true,
      borderRadius: PocketPodRadii.cardLg,
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: PocketPodPalette.whiteGlass20,
              borderRadius: BorderRadius.circular(PocketPodRadii.lg),
              border: Border.all(color: PocketPodPalette.whiteGlass30, width: 1),
            ),
            child: const Icon(
              Icons.equalizer_rounded,
              size: 24,
              color: PocketPodPalette.pureWhite,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'NOW PLAYING',
                  style: PocketPodTypography.tinyBadge(
                    color: PocketPodPalette.whiteSubtle,
                    weight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.cardTitleLarge(
                    color: PocketPodPalette.pureWhite,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${track.artist} · $elapsedText / $totalText',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.captionMeta(
                    color: PocketPodPalette.whiteSubtle,
                    tabular: true,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Material(
            type: MaterialType.circle,
            color: PocketPodPalette.whiteGlass20,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                triggerMediaHaptic(hapticEnabled, hapticIntensity);
                onTogglePlayPause();
              },
              customBorder: const CircleBorder(),
              radius: 22,
              splashFactory: InkRipple.splashFactory,
              splashColor: PocketPodPalette.whiteGlass35,
              highlightColor: PocketPodPalette.whiteGlass20,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: PocketPodPalette.whiteGlass30,
                    width: 1,
                  ),
                ),
                child: Icon(
                  playback.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  size: 22,
                  color: PocketPodPalette.pureWhite,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueBottomDock extends StatelessWidget {
  const _QueueBottomDock({
    required this.playback,
    required this.canSave,
    required this.hapticEnabled,
    required this.hapticIntensity,
    required this.onSavePlaylist,
    required this.onTogglePlayPause,
    required this.onSkipNext,
  });

  final PlaybackStateSnapshot playback;
  final bool canSave;
  final bool hapticEnabled;
  final HapticIntensity hapticIntensity;
  final VoidCallback onSavePlaylist;
  final VoidCallback onTogglePlayPause;
  final VoidCallback onSkipNext;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: AnimatedContainer(
          duration: PocketPodMotion.themeCrossfade,
          curve: PocketPodMotion.standardCurve,
          decoration: BoxDecoration(
            color: colors.bottomDockBg,
            border: Border(
              top: BorderSide(color: colors.topBarBorder, width: 1),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  PocketPodChip(
                    label: 'Save as Playlist',
                    leadingIcon: Icons.playlist_add_rounded,
                    immersive: true,
                    height: 38,
                    horizontalPadding: 14,
                    iconSize: 17,
                    fontSize: 12,
                    tooltip: 'Save current queue as a new playlist',
                    onTap: canSave ? onSavePlaylist : null,
                  ),
                  const Spacer(),
                  PocketPodTransportButton(
                    icon: playback.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    heroPrimary: true,
                    size: 40,
                    iconSize: 22,
                    tooltip: playback.isPlaying ? 'Pause' : 'Play',
                    enableHaptics: true,
                    hapticEnabled: hapticEnabled,
                    hapticIntensity: hapticIntensity,
                    onTap: playback.hasTrack ? onTogglePlayPause : null,
                  ),
                  const SizedBox(width: 8),
                  PocketPodTransportButton(
                    icon: Icons.skip_next_rounded,
                    immersive: true,
                    size: 40,
                    iconSize: 22,
                    motion: TransportButtonMotion.skipNext,
                    tooltip: 'Next track',
                    enableHaptics: true,
                    hapticEnabled: hapticEnabled,
                    hapticIntensity: hapticIntensity,
                    onTap: playback.hasNext ? onSkipNext : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QueueNameDialog extends StatefulWidget {
  const _QueueNameDialog({
    required this.title,
    required this.confirmLabel,
  });

  final String title;
  final String confirmLabel;

  @override
  State<_QueueNameDialog> createState() => _QueueNameDialogState();
}

class _QueueNameDialogState extends State<_QueueNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _controller.text.trim();
    if (trimmed.isNotEmpty) {
      Navigator.of(context).pop(trimmed);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          hintText: 'Playlist name',
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
