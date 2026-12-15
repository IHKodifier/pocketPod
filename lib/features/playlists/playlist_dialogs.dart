import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/models/models.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';

/// Holds a playlist ID whose `PlaylistDetailScreen` should automatically open
/// the [AddSongsPickerSheet] right after loading (used by "Create & Add Songs").
final pendingAddSongsPlaylistIdProvider = StateProvider<String?>((ref) => null);

/// Result returned by [CreatePlaylistDialog].
@immutable
class CreatePlaylistDialogResult {
  const CreatePlaylistDialogResult({
    required this.name,
    this.openSongPicker = false,
  });

  final String name;
  final bool openSongPicker;
}

/// Shared visual identity and metadata formatters for PocketPod playlists.
abstract final class PlaylistVisuals {
  static IconData iconForKind(PlaylistKind kind, String name) {
    return switch (kind) {
      PlaylistKind.onTheGo => Icons.queue_music_rounded,
      PlaylistKind.smartMostPlayed => Icons.star_rounded,
      PlaylistKind.smartRecentlyAdded => Icons.schedule_rounded,
      PlaylistKind.m3u8 => Icons.sd_card_outlined,
      PlaylistKind.custom => _customIconForName(name),
    };
  }

  static IconData _customIconForName(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('night') ||
        lower.contains('sleep') ||
        lower.contains('late')) {
      return Icons.nightlight_round;
    }
    if (lower.contains('acoustic') ||
        lower.contains('chill') ||
        lower.contains('morning')) {
      return Icons.headphones_rounded;
    }
    return Icons.queue_music_rounded;
  }

  static LinearGradient gradientForKind(PlaylistKind kind, String name) {
    return switch (kind) {
      PlaylistKind.onTheGo => kPocketPodBlueGradient,
      PlaylistKind.smartMostPlayed => PocketPodSwatches.appleBlue,
      PlaylistKind.smartRecentlyAdded => PocketPodSwatches.steelBlue,
      PlaylistKind.m3u8 => PocketPodSwatches.deepSlate,
      PlaylistKind.custom => PocketPodSwatches.forKey(name),
    };
  }

  static String storageHintForPath(String? path) {
    if (path == null || path.isEmpty) return '';
    final lower = path.toLowerCase();
    if (lower.contains('sdcard') ||
        lower.contains('sd_card') ||
        lower.contains('external')) {
      return 'SD Card';
    }
    if (lower.contains('usb') || lower.contains('otg')) {
      return 'USB';
    }
    return 'Local';
  }

  static String subtitleForPlaylist(Playlist pl, {String? storageHint}) {
    final songsLabel =
        '${pl.trackCount} ${pl.trackCount == 1 ? 'Song' : 'Songs'}';
    final durationLabel = DurationFormatter.formatSummary(pl.totalDuration);

    if (pl.isSmart) {
      if (pl.trackCount == 0) {
        return '$songsLabel · Smart List';
      }
      return '$songsLabel · $durationLabel · Smart';
    }

    if (pl.trackCount == 0) {
      if (pl.kind == PlaylistKind.m3u8) {
        final hint = storageHint ?? storageHintForPath(pl.sourcePath);
        return hint.isNotEmpty ? '$songsLabel · $hint' : '$songsLabel · Empty';
      }
      return '$songsLabel · Empty';
    }

    if (pl.kind == PlaylistKind.m3u8) {
      final hint = storageHint ?? storageHintForPath(pl.sourcePath);
      final location = hint.isNotEmpty ? ' · $hint' : '';
      return '$songsLabel · $durationLabel$location';
    }
    return '$songsLabel · $durationLabel';
  }
}

/// Dedicated [StatefulWidget] dialog for creating a new custom playlist with
/// live non-empty validation and optional "Create & Add Songs" workflow.
class CreatePlaylistDialog extends StatefulWidget {
  const CreatePlaylistDialog({super.key});

  @override
  State<CreatePlaylistDialog> createState() => _CreatePlaylistDialogState();
}

class _CreatePlaylistDialogState extends State<CreatePlaylistDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _hasValidName = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final valid = _controller.text.trim().isNotEmpty;
    if (valid != _hasValidName || (_errorText != null && valid)) {
      setState(() {
        _hasValidName = valid;
        if (valid) _errorText = null;
      });
    }
  }

  void _submit({required bool openSongPicker}) {
    final trimmed = _controller.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _errorText = 'Enter a playlist name');
      return;
    }
    Navigator.of(context).pop(
      CreatePlaylistDialogResult(
        name: trimmed,
        openSongPicker: openSongPicker,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;

    return AlertDialog(
      title: const Text('New Playlist'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Create a local playlist stored right on your device.',
            style: PocketPodTypography.captionMeta(color: colors.textSecondary),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: 'Playlist name',
              errorText: _errorText,
            ),
            onSubmitted: (_) => _submit(openSongPicker: false),
          ),
        ],
      ),
      actionsOverflowButtonSpacing: 6,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _hasValidName ? () => _submit(openSongPicker: true) : null,
          child: const Text('Create & Add Songs'),
        ),
        FilledButton(
          onPressed:
              _hasValidName ? () => _submit(openSongPicker: false) : null,
          child: const Text('Create'),
        ),
      ],
    );
  }
}

/// Dedicated [StatefulWidget] dialog for renaming an existing playlist or
/// saving On-The-Go as a named playlist, disposing its controller in [dispose].
class PlaylistNameDialog extends StatefulWidget {
  const PlaylistNameDialog({
    super.key,
    required this.title,
    required this.confirmLabel,
    this.subtitle,
    this.initialValue = '',
    this.hintText = 'Playlist name',
  });

  final String title;
  final String confirmLabel;
  final String? subtitle;
  final String initialValue;
  final String hintText;

  @override
  State<PlaylistNameDialog> createState() => _PlaylistNameDialogState();
}

class _PlaylistNameDialogState extends State<PlaylistNameDialog> {
  late final TextEditingController _controller;
  late bool _hasValidName;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
    _hasValidName = widget.initialValue.trim().isNotEmpty;
    if (widget.initialValue.isNotEmpty) {
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.initialValue.length,
      );
    }
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final valid = _controller.text.trim().isNotEmpty;
    if (valid != _hasValidName || (_errorText != null && valid)) {
      setState(() {
        _hasValidName = valid;
        if (valid) _errorText = null;
      });
    }
  }

  void _submit() {
    final trimmed = _controller.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _errorText = 'Enter a playlist name');
      return;
    }
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;

    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.subtitle != null) ...[
            Text(
              widget.subtitle!,
              style: PocketPodTypography.captionMeta(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: widget.hintText,
              errorText: _errorText,
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _hasValidName ? _submit : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Shows a confirmation dialog displaying the playlist's name and track count
/// before deleting a custom or `.m3u8` playlist.
Future<bool> showDeletePlaylistConfirmDialog(
  BuildContext context,
  Playlist playlist, {
  int? trackCountOverride,
}) async {
  final count = trackCountOverride ?? playlist.trackCount;
  final songCountText = '$count ${count == 1 ? 'song' : 'songs'}';

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final colors = dialogContext.pocketPodColors;
      return AlertDialog(
        title: const Text('Delete Playlist?'),
        content: Text(
          'Delete "${playlist.name}" ($songCountText) from PocketPod? '
          'Your audio files on disk will not be affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.statusDanger,
              foregroundColor: PocketPodPalette.pureWhite,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      );
    },
  );
  return confirmed == true;
}

/// Shows a confirmation dialog before clearing all songs from `On-The-Go`.
Future<bool> showClearPlaylistConfirmDialog(
  BuildContext context,
  Playlist playlist, {
  int? trackCountOverride,
}) async {
  final count = trackCountOverride ?? playlist.trackCount;
  final songCountText = '$count ${count == 1 ? 'song' : 'songs'}';

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final colors = dialogContext.pocketPodColors;
      return AlertDialog(
        title: Text('Clear ${playlist.name}?'),
        content: Text(
          'Remove all $songCountText from "${playlist.name}"? '
          'Your audio files will remain in your library.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.statusDanger,
              foregroundColor: PocketPodPalette.pureWhite,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Clear'),
          ),
        ],
      );
    },
  );
  return confirmed == true;
}

/// Exports [tracks] for [playlist] into an `.m3u8` file under
/// `PocketPod/Playlists/` and shows user feedback via [SnackBar].
Future<void> exportPlaylistToM3u8({
  required BuildContext context,
  required Playlist playlist,
  required List<Track> tracks,
}) async {
  if (tracks.isEmpty) {
    if (!context.mounted) return;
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

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Exported $fileName (${tracks.length} tracks)'),
      ),
    );
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Prepared $fileName (${tracks.length} tracks)'),
      ),
    );
  }
}

/// Opens the searchable multi-select [AddSongsPickerSheet] and returns the
/// ordered list of selected track IDs, or `null` if dismissed.
Future<List<String>?> showAddSongsPickerSheet({
  required BuildContext context,
  required String playlistName,
  required List<Track> allTracks,
  required Set<String> existingTrackIds,
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    builder: (_) => AddSongsPickerSheet(
      playlistName: playlistName,
      allTracks: allTracks,
      existingTrackIds: existingTrackIds,
    ),
  );
}

/// Searchable multi-select modal sheet for adding songs to a playlist.
///
/// Features live search filtering, `Select All` / `Clear` helpers, badges on
/// tracks already in the playlist, checkmarks, and live selection count on the
/// Apple Blue CTA.
class AddSongsPickerSheet extends StatefulWidget {
  const AddSongsPickerSheet({
    super.key,
    required this.playlistName,
    required this.allTracks,
    required this.existingTrackIds,
  });

  final String playlistName;
  final List<Track> allTracks;
  final Set<String> existingTrackIds;

  @override
  State<AddSongsPickerSheet> createState() => _AddSongsPickerSheetState();
}

class _AddSongsPickerSheetState extends State<AddSongsPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _selectedIds = <String>{};
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Track> _filteredTracks() {
    final trimmed = _query.trim().toLowerCase();
    if (trimmed.isEmpty) return widget.allTracks;
    return widget.allTracks
        .where(
          (t) =>
              t.title.toLowerCase().contains(trimmed) ||
              t.artist.toLowerCase().contains(trimmed) ||
              t.album.toLowerCase().contains(trimmed),
        )
        .toList(growable: false);
  }

  void _selectAllVisible(List<Track> visibleTracks) {
    if (visibleTracks.isEmpty) return;
    final notYetInPlaylist = visibleTracks
        .where((t) => !widget.existingTrackIds.contains(t.id))
        .toList(growable: false);
    final targets =
        notYetInPlaylist.isNotEmpty ? notYetInPlaylist : visibleTracks;
    setState(() {
      for (final track in targets) {
        _selectedIds.add(track.id);
      }
    });
  }

  void _clearSelection() {
    if (_selectedIds.isEmpty) return;
    setState(_selectedIds.clear);
  }

  void _confirmSelection() {
    // Preserve library order for predictable playlist insertion.
    final ordered = widget.allTracks
        .where((t) => _selectedIds.contains(t.id))
        .map((t) => t.id)
        .toList(growable: false);
    Navigator.of(context).pop(ordered);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final filtered = _filteredTracks();
    final selectedCount = _selectedIds.length;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.80,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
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
                    const SizedBox(width: 8),
                    PocketPodChip(
                      label: selectedCount == 0
                          ? 'Done'
                          : 'Add ($selectedCount)',
                      primary: selectedCount > 0,
                      height: 32,
                      horizontalPadding: 14,
                      onTap: _confirmSelection,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SearchInputPill(
                  controller: _searchController,
                  hintText: 'Search local songs, artists, albums...',
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        selectedCount > 0
                            ? '$selectedCount selected · ${filtered.length} shown'
                            : '${filtered.length} ${filtered.length == 1 ? 'song' : 'songs'} available',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PocketPodTypography.captionMeta(
                          color: colors.textSecondary,
                          weight: FontWeight.w500,
                          tabular: true,
                        ),
                      ),
                    ),
                    if (filtered.isNotEmpty) ...[
                      PocketPodChip(
                        label: 'Select All',
                        height: 28,
                        horizontalPadding: 10,
                        fontSize: 11.5,
                        onTap: () => _selectAllVisible(filtered),
                      ),
                    ],
                    if (selectedCount > 0) ...[
                      const SizedBox(width: 6),
                      PocketPodChip(
                        label: 'Clear',
                        height: 28,
                        horizontalPadding: 10,
                        fontSize: 11.5,
                        onTap: _clearSelection,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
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
                              showDuration: false,
                              leadingStyle: TrackLeadingStyle.artwork,
                              subtitle: '${track.artist} · ${track.album}',
                              onTap: () {
                                setState(() {
                                  if (isSelected) {
                                    _selectedIds.remove(track.id);
                                  } else {
                                    _selectedIds.add(track.id);
                                  }
                                });
                              },
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (alreadyInPlaylist) ...[
                                    QualityBadge(
                                      label: 'IN PLAYLIST',
                                      style: isSelected
                                          ? QualityBadgeStyle.onBlue
                                          : QualityBadgeStyle.accent,
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Icon(
                                    isSelected
                                        ? Icons.check_circle_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    size: 20,
                                    color: isSelected
                                        ? PocketPodPalette.pureWhite
                                        : colors.textSecondary,
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                AnimatedSize(
                  duration: PocketPodMotion.rowSelection,
                  curve: PocketPodMotion.standardCurve,
                  child: selectedCount == 0
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: _PrimaryAddSongsCta(
                            count: selectedCount,
                            onTap: _confirmSelection,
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

class _PrimaryAddSongsCta extends StatelessWidget {
  const _PrimaryAddSongsCta({
    required this.count,
    required this.onTap,
  });

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = 'Add $count ${count == 1 ? 'Song' : 'Songs'}';
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: context.pocketPodColors.appleBlueGradient,
        borderRadius: BorderRadius.circular(PocketPodRadii.full),
        border: Border.all(
          color: PocketPodPalette.whiteGlass30,
          width: 0.75,
        ),
        boxShadow: PocketPodShadows.appleBluePill,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(PocketPodRadii.full),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(PocketPodRadii.full),
          child: SizedBox(
            height: 44,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.playlist_add_check_rounded,
                  size: 19,
                  color: PocketPodPalette.pureWhite,
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: PocketPodTypography.bodyMedium(
                    color: PocketPodPalette.pureWhite,
                    weight: FontWeight.w600,
                    tabular: true,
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

/// Modal bottom sheet displaying contextual CRUD actions for any playlist.
Future<void> showPlaylistOptionsSheet({
  required BuildContext context,
  required Playlist playlist,
  required VoidCallback onPlay,
  required VoidCallback onShuffle,
  VoidCallback? onAddSongs,
  VoidCallback? onRename,
  VoidCallback? onExportM3u8,
  VoidCallback? onClear,
  VoidCallback? onDelete,
}) {
  final isCustomOrM3u8 =
      playlist.kind == PlaylistKind.custom || playlist.kind == PlaylistKind.m3u8;
  final isOnTheGo = playlist.kind == PlaylistKind.onTheGo;
  final isM3u8 = playlist.kind == PlaylistKind.m3u8;

  return showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) {
      final colors = sheetContext.pocketPodColors;
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: PlaylistVisuals.gradientForKind(
                        playlist.kind,
                        playlist.name,
                      ),
                      borderRadius: BorderRadius.circular(PocketPodRadii.md),
                    ),
                    child: Icon(
                      PlaylistVisuals.iconForKind(playlist.kind, playlist.name),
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
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                playlist.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PocketPodTypography.cardTitleLarge(
                                  color: colors.textPrimary,
                                  weight: FontWeight.w700,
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
                ],
              ),
              const SizedBox(height: 14),
              PocketPodGroupedCard(
                children: [
                  PlaylistMenuRow(
                    icon: Icons.play_arrow_rounded,
                    label: 'Play',
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      onPlay();
                    },
                  ),
                  PlaylistMenuRow(
                    icon: Icons.shuffle_rounded,
                    label: 'Shuffle',
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      onShuffle();
                    },
                  ),
                  if (playlist.isEditable && onAddSongs != null)
                    PlaylistMenuRow(
                      icon: Icons.library_add_rounded,
                      label: 'Add Songs',
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        onAddSongs();
                      },
                    ),
                  if (isCustomOrM3u8 && onRename != null)
                    PlaylistMenuRow(
                      icon: Icons.edit_outlined,
                      label: 'Rename',
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        onRename();
                      },
                    ),
                  if (onExportM3u8 != null)
                    PlaylistMenuRow(
                      icon: Icons.ios_share_rounded,
                      label: 'Export .m3u8',
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        onExportM3u8();
                      },
                    ),
                  if (isOnTheGo && onClear != null && playlist.trackCount > 0)
                    PlaylistMenuRow(
                      icon: Icons.clear_all_rounded,
                      label: 'Clear On-The-Go',
                      destructive: true,
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        onClear();
                      },
                    ),
                  if (isCustomOrM3u8 && onDelete != null)
                    PlaylistMenuRow(
                      icon: Icons.delete_outline_rounded,
                      label: 'Delete',
                      destructive: true,
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        onDelete();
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

/// Reusable tactile action row inside [PocketPodGroupedCard] modal menus.
class PlaylistMenuRow extends StatelessWidget {
  const PlaylistMenuRow({
    super.key,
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
