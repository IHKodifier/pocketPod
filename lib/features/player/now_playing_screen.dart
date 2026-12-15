import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';

/// Full-screen Now Playing player matching Stitch `Now Playing 2026` in both
/// Daylight and immersive Smoked Charcoal (`#0E0F13`) themes.
class NowPlayingScreen extends ConsumerStatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  ConsumerState<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends ConsumerState<NowPlayingScreen> {
  bool _isScrubbing = false;
  double _scrubFraction = 0.0;
  double? _dragVolume;

  void _handleBack(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/songs');
    }
  }

  String _formatTrackQuality(Track track) {
    final format = track.formatLabel.toUpperCase();
    if (track.bitDepth != null) {
      return '${track.bitDepth}-BIT · $format';
    }
    if (track.bitrateKbps != null) {
      return '${track.bitrateKbps} KBPS · $format';
    }
    return format;
  }

  Future<void> _playFirstLibraryTrack() async {
    final songs = await ref.read(songsProvider.future);
    if (!mounted) return;
    if (songs.isEmpty) {
      context.go('/songs');
      return;
    }
    await ref.read(audioControllerProvider).setQueueAndPlay(
          songs,
          initialIndex: 0,
          autoPlay: true,
        );
  }

  Future<void> _addTrackToPlaylist({
    required Playlist playlist,
    required Track track,
  }) async {
    final repo = ref.read(libraryRepositoryProvider);
    await repo.addTrackToPlaylist(playlist.id, track.id);
    ref.read(libraryRevisionProvider.notifier).state++;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Added "${track.title}" to ${playlist.name}'),
      ),
    );
  }

  Future<void> _showAddToPlaylistSheet(Track track) async {
    final repo = ref.read(libraryRepositoryProvider);
    final playlists = await repo.getPlaylists();
    if (!mounted) return;

    final editablePlaylists =
        playlists.where((p) => p.isEditable).toList(growable: false);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final colors = sheetContext.pocketPodColors;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Add to Playlist',
                  style: PocketPodTypography.cardTitleLarge(
                    color: colors.textPrimary,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${track.title} · ${track.artist}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.captionMeta(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: editablePlaylists.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      if (index == editablePlaylists.length) {
                        return PocketPodCard(
                          onTap: () async {
                            Navigator.of(sheetContext).pop();
                            await _showQuickCreatePlaylistAndAdd(track);
                          },
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: colors.chipBg,
                                  borderRadius:
                                      BorderRadius.circular(PocketPodRadii.md),
                                ),
                                child: Icon(
                                  Icons.add_rounded,
                                  size: 20,
                                  color: colors.accentText,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'New Playlist...',
                                  style: PocketPodTypography.trackRowTitle(
                                    color: colors.accentText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      final playlist = editablePlaylists[index];
                      final isOnTheGo = playlist.kind == PlaylistKind.onTheGo;
                      return PocketPodCard(
                        onTap: () async {
                          Navigator.of(sheetContext).pop();
                          await _addTrackToPlaylist(
                            playlist: playlist,
                            track: track,
                          );
                        },
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                gradient: isOnTheGo
                                    ? kPocketPodBlueGradient
                                    : PocketPodSwatches.forKey(playlist.name),
                                borderRadius:
                                    BorderRadius.circular(PocketPodRadii.md),
                              ),
                              child: Icon(
                                isOnTheGo
                                    ? Icons.queue_music_rounded
                                    : Icons.playlist_play_rounded,
                                size: 20,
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
                                    playlist.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: PocketPodTypography.trackRowTitle(
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${playlist.trackCount} ${playlist.trackCount == 1 ? 'Song' : 'Songs'}',
                                    style: PocketPodTypography.captionMeta(
                                      color: colors.textSecondary,
                                      tabular: true,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.add_circle_outline_rounded,
                              size: 20,
                              color: colors.textSecondary,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showQuickCreatePlaylistAndAdd(Track track) async {
    final createdName = await showDialog<String>(
      context: context,
      builder: (_) => const _PlaylistNameDialog(
        title: 'New Playlist',
        confirmLabel: 'Create',
      ),
    );

    if (createdName == null || createdName.isEmpty || !mounted) return;
    final repo = ref.read(libraryRepositoryProvider);
    final playlist = await repo.createPlaylist(name: createdName);
    await repo.addTrackToPlaylist(playlist.id, track.id);
    ref.read(libraryRevisionProvider.notifier).state++;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Created "${playlist.name}" and added "${track.title}"'),
      ),
    );
  }

  Future<void> _showTrackOptionsSheet(Track track) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        final colors = sheetContext.pocketPodColors;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    AlbumArtwork(
                      artworkPath: track.artworkPath,
                      artworkBytes: track.artworkBytes,
                      title: track.album,
                      artist: track.artist,
                      size: 46,
                      borderRadius: PocketPodRadii.md,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PocketPodTypography.trackRowTitle(
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${track.artist} — ${track.album}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PocketPodTypography.captionMeta(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                PocketPodGroupedCard(
                  children: [
                    _SheetActionRow(
                      icon: Icons.person_outline_rounded,
                      title: 'Go to Artist',
                      subtitle: track.artist,
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        context.push(
                          '/artists/${Uri.encodeComponent(track.artist)}',
                        );
                      },
                    ),
                    _SheetActionRow(
                      icon: Icons.album_outlined,
                      title: 'Go to Album',
                      subtitle: track.album,
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        context.push(
                          '/albums/${Uri.encodeComponent(track.artist)}/${Uri.encodeComponent(track.album)}',
                        );
                      },
                    ),
                    _SheetActionRow(
                      icon: Icons.playlist_add_rounded,
                      title: 'Add to Playlist / On-The-Go',
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _showAddToPlaylistSheet(track);
                      },
                    ),
                    _SheetActionRow(
                      icon: Icons.graphic_eq_rounded,
                      title: '5-Band Equalizer',
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        context.push('/equalizer');
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showAudioOutputSheet(
    PlaybackStateSnapshot playback,
    EqualizerState eqState,
  ) async {
    final track = playback.currentTrack;
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        final colors = sheetContext.pocketPodColors;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Audio Output & DSP',
                  style: PocketPodTypography.cardTitleLarge(
                    color: colors.textPrimary,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                PocketPodGroupedCard(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              gradient: kPocketPodBlueGradient,
                              borderRadius:
                                  BorderRadius.circular(PocketPodRadii.md),
                            ),
                            child: const Icon(
                              Icons.headphones_rounded,
                              size: 19,
                              color: PocketPodPalette.pureWhite,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  playback.outputDeviceLabel,
                                  style: PocketPodTypography.bodyMedium(
                                    color: colors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  track?.audioSpecsSummary ?? 'Local Playback',
                                  style: PocketPodTypography.captionMeta(
                                    color: colors.textSecondary,
                                    tabular: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          QualityBadge(
                            label: '${(playback.volume * 100).round()}%',
                            style: QualityBadgeStyle.accent,
                          ),
                        ],
                      ),
                    ),
                    _SheetActionRow(
                      icon: Icons.graphic_eq_rounded,
                      title: '5-Band Equalizer',
                      subtitle: eqState.enabled
                          ? '${eqState.presetName} · Active'
                          : 'Bypassed',
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        context.push('/equalizer');
                      },
                    ),
                    _SheetActionRow(
                      icon: Icons.queue_music_rounded,
                      title: 'Up Next Queue',
                      subtitle: '${playback.queue.length} tracks in session',
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        context.push('/queue');
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final playback = ref.watch(currentPlaybackStateProvider);
    final settings = ref.watch(settingsControllerProvider);
    final eqState = ref.watch(currentEqualizerStateProvider);

    final track = playback.currentTrack;
    final queueCount = playback.queue.length;
    final displayTrackNumber =
        playback.currentIndex >= 0 ? playback.currentIndex + 1 : 1;

    final topBarTitle = track != null && queueCount > 0
        ? '$displayTrackNumber of $queueCount'
        : 'Now Playing';
    final topBarSubtitle = track != null ? _formatTrackQuality(track) : null;

    return PocketPodScaffold(
      immersive: true,
      topBar: PocketPodTopBar(
        compact: true,
        immersive: true,
        title: topBarTitle,
        subtitle: topBarSubtitle,
        onBack: () => _handleBack(context),
        showThemeToggle: true,
        trailingAction: PocketPodChip.icon(
          icon: Icons.queue_music_rounded,
          size: 36,
          iconSize: 20,
          immersive: true,
          tooltip: 'Up Next Queue',
          onTap: () => context.push('/queue'),
        ),
      ),
      body: SafeArea(
        top: false,
        child: track == null
            ? _buildEmptyState(context, colors)
            : _buildPlayerStage(
                context: context,
                colors: colors,
                playback: playback,
                track: track,
                settings: settings,
                eqState: eqState,
              ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, PocketPodColors colors) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26),
        child: PocketPodCard(
          borderRadius: PocketPodRadii.cardLg,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  gradient: kPocketPodBlueGradient,
                  borderRadius: BorderRadius.circular(PocketPodRadii.card),
                  boxShadow: PocketPodShadows.appleBluePill,
                ),
                child: const Icon(
                  Icons.music_note_rounded,
                  size: 32,
                  color: PocketPodPalette.pureWhite,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Nothing Playing Yet',
                style: PocketPodTypography.detailTitle(
                  color: colors.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Start playing from your local library or jump into your first indexed track.',
                style: PocketPodTypography.captionMeta(
                  color: colors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  PocketPodChip(
                    label: 'Play First Track',
                    leadingIcon: Icons.play_arrow_rounded,
                    primary: true,
                    height: 36,
                    horizontalPadding: 14,
                    onTap: _playFirstLibraryTrack,
                  ),
                  PocketPodChip(
                    label: 'Browse Library',
                    leadingIcon: Icons.library_music_outlined,
                    immersive: true,
                    height: 36,
                    horizontalPadding: 14,
                    onTap: () => context.go('/songs'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlayerStage({
    required BuildContext context,
    required PocketPodColors colors,
    required PlaybackStateSnapshot playback,
    required Track track,
    required AppSettings settings,
    required EqualizerState eqState,
  }) {
    final totalDuration = playback.duration.inMilliseconds > 0
        ? playback.duration
        : track.duration;
    final totalMs = totalDuration.inMilliseconds;
    final currentFraction = totalMs > 0
        ? (playback.position.inMilliseconds / totalMs).clamp(0.0, 1.0)
        : 0.0;
    final effectiveFraction = _isScrubbing ? _scrubFraction : currentFraction;
    final displayPosition = totalMs > 0
        ? Duration(milliseconds: (effectiveFraction * totalMs).round())
        : Duration.zero;
    final effectiveVolume =
        (_dragVolume ?? playback.volume).clamp(0.0, 1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final maxHeight = constraints.maxHeight;
        final isCompactHeight = maxHeight < 620;
        final artSize = math
            .min(
              264.0,
              math.min(maxWidth - 72, maxHeight * 0.40),
            )
            .clamp(160.0, 264.0);

        final stageContent = Padding(
          padding: const EdgeInsets.fromLTRB(
            PocketPodSpacing.space26,
            PocketPodSpacing.space12,
            PocketPodSpacing.space26,
            PocketPodSpacing.space10,
          ),
          child: Column(
            mainAxisAlignment: isCompactHeight
                ? MainAxisAlignment.start
                : MainAxisAlignment.spaceBetween,
            children: [
              // Hero Artwork + Mirror Reflection (swipe down to dismiss)
              GestureDetector(
                onVerticalDragEnd: (details) {
                  if ((details.primaryVelocity ?? 0) > 420) {
                    _handleBack(context);
                  }
                },
                child: AlbumArtwork(
                  artworkPath: track.artworkPath,
                  artworkBytes: track.artworkBytes,
                  title: track.album,
                  artist: track.artist,
                  size: artSize,
                  borderRadius: PocketPodRadii.artLg,
                  showReflection: true,
                  reflectionHeight: 28,
                  showShadow: true,
                  hiResBadge:
                      track.isHiRes ? '${track.bitDepth ?? 24}-BIT' : null,
                ),
              ),

              if (isCompactHeight) const SizedBox(height: 8),

              // Track Title, Subtitle & Quick EQ / Add-to-Playlist Actions
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: PocketPodTypography.detailTitle(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  GestureDetector(
                    onTap: () => _showTrackOptionsSheet(track),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      child: Text(
                        '${track.artist} — ${track.album}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: PocketPodTypography.bodyMedium(
                          color: colors.textSecondary,
                          weight: FontWeight.w400,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      PocketPodChip(
                        label: eqState.enabled ? 'EQ · ${eqState.presetName}' : 'EQ',
                        leadingIcon: Icons.graphic_eq_rounded,
                        primary: eqState.enabled,
                        immersive: !eqState.enabled,
                        height: 28,
                        horizontalPadding: 10,
                        iconSize: 14,
                        fontSize: 11,
                        tooltip: 'Open 5-Band Equalizer',
                        onTap: () => context.push('/equalizer'),
                      ),
                      const SizedBox(width: 8),
                      PocketPodChip(
                        label: 'Add to Playlist',
                        leadingIcon: Icons.playlist_add_rounded,
                        immersive: true,
                        height: 28,
                        horizontalPadding: 10,
                        iconSize: 15,
                        fontSize: 11,
                        tooltip: 'Add to On-The-Go or Playlist',
                        onTap: () => _showAddToPlaylistSheet(track),
                      ),
                    ],
                  ),
                ],
              ),

              if (isCompactHeight) const SizedBox(height: 14),

              // Scrubber Bar with Flanking Prev/Next Buttons + Timestamps
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      PocketPodChip.icon(
                        icon: Icons.skip_previous_rounded,
                        size: 32,
                        iconSize: 18,
                        immersive: true,
                        tooltip: 'Previous track',
                        onTap: () => ref
                            .read(audioControllerProvider)
                            .skipToPrevious(),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 5,
                            activeTrackColor: colors.brandBlueStart,
                            inactiveTrackColor: colors.sliderTrackBg,
                            thumbColor: PocketPodPalette.pureWhite,
                            overlayColor: colors.brandBlueStart
                                .withValues(alpha: 0.16),
                            trackShape: const RoundedRectSliderTrackShape(),
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 8,
                              elevation: 3,
                              pressedElevation: 5,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 15,
                            ),
                          ),
                          child: Slider(
                            value: effectiveFraction,
                            onChangeStart: (v) {
                              setState(() {
                                _isScrubbing = true;
                                _scrubFraction = v;
                              });
                            },
                            onChanged: (v) {
                              setState(() {
                                _isScrubbing = true;
                                _scrubFraction = v;
                              });
                            },
                            onChangeEnd: (v) {
                              final target = Duration(
                                milliseconds: (v * totalMs).round(),
                              );
                              setState(() {
                                _isScrubbing = false;
                              });
                              ref.read(audioControllerProvider).seek(target);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      PocketPodChip.icon(
                        icon: Icons.skip_next_rounded,
                        size: 32,
                        iconSize: 18,
                        immersive: true,
                        tooltip: 'Next track',
                        onTap: () =>
                            ref.read(audioControllerProvider).skipToNext(),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 42),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          DurationFormatter.format(displayPosition),
                          style: PocketPodTypography.captionMeta(
                            color: colors.textSecondary,
                            weight: FontWeight.w500,
                            tabular: true,
                          ),
                        ),
                        Text(
                          DurationFormatter.formatRemaining(
                            displayPosition,
                            totalDuration,
                          ),
                          style: PocketPodTypography.captionMeta(
                            color: colors.textSecondary,
                            weight: FontWeight.w500,
                            tabular: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              if (isCompactHeight) const SizedBox(height: 14),

              // Primary Transport Controls Row
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Shuffle toggle
                    _ModeIconButton(
                      icon: Icons.shuffle_rounded,
                      active: playback.shuffleEnabled,
                      tooltip: playback.shuffleEnabled
                          ? 'Shuffle On'
                          : 'Shuffle Off',
                      onTap: () =>
                          ref.read(audioControllerProvider).toggleShuffle(),
                    ),

                    // Seek backward (5 / 10 / 15 / 30s)
                    _SeekStepButton(
                      seconds: settings.seekStepSeconds,
                      forward: false,
                      onTap: () =>
                          ref.read(audioControllerProvider).seekBackward(),
                    ),

                    // Play / Pause Hero CTA
                    _HeroPlayPauseButton(
                      isPlaying: playback.isPlaying,
                      isLoading: playback.isLoading,
                      onTap: () =>
                          ref.read(audioControllerProvider).togglePlayPause(),
                    ),

                    // Seek forward (5 / 10 / 15 / 30s)
                    _SeekStepButton(
                      seconds: settings.seekStepSeconds,
                      forward: true,
                      onTap: () =>
                          ref.read(audioControllerProvider).seekForward(),
                    ),

                    // Repeat cycle toggle (off / all / one)
                    _ModeIconButton(
                      icon: playback.repeatMode == PlaybackRepeatMode.one
                          ? Icons.repeat_one_rounded
                          : Icons.repeat_rounded,
                      active: playback.repeatMode != PlaybackRepeatMode.off,
                      badgeText: playback.repeatMode == PlaybackRepeatMode.one
                          ? '1'
                          : null,
                      tooltip: switch (playback.repeatMode) {
                        PlaybackRepeatMode.off => 'Repeat Off',
                        PlaybackRepeatMode.all => 'Repeat All',
                        PlaybackRepeatMode.one => 'Repeat One',
                      },
                      onTap: () =>
                          ref.read(audioControllerProvider).cycleRepeatMode(),
                    ),
                  ],
                ),
              ),

              if (isCompactHeight) const SizedBox(height: 14),

              // Volume Slider & Audio Output Device Pill
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.volume_down_rounded,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 4,
                            activeTrackColor: colors.brandBlueStart,
                            inactiveTrackColor: colors.sliderTrackBg,
                            thumbColor: PocketPodPalette.pureWhite,
                            overlayColor: colors.brandBlueStart
                                .withValues(alpha: 0.14),
                            trackShape: const RoundedRectSliderTrackShape(),
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 7,
                              elevation: 2.5,
                              pressedElevation: 4,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 14,
                            ),
                          ),
                          child: Slider(
                            value: effectiveVolume,
                            onChanged: (value) {
                              setState(() => _dragVolume = value);
                              ref.read(audioControllerProvider).setVolume(value);
                            },
                            onChangeEnd: (value) {
                              setState(() => _dragVolume = null);
                              ref.read(audioControllerProvider).setVolume(value);
                            },
                          ),
                        ),
                      ),
                      Icon(
                        Icons.volume_up_rounded,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  PocketPodChip(
                    label: playback.outputDeviceLabel,
                    leadingWidget: Icon(
                      Icons.headphones_rounded,
                      size: 15,
                      color: colors.brandBlueStart,
                    ),
                    immersive: true,
                    height: 30,
                    horizontalPadding: 12,
                    fontSize: 11,
                    tooltip: 'Audio output & DSP info',
                    onTap: () => _showAudioOutputSheet(playback, eqState),
                  ),
                ],
              ),
            ],
          ),
        );

        if (isCompactHeight) {
          return SingleChildScrollView(child: stageContent);
        }
        return stageContent;
      },
    );
  }
}

class _HeroPlayPauseButton extends StatefulWidget {
  const _HeroPlayPauseButton({
    required this.isPlaying,
    required this.isLoading,
    required this.onTap,
  });

  final bool isPlaying;
  final bool isLoading;
  final VoidCallback onTap;

  @override
  State<_HeroPlayPauseButton> createState() => _HeroPlayPauseButtonState();
}

class _HeroPlayPauseButtonState extends State<_HeroPlayPauseButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;

    return Tooltip(
      message: widget.isPlaying ? 'Pause' : 'Play',
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: PocketPodMotion.chipPress,
        curve: PocketPodMotion.pressCurve,
        child: Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: colors.appleBlueGradient,
            border: Border.all(
              color: PocketPodPalette.whiteGlass35,
              width: 1,
            ),
            boxShadow: PocketPodShadows.heroPlayButton,
          ),
          child: Material(
            type: MaterialType.transparency,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (v) {
                if (_pressed != v) setState(() => _pressed = v);
              },
              customBorder: const CircleBorder(),
              child: Center(
                child: widget.isLoading
                    ? const SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.6,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            PocketPodPalette.pureWhite,
                          ),
                        ),
                      )
                    : Icon(
                        widget.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 34,
                        color: PocketPodPalette.pureWhite,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SeekStepButton extends StatefulWidget {
  const _SeekStepButton({
    required this.seconds,
    required this.forward,
    required this.onTap,
  });

  final int seconds;
  final bool forward;
  final VoidCallback onTap;

  @override
  State<_SeekStepButton> createState() => _SeekStepButtonState();
}

class _SeekStepButtonState extends State<_SeekStepButton> {
  bool _pressed = false;

  IconData? _standardIconFor(int step, bool forward) {
    return switch (step) {
      5 => forward ? Icons.forward_5_rounded : Icons.replay_5_rounded,
      10 => forward ? Icons.forward_10_rounded : Icons.replay_10_rounded,
      30 => forward ? Icons.forward_30_rounded : Icons.replay_30_rounded,
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final standardIcon = _standardIconFor(widget.seconds, widget.forward);
    final label = widget.forward
        ? 'Seek forward ${widget.seconds}s'
        : 'Seek back ${widget.seconds}s';

    return Tooltip(
      message: label,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: PocketPodMotion.chipPress,
        curve: PocketPodMotion.pressCurve,
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _pressed ? colors.transportBtnHover : colors.transportBtnBg,
          ),
          child: Material(
            type: MaterialType.transparency,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (v) {
                if (_pressed != v) setState(() => _pressed = v);
              },
              customBorder: const CircleBorder(),
              child: Center(
                child: standardIcon != null
                    ? Icon(
                        standardIcon,
                        size: 28,
                        color: colors.textPrimary,
                      )
                    : Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(
                            widget.forward
                                ? Icons.refresh_rounded
                                : Icons.replay_rounded,
                            size: 28,
                            color: colors.textPrimary,
                          ),
                          Positioned(
                            bottom: 9,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                                vertical: 0.5,
                              ),
                              decoration: BoxDecoration(
                                color: colors.canvasImmersive,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${widget.seconds}',
                                style: PocketPodTypography.microTag(
                                  color: colors.textPrimary,
                                ).copyWith(
                                  fontSize: 8.5,
                                  fontFeatures:
                                      PocketPodTypography.tabularFeatures,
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

class _ModeIconButton extends StatelessWidget {
  const _ModeIconButton({
    required this.icon,
    required this.active,
    required this.tooltip,
    required this.onTap,
    this.badgeText,
  });

  final IconData icon;
  final bool active;
  final String tooltip;
  final VoidCallback onTap;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final iconColor = active ? colors.brandBlueStart : colors.textSecondary;

    return Tooltip(
      message: tooltip,
      child: Material(
        type: MaterialType.transparency,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, size: 22, color: iconColor),
                if (active)
                  Positioned(
                    bottom: 4,
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.brandBlueStart,
                      ),
                    ),
                  ),
                if (badgeText != null)
                  Positioned(
                    top: 5,
                    right: 5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3.5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: colors.brandBlueStart,
                        borderRadius: BorderRadius.circular(PocketPodRadii.full),
                      ),
                      child: Text(
                        badgeText!,
                        style: PocketPodTypography.microTag(
                          color: PocketPodPalette.pureWhite,
                        ).copyWith(fontSize: 8),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetActionRow extends StatelessWidget {
  const _SheetActionRow({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: colors.accentText),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: PocketPodTypography.bodyMedium(
                        color: colors.textPrimary,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PocketPodTypography.captionMeta(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: colors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaylistNameDialog extends StatefulWidget {
  const _PlaylistNameDialog({
    required this.title,
    required this.confirmLabel,
  });

  final String title;
  final String confirmLabel;

  @override
  State<_PlaylistNameDialog> createState() => _PlaylistNameDialogState();
}

class _PlaylistNameDialogState extends State<_PlaylistNameDialog> {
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
