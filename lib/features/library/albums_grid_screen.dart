import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import 'track_action_sheet.dart';

enum _AlbumSortMode {
  title('A–Z'),
  year('Year'),
  artist('Artist');

  const _AlbumSortMode(this.label);
  final String label;

  _AlbumSortMode get next => switch (this) {
        _AlbumSortMode.title => _AlbumSortMode.year,
        _AlbumSortMode.year => _AlbumSortMode.artist,
        _AlbumSortMode.artist => _AlbumSortMode.title,
      };
}

/// Root Albums Grid tab matching Google Stitch `Albums Grid 2026`
/// (Daylight & Smoked Charcoal themes).
class AlbumsGridScreen extends ConsumerStatefulWidget {
  const AlbumsGridScreen({super.key});

  @override
  ConsumerState<AlbumsGridScreen> createState() => _AlbumsGridScreenState();
}

class _AlbumsGridScreenState extends ConsumerState<AlbumsGridScreen> {
  _AlbumSortMode _sortMode = _AlbumSortMode.title;

  List<AlbumSummary>? _cachedSourceAlbums;
  _AlbumSortMode? _cachedSortMode;
  List<AlbumSummary> _cachedSortedAlbums = const [];

  List<AlbumSummary> _sortedAlbums(List<AlbumSummary> source) {
    if (identical(source, _cachedSourceAlbums) &&
        _sortMode == _cachedSortMode) {
      return _cachedSortedAlbums;
    }
    final sorted = List<AlbumSummary>.from(source);
    switch (_sortMode) {
      case _AlbumSortMode.title:
        sorted.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      case _AlbumSortMode.year:
        sorted.sort((a, b) {
          final yearA = a.year ?? -1;
          final yearB = b.year ?? -1;
          final cmp = yearB.compareTo(yearA);
          if (cmp != 0) return cmp;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
      case _AlbumSortMode.artist:
        sorted.sort((a, b) {
          final cmp =
              a.artist.toLowerCase().compareTo(b.artist.toLowerCase());
          if (cmp != 0) return cmp;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
    }
    _cachedSourceAlbums = source;
    _cachedSortMode = _sortMode;
    _cachedSortedAlbums = sorted;
    return sorted;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final albumsAsync = ref.watch(albumsProvider);
    final activeAlbum = ref.watch(
      playbackStateProvider.select((asyncState) {
        final track = asyncState.valueOrNull?.currentTrack;
        if (track == null) return null;
        return (
          album: track.album.trim().toLowerCase(),
          artist: track.artist.trim().toLowerCase(),
          albumArtist: track.albumArtist?.trim().toLowerCase(),
        );
      }),
    );
    final demoEnabled = ref.watch(
      settingsControllerProvider.select((s) => s.demoLibraryEnabled),
    );

    final rawAlbums = albumsAsync.valueOrNull;
    final albumCountBadge = rawAlbums == null
        ? null
        : '${rawAlbums.length} ${rawAlbums.length == 1 ? 'album' : 'albums'}';

    return PocketPodScaffold(
      topBar: PocketPodTopBar(
        title: 'Albums',
        titleBadge: albumCountBadge,
        onSettingsTap: () => context.push('/settings'),
        onSearchTap: () => context.push('/search'),
        showThemeToggle: true,
        showNowPlaying: activeAlbum != null,
        onNowPlayingTap: () => context.push('/now-playing'),
        trailingTitleWidget: PocketPodChip(
          label: _sortMode.label,
          leadingIcon: Icons.sort_rounded,
          height: 30,
          horizontalPadding: 11,
          iconSize: 15,
          fontSize: 11,
          tooltip: 'Sort albums',
          onTap: () => setState(() => _sortMode = _sortMode.next),
        ),
      ),
      body: albumsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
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
                    size: 32,
                    color: colors.textSecondary,
                  ),
                  const SizedBox(height: PocketPodSpacing.space8),
                  Text(
                    'Unable to load albums.',
                    style: PocketPodTypography.bodyMedium(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: PocketPodSpacing.space12),
                  PocketPodChip(
                    label: 'Retry',
                    primary: true,
                    onTap: () => ref.invalidate(albumsProvider),
                  ),
                ],
              ),
            ),
          ),
        ),
        data: (albums) {
          if (albums.isEmpty) {
            return _AlbumsEmptyState(
              demoEnabled: demoEnabled,
              onOpenSettings: () => context.push('/settings'),
              onEnableDemo: () => ref
                  .read(settingsControllerProvider.notifier)
                  .setDemoLibraryEnabled(true),
            );
          }

          final sorted = _sortedAlbums(albums);

          return LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final crossAxisCount = width >= 840
                  ? 4
                  : width >= 600
                      ? 3
                      : 2;

              return GridView.builder(
                scrollCacheExtent: const ScrollCacheExtent.pixels(400),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: PocketPodSpacing.space12,
                  mainAxisSpacing: PocketPodSpacing.space12,
                  childAspectRatio: 0.70,
                ),
                itemCount: sorted.length,
                itemBuilder: (context, index) {
                  final album = sorted[index];
                  final isCurrentAlbum = _matchesAlbum(activeAlbum, album);

                  return _AlbumGridCard(
                    album: album,
                    selected: isCurrentAlbum,
                    onTap: () => context.push(
                      '/albums/${Uri.encodeComponent(album.artist)}/${Uri.encodeComponent(album.name)}',
                    ),
                    onLongPress: () => showAlbumActionSheet(context, ref, album),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  static bool _matchesAlbum(
    ({String album, String artist, String? albumArtist})? active,
    AlbumSummary album,
  ) {
    if (active == null) return false;
    if (active.album != album.name.trim().toLowerCase()) {
      return false;
    }
    final targetArtist = album.artist.trim().toLowerCase();
    return active.artist == targetArtist || active.albumArtist == targetArtist;
  }
}

class _AlbumGridCard extends StatefulWidget {
  const _AlbumGridCard({
    required this.album,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  final AlbumSummary album;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  State<_AlbumGridCard> createState() => _AlbumGridCardState();
}

class _AlbumGridCardState extends State<_AlbumGridCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final album = widget.album;
    final selected = widget.selected;
    final radius = BorderRadius.circular(PocketPodRadii.cardLg);

    final decoration = selected
        ? BoxDecoration(
            gradient: colors.appleBlueGradient,
            borderRadius: radius,
            border: Border.all(
              color: PocketPodPalette.whiteGlass30,
              width: 1,
            ),
            boxShadow: PocketPodShadows.selectedAlbum,
          )
        : BoxDecoration(
            color: colors.cardSurface,
            borderRadius: radius,
            border: Border.all(color: colors.hairlineBorder, width: 1),
            boxShadow: colors.cardShadow,
          );

    final detailParts = <String>[
      if (album.year != null) '${album.year}',
      '${album.trackCount} ${album.trackCount == 1 ? 'Song' : 'Songs'}',
      if (album.formatLabel.trim().isNotEmpty)
        album.formatLabel.trim().toUpperCase(),
    ];

    return RepaintBoundary(
      child: AnimatedScale(
        scale: _pressed ? 0.98 : 1.0,
        duration: PocketPodMotion.chipPress,
        curve: PocketPodMotion.pressCurve,
        child: AnimatedContainer(
          duration: PocketPodMotion.rowSelection,
          curve: PocketPodMotion.pressCurve,
          decoration: decoration,
          child: Material(
            type: MaterialType.transparency,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              onHighlightChanged: (v) {
                if (_pressed != v) setState(() => _pressed = v);
              },
              borderRadius: radius,
              splashColor: selected
                  ? PocketPodPalette.whiteGlass20
                  : colors.accentText.withValues(alpha: 0.08),
              child: Padding(
                padding: const EdgeInsets.all(9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AlbumArtwork(
                      artworkPath: album.artworkPath,
                      artworkBytes: album.artworkBytes,
                      title: album.name,
                      artist: album.artist,
                      borderRadius: PocketPodRadii.lg,
                      selected: selected,
                      hiResBadge: _badgeForFormat(album.formatLabel),
                    ),
                    const SizedBox(height: PocketPodSpacing.space8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            album.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PocketPodTypography.bodyMedium(
                              color: selected
                                  ? PocketPodPalette.pureWhite
                                  : colors.textPrimary,
                              weight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            album.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PocketPodTypography.captionMeta(
                              color: selected
                                  ? PocketPodPalette.whiteSubtle
                                  : colors.textSecondary,
                              weight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            detailParts.join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PocketPodTypography.microLabel(
                              color: selected
                                  ? PocketPodPalette.whiteSubtle
                                  : colors.textMuted,
                              weight: FontWeight.w400,
                              tabular: true,
                            ),
                          ),
                        ],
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

  static String? _badgeForFormat(String formatLabel) {
    final upper = formatLabel.trim().toUpperCase();
    if (upper == 'FLAC' ||
        upper == 'ALAC' ||
        upper == 'WAV' ||
        upper == 'AIFF' ||
        upper == 'DSD') {
      return upper;
    }
    return null;
  }
}

class _AlbumsEmptyState extends StatelessWidget {
  const _AlbumsEmptyState({
    required this.demoEnabled,
    required this.onOpenSettings,
    required this.onEnableDemo,
  });

  final bool demoEnabled;
  final VoidCallback onOpenSettings;
  final VoidCallback onEnableDemo;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: PocketPodCard(
          borderRadius: PocketPodRadii.cardLg,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  gradient: colors.appleBlueGradient,
                  borderRadius: BorderRadius.circular(PocketPodRadii.card),
                  boxShadow: PocketPodShadows.appleBluePill,
                ),
                child: const Icon(
                  Icons.album_outlined,
                  size: 28,
                  color: PocketPodPalette.pureWhite,
                ),
              ),
              const SizedBox(height: PocketPodSpacing.space14),
              Text(
                'No Albums Yet',
                style: PocketPodTypography.cardTitleLarge(
                  color: colors.textPrimary,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: PocketPodSpacing.space6),
              Text(
                'Add a watched music folder in Settings or enable Demo Library to browse albums.',
                textAlign: TextAlign.center,
                style: PocketPodTypography.captionMeta(
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: PocketPodSpacing.space16),
              Wrap(
                spacing: PocketPodSpacing.space8,
                runSpacing: PocketPodSpacing.space8,
                alignment: WrapAlignment.center,
                children: [
                  PocketPodChip(
                    label: 'Watched Folders',
                    leadingIcon: Icons.folder_open_rounded,
                    primary: true,
                    height: 36,
                    horizontalPadding: 14,
                    onTap: onOpenSettings,
                  ),
                  if (!demoEnabled)
                    PocketPodChip(
                      label: 'Enable Demo Library',
                      leadingIcon: Icons.library_music_outlined,
                      height: 36,
                      horizontalPadding: 14,
                      onTap: onEnableDemo,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
