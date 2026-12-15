import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';

/// Playlists tab screen matching Stitch `Playlists 2026` in both Daylight
/// and Smoked Charcoal themes.
class PlaylistsScreen extends ConsumerWidget {
  const PlaylistsScreen({super.key});

  Future<void> _showCreatePlaylistDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _PlaylistTextDialog(
        title: 'New Playlist',
        confirmLabel: 'Create',
      ),
    );

    if (name == null || name.isEmpty || !context.mounted) return;

    final repo = ref.read(libraryRepositoryProvider);
    final created = await repo.createPlaylist(
      name: name,
      kind: PlaylistKind.custom,
    );
    ref.read(libraryRevisionProvider.notifier).state++;

    if (!context.mounted) return;
    context.push('/playlists/${Uri.encodeComponent(created.id)}');
  }

  Future<void> _handleImportM3u8(BuildContext context, WidgetRef ref) async {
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

      if (!context.mounted) return;
      final message = importedIds.isEmpty
          ? 'No matching indexed local tracks found in that playlist file.'
          : 'Imported .m3u8 playlist (${importedIds.length} ${importedIds.length == 1 ? 'track' : 'tracks'})';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to open playlist file picker on this device.'),
        ),
      );
    }
  }

  Future<void> _playPlaylist(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist, {
    bool shuffle = false,
  }) async {
    final includeDemo = ref.read(settingsControllerProvider).demoLibraryEnabled;
    final tracks = await ref
        .read(libraryRepositoryProvider)
        .getPlaylistTracks(playlist.id, includeDemo: includeDemo);
    if (tracks.isEmpty) {
      if (!context.mounted) return;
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

  Future<void> _renamePlaylist(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist,
  ) async {
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => _PlaylistTextDialog(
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

  Future<void> _confirmDeletePlaylist(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors = dialogContext.pocketPodColors;
        return AlertDialog(
          title: const Text('Delete Playlist?'),
          content: Text(
            'Remove "${playlist.name}" from PocketPod? Your audio files on disk will not be affected.',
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

    if (confirmed != true) return;
    await ref.read(libraryRepositoryProvider).deletePlaylist(playlist.id);
    ref.read(libraryRevisionProvider.notifier).state++;

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Deleted "${playlist.name}"')),
    );
  }

  Future<void> _showPlaylistContextMenu(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist,
  ) async {
    final canMutate =
        playlist.kind == PlaylistKind.custom || playlist.kind == PlaylistKind.m3u8;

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
                  playlist.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.cardTitleLarge(
                    color: colors.textPrimary,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                PocketPodGroupedCard(
                  children: [
                    _PlaylistMenuRow(
                      icon: Icons.play_arrow_rounded,
                      label: 'Play All',
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _playPlaylist(context, ref, playlist);
                      },
                    ),
                    _PlaylistMenuRow(
                      icon: Icons.shuffle_rounded,
                      label: 'Shuffle Playlist',
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _playPlaylist(context, ref, playlist, shuffle: true);
                      },
                    ),
                    if (canMutate) ...[
                      _PlaylistMenuRow(
                        icon: Icons.edit_outlined,
                        label: 'Rename',
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          _renamePlaylist(context, ref, playlist);
                        },
                      ),
                      _PlaylistMenuRow(
                        icon: Icons.delete_outline_rounded,
                        label: 'Delete Playlist',
                        destructive: true,
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          _confirmDeletePlaylist(context, ref, playlist);
                        },
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _storageHintForPath(String? path) {
    if (path == null || path.isEmpty) return '';
    final lower = path.toLowerCase();
    if (lower.contains('sdcard') || lower.contains('sd_card') || lower.contains('external')) {
      return 'SD Card';
    }
    if (lower.contains('usb') || lower.contains('otg')) {
      return 'USB';
    }
    return 'Local';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.pocketPodColors;
    final playlistsAsync = ref.watch(playlistsProvider);
    final playback = ref.watch(currentPlaybackStateProvider);

    return PocketPodScaffold(
      topBar: PocketPodTopBar(
        title: 'Playlists',
        onSettingsTap: () => context.push('/settings'),
        onSearchTap: () => context.push('/search'),
        showThemeToggle: true,
        showNowPlaying: playback.hasTrack,
        onNowPlayingTap: () => context.push('/now-playing'),
        trailingTitleWidget: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PocketPodChip.icon(
              icon: Icons.file_open_outlined,
              size: 30,
              iconSize: 16,
              tooltip: 'Import .m3u8 playlist',
              onTap: () => _handleImportM3u8(context, ref),
            ),
            const SizedBox(width: 6),
            PocketPodChip(
              label: 'New',
              leadingIcon: Icons.add_rounded,
              height: 30,
              horizontalPadding: 11,
              iconSize: 16,
              fontSize: 12,
              tooltip: 'Create new playlist',
              onTap: () => _showCreatePlaylistDialog(context, ref),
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
          final smartAndSpecial = <Playlist>[];
          final userPlaylists = <Playlist>[];

          for (final pl in playlists) {
            if (pl.kind == PlaylistKind.onTheGo ||
                pl.kind == PlaylistKind.smartMostPlayed ||
                pl.kind == PlaylistKind.smartRecentlyAdded) {
              smartAndSpecial.add(pl);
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
          smartAndSpecial.sort(
            (a, b) => specialRank(a.kind).compareTo(specialRank(b.kind)),
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
            children: [
              // Section 1: Smart & Special
              if (smartAndSpecial.isNotEmpty) ...[
                const SectionLabel(title: 'Smart & Special'),
                for (var i = 0; i < smartAndSpecial.length; i++) ...[
                  _PlaylistRowCard(
                    playlist: smartAndSpecial[i],
                    storageHint:
                        _storageHintForPath(smartAndSpecial[i].sourcePath),
                    onTap: () => context.push(
                      '/playlists/${Uri.encodeComponent(smartAndSpecial[i].id)}',
                    ),
                    onLongPress: () => _showPlaylistContextMenu(
                      context,
                      ref,
                      smartAndSpecial[i],
                    ),
                  ),
                  if (i < smartAndSpecial.length - 1) const SizedBox(height: 8),
                ],
                const SizedBox(height: 16),
              ],

              // Section 2: User & .m3u8 Playlists
              SectionLabel(
                title: 'Your Playlists',
                trailingText: userPlaylists.isEmpty
                    ? null
                    : '${userPlaylists.length} ${userPlaylists.length == 1 ? 'list' : 'lists'}',
                actionLabel: 'Import .m3u8',
                onActionTap: () => _handleImportM3u8(context, ref),
              ),
              if (userPlaylists.isEmpty)
                PocketPodCard(
                  borderRadius: PocketPodRadii.cardLg,
                  padding: const EdgeInsets.all(20),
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
                        'No Custom Playlists Yet',
                        style: PocketPodTypography.cardTitleLarge(
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Create a playlist for your favorite tracks or import an existing .m3u8 file.',
                        style: PocketPodTypography.captionMeta(
                          color: colors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          PocketPodChip(
                            label: 'New Playlist',
                            leadingIcon: Icons.add_rounded,
                            primary: true,
                            height: 32,
                            horizontalPadding: 13,
                            onTap: () => _showCreatePlaylistDialog(context, ref),
                          ),
                          PocketPodChip(
                            label: 'Import .m3u8',
                            leadingIcon: Icons.file_open_outlined,
                            height: 32,
                            horizontalPadding: 13,
                            onTap: () => _handleImportM3u8(context, ref),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else
                for (var i = 0; i < userPlaylists.length; i++) ...[
                  _PlaylistRowCard(
                    playlist: userPlaylists[i],
                    storageHint:
                        _storageHintForPath(userPlaylists[i].sourcePath),
                    onTap: () => context.push(
                      '/playlists/${Uri.encodeComponent(userPlaylists[i].id)}',
                    ),
                    onLongPress: () => _showPlaylistContextMenu(
                      context,
                      ref,
                      userPlaylists[i],
                    ),
                  ),
                  if (i < userPlaylists.length - 1) const SizedBox(height: 8),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _PlaylistRowCard extends StatelessWidget {
  const _PlaylistRowCard({
    required this.playlist,
    required this.storageHint,
    required this.onTap,
    required this.onLongPress,
  });

  final Playlist playlist;
  final String storageHint;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  IconData _iconForKind(PlaylistKind kind, String name) {
    return switch (kind) {
      PlaylistKind.onTheGo => Icons.queue_music_rounded,
      PlaylistKind.smartMostPlayed => Icons.star_rounded,
      PlaylistKind.smartRecentlyAdded => Icons.schedule_rounded,
      PlaylistKind.m3u8 => Icons.sd_card_outlined,
      PlaylistKind.custom => _customIconForName(name),
    };
  }

  IconData _customIconForName(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('night') || lower.contains('sleep') || lower.contains('late')) {
      return Icons.nightlight_round;
    }
    if (lower.contains('acoustic') || lower.contains('chill') || lower.contains('morning')) {
      return Icons.headphones_rounded;
    }
    return Icons.queue_music_rounded;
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

  String _subtitleForPlaylist(Playlist pl) {
    final songsLabel = '${pl.trackCount} ${pl.trackCount == 1 ? 'Song' : 'Songs'}';
    if (pl.isSmart) {
      return '$songsLabel · Smart List';
    }
    final durationLabel = DurationFormatter.formatSummary(pl.totalDuration);
    if (pl.kind == PlaylistKind.m3u8) {
      final location = storageHint.isNotEmpty ? ' · $storageHint' : '';
      return '$songsLabel · $durationLabel$location';
    }
    return '$songsLabel · $durationLabel';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final isOnTheGo = playlist.kind == PlaylistKind.onTheGo;
    final isM3u8 = playlist.kind == PlaylistKind.m3u8;

    return PocketPodCard(
      borderRadius: PocketPodRadii.card,
      padding: const EdgeInsets.symmetric(
        horizontal: PocketPodSpacing.space14,
        vertical: 11,
      ),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: _gradientForKind(playlist.kind, playlist.name),
              borderRadius: BorderRadius.circular(PocketPodRadii.lg),
              boxShadow: isOnTheGo ? PocketPodShadows.appleBluePill : null,
            ),
            child: Icon(
              _iconForKind(playlist.kind, playlist.name),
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
                  _subtitleForPlaylist(playlist),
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
          const SizedBox(width: 8),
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

class _PlaylistMenuRow extends StatelessWidget {
  const _PlaylistMenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final fg = destructive ? colors.statusDanger : colors.textPrimary;
    final iconColor = destructive ? colors.statusDanger : colors.accentText;

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: iconColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: PocketPodTypography.bodyMedium(color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaylistTextDialog extends StatefulWidget {
  const _PlaylistTextDialog({
    required this.title,
    required this.confirmLabel,
    this.initialValue = '',
  });

  final String title;
  final String confirmLabel;
  final String initialValue;

  @override
  State<_PlaylistTextDialog> createState() => _PlaylistTextDialogState();
}

class _PlaylistTextDialogState extends State<_PlaylistTextDialog> {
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
