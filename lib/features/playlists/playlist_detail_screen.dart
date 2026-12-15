import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';

/// Playlist Detail drill-down screen supporting On-The-Go, Smart Lists
/// (Top 25 Most Played, Recently Added), custom playlists, and `.m3u8` lists.
class PlaylistDetailScreen extends ConsumerStatefulWidget {
  const PlaylistDetailScreen({
    super.key,
    required this.playlistId,
  });

  final String playlistId;

  @override
  ConsumerState<PlaylistDetailScreen> createState() =>
      _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends ConsumerState<PlaylistDetailScreen> {
  void _handleBack(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/playlists');
    }
  }

  Future<void> _playTracks(
    List<Track> tracks, {
    int initialIndex = 0,
    bool shuffle = false,
  }) async {
    if (tracks.isEmpty) return;
    final audio = ref.read(audioControllerProvider);
    final queue = List<Track>.from(tracks);
    if (shuffle) {
      queue.shuffle(math.Random());
    }
    await audio.setShuffleEnabled(shuffle);
    await audio.setQueueAndPlay(
      queue,
      initialIndex: shuffle ? 0 : initialIndex,
      autoPlay: true,
    );
  }

  Future<void> _saveOnTheGoAsPlaylist(List<Track> tracks) async {
    if (tracks.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add songs to On-The-Go before saving.')),
      );
      return;
    }

    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _PlaylistDetailNameDialog(
        title: 'Save On-The-Go as Playlist',
        confirmLabel: 'Save',
      ),
    );

    if (name == null || name.isEmpty || !mounted) return;

    final repo = ref.read(libraryRepositoryProvider);
    final created = await repo.createPlaylist(
      name: name,
      kind: PlaylistKind.custom,
    );
    await repo.addTracksToPlaylist(
      created.id,
      tracks.map((t) => t.id).toList(growable: false),
    );
    ref.read(libraryRevisionProvider.notifier).state++;

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Saved "${created.name}" (${tracks.length} ${tracks.length == 1 ? 'song' : 'songs'})',
        ),
      ),
    );
  }

  Future<void> _clearPlaylist(Playlist playlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors = dialogContext.pocketPodColors;
        return AlertDialog(
          title: Text('Clear ${playlist.name}?'),
          content: const Text(
            'Remove all songs from this playlist? Your audio files will remain in your library.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.statusDanger,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Clear'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    await ref.read(libraryRepositoryProvider).clearPlaylist(playlist.id);
    ref.read(libraryRevisionProvider.notifier).state++;

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Cleared "${playlist.name}"')),
    );
  }

  Future<void> _renamePlaylist(Playlist playlist) async {
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => _PlaylistDetailNameDialog(
        title: 'Rename Playlist',
        confirmLabel: 'Save',
        initialValue: playlist.name,
      ),
    );

    if (newName == null || newName.isEmpty || newName == playlist.name) return;

    await ref
        .read(libraryRepositoryProvider)
        .renamePlaylist(playlist.id, newName);
    ref.read(libraryRevisionProvider.notifier).state++;
  }

  Future<void> _deletePlaylist(Playlist playlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors = dialogContext.pocketPodColors;
        return AlertDialog(
          title: const Text('Delete Playlist?'),
          content: Text(
            'Delete "${playlist.name}"? Your audio files on disk will not be affected.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.statusDanger,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    await ref.read(libraryRepositoryProvider).deletePlaylist(playlist.id);
    ref.read(libraryRevisionProvider.notifier).state++;

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Deleted "${playlist.name}"')),
    );
    _handleBack(context);
  }

  Future<void> _exportM3u8(Playlist playlist, List<Track> tracks) async {
    if (tracks.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add songs before exporting .m3u8.')),
      );
      return;
    }

    final buffer = StringBuffer()
      ..writeln('#EXTM3U')
      ..writeln('#PLAYLIST:${playlist.name.trim()}');

    for (final track in tracks) {
      final rawPath = track.filePath ?? track.assetPath;
      if (rawPath == null || rawPath.trim().isEmpty) continue;
      final durationSec = (track.durationMs / 1000).round();
      final displayTitle = track.artist.trim().isNotEmpty
          ? '${track.artist} - ${track.title}'
          : track.title;
      buffer
        ..writeln('#EXTINF:$durationSec,$displayTitle')
        ..writeln(rawPath.replaceAll('\\', '/'));
    }

    final sanitizedName = playlist.name
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\- ]+'), '')
        .replaceAll(RegExp(r'\s+'), '_');
    final fileName =
        '${sanitizedName.isEmpty ? 'pocketpod_playlist' : sanitizedName}.m3u8';

    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final exportDir = Directory(p.join(docsDir.path, 'PocketPod', 'Playlists'));
      if (!await exportDir.exists()) {
        await exportDir.create(recursive: true);
      }
      final exportFile = File(p.join(exportDir.path, fileName));
      await exportFile.writeAsString(buffer.toString());

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Exported .m3u8 to ${exportFile.path}'),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Prepared $fileName (${tracks.length} tracks)'),
        ),
      );
    }
  }

  Future<void> _showAddSongsModal(
    Playlist playlist,
    List<Track> existingTracks,
  ) async {
    final allTracks = await ref.read(songsProvider.future);
    if (!mounted) return;

    final existingIds = existingTracks.map((t) => t.id).toSet();
    final selectedIds = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _AddSongsPickerSheet(
        playlistName: playlist.name,
        allTracks: allTracks,
        existingTrackIds: existingIds,
      ),
    );

    if (selectedIds == null || selectedIds.isEmpty || !mounted) return;

    await ref
        .read(libraryRepositoryProvider)
        .addTracksToPlaylist(playlist.id, selectedIds);
    ref.read(libraryRevisionProvider.notifier).state++;

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Added ${selectedIds.length} ${selectedIds.length == 1 ? 'song' : 'songs'} to ${playlist.name}',
        ),
      ),
    );
  }

  Future<void> _removeTrack(Playlist playlist, Track track) async {
    await ref
        .read(libraryRepositoryProvider)
        .removeTrackFromPlaylist(playlist.id, track.id);
    ref.read(libraryRevisionProvider.notifier).state++;
  }

  Future<void> _reorderTracks(
    Playlist playlist,
    int oldIndex,
    int newIndex,
  ) async {
    await ref
        .read(libraryRepositoryProvider)
        .reorderPlaylistTracks(playlist.id, oldIndex, newIndex);
    ref.read(libraryRevisionProvider.notifier).state++;
  }

  String _formatAddedDate(int epochMs) {
    if (epochMs <= 0) return 'Recently';
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final month = months[(dt.month - 1).clamp(0, 11)];
    return '$month ${dt.day}, ${dt.year}';
  }

  String _eyebrowForKind(PlaylistKind kind) {
    return switch (kind) {
      PlaylistKind.onTheGo => 'On-The-Go',
      PlaylistKind.smartMostPlayed => 'Smart Playlist · Auto-Updated',
      PlaylistKind.smartRecentlyAdded => 'Smart Playlist · Auto-Updated',
      PlaylistKind.m3u8 => '.m3u8 Playlist',
      PlaylistKind.custom => 'Local Playlist',
    };
  }

  String _smartTrackSubtitle(PlaylistKind kind, Track track) {
    if (kind == PlaylistKind.smartMostPlayed) {
      final plays = track.playCount == 1 ? '1 play' : '${track.playCount} plays';
      return '${track.artist} · $plays';
    }
    return '${track.artist} · Added ${_formatAddedDate(track.dateAddedMs)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final playlistAsync = ref.watch(playlistByIdProvider(widget.playlistId));
    final tracksAsync = ref.watch(playlistTracksProvider(widget.playlistId));
    final playback = ref.watch(currentPlaybackStateProvider);

    final playlist = playlistAsync.valueOrNull;
    final tracks = tracksAsync.valueOrNull ?? const <Track>[];
    final totalDurationMs = tracks.fold<int>(
      0,
      (sum, t) => sum + t.durationMs,
    );

    return PocketPodScaffold(
      topBar: PocketPodTopBar(
        backLabel: 'Playlists',
        onBack: () => _handleBack(context),
        showThemeToggle: true,
        showNowPlaying: playback.hasTrack,
        onNowPlayingTap: () => context.push('/now-playing'),
        bottomChild: playlist == null
            ? null
            : _buildHeroHeader(
                colors: colors,
                playlist: playlist,
                tracks: tracks,
                totalDuration: Duration(milliseconds: totalDurationMs),
              ),
      ),
      body: playlistAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _buildMessageCard(
          colors: colors,
          icon: Icons.error_outline_rounded,
          title: 'Could Not Load Playlist',
          subtitle: 'Please try again.',
          actionLabel: 'Back to Playlists',
          onAction: () => _handleBack(context),
        ),
        data: (loadedPlaylist) {
          if (loadedPlaylist == null) {
            return _buildMessageCard(
              colors: colors,
              icon: Icons.queue_music_rounded,
              title: 'Playlist Not Found',
              subtitle: 'This playlist may have been deleted or moved.',
              actionLabel: 'Back to Playlists',
              onAction: () => _handleBack(context),
            );
          }

          return tracksAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => _buildMessageCard(
              colors: colors,
              icon: Icons.error_outline_rounded,
              title: 'Could Not Load Tracks',
              subtitle: 'Unable to fetch songs for "${loadedPlaylist.name}".',
              actionLabel: 'Retry',
              onAction: () =>
                  ref.invalidate(playlistTracksProvider(widget.playlistId)),
            ),
            data: (loadedTracks) {
              if (loadedTracks.isEmpty) {
                return _buildEmptyTracksState(
                  colors: colors,
                  playlist: loadedPlaylist,
                );
              }

              if (loadedPlaylist.isSmart) {
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                  itemCount: loadedTracks.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final track = loadedTracks[index];
                    final isCurrent = playback.currentTrack?.id == track.id;
                    return TrackListTile(
                      track: track,
                      standaloneCard: true,
                      leadingStyle: TrackLeadingStyle.artwork,
                      isPlaying: isCurrent,
                      subtitle: _smartTrackSubtitle(loadedPlaylist.kind, track),
                      showQualityBadge: true,
                      onTap: () => _playTracks(
                        loadedTracks,
                        initialIndex: index,
                      ),
                    );
                  },
                );
              }

              // Editable lists (On-The-Go, custom, m3u8): drag-to-reorder & remove
              return ReorderableListView.builder(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                buildDefaultDragHandles: false,
                itemCount: loadedTracks.length,
                onReorderItem: (oldIndex, newIndex) =>
                    _reorderTracks(loadedPlaylist, oldIndex, newIndex),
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
                              BorderRadius.circular(PocketPodRadii.cardSm),
                          child: childWidget,
                        ),
                      );
                    },
                    child: child,
                  );
                },
                itemBuilder: (context, index) {
                  final track = loadedTracks[index];
                  final isCurrent = playback.currentTrack?.id == track.id;

                  return Padding(
                    key: ValueKey('pl_${loadedPlaylist.id}_${track.id}_$index'),
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Dismissible(
                      key: ValueKey(
                        'pl_dismiss_${loadedPlaylist.id}_${track.id}_$index',
                      ),
                      direction: DismissDirection.endToStart,
                      onDismissed: (_) => _removeTrack(loadedPlaylist, track),
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(
                          color: colors.statusDanger.withValues(alpha: 0.16),
                          borderRadius:
                              BorderRadius.circular(PocketPodRadii.cardSm),
                          border: Border.all(
                            color: colors.statusDanger.withValues(alpha: 0.32),
                          ),
                        ),
                        child: Icon(
                          Icons.delete_outline_rounded,
                          color: colors.statusDanger,
                          size: 20,
                        ),
                      ),
                      child: TrackListTile(
                        track: track,
                        standaloneCard: true,
                        leadingStyle: TrackLeadingStyle.artwork,
                        isPlaying: isCurrent,
                        onTap: () => _playTracks(
                          loadedTracks,
                          initialIndex: index,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: () =>
                                  _removeTrack(loadedPlaylist, track),
                              icon: Icon(
                                Icons.close_rounded,
                                size: 17,
                                color: isCurrent
                                    ? PocketPodPalette.whiteBright
                                    : colors.textSecondary,
                              ),
                              tooltip: 'Remove from playlist',
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                            ),
                            ReorderableDragStartListener(
                              index: index,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                  vertical: 4,
                                ),
                                child: Icon(
                                  Icons.drag_handle_rounded,
                                  size: 19,
                                  color: isCurrent
                                      ? PocketPodPalette.whiteBright
                                      : colors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildHeroHeader({
    required PocketPodColors colors,
    required Playlist playlist,
    required List<Track> tracks,
    required Duration totalDuration,
  }) {
    final isOnTheGo = playlist.kind == PlaylistKind.onTheGo;
    final isCustomOrM3u8 = playlist.kind == PlaylistKind.custom ||
        playlist.kind == PlaylistKind.m3u8;

    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 2, 6, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _PlaylistArtworkTile(
                playlist: playlist,
                tracks: tracks,
              ),
              const SizedBox(width: PocketPodSpacing.space14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _eyebrowForKind(playlist.kind),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PocketPodTypography.captionMeta(
                        color: colors.brandBlueStart,
                        weight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      playlist.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: PocketPodTypography.detailTitle(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${tracks.length} ${tracks.length == 1 ? 'Song' : 'Songs'} · ${DurationFormatter.formatSummary(totalDuration)}',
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
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PocketPodChip(
                label: 'Play',
                leadingIcon: Icons.play_arrow_rounded,
                primary: true,
                height: 30,
                horizontalPadding: 12,
                iconSize: 16,
                fontSize: 12,
                onTap: tracks.isEmpty ? null : () => _playTracks(tracks),
              ),
              PocketPodChip(
                label: 'Shuffle',
                leadingIcon: Icons.shuffle_rounded,
                height: 30,
                horizontalPadding: 11,
                iconSize: 15,
                fontSize: 12,
                onTap: tracks.isEmpty
                    ? null
                    : () => _playTracks(tracks, shuffle: true),
              ),
              if (isOnTheGo) ...[
                PocketPodChip(
                  label: 'Add Songs',
                  leadingIcon: Icons.add_rounded,
                  height: 30,
                  horizontalPadding: 11,
                  iconSize: 15,
                  fontSize: 12,
                  onTap: () => _showAddSongsModal(playlist, tracks),
                ),
                PocketPodChip(
                  label: 'Save as Playlist',
                  leadingIcon: Icons.playlist_add_rounded,
                  height: 30,
                  horizontalPadding: 11,
                  iconSize: 15,
                  fontSize: 12,
                  onTap: tracks.isEmpty
                      ? null
                      : () => _saveOnTheGoAsPlaylist(tracks),
                ),
                PocketPodChip(
                  label: 'Clear',
                  leadingIcon: Icons.clear_all_rounded,
                  height: 30,
                  horizontalPadding: 11,
                  iconSize: 15,
                  fontSize: 12,
                  onTap: tracks.isEmpty ? null : () => _clearPlaylist(playlist),
                ),
              ] else if (isCustomOrM3u8) ...[
                PocketPodChip(
                  label: 'Add Songs',
                  leadingIcon: Icons.add_rounded,
                  height: 30,
                  horizontalPadding: 11,
                  iconSize: 15,
                  fontSize: 12,
                  onTap: () => _showAddSongsModal(playlist, tracks),
                ),
                PocketPodChip(
                  label: 'Export .m3u8',
                  leadingIcon: Icons.ios_share_rounded,
                  height: 30,
                  horizontalPadding: 11,
                  iconSize: 14,
                  fontSize: 12,
                  onTap: tracks.isEmpty
                      ? null
                      : () => _exportM3u8(playlist, tracks),
                ),
                PocketPodChip(
                  label: 'Rename',
                  leadingIcon: Icons.edit_outlined,
                  height: 30,
                  horizontalPadding: 11,
                  iconSize: 14,
                  fontSize: 12,
                  onTap: () => _renamePlaylist(playlist),
                ),
                PocketPodChip(
                  label: 'Delete',
                  leadingIcon: Icons.delete_outline_rounded,
                  height: 30,
                  horizontalPadding: 11,
                  iconSize: 14,
                  fontSize: 12,
                  onTap: () => _deletePlaylist(playlist),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyTracksState({
    required PocketPodColors colors,
    required Playlist playlist,
  }) {
    final String title;
    final String subtitle;
    switch (playlist.kind) {
      case PlaylistKind.onTheGo:
        title = 'On-The-Go is Empty';
        subtitle =
            'Tap Add Songs or add tracks from Now Playing to build a quick session playlist.';
      case PlaylistKind.smartMostPlayed:
        title = 'No Plays Recorded Yet';
        subtitle =
            'Listen to songs in your library and your Top 25 Most Played tracks will appear here automatically.';
      case PlaylistKind.smartRecentlyAdded:
        title = 'No Tracks Indexed Yet';
        subtitle =
            'Add a music folder or enable Demo Library in Settings to populate Recently Added.';
      case PlaylistKind.custom:
      case PlaylistKind.m3u8:
        title = 'No Songs in This Playlist Yet';
        subtitle =
            'Tap Add Songs to pick local tracks from your PocketPod library.';
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: PocketPodCard(
          borderRadius: PocketPodRadii.cardLg,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  gradient: kPocketPodBlueGradient,
                  borderRadius: BorderRadius.circular(PocketPodRadii.card),
                ),
                child: const Icon(
                  Icons.queue_music_rounded,
                  size: 28,
                  color: PocketPodPalette.pureWhite,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: PocketPodTypography.cardTitleLarge(
                  color: colors.textPrimary,
                  weight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: PocketPodTypography.captionMeta(
                  color: colors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              if (playlist.isEditable) ...[
                const SizedBox(height: 16),
                PocketPodChip(
                  label: 'Add Songs',
                  leadingIcon: Icons.add_rounded,
                  primary: true,
                  height: 34,
                  horizontalPadding: 14,
                  onTap: () => _showAddSongsModal(playlist, const []),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageCard({
    required PocketPodColors colors,
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: PocketPodCard(
          borderRadius: PocketPodRadii.cardLg,
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 32, color: colors.textSecondary),
              const SizedBox(height: 10),
              Text(
                title,
                style: PocketPodTypography.cardTitleLarge(
                  color: colors.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: PocketPodTypography.captionMeta(
                  color: colors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              PocketPodChip(
                label: actionLabel,
                primary: true,
                height: 32,
                horizontalPadding: 14,
                onTap: onAction,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaylistArtworkTile extends StatelessWidget {
  const _PlaylistArtworkTile({
    required this.playlist,
    required this.tracks,
  });

  final Playlist playlist;
  final List<Track> tracks;

  IconData _iconForKind(PlaylistKind kind) {
    return switch (kind) {
      PlaylistKind.onTheGo => Icons.queue_music_rounded,
      PlaylistKind.smartMostPlayed => Icons.star_rounded,
      PlaylistKind.smartRecentlyAdded => Icons.schedule_rounded,
      PlaylistKind.m3u8 => Icons.sd_card_outlined,
      PlaylistKind.custom => Icons.queue_music_rounded,
    };
  }

  LinearGradient _gradientForKind(PlaylistKind kind, String name) {
    return switch (kind) {
      PlaylistKind.onTheGo => kPocketPodBlueGradient,
      PlaylistKind.smartMostPlayed => PocketPodSwatches.appleBlue,
      PlaylistKind.smartRecentlyAdded => PocketPodSwatches.steelBlue,
      PlaylistKind.m3u8 => PocketPodSwatches.deepSlate,
      PlaylistKind.custom => PocketPodSwatches.forKey(name),
    };
  }

  @override
  Widget build(BuildContext context) {
    final artTracks = tracks
        .where(
          (t) =>
              (t.artworkBytes != null && t.artworkBytes!.isNotEmpty) ||
              (t.artworkPath != null && t.artworkPath!.trim().isNotEmpty),
        )
        .take(4)
        .toList(growable: false);

    if (artTracks.length >= 4) {
      return Container(
        width: 84,
        height: 84,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(PocketPodRadii.card),
          border: Border.all(
            color: context.pocketPodColors.hairlineBorder,
            width: 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(PocketPodRadii.card - 1),
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: 4,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
            ),
            itemBuilder: (_, index) {
              final track = artTracks[index];
              return AlbumArtwork(
                artworkPath: track.artworkPath,
                artworkBytes: track.artworkBytes,
                title: track.album,
                artist: track.artist,
                size: 42,
                borderRadius: 0,
              );
            },
          ),
        ),
      );
    }

    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        gradient: _gradientForKind(playlist.kind, playlist.name),
        borderRadius: BorderRadius.circular(PocketPodRadii.card),
        border: Border.all(color: PocketPodPalette.whiteGlass24, width: 1),
        boxShadow: PocketPodShadows.appleBluePill,
      ),
      child: Icon(
        _iconForKind(playlist.kind),
        size: 34,
        color: PocketPodPalette.pureWhite,
      ),
    );
  }
}

class _AddSongsPickerSheet extends StatefulWidget {
  const _AddSongsPickerSheet({
    required this.playlistName,
    required this.allTracks,
    required this.existingTrackIds,
  });

  final String playlistName;
  final List<Track> allTracks;
  final Set<String> existingTrackIds;

  @override
  State<_AddSongsPickerSheet> createState() => _AddSongsPickerSheetState();
}

class _AddSongsPickerSheetState extends State<_AddSongsPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _selectedIds = <String>{};
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final trimmed = _query.trim().toLowerCase();
    final filtered = trimmed.isEmpty
        ? widget.allTracks
        : widget.allTracks
            .where(
              (t) =>
                  t.title.toLowerCase().contains(trimmed) ||
                  t.artist.toLowerCase().contains(trimmed) ||
                  t.album.toLowerCase().contains(trimmed),
            )
            .toList(growable: false);

    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add Songs',
                          style: PocketPodTypography.cardTitleLarge(
                            color: colors.textPrimary,
                            weight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Select tracks for ${widget.playlistName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PocketPodTypography.captionMeta(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PocketPodChip(
                    label: _selectedIds.isEmpty
                        ? 'Done'
                        : 'Add (${_selectedIds.length})',
                    primary: _selectedIds.isNotEmpty,
                    height: 32,
                    horizontalPadding: 14,
                    onTap: () => Navigator.of(context).pop(
                      _selectedIds.toList(growable: false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SearchInputPill(
                controller: _searchController,
                hintText: 'Search local songs...',
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          widget.allTracks.isEmpty
                              ? 'No indexed songs in your library.'
                              : 'No songs match "$_query".',
                          style: PocketPodTypography.captionMeta(
                            color: colors.textSecondary,
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (context, index) {
                          final track = filtered[index];
                          final isSelected = _selectedIds.contains(track.id);
                          final alreadyInPlaylist =
                              widget.existingTrackIds.contains(track.id);

                          return TrackListTile(
                            track: track,
                            standaloneCard: true,
                            isSelected: isSelected,
                            leadingStyle: TrackLeadingStyle.artwork,
                            subtitle: alreadyInPlaylist
                                ? '${track.artist} · Already in playlist'
                                : '${track.artist} · ${track.album}',
                            onTap: () {
                              setState(() {
                                if (isSelected) {
                                  _selectedIds.remove(track.id);
                                } else {
                                  _selectedIds.add(track.id);
                                }
                              });
                            },
                            trailing: Icon(
                              isSelected
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 20,
                              color: isSelected
                                  ? PocketPodPalette.pureWhite
                                  : colors.textSecondary,
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaylistDetailNameDialog extends StatefulWidget {
  const _PlaylistDetailNameDialog({
    required this.title,
    required this.confirmLabel,
    this.initialValue = '',
  });

  final String title;
  final String confirmLabel;
  final String initialValue;

  @override
  State<_PlaylistDetailNameDialog> createState() =>
      _PlaylistDetailNameDialogState();
}

class _PlaylistDetailNameDialogState extends State<_PlaylistDetailNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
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
