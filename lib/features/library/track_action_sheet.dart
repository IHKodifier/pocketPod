import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import 'tag_editor_sheet.dart';

/// Displays a subtle floating confirmation snackbar using PocketPod styling.
void showPocketPodFeedback(BuildContext context, String message) {
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 2),
    ),
  );
}

/// Reusable Stitch-styled modal bottom sheet for track queue and playlist actions:
/// - Play Next
/// - Add to Queue
/// - Add to On-The-Go
/// - Add to Playlist (opens picker sheet with inline `+ New Playlist` creation)
/// - Optional Go to Artist / Go to Album shortcuts
Future<void> showTrackActionSheet(
  BuildContext context,
  WidgetRef ref,
  Track track, {
  bool showGoToArtist = true,
  bool showGoToAlbum = true,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (sheetContext) => _TrackActionSheet(
      track: track,
      parentContext: context,
      ref: ref,
      showGoToArtist: showGoToArtist,
      showGoToAlbum: showGoToAlbum,
    ),
  );
}

/// Compact Stitch-styled modal bottom sheet for quick artist actions on long-press.
Future<void> showArtistActionSheet(
  BuildContext context,
  WidgetRef ref,
  ArtistSummary artist,
) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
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
                  ArtistAvatar(
                    artistName: artist.name,
                    initials: artist.initials,
                    size: 46,
                    borderRadius: PocketPodRadii.lg,
                    imagePath: artist.sampleArtwork,
                    imageBytes: artist.sampleArtworkBytes,
                  ),
                  const SizedBox(width: PocketPodSpacing.space12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          artist.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PocketPodTypography.cardTitleLarge(
                            color: colors.textPrimary,
                            weight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${artist.albumCount} ${artist.albumCount == 1 ? 'Album' : 'Albums'} · '
                          '${artist.trackCount} ${artist.trackCount == 1 ? 'Song' : 'Songs'}',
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
              const SizedBox(height: PocketPodSpacing.space14),
              PocketPodGroupedCard(
                showShadow: false,
                children: [
                  _SheetActionRow(
                    icon: Icons.play_arrow_rounded,
                    label: 'Play All',
                    accent: true,
                    onTap: () async {
                      Navigator.of(sheetContext).pop();
                      final includeDemo =
                          ref.read(settingsControllerProvider).demoLibraryEnabled;
                      final tracks = await ref
                          .read(libraryRepositoryProvider)
                          .getTracksByArtist(artist.name, includeDemo: includeDemo);
                      if (tracks.isEmpty) return;
                      await ref
                          .read(audioControllerProvider)
                          .setQueueAndPlay(tracks, initialIndex: 0, autoPlay: true);
                    },
                  ),
                  _SheetActionRow(
                    icon: Icons.shuffle_rounded,
                    label: 'Shuffle Artist',
                    onTap: () async {
                      Navigator.of(sheetContext).pop();
                      final includeDemo =
                          ref.read(settingsControllerProvider).demoLibraryEnabled;
                      final tracks = await ref
                          .read(libraryRepositoryProvider)
                          .getTracksByArtist(artist.name, includeDemo: includeDemo);
                      if (tracks.isEmpty) return;
                      final shuffled = List<Track>.from(tracks)..shuffle();
                      await ref.read(audioControllerProvider).setQueueAndPlay(
                            shuffled,
                            initialIndex: 0,
                            autoPlay: true,
                          );
                    },
                  ),
                  _SheetActionRow(
                    icon: Icons.queue_music_rounded,
                    label: 'Add to Queue',
                    onTap: () async {
                      Navigator.of(sheetContext).pop();
                      final includeDemo =
                          ref.read(settingsControllerProvider).demoLibraryEnabled;
                      final tracks = await ref
                          .read(libraryRepositoryProvider)
                          .getTracksByArtist(artist.name, includeDemo: includeDemo);
                      if (tracks.isEmpty) return;
                      final audio = ref.read(audioControllerProvider);
                      for (final track in tracks) {
                        await audio.appendToQueue(track);
                      }
                      if (context.mounted) {
                        showPocketPodFeedback(
                          context,
                          'Added ${tracks.length} ${tracks.length == 1 ? 'song' : 'songs'} to Up Next',
                        );
                      }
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

/// Compact Stitch-styled modal bottom sheet for quick album actions on long-press.
Future<void> showAlbumActionSheet(
  BuildContext context,
  WidgetRef ref,
  AlbumSummary album,
) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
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
                    artworkPath: album.artworkPath,
                    artworkBytes: album.artworkBytes,
                    title: album.name,
                    artist: album.artist,
                    size: 46,
                    borderRadius: PocketPodRadii.md,
                  ),
                  const SizedBox(width: PocketPodSpacing.space12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          album.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PocketPodTypography.cardTitleLarge(
                            color: colors.textPrimary,
                            weight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${album.artist} · ${album.trackCount} ${album.trackCount == 1 ? 'Song' : 'Songs'}',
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
              const SizedBox(height: PocketPodSpacing.space14),
              PocketPodGroupedCard(
                showShadow: false,
                children: [
                  _SheetActionRow(
                    icon: Icons.play_arrow_rounded,
                    label: 'Play Album',
                    accent: true,
                    onTap: () async {
                      Navigator.of(sheetContext).pop();
                      final includeDemo =
                          ref.read(settingsControllerProvider).demoLibraryEnabled;
                      final tracks = await ref
                          .read(libraryRepositoryProvider)
                          .getTracksByAlbum(
                            album.name,
                            artist: album.artist,
                            includeDemo: includeDemo,
                          );
                      if (tracks.isEmpty) return;
                      await ref
                          .read(audioControllerProvider)
                          .setQueueAndPlay(tracks, initialIndex: 0, autoPlay: true);
                    },
                  ),
                  _SheetActionRow(
                    icon: Icons.shuffle_rounded,
                    label: 'Shuffle Album',
                    onTap: () async {
                      Navigator.of(sheetContext).pop();
                      final includeDemo =
                          ref.read(settingsControllerProvider).demoLibraryEnabled;
                      final tracks = await ref
                          .read(libraryRepositoryProvider)
                          .getTracksByAlbum(
                            album.name,
                            artist: album.artist,
                            includeDemo: includeDemo,
                          );
                      if (tracks.isEmpty) return;
                      final shuffled = List<Track>.from(tracks)..shuffle();
                      await ref.read(audioControllerProvider).setQueueAndPlay(
                            shuffled,
                            initialIndex: 0,
                            autoPlay: true,
                          );
                    },
                  ),
                  _SheetActionRow(
                    icon: Icons.queue_music_rounded,
                    label: 'Add to Queue',
                    onTap: () async {
                      Navigator.of(sheetContext).pop();
                      final includeDemo =
                          ref.read(settingsControllerProvider).demoLibraryEnabled;
                      final tracks = await ref
                          .read(libraryRepositoryProvider)
                          .getTracksByAlbum(
                            album.name,
                            artist: album.artist,
                            includeDemo: includeDemo,
                          );
                      if (tracks.isEmpty) return;
                      final audio = ref.read(audioControllerProvider);
                      for (final track in tracks) {
                        await audio.appendToQueue(track);
                      }
                      if (context.mounted) {
                        showPocketPodFeedback(
                          context,
                          'Added "${album.name}" to Up Next',
                        );
                      }
                    },
                  ),
                  _SheetActionRow(
                    icon: Icons.person_outline_rounded,
                    label: 'Go to Artist',
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      if (context.mounted) {
                        context.push(
                          '/artists/${Uri.encodeComponent(album.artist)}',
                        );
                      }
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

/// Opens a playlist picker bottom sheet to add [track] to an existing editable
/// playlist or create a new custom playlist on the spot.
Future<void> showAddToPlaylistSheet(
  BuildContext context,
  WidgetRef ref,
  Track track,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (sheetContext) => _AddToPlaylistSheet(
      track: track,
      parentContext: context,
      ref: ref,
    ),
  );
}

class _TrackActionSheet extends StatelessWidget {
  const _TrackActionSheet({
    required this.track,
    required this.parentContext,
    required this.ref,
    required this.showGoToArtist,
    required this.showGoToAlbum,
  });

  final Track track;
  final BuildContext parentContext;
  final WidgetRef ref;
  final bool showGoToArtist;
  final bool showGoToAlbum;

  Future<void> _playNext(BuildContext sheetContext) async {
    Navigator.of(sheetContext).pop();
    await ref.read(audioControllerProvider).addToQueueNext(track);
    if (parentContext.mounted) {
      showPocketPodFeedback(parentContext, 'Playing "${track.title}" next');
    }
  }

  Future<void> _addToQueue(BuildContext sheetContext) async {
    Navigator.of(sheetContext).pop();
    await ref.read(audioControllerProvider).appendToQueue(track);
    if (parentContext.mounted) {
      showPocketPodFeedback(parentContext, 'Added "${track.title}" to Up Next');
    }
  }

  Future<void> _addToOnTheGo(BuildContext sheetContext) async {
    Navigator.of(sheetContext).pop();
    final repo = ref.read(libraryRepositoryProvider);
    final playlists = await repo.getPlaylists();
    Playlist? onTheGo;
    for (final p in playlists) {
      if (p.kind == PlaylistKind.onTheGo) {
        onTheGo = p;
        break;
      }
    }
    onTheGo ??= await repo.createPlaylist(
      name: 'On-The-Go',
      kind: PlaylistKind.onTheGo,
    );
    await repo.addTrackToPlaylist(onTheGo.id, track.id);
    ref.read(libraryRevisionProvider.notifier).state++;
    if (parentContext.mounted) {
      showPocketPodFeedback(
        parentContext,
        'Added "${track.title}" to On-The-Go',
      );
    }
  }

  void _openAddToPlaylist(BuildContext sheetContext) {
    Navigator.of(sheetContext).pop();
    if (!parentContext.mounted) return;
    showAddToPlaylistSheet(parentContext, ref, track);
  }

  void _openTagEditor(BuildContext sheetContext) {
    Navigator.of(sheetContext).pop();
    if (!parentContext.mounted) return;
    showTagEditorSheet(parentContext, ref, track);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Track summary header
            Row(
              children: [
                AlbumArtwork(
                  artworkPath: track.artworkPath,
                  artworkBytes: track.artworkBytes,
                  title: track.album,
                  artist: track.artist,
                  size: 48,
                  borderRadius: PocketPodRadii.md,
                ),
                const SizedBox(width: PocketPodSpacing.space12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PocketPodTypography.trackRowTitle(
                          color: colors.textPrimary,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${track.artist} · ${track.album}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PocketPodTypography.captionMeta(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: PocketPodSpacing.space8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    QualityBadge.fromTrack(
                      track,
                      compact: true,
                      style: QualityBadgeStyle.neutral,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      DurationFormatter.formatMs(track.durationMs),
                      style: PocketPodTypography.microLabel(
                        color: colors.textSecondary,
                        tabular: true,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: PocketPodSpacing.space14),

            // Queue & Playlist actions
            PocketPodGroupedCard(
              showShadow: false,
              children: [
                _SheetActionRow(
                  icon: Icons.playlist_play_rounded,
                  label: 'Play Next',
                  accent: true,
                  onTap: () => _playNext(context),
                ),
                _SheetActionRow(
                  icon: Icons.queue_music_rounded,
                  label: 'Add to Queue',
                  onTap: () => _addToQueue(context),
                ),
                _SheetActionRow(
                  icon: Icons.bolt_rounded,
                  label: 'Add to On-The-Go',
                  onTap: () => _addToOnTheGo(context),
                ),
                _SheetActionRow(
                  icon: Icons.playlist_add_rounded,
                  label: 'Add to Playlist',
                  trailingChevron: true,
                  onTap: () => _openAddToPlaylist(context),
                ),
                _SheetActionRow(
                  icon: Icons.edit_note_rounded,
                  label: 'Edit ID3 Tags',
                  subtitle: track.isDemo
                      ? 'Update PocketPod library metadata'
                      : 'Edit audio file & library metadata',
                  trailingChevron: true,
                  onTap: () => _openTagEditor(context),
                ),
              ],
            ),

            if (showGoToArtist || showGoToAlbum) ...[
              const SizedBox(height: PocketPodSpacing.space10),
              PocketPodGroupedCard(
                showShadow: false,
                children: [
                  if (showGoToArtist)
                    _SheetActionRow(
                      icon: Icons.person_outline_rounded,
                      label: 'Go to Artist',
                      subtitle: track.artist,
                      trailingChevron: true,
                      onTap: () {
                        Navigator.of(context).pop();
                        if (parentContext.mounted) {
                          parentContext.push(
                            '/artists/${Uri.encodeComponent(track.artist)}',
                          );
                        }
                      },
                    ),
                  if (showGoToAlbum)
                    _SheetActionRow(
                      icon: Icons.album_outlined,
                      label: 'Go to Album',
                      subtitle: track.album,
                      trailingChevron: true,
                      onTap: () {
                        Navigator.of(context).pop();
                        if (parentContext.mounted) {
                          parentContext.push(
                            '/albums/${Uri.encodeComponent(track.artist)}/${Uri.encodeComponent(track.album)}',
                          );
                        }
                      },
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AddToPlaylistSheet extends StatefulWidget {
  const _AddToPlaylistSheet({
    required this.track,
    required this.parentContext,
    required this.ref,
  });

  final Track track;
  final BuildContext parentContext;
  final WidgetRef ref;

  @override
  State<_AddToPlaylistSheet> createState() => _AddToPlaylistSheetState();
}

class _AddToPlaylistSheetState extends State<_AddToPlaylistSheet> {
  late Future<List<Playlist>> _playlistsFuture;
  bool _creatingNew = false;
  final TextEditingController _nameController = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _playlistsFuture = _loadEditablePlaylists();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<List<Playlist>> _loadEditablePlaylists() async {
    final all = await widget.ref.read(libraryRepositoryProvider).getPlaylists();
    return all
        .where(
          (p) =>
              p.kind == PlaylistKind.onTheGo || p.kind == PlaylistKind.custom,
        )
        .toList(growable: false);
  }

  Future<void> _addToPlaylist(Playlist playlist) async {
    if (_submitting) return;
    final parentContext = widget.parentContext;
    setState(() => _submitting = true);
    try {
      final repo = widget.ref.read(libraryRepositoryProvider);
      await repo.addTrackToPlaylist(playlist.id, widget.track.id);
      widget.ref.read(libraryRevisionProvider.notifier).state++;
      if (mounted) Navigator.of(context).pop();
      if (parentContext.mounted) {
        showPocketPodFeedback(
          parentContext,
          'Added "${widget.track.title}" to ${playlist.name}',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _createAndAdd() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _submitting) return;
    final parentContext = widget.parentContext;
    setState(() => _submitting = true);
    try {
      final repo = widget.ref.read(libraryRepositoryProvider);
      final created = await repo.createPlaylist(
        name: name,
        kind: PlaylistKind.custom,
      );
      await repo.addTrackToPlaylist(created.id, widget.track.id);
      widget.ref.read(libraryRevisionProvider.notifier).state++;
      if (mounted) Navigator.of(context).pop();
      if (parentContext.mounted) {
        showPocketPodFeedback(
          parentContext,
          'Added "${widget.track.title}" to ${created.name}',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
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
                        widget.track.title,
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
                  label: _creatingNew ? 'Cancel' : 'New',
                  leadingIcon:
                      _creatingNew ? Icons.close_rounded : Icons.add_rounded,
                  height: 30,
                  horizontalPadding: 11,
                  iconSize: 15,
                  fontSize: 12,
                  primary: !_creatingNew,
                  onTap: () => setState(() => _creatingNew = !_creatingNew),
                ),
              ],
            ),
            const SizedBox(height: PocketPodSpacing.space12),

            if (_creatingNew) ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _nameController,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        hintText: 'Playlist name...',
                      ),
                      onSubmitted: (_) => _createAndAdd(),
                    ),
                  ),
                  const SizedBox(width: PocketPodSpacing.space8),
                  PocketPodChip(
                    label: 'Create',
                    primary: true,
                    height: 36,
                    horizontalPadding: 14,
                    onTap: _createAndAdd,
                  ),
                ],
              ),
              const SizedBox(height: PocketPodSpacing.space12),
            ],

            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: FutureBuilder<List<Playlist>>(
                future: _playlistsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final playlists = snapshot.data ?? const [];
                  if (playlists.isEmpty) {
                    return PocketPodCard(
                      showShadow: false,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.queue_music_rounded,
                            size: 28,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No editable playlists yet',
                            style: PocketPodTypography.bodyMedium(
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tap New above to create a local playlist.',
                            style: PocketPodTypography.captionMeta(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return SingleChildScrollView(
                    child: PocketPodGroupedCard(
                      showShadow: false,
                      children: playlists.map((playlist) {
                        final isOnTheGo =
                            playlist.kind == PlaylistKind.onTheGo;
                        return _SheetActionRow(
                          icon: isOnTheGo
                              ? Icons.bolt_rounded
                              : Icons.queue_music_rounded,
                          label: playlist.name,
                          subtitle:
                              '${playlist.trackCount} ${playlist.trackCount == 1 ? 'Song' : 'Songs'}',
                          accent: isOnTheGo,
                          onTap: () => _addToPlaylist(playlist),
                        );
                      }).toList(growable: false),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetActionRow extends StatelessWidget {
  const _SheetActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.accent = false,
    this.trailingChevron = false,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final bool accent;
  final bool trailingChevron;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: PocketPodSpacing.space14,
            vertical: 12,
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  gradient: accent ? colors.appleBlueGradient : null,
                  color: accent ? null : colors.chipBg,
                  borderRadius: BorderRadius.circular(PocketPodRadii.md),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: accent ? PocketPodPalette.pureWhite : colors.chipText,
                ),
              ),
              const SizedBox(width: PocketPodSpacing.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PocketPodTypography.bodyMedium(
                        color: colors.textPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PocketPodTypography.microLabel(
                          color: colors.textSecondary,
                          weight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailingChevron)
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: colors.textSecondary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact overflow menu trigger button designed for trailing placement on
/// [TrackListTile] rows without crowding durations.
class TrackMoreButton extends StatelessWidget {
  const TrackMoreButton({
    super.key,
    required this.onTap,
    this.onBlue = false,
  });

  final VoidCallback onTap;
  final bool onBlue;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Icon(
          Icons.more_vert_rounded,
          size: 18,
          color: onBlue ? PocketPodPalette.whiteBright : colors.textSecondary,
        ),
      ),
    );
  }
}
