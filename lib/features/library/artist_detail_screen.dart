import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import 'track_action_sheet.dart';

/// Artist detail drill-down screen matching Stitch `Artist Detail 2026`.
class ArtistDetailScreen extends ConsumerWidget {
  const ArtistDetailScreen({
    super.key,
    required this.artistName,
  });

  final String artistName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.pocketPodColors;
    final albumsAsync = ref.watch(artistAlbumsProvider(artistName));
    final tracksAsync = ref.watch(artistTracksProvider(artistName));
    final playback = ref.watch(currentPlaybackStateProvider);

    final albums = albumsAsync.valueOrNull ?? const <AlbumSummary>[];
    final tracks = tracksAsync.valueOrNull ?? const <Track>[];
    final hasHiRes = tracks.any((t) => t.isHiRes);
    final sampleArtPath = _resolveSampleArtPath(albums, tracks);
    final sampleArtBytes = _resolveSampleArtBytes(albums, tracks);

    return PocketPodScaffold(
      topBar: PocketPodTopBar(
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/artists');
          }
        },
        backLabel: 'Artists',
        showThemeToggle: true,
        showNowPlaying: playback.hasTrack,
        onNowPlayingTap: () => context.push('/now-playing'),
        bottomChild: _ArtistHeroHeader(
          artistName: artistName,
          albumCount: albums.length,
          trackCount: tracks.length,
          isHiRes: hasHiRes,
          primaryFormat: _primaryFormat(tracks),
          sampleArtworkPath: sampleArtPath,
          sampleArtworkBytes: sampleArtBytes,
          onPlayAll: tracks.isEmpty
              ? null
              : () => ref.read(audioControllerProvider).setQueueAndPlay(
                    tracks,
                    initialIndex: 0,
                    autoPlay: true,
                  ),
          onShuffle: tracks.isEmpty
              ? null
              : () {
                  final shuffled = List<Track>.from(tracks)..shuffle();
                  ref.read(audioControllerProvider).setQueueAndPlay(
                        shuffled,
                        initialIndex: 0,
                        autoPlay: true,
                      );
                },
        ),
      ),
      body: tracksAsync.when(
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
                    'Could not load tracks for $artistName.',
                    textAlign: TextAlign.center,
                    style: PocketPodTypography.bodyMedium(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: PocketPodSpacing.space12),
                  PocketPodChip(
                    label: 'Retry',
                    primary: true,
                    onTap: () {
                      ref.invalidate(artistAlbumsProvider(artistName));
                      ref.invalidate(artistTracksProvider(artistName));
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        data: (artistTracks) {
          if (artistTracks.isEmpty && albums.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: PocketPodCard(
                  borderRadius: PocketPodRadii.cardLg,
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ArtistAvatar(
                        artistName: artistName,
                        size: 56,
                        borderRadius: PocketPodRadii.card,
                      ),
                      const SizedBox(height: PocketPodSpacing.space12),
                      Text(
                        'No songs found for $artistName',
                        textAlign: TextAlign.center,
                        style: PocketPodTypography.cardTitleLarge(
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final currentTrackId = playback.currentTrack?.id;
          final showAlbumSubtitle = albums.length > 1;

          return CustomScrollView(
            slivers: [
              if (albums.isNotEmpty) ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                  sliver: SliverToBoxAdapter(
                    child: SectionLabel(
                      title: 'Albums',
                      trailingText:
                          '${albums.length} ${albums.length == 1 ? 'Album' : 'Albums'}',
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 168,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      itemCount: albums.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(width: PocketPodSpacing.space10),
                      itemBuilder: (context, index) {
                        final album = albums[index];
                        final isCurrentAlbum = playback.currentTrack != null &&
                            playback.currentTrack!.album.toLowerCase() ==
                                album.name.toLowerCase();
                        return _HorizontalAlbumCard(
                          album: album,
                          selected: isCurrentAlbum,
                          onTap: () => context.push(
                            '/albums/${Uri.encodeComponent(album.artist)}/${Uri.encodeComponent(album.name)}',
                          ),
                          onLongPress: () =>
                              showAlbumActionSheet(context, ref, album),
                        );
                      },
                    ),
                  ),
                ),
              ],
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  14,
                  albums.isNotEmpty ? 14 : 12,
                  14,
                  0,
                ),
                sliver: SliverToBoxAdapter(
                  child: SectionLabel(
                    title: 'Songs',
                    trailingText:
                        '${artistTracks.length} ${artistTracks.length == 1 ? 'Song' : 'Songs'}',
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                sliver: SliverList.separated(
                  itemCount: artistTracks.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: PocketPodSpacing.space6),
                  itemBuilder: (context, index) {
                    final track = artistTracks[index];
                    final isPlayingTrack = currentTrackId == track.id;

                    return TrackListTile(
                      track: track,
                      standaloneCard: true,
                      isPlaying: isPlayingTrack,
                      leadingStyle: TrackLeadingStyle.trackNumber,
                      displayIndex: index + 1,
                      subtitle: showAlbumSubtitle ? track.album : '',
                      showSubtitle: showAlbumSubtitle,
                      showQualityBadge: track.isHiRes,
                      onTap: () =>
                          ref.read(audioControllerProvider).setQueueAndPlay(
                                artistTracks,
                                initialIndex: index,
                                autoPlay: true,
                              ),
                      onLongPress: () => showTrackActionSheet(
                        context,
                        ref,
                        track,
                        showGoToArtist: false,
                        showGoToAlbum: true,
                      ),
                      trailing: TrackMoreButton(
                        onBlue: isPlayingTrack,
                        onTap: () => showTrackActionSheet(
                          context,
                          ref,
                          track,
                          showGoToArtist: false,
                          showGoToAlbum: true,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static String? _resolveSampleArtPath(
    List<AlbumSummary> albums,
    List<Track> tracks,
  ) {
    for (final album in albums) {
      if (album.artworkPath != null && album.artworkPath!.trim().isNotEmpty) {
        return album.artworkPath;
      }
    }
    for (final track in tracks) {
      if (track.artworkPath != null && track.artworkPath!.trim().isNotEmpty) {
        return track.artworkPath;
      }
    }
    return null;
  }

  static Uint8List? _resolveSampleArtBytes(
    List<AlbumSummary> albums,
    List<Track> tracks,
  ) {
    for (final album in albums) {
      if (album.artworkBytes != null && album.artworkBytes!.isNotEmpty) {
        return album.artworkBytes;
      }
    }
    for (final track in tracks) {
      if (track.artworkBytes != null && track.artworkBytes!.isNotEmpty) {
        return track.artworkBytes;
      }
    }
    return null;
  }

  static String? _primaryFormat(List<Track> tracks) {
    if (tracks.isEmpty) return null;
    final first = tracks.first.formatLabel.trim().toUpperCase();
    return first.isEmpty ? null : first;
  }
}

class _ArtistHeroHeader extends StatelessWidget {
  const _ArtistHeroHeader({
    required this.artistName,
    required this.albumCount,
    required this.trackCount,
    required this.isHiRes,
    required this.primaryFormat,
    required this.sampleArtworkPath,
    required this.sampleArtworkBytes,
    required this.onPlayAll,
    required this.onShuffle,
  });

  final String artistName;
  final int albumCount;
  final int trackCount;
  final bool isHiRes;
  final String? primaryFormat;
  final String? sampleArtworkPath;
  final Uint8List? sampleArtworkBytes;
  final VoidCallback? onPlayAll;
  final VoidCallback? onShuffle;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;

    final metaParts = <String>[
      '$albumCount ${albumCount == 1 ? 'Album' : 'Albums'}',
      '$trackCount ${trackCount == 1 ? 'Song' : 'Songs'}',
      if (isHiRes) '24-bit',
      ?primaryFormat,
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 2, 6, 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(PocketPodRadii.card),
              border: Border.all(color: colors.hairlineBorder, width: 1),
              boxShadow: colors.cardShadow,
            ),
            child: ArtistAvatar(
              artistName: artistName,
              size: 88,
              borderRadius: PocketPodRadii.card,
              imagePath: sampleArtworkPath,
              imageBytes: sampleArtworkBytes,
            ),
          ),
          const SizedBox(width: PocketPodSpacing.space14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Artist',
                  style: PocketPodTypography.captionMeta(
                    color: PocketPodPalette.brandBlueStart,
                    weight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  artistName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.detailTitle(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: PocketPodSpacing.space2),
                Text(
                  metaParts.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.captionMeta(
                    color: colors.textSecondary,
                    tabular: true,
                  ),
                ),
                const SizedBox(height: PocketPodSpacing.space8),
                Wrap(
                  spacing: PocketPodSpacing.space8,
                  runSpacing: PocketPodSpacing.space6,
                  children: [
                    PocketPodChip(
                      label: 'Play All',
                      leadingIcon: Icons.play_arrow_rounded,
                      primary: true,
                      height: 30,
                      horizontalPadding: 12,
                      iconSize: 15,
                      fontSize: 12,
                      onTap: onPlayAll,
                    ),
                    PocketPodChip(
                      label: 'Shuffle',
                      leadingIcon: Icons.shuffle_rounded,
                      height: 30,
                      horizontalPadding: 11,
                      iconSize: 15,
                      fontSize: 12,
                      onTap: onShuffle,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HorizontalAlbumCard extends StatelessWidget {
  const _HorizontalAlbumCard({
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
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final subParts = <String>[
      if (album.year != null) '${album.year}',
      '${album.trackCount} ${album.trackCount == 1 ? 'Song' : 'Songs'}',
    ];

    return SizedBox(
      width: 122,
      child: PocketPodCard(
        selected: selected,
        borderRadius: PocketPodRadii.card,
        padding: const EdgeInsets.all(8),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            AlbumArtwork(
              artworkPath: album.artworkPath,
              artworkBytes: album.artworkBytes,
              title: album.name,
              artist: album.artist,
              size: 104,
              borderRadius: PocketPodRadii.md,
              selected: selected,
              hiResBadge: _albumFormatBadge(album),
            ),
            const SizedBox(height: PocketPodSpacing.space6),
            Text(
              album.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PocketPodTypography.inputBody(
                color: selected
                    ? PocketPodPalette.pureWhite
                    : colors.textPrimary,
                weight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              subParts.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PocketPodTypography.microLabel(
                color: selected
                    ? PocketPodPalette.whiteSubtle
                    : colors.textSecondary,
                weight: FontWeight.w400,
                tabular: true,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String? _albumFormatBadge(AlbumSummary album) {
    final fmt = album.formatLabel.trim().toUpperCase();
    if (fmt == 'FLAC' || fmt == 'ALAC' || fmt == 'WAV' || fmt == 'AIFF') {
      return fmt;
    }
    return null;
  }
}
