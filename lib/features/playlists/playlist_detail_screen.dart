import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import 'playlist_dialogs.dart';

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
  List<Track>? _optimisticTracks;
  int _pendingMutations = 0;
  bool _autoOpenedAddSongs = false;

  @override
  void didUpdateWidget(covariant PlaylistDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playlistId != widget.playlistId) {
      _optimisticTracks = null;
      _pendingMutations = 0;
      _autoOpenedAddSongs = false;
    }
  }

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
      builder: (_) => const PlaylistNameDialog(
        title: 'Save On-The-Go as Playlist',
        subtitle: 'Create a permanent local playlist from your current On-The-Go tracks.',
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

  Future<void> _clearPlaylist(Playlist playlist, int trackCount) async {
    final confirmed = await showClearPlaylistConfirmDialog(
      context,
      playlist,
      trackCountOverride: trackCount,
    );
    if (!confirmed || !mounted) return;

    setState(() {
      _optimisticTracks = const <Track>[];
      _pendingMutations++;
    });

    try {
      await ref.read(libraryRepositoryProvider).clearPlaylist(playlist.id);
      ref.read(libraryRevisionProvider.notifier).state++;
      await _awaitRefreshedTracks();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Cleared "${playlist.name}"')),
      );
    } finally {
      _finishMutation();
    }
  }

  Future<void> _renamePlaylist(Playlist playlist) async {
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => PlaylistNameDialog(
        title: 'Rename Playlist',
        confirmLabel: 'Save',
        initialValue: playlist.name,
      ),
    );

    if (newName == null ||
        newName.isEmpty ||
        newName == playlist.name ||
        !mounted) {
      return;
    }

    await ref
        .read(libraryRepositoryProvider)
        .renamePlaylist(playlist.id, newName);
    ref.read(libraryRevisionProvider.notifier).state++;

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Renamed playlist to "$newName"')),
    );
  }

  Future<void> _deletePlaylist(Playlist playlist, int trackCount) async {
    final confirmed = await showDeletePlaylistConfirmDialog(
      context,
      playlist,
      trackCountOverride: trackCount,
    );
    if (!confirmed || !mounted) return;

    await ref.read(libraryRepositoryProvider).deletePlaylist(playlist.id);
    ref.read(libraryRevisionProvider.notifier).state++;

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Deleted "${playlist.name}"')),
    );
    _handleBack(context);
  }

  Future<void> _exportM3u8(Playlist playlist, List<Track> tracks) {
    return exportPlaylistToM3u8(
      context: context,
      playlist: playlist,
      tracks: tracks,
    );
  }

  Future<void> _showAddSongsModal(
    Playlist playlist,
    List<Track> existingTracks,
  ) async {
    final allTracks = await ref.read(songsProvider.future);
    if (!mounted) return;

    final existingIds = existingTracks.map((t) => t.id).toSet();
    final selectedIds = await showAddSongsPickerSheet(
      context: context,
      playlistName: playlist.name,
      allTracks: allTracks,
      existingTrackIds: existingIds,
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

  Future<void> _removeTrack(
    Playlist playlist,
    Track track,
    List<Track> currentTracks,
  ) async {
    final updated = currentTracks
        .where((t) => t.id != track.id)
        .toList(growable: false);

    setState(() {
      _optimisticTracks = updated;
      _pendingMutations++;
    });

    try {
      final repo = ref.read(libraryRepositoryProvider);
      final revisionNotifier = ref.read(libraryRevisionProvider.notifier);
      await repo.removeTrackFromPlaylist(playlist.id, track.id);
      revisionNotifier.state++;
      await _awaitRefreshedTracks();

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Removed "${track.title}" from ${playlist.name}'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              await repo.addTrackToPlaylist(playlist.id, track.id);
              revisionNotifier.state++;
            },
          ),
        ),
      );
    } finally {
      _finishMutation();
    }
  }

  Future<void> _reorderTracks(
    Playlist playlist,
    int oldIndex,
    int newIndex,
    List<Track> currentTracks,
  ) async {
    if (oldIndex < 0 || oldIndex >= currentTracks.length) return;
    final clampedTarget = newIndex.clamp(0, currentTracks.length - 1);
    if (oldIndex == clampedTarget) return;

    final updated = List<Track>.from(currentTracks);
    final moved = updated.removeAt(oldIndex);
    updated.insert(clampedTarget, moved);

    setState(() {
      _optimisticTracks = updated;
      _pendingMutations++;
    });

    try {
      await ref
          .read(libraryRepositoryProvider)
          .reorderPlaylistTracks(playlist.id, oldIndex, clampedTarget);
      ref.read(libraryRevisionProvider.notifier).state++;
      await _awaitRefreshedTracks();
    } finally {
      _finishMutation();
    }
  }

  Future<void> _awaitRefreshedTracks() async {
    try {
      await ref.read(playlistTracksProvider(widget.playlistId).future);
    } catch (_) {
      // Fall back to provider error handling in build().
    }
  }

  void _finishMutation() {
    if (!mounted) return;
    _pendingMutations = math.max(0, _pendingMutations - 1);
    if (_pendingMutations == 0 && _optimisticTracks != null) {
      setState(() => _optimisticTracks = null);
    }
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

  List<String> _buildOccurrenceKeys(String playlistId, List<Track> tracks) {
    final counts = <String, int>{};
    return List<String>.generate(tracks.length, (i) {
      final id = tracks[i].id;
      final occ = counts[id] ?? 0;
      counts[id] = occ + 1;
      return '${playlistId}_${id}_$occ';
    }, growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final playlistAsync = ref.watch(playlistByIdProvider(widget.playlistId));
    final tracksAsync = ref.watch(playlistTracksProvider(widget.playlistId));
    final currentTrackId = ref.watch(
      playbackStateProvider.select((s) => s.valueOrNull?.currentTrack?.id),
    );
    final hasActiveTrack = currentTrackId != null;

    final playlist = playlistAsync.valueOrNull;
    final loadedTracks = tracksAsync.valueOrNull ?? const <Track>[];
    final tracks = _optimisticTracks ?? loadedTracks;
    final totalDurationMs = tracks.fold<int>(
      0,
      (sum, t) => sum + t.durationMs,
    );

    // If opened via "Create & Add Songs", automatically present the picker once.
    if (!_autoOpenedAddSongs &&
        playlist != null &&
        playlist.isEditable &&
        tracksAsync.hasValue &&
        ref.read(pendingAddSongsPlaylistIdProvider) == playlist.id) {
      _autoOpenedAddSongs = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(pendingAddSongsPlaylistIdProvider.notifier).state = null;
        _showAddSongsModal(playlist, tracks);
      });
    }

    return PocketPodScaffold(
      topBar: PocketPodTopBar(
        backLabel: 'Playlists',
        onBack: () => _handleBack(context),
        showThemeToggle: true,
        showNowPlaying: hasActiveTrack,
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
            data: (_) {
              final displayedTracks = _optimisticTracks ?? loadedTracks;
              if (displayedTracks.isEmpty) {
                return _buildEmptyTracksState(
                  colors: colors,
                  playlist: loadedPlaylist,
                );
              }

              if (loadedPlaylist.isSmart) {
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                  itemCount: displayedTracks.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final track = displayedTracks[index];
                    final isCurrent = currentTrackId == track.id;
                    return TrackListTile(
                      track: track,
                      standaloneCard: true,
                      leadingStyle: TrackLeadingStyle.artwork,
                      isPlaying: isCurrent,
                      subtitle: _smartTrackSubtitle(loadedPlaylist.kind, track),
                      showQualityBadge: true,
                      onTap: () => _playTracks(
                        displayedTracks,
                        initialIndex: index,
                      ),
                    );
                  },
                );
              }

              // Editable lists (On-The-Go, custom, m3u8): drag-to-reorder & remove
              final itemKeys = _buildOccurrenceKeys(
                loadedPlaylist.id,
                displayedTracks,
              );

              return ReorderableListView.builder(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                buildDefaultDragHandles: false,
                itemCount: displayedTracks.length,
                onReorderItem: (oldIndex, newIndex) => _reorderTracks(
                  loadedPlaylist,
                  oldIndex,
                  newIndex,
                  displayedTracks,
                ),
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
                  final track = displayedTracks[index];
                  final isCurrent = currentTrackId == track.id;
                  final uniqueKey = itemKeys[index];

                  return Padding(
                    key: ValueKey('pl_item_$uniqueKey'),
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Dismissible(
                      key: ValueKey('pl_dismiss_$uniqueKey'),
                      direction: DismissDirection.endToStart,
                      onDismissed: (_) =>
                          _removeTrack(loadedPlaylist, track, displayedTracks),
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(
                          color: colors.statusDanger.withValues(alpha: 0.14),
                          borderRadius:
                              BorderRadius.circular(PocketPodRadii.cardSm),
                          border: Border.all(
                            color: colors.statusDanger.withValues(alpha: 0.30),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Remove',
                              style: PocketPodTypography.captionMeta(
                                color: colors.statusDanger,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.delete_outline_rounded,
                              color: colors.statusDanger,
                              size: 19,
                            ),
                          ],
                        ),
                      ),
                      child: TrackListTile(
                        track: track,
                        standaloneCard: true,
                        leadingStyle: TrackLeadingStyle.artwork,
                        isPlaying: isCurrent,
                        onTap: () => _playTracks(
                          displayedTracks,
                          initialIndex: index,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: () => _removeTrack(
                                loadedPlaylist,
                                track,
                                displayedTracks,
                              ),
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
    final isM3u8 = playlist.kind == PlaylistKind.m3u8;
    final hasTracks = tracks.isNotEmpty;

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
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _eyebrowForKind(playlist.kind),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PocketPodTypography.captionMeta(
                              color: colors.brandBlueStart,
                              weight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        if (isM3u8) ...[
                          const SizedBox(width: 6),
                          const QualityBadge(
                            label: '.M3U8',
                            style: QualityBadgeStyle.accent,
                          ),
                        ],
                      ],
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
                      tracks.isEmpty
                          ? '0 Songs · Empty'
                          : '${tracks.length} ${tracks.length == 1 ? 'Song' : 'Songs'} · ${DurationFormatter.formatSummary(totalDuration)}',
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
              _buildActionChip(
                label: 'Play',
                leadingIcon: Icons.play_arrow_rounded,
                primary: true,
                enabled: hasTracks,
                onTap: () => _playTracks(tracks),
              ),
              _buildActionChip(
                label: 'Shuffle',
                leadingIcon: Icons.shuffle_rounded,
                enabled: hasTracks,
                onTap: () => _playTracks(tracks, shuffle: true),
              ),
              if (isOnTheGo) ...[
                _buildActionChip(
                  label: 'Add Songs',
                  leadingIcon: Icons.add_rounded,
                  enabled: true,
                  onTap: () => _showAddSongsModal(playlist, tracks),
                ),
                _buildActionChip(
                  label: 'Save as Playlist',
                  leadingIcon: Icons.playlist_add_rounded,
                  enabled: hasTracks,
                  onTap: () => _saveOnTheGoAsPlaylist(tracks),
                ),
                _buildActionChip(
                  label: 'Export .m3u8',
                  leadingIcon: Icons.ios_share_rounded,
                  iconSize: 14,
                  enabled: hasTracks,
                  onTap: () => _exportM3u8(playlist, tracks),
                ),
                _DestructiveActionChip(
                  label: 'Clear',
                  icon: Icons.clear_all_rounded,
                  enabled: hasTracks,
                  onTap: () => _clearPlaylist(playlist, tracks.length),
                ),
              ] else if (isCustomOrM3u8) ...[
                _buildActionChip(
                  label: 'Add Songs',
                  leadingIcon: Icons.add_rounded,
                  enabled: true,
                  onTap: () => _showAddSongsModal(playlist, tracks),
                ),
                _buildActionChip(
                  label: 'Rename',
                  leadingIcon: Icons.edit_outlined,
                  iconSize: 14,
                  enabled: true,
                  onTap: () => _renamePlaylist(playlist),
                ),
                _buildActionChip(
                  label: 'Export .m3u8',
                  leadingIcon: Icons.ios_share_rounded,
                  iconSize: 14,
                  enabled: hasTracks,
                  onTap: () => _exportM3u8(playlist, tracks),
                ),
                _DestructiveActionChip(
                  label: 'Delete Playlist',
                  icon: Icons.delete_outline_rounded,
                  enabled: true,
                  onTap: () => _deletePlaylist(playlist, tracks.length),
                ),
              ] else ...[
                _buildActionChip(
                  label: 'Export .m3u8',
                  leadingIcon: Icons.ios_share_rounded,
                  iconSize: 14,
                  enabled: hasTracks,
                  onTap: () => _exportM3u8(playlist, tracks),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionChip({
    required String label,
    required IconData leadingIcon,
    required bool enabled,
    required VoidCallback onTap,
    bool primary = false,
    double iconSize = 15,
  }) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: PocketPodChip(
        label: label,
        leadingIcon: leadingIcon,
        primary: primary,
        height: 30,
        horizontalPadding: primary ? 12 : 11,
        iconSize: primary ? 16 : iconSize,
        fontSize: 12,
        onTap: enabled ? onTap : null,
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
                  boxShadow: PocketPodShadows.appleBluePill,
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

class _DestructiveActionChip extends StatefulWidget {
  const _DestructiveActionChip({
    required this.label,
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_DestructiveActionChip> createState() => _DestructiveActionChipState();
}

class _DestructiveActionChipState extends State<_DestructiveActionChip> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final danger = colors.statusDanger;

    return Opacity(
      opacity: widget.enabled ? 1.0 : 0.45,
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: PocketPodMotion.chipPress,
        curve: PocketPodMotion.pressCurve,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: danger.withValues(alpha: colors.isDark ? 0.16 : 0.10),
            borderRadius: BorderRadius.circular(PocketPodRadii.full),
            border: Border.all(
              color: danger.withValues(alpha: colors.isDark ? 0.34 : 0.24),
              width: 0.9,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: BorderRadius.circular(PocketPodRadii.full),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.enabled ? widget.onTap : null,
              onHighlightChanged: (v) {
                if (_pressed != v) setState(() => _pressed = v);
              },
              borderRadius: BorderRadius.circular(PocketPodRadii.full),
              child: Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(widget.icon, size: 14, color: danger),
                    const SizedBox(width: 4),
                    Text(
                      widget.label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: PocketPodTypography.fontFamily,
                        fontFamilyFallback:
                            PocketPodTypography.fontFamilyFallback,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        height: 1.15,
                        color: danger,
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

class _PlaylistArtworkTile extends StatelessWidget {
  const _PlaylistArtworkTile({
    required this.playlist,
    required this.tracks,
  });

  final Playlist playlist;
  final List<Track> tracks;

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
        gradient: PlaylistVisuals.gradientForKind(playlist.kind, playlist.name),
        borderRadius: BorderRadius.circular(PocketPodRadii.card),
        border: Border.all(color: PocketPodPalette.whiteGlass24, width: 1),
        boxShadow: PocketPodShadows.appleBluePill,
      ),
      child: Icon(
        PlaylistVisuals.iconForKind(playlist.kind, playlist.name),
        size: 34,
        color: PocketPodPalette.pureWhite,
      ),
    );
  }
}
