import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import 'playlist_dialogs.dart';

/// Playlists tab screen matching Stitch `Playlists 2026` in both Daylight
/// and Smoked Charcoal themes with complete local CRUD workflows.
class PlaylistsScreen extends ConsumerStatefulWidget {
  const PlaylistsScreen({super.key});

  @override
  ConsumerState<PlaylistsScreen> createState() => _PlaylistsScreenState();
}

class _PlaylistsScreenState extends ConsumerState<PlaylistsScreen> {
  /// Tracks custom/`.m3u8` playlists currently dismissed via swipe so the
  /// dismissed [Dismissible] leaves the tree immediately while SQLite deletes.
  final Set<String> _pendingDeletedIds = <String>{};

  Future<void> _showCreatePlaylistDialog() async {
    final result = await showDialog<CreatePlaylistDialogResult>(
      context: context,
      builder: (_) => const CreatePlaylistDialog(),
    );

    if (result == null || result.name.isEmpty || !mounted) return;

    final repo = ref.read(libraryRepositoryProvider);
    final created = await repo.createPlaylist(
      name: result.name,
      kind: PlaylistKind.custom,
    );
    if (result.openSongPicker) {
      ref.read(pendingAddSongsPlaylistIdProvider.notifier).state = created.id;
    }
    ref.read(libraryRevisionProvider.notifier).state++;

    if (!mounted) return;
    context.push('/playlists/${Uri.encodeComponent(created.id)}');
  }

  Future<void> _handleImportM3u8() async {
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['m3u8', 'm3u'],
        dialogTitle: 'Import .m3u8 Playlist',
      );
      if (picked.isEmpty) return;
      final filePath = picked.first.path;
      if (filePath == null || filePath.trim().isEmpty) return;

      final scanner = ref.read(libraryScannerProvider);
      final importedIds = await scanner.importM3u8Playlist(filePath);
      ref.read(libraryRevisionProvider.notifier).state++;

      if (!mounted) return;
      final message = importedIds.isEmpty
          ? 'No matching indexed local tracks found in that playlist file.'
          : 'Imported .m3u8 playlist (${importedIds.length} ${importedIds.length == 1 ? 'track' : 'tracks'})';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to open playlist file picker on this device.'),
        ),
      );
    }
  }

  Future<void> _playPlaylist(
    Playlist playlist, {
    bool shuffle = false,
  }) async {
    final includeDemo = ref.read(settingsControllerProvider).demoLibraryEnabled;
    final tracks = await ref
        .read(libraryRepositoryProvider)
        .getPlaylistTracks(playlist.id, includeDemo: includeDemo);
    if (tracks.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"${playlist.name}" has no tracks yet.')),
      );
      return;
    }

    final audio = ref.read(audioControllerProvider);
    final queue = List<Track>.from(tracks);
    if (shuffle) {
      queue.shuffle(math.Random());
    }
    await audio.setShuffleEnabled(shuffle);
    await audio.setQueueAndPlay(queue, initialIndex: 0, autoPlay: true);
  }

  Future<void> _addSongsToPlaylist(Playlist playlist) async {
    if (!playlist.isEditable) return;
    final includeDemo = ref.read(settingsControllerProvider).demoLibraryEnabled;
    final repo = ref.read(libraryRepositoryProvider);
    final existingTracks = await repo.getPlaylistTracks(
      playlist.id,
      includeDemo: includeDemo,
    );
    final allTracks = await ref.read(songsProvider.future);
    if (!mounted) return;

    final selectedIds = await showAddSongsPickerSheet(
      context: context,
      playlistName: playlist.name,
      allTracks: allTracks,
      existingTrackIds: existingTracks.map((t) => t.id).toSet(),
    );

    if (selectedIds == null || selectedIds.isEmpty || !mounted) return;

    await repo.addTracksToPlaylist(playlist.id, selectedIds);
    ref.read(libraryRevisionProvider.notifier).state++;

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Added ${selectedIds.length} ${selectedIds.length == 1 ? 'song' : 'songs'} to "${playlist.name}"',
        ),
      ),
    );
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

  Future<void> _exportPlaylist(Playlist playlist) async {
    final includeDemo = ref.read(settingsControllerProvider).demoLibraryEnabled;
    final tracks = await ref
        .read(libraryRepositoryProvider)
        .getPlaylistTracks(playlist.id, includeDemo: includeDemo);
    if (!mounted) return;
    await exportPlaylistToM3u8(
      context: context,
      playlist: playlist,
      tracks: tracks,
    );
  }

  Future<void> _clearOnTheGo(Playlist playlist) async {
    final confirmed = await showClearPlaylistConfirmDialog(context, playlist);
    if (!confirmed || !mounted) return;

    await ref.read(libraryRepositoryProvider).clearPlaylist(playlist.id);
    ref.read(libraryRevisionProvider.notifier).state++;

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Cleared "${playlist.name}"')),
    );
  }

  Future<void> _deletePlaylistConfirmed(Playlist playlist) async {
    try {
      await ref.read(libraryRepositoryProvider).deletePlaylist(playlist.id);
      ref.read(libraryRevisionProvider.notifier).state++;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Deleted "${playlist.name}"')),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _pendingDeletedIds.remove(playlist.id));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete "${playlist.name}".')),
        );
      }
    }
  }

  Future<void> _confirmAndDeletePlaylist(Playlist playlist) async {
    final confirmed = await showDeletePlaylistConfirmDialog(context, playlist);
    if (!confirmed || !mounted) return;
    setState(() => _pendingDeletedIds.add(playlist.id));
    await _deletePlaylistConfirmed(playlist);
  }

  Future<void> _openPlaylistOptions(Playlist playlist) {
    final isCustomOrM3u8 = playlist.kind == PlaylistKind.custom ||
        playlist.kind == PlaylistKind.m3u8;
    final isOnTheGo = playlist.kind == PlaylistKind.onTheGo;

    return showPlaylistOptionsSheet(
      context: context,
      playlist: playlist,
      onPlay: () => _playPlaylist(playlist),
      onShuffle: () => _playPlaylist(playlist, shuffle: true),
      onAddSongs: playlist.isEditable ? () => _addSongsToPlaylist(playlist) : null,
      onRename: isCustomOrM3u8 ? () => _renamePlaylist(playlist) : null,
      onExportM3u8: () => _exportPlaylist(playlist),
      onClear: isOnTheGo ? () => _clearOnTheGo(playlist) : null,
      onDelete: isCustomOrM3u8 ? () => _confirmAndDeletePlaylist(playlist) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final playlistsAsync = ref.watch(playlistsProvider);
    final currentTrackId = ref.watch(
      playbackStateProvider.select((s) => s.valueOrNull?.currentTrack?.id),
    );
    final hasActiveTrack = currentTrackId != null;

    return PocketPodScaffold(
      topBar: PocketPodTopBar(
        title: 'Playlists',
        onSettingsTap: () => context.push('/settings'),
        onSearchTap: () => context.push('/search'),
        showThemeToggle: true,
        showNowPlaying: hasActiveTrack,
        onNowPlayingTap: () => context.push('/now-playing'),
        trailingTitleWidget: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PocketPodChip(
              label: 'Import',
              leadingIcon: Icons.file_open_outlined,
              height: 30,
              horizontalPadding: 10,
              iconSize: 15,
              fontSize: 12,
              tooltip: 'Import .m3u8 playlist',
              onTap: _handleImportM3u8,
            ),
            const SizedBox(width: 6),
            PocketPodChip(
              label: 'New',
              leadingIcon: Icons.add_rounded,
              primary: true,
              height: 30,
              horizontalPadding: 12,
              iconSize: 16,
              fontSize: 12,
              tooltip: 'Create new playlist',
              onTap: _showCreatePlaylistDialog,
            ),
          ],
        ),
      ),
      body: playlistsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: PocketPodCard(
              borderRadius: PocketPodRadii.cardLg,
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 28,
                    color: colors.statusDanger,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Could not load playlists',
                    style: PocketPodTypography.cardTitleLarge(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  PocketPodChip(
                    label: 'Retry',
                    primary: true,
                    onTap: () => ref.invalidate(playlistsProvider),
                  ),
                ],
              ),
            ),
          ),
        ),
        data: (playlists) {
          final visibleIds = playlists.map((p) => p.id).toSet();
          _pendingDeletedIds.removeWhere((id) => !visibleIds.contains(id));

          final smartAndBuiltIn = <Playlist>[];
          final userPlaylists = <Playlist>[];

          for (final pl in playlists) {
            if (_pendingDeletedIds.contains(pl.id)) continue;
            if (pl.kind == PlaylistKind.onTheGo ||
                pl.kind == PlaylistKind.smartMostPlayed ||
                pl.kind == PlaylistKind.smartRecentlyAdded) {
              smartAndBuiltIn.add(pl);
            } else {
              userPlaylists.add(pl);
            }
          }

          int specialRank(PlaylistKind kind) => switch (kind) {
                PlaylistKind.onTheGo => 0,
                PlaylistKind.smartMostPlayed => 1,
                PlaylistKind.smartRecentlyAdded => 2,
                _ => 3,
              };
          smartAndBuiltIn.sort(
            (a, b) => specialRank(a.kind).compareTo(specialRank(b.kind)),
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
            children: [
              // Section 1: Smart & Built-In (never deletable)
              if (smartAndBuiltIn.isNotEmpty) ...[
                SectionLabel(
                  title: 'Smart & Built-In',
                  trailingText: '${smartAndBuiltIn.length} lists',
                ),
                for (var i = 0; i < smartAndBuiltIn.length; i++) ...[
                  _PlaylistRowCard(
                    playlist: smartAndBuiltIn[i],
                    showOverflowMenu: false,
                    onTap: () => context.push(
                      '/playlists/${Uri.encodeComponent(smartAndBuiltIn[i].id)}',
                    ),
                    onLongPress: () =>
                        _openPlaylistOptions(smartAndBuiltIn[i]),
                  ),
                  if (i < smartAndBuiltIn.length - 1) const SizedBox(height: 8),
                ],
                const SizedBox(height: 18),
              ],

              // Section 2: User & .m3u8 Playlists (full CRUD + swipe-to-delete)
              SectionLabel(
                title: 'Your Playlists',
                trailingText: userPlaylists.isEmpty
                    ? null
                    : '${userPlaylists.length} ${userPlaylists.length == 1 ? 'playlist' : 'playlists'}',
              ),
              if (userPlaylists.isEmpty)
                _buildEmptyUserPlaylistsCard(colors)
              else
                for (var i = 0; i < userPlaylists.length; i++) ...[
                  _buildDismissibleUserPlaylistRow(
                    colors: colors,
                    playlist: userPlaylists[i],
                  ),
                  if (i < userPlaylists.length - 1) const SizedBox(height: 8),
                ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildEmptyUserPlaylistsCard(PocketPodColors colors) {
    return PocketPodCard(
      borderRadius: PocketPodRadii.cardLg,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: kPocketPodBlueGradient,
              borderRadius: BorderRadius.circular(PocketPodRadii.card),
              boxShadow: PocketPodShadows.appleBluePill,
            ),
            child: const Icon(
              Icons.queue_music_rounded,
              size: 26,
              color: PocketPodPalette.pureWhite,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'No Custom Playlists Yet',
            style: PocketPodTypography.cardTitleLarge(
              color: colors.textPrimary,
              weight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'Build custom mixes from your local tracks or import an existing .m3u8 playlist.',
            style: PocketPodTypography.captionMeta(
              color: colors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              PocketPodChip(
                label: 'Create Your First Playlist',
                leadingIcon: Icons.add_rounded,
                primary: true,
                height: 34,
                horizontalPadding: 14,
                onTap: _showCreatePlaylistDialog,
              ),
              PocketPodChip(
                label: 'Import .m3u8',
                leadingIcon: Icons.file_open_outlined,
                height: 34,
                horizontalPadding: 13,
                onTap: _handleImportM3u8,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDismissibleUserPlaylistRow({
    required PocketPodColors colors,
    required Playlist playlist,
  }) {
    return Dismissible(
      key: ValueKey('playlist_dismiss_${playlist.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => showDeletePlaylistConfirmDialog(context, playlist),
      onDismissed: (_) {
        setState(() => _pendingDeletedIds.add(playlist.id));
        _deletePlaylistConfirmed(playlist);
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: colors.statusDanger.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(PocketPodRadii.card),
          border: Border.all(
            color: colors.statusDanger.withValues(alpha: 0.30),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Delete',
              style: PocketPodTypography.captionMeta(
                color: colors.statusDanger,
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.delete_outline_rounded,
              color: colors.statusDanger,
              size: 20,
            ),
          ],
        ),
      ),
      child: _PlaylistRowCard(
        playlist: playlist,
        showOverflowMenu: true,
        onTap: () => context.push(
          '/playlists/${Uri.encodeComponent(playlist.id)}',
        ),
        onLongPress: () => _openPlaylistOptions(playlist),
        onOverflowTap: () => _openPlaylistOptions(playlist),
      ),
    );
  }
}

class _PlaylistRowCard extends StatelessWidget {
  const _PlaylistRowCard({
    required this.playlist,
    required this.showOverflowMenu,
    required this.onTap,
    required this.onLongPress,
    this.onOverflowTap,
  });

  final Playlist playlist;
  final bool showOverflowMenu;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback? onOverflowTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final isOnTheGo = playlist.kind == PlaylistKind.onTheGo;
    final isM3u8 = playlist.kind == PlaylistKind.m3u8;

    return PocketPodCard(
      borderRadius: PocketPodRadii.card,
      padding: EdgeInsets.fromLTRB(
        PocketPodSpacing.space14,
        11,
        showOverflowMenu ? 8 : PocketPodSpacing.space14,
        11,
      ),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: PlaylistVisuals.gradientForKind(
                playlist.kind,
                playlist.name,
              ),
              borderRadius: BorderRadius.circular(PocketPodRadii.lg),
              boxShadow: isOnTheGo ? PocketPodShadows.appleBluePill : null,
            ),
            child: Icon(
              PlaylistVisuals.iconForKind(playlist.kind, playlist.name),
              size: isOnTheGo ? 22 : 21,
              color: PocketPodPalette.pureWhite,
            ),
          ),
          const SizedBox(width: PocketPodSpacing.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        playlist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PocketPodTypography.cardTitleLarge(
                          color: colors.textPrimary,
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
                const SizedBox(height: PocketPodSpacing.space2),
                Text(
                  PlaylistVisuals.subtitleForPlaylist(playlist),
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
          if (showOverflowMenu && onOverflowTap != null) ...[
            const SizedBox(width: 4),
            IconButton(
              onPressed: onOverflowTap,
              icon: Icon(
                Icons.more_horiz_rounded,
                size: 20,
                color: colors.textSecondary,
              ),
              tooltip: 'Playlist options',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(
                minWidth: 32,
                minHeight: 32,
              ),
            ),
          ],
          const SizedBox(width: 2),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: colors.textSecondary,
          ),
        ],
      ),
    );
  }
}
