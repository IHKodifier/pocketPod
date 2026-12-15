import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import 'track_action_sheet.dart';

/// Root Artists library tab matching Google Stitch `iPod Music 2026`
/// (Daylight & Smoked Charcoal themes).
class ArtistsScreen extends ConsumerWidget {
  const ArtistsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.pocketPodColors;
    final artistsAsync = ref.watch(artistsProvider);
    final songsAsync = ref.watch(songsProvider);
    final activeArtist = ref.watch(
      playbackStateProvider.select((asyncState) {
        final track = asyncState.valueOrNull?.currentTrack;
        if (track == null) return null;
        return (
          artist: track.artist.trim().toLowerCase(),
          albumArtist: track.albumArtist?.trim().toLowerCase(),
        );
      }),
    );
    final demoEnabled = ref.watch(
      settingsControllerProvider.select((s) => s.demoLibraryEnabled),
    );

    final artists = artistsAsync.valueOrNull;
    final songs = songsAsync.valueOrNull;
    final summaryText = _buildSummaryText(artists, songs);

    return PocketPodScaffold(
      topBar: PocketPodTopBar(
        title: 'Artists',
        trailingTitleText: summaryText,
        onSettingsTap: () => context.push('/settings'),
        onSearchTap: () => context.push('/search'),
        showThemeToggle: true,
        showNowPlaying: activeArtist != null,
        onNowPlayingTap: () => context.push('/now-playing'),
        bottomChild: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: SearchInputPill(
            hintText: 'Search artists, albums, songs...',
            readOnly: true,
            onTap: () => context.push('/search'),
          ),
        ),
      ),
      body: artistsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _LibraryErrorState(
          message: 'Unable to load artists.',
          onRetry: () => ref.invalidate(artistsProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return _ArtistsEmptyState(
              demoEnabled: demoEnabled,
              onOpenSettings: () => context.push('/settings'),
              onEnableDemo: () => ref
                  .read(settingsControllerProvider.notifier)
                  .setDemoLibraryEnabled(true),
            );
          }

          return ListView.separated(
            scrollCacheExtent: const ScrollCacheExtent.pixels(400),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
            itemCount: items.length,
            separatorBuilder: (_, _) =>
                const SizedBox(height: PocketPodSpacing.space8),
            itemBuilder: (context, index) {
              final artist = items[index];
              final isSelected = _isArtistPlaying(activeArtist, artist.name);

              return _ArtistRowCard(
                artist: artist,
                selected: isSelected,
                colors: colors,
                onTap: () => context.push(
                  '/artists/${Uri.encodeComponent(artist.name)}',
                ),
                onLongPress: () => showArtistActionSheet(context, ref, artist),
              );
            },
          );
        },
      ),
    );
  }

  static bool _isArtistPlaying(
    ({String artist, String? albumArtist})? active,
    String artistName,
  ) {
    if (active == null) return false;
    final target = artistName.trim().toLowerCase();
    return active.artist == target || active.albumArtist == target;
  }

  static String? _buildSummaryText(
    List<ArtistSummary>? artists,
    List<Track>? songs,
  ) {
    if (artists == null) return null;
    final count = artists.length;
    final countLabel = '$count ${count == 1 ? 'Artist' : 'Artists'}';
    if (count == 0) return countLabel;

    final primaryFormat = _dominantFormat(songs);
    if (primaryFormat != null) {
      return '$countLabel · $primaryFormat';
    }
    if (artists.any((a) => a.isHiRes)) {
      return '$countLabel · 24-bit';
    }
    return countLabel;
  }

  static String? _dominantFormat(List<Track>? songs) {
    if (songs == null || songs.isEmpty) return null;
    final counts = <String, int>{};
    for (final track in songs) {
      final fmt = track.formatLabel.trim().toUpperCase();
      if (fmt.isEmpty) continue;
      counts[fmt] = (counts[fmt] ?? 0) + 1;
    }
    if (counts.isEmpty) return null;
    String best = counts.keys.first;
    var bestCount = 0;
    counts.forEach((format, count) {
      if (count > bestCount) {
        best = format;
        bestCount = count;
      }
    });
    return best;
  }
}

class _ArtistRowCard extends StatelessWidget {
  const _ArtistRowCard({
    required this.artist,
    required this.selected,
    required this.colors,
    required this.onTap,
    required this.onLongPress,
  });

  final ArtistSummary artist;
  final bool selected;
  final PocketPodColors colors;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final albumText =
        '${artist.albumCount} ${artist.albumCount == 1 ? 'Album' : 'Albums'}';
    final songText =
        '${artist.trackCount} ${artist.trackCount == 1 ? 'Song' : 'Songs'}';
    final subtitle = artist.isHiRes
        ? '$albumText · $songText · 24-bit'
        : '$albumText · $songText';

    return PocketPodCard(
      selected: selected,
      borderRadius: PocketPodRadii.card,
      padding: const EdgeInsets.symmetric(
        horizontal: PocketPodSpacing.space14,
        vertical: 11,
      ),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Row(
        children: [
          ArtistAvatar(
            artistName: artist.name,
            initials: artist.initials,
            size: 44,
            borderRadius: PocketPodRadii.lg,
            selected: selected,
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
                    color: selected
                        ? PocketPodPalette.pureWhite
                        : colors.textPrimary,
                    weight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
                const SizedBox(height: PocketPodSpacing.space2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.captionMeta(
                    color: selected
                        ? PocketPodPalette.whiteSubtle
                        : colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: PocketPodSpacing.space8),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: selected
                ? PocketPodPalette.whiteBright
                : colors.textSecondary,
          ),
        ],
      ),
    );
  }
}

class _ArtistsEmptyState extends StatelessWidget {
  const _ArtistsEmptyState({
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
                  Icons.person_outline_rounded,
                  size: 28,
                  color: PocketPodPalette.pureWhite,
                ),
              ),
              const SizedBox(height: PocketPodSpacing.space14),
              Text(
                'No Artists Yet',
                style: PocketPodTypography.cardTitleLarge(
                  color: colors.textPrimary,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: PocketPodSpacing.space6),
              Text(
                'Add a local music folder in Settings or turn on the built-in Demo Library to start listening.',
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

class _LibraryErrorState extends StatelessWidget {
  const _LibraryErrorState({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    return Center(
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
              const SizedBox(height: PocketPodSpacing.space10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: PocketPodTypography.bodyMedium(
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: PocketPodSpacing.space12),
              PocketPodChip(
                label: 'Try Again',
                leadingIcon: Icons.refresh_rounded,
                primary: true,
                onTap: onRetry,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
