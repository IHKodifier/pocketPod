import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import 'track_action_sheet.dart';

/// Album detail drill-down screen matching `SCREENS_SPEC.md` Screen 12
/// in the exact Google Stitch `Artist Detail 2026` visual language.
class AlbumDetailScreen extends ConsumerWidget {
  const AlbumDetailScreen({
    super.key,
    required this.artistName,
    required this.albumName,
  });

  final String artistName;
  final String albumName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.pocketPodColors;
    final tracksAsync = ref.watch(albumTracksProvider((albumName, artistName)));
    final artistAlbumsAsync = ref.watch(artistAlbumsProvider(artistName));
    final playback = ref.watch(currentPlaybackStateProvider);

    final tracks = tracksAsync.valueOrNull ?? const <Track>[];
    final sortedTracks = _sortAlbumTracks(tracks);

    AlbumSummary? matchedSummary;
    for (final summary in artistAlbumsAsync.valueOrNull ?? const <AlbumSummary>[]) {
      if (summary.name.toLowerCase() == albumName.toLowerCase()) {
        matchedSummary = summary;
        break;
      }
    }

    final totalDurationMs = sortedTracks.fold<int>(
      0,
      (sum, t) => sum + t.durationMs,
    );
    final totalDuration = Duration(milliseconds: totalDurationMs);
    final artworkPath = matchedSummary?.artworkPath ??
        _firstNonEmptyPath(sortedTracks);
    final artworkBytes = matchedSummary?.artworkBytes ??
        _firstNonEmptyBytes(sortedTracks);
    final sampleTrack = sortedTracks.isNotEmpty ? sortedTracks.first : null;

    return PocketPodScaffold(
      topBar: PocketPodTopBar(
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/albums');
          }
        },
        backLabel: 'Albums',
        showThemeToggle: true,
        showNowPlaying: playback.hasTrack,
        onNowPlayingTap: () => context.push('/now-playing'),
        bottomChild: _AlbumHeroHeader(
          artistName: artistName,
          albumName: albumName,
          year: matchedSummary?.year,
          trackCount: sortedTracks.length,
          totalDuration: totalDuration,
          sampleTrack: sampleTrack,
          formatFallback: matchedSummary?.formatLabel,
          artworkPath: artworkPath,
          artworkBytes: artworkBytes,
          onArtistTap: () => context.push(
            '/artists/${Uri.encodeComponent(artistName)}',
          ),
          onPlayAll: sortedTracks.isEmpty
              ? null
              : () => ref.read(audioControllerProvider).setQueueAndPlay(
                    sortedTracks,
                    initialIndex: 0,
                    autoPlay: true,
                  ),
          onShuffle: sortedTracks.isEmpty
              ? null
              : () {
                  final shuffled = List<Track>.from(sortedTracks)..shuffle();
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
                    'Could not load tracks for $albumName.',
                    textAlign: TextAlign.center,
                    style: PocketPodTypography.bodyMedium(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: PocketPodSpacing.space12),
                  PocketPodChip(
                    label: 'Retry',
                    primary: true,
                    onTap: () => ref.invalidate(
                      albumTracksProvider((albumName, artistName)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        data: (_) {
          if (sortedTracks.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: PocketPodCard(
                  borderRadius: PocketPodRadii.cardLg,
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AlbumArtwork(
                        title: albumName,
                        artist: artistName,
                        size: 64,
                        borderRadius: PocketPodRadii.lg,
                      ),
                      const SizedBox(height: PocketPodSpacing.space12),
                      Text(
                        'No songs found in $albumName',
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
          final hasMultipleDiscs = sortedTracks.any(
            (t) => (t.discNumber ?? 1) > 1,
          );
          final listItems = _buildTrackListItems(
            sortedTracks,
            hasMultipleDiscs: hasMultipleDiscs,
          );
          final formatSummary = sampleTrack?.audioSpecsSummary ??
              matchedSummary?.formatLabel.toUpperCase() ??
              '';

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
            itemCount: listItems.length + 1,
            itemBuilder: (context, index) {
              if (index == listItems.length) {
                final footerParts = <String>[
                  '${sortedTracks.length} ${sortedTracks.length == 1 ? 'Song' : 'Songs'}',
                  DurationFormatter.formatSummary(totalDuration),
                  if (formatSummary.isNotEmpty) formatSummary,
                ];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    footerParts.join(' · '),
                    textAlign: TextAlign.center,
                    style: PocketPodTypography.microLabel(
                      color: colors.textSecondary,
                      weight: FontWeight.w500,
                      tabular: true,
                    ),
                  ),
                );
              }

              final entry = listItems[index];
              if (entry.discHeader != null) {
                return Padding(
                  padding: EdgeInsets.only(top: index == 0 ? 0 : 10, bottom: 6),
                  child: SectionLabel(
                    title: 'Disc ${entry.discHeader}',
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                );
              }

              final track = entry.track!;
              final flatIndex = entry.flatIndex!;
              final isPlayingTrack = currentTrackId == track.id;

              return Padding(
                padding: const EdgeInsets.only(bottom: PocketPodSpacing.space6),
                child: TrackListTile(
                  track: track,
                  standaloneCard: true,
                  isPlaying: isPlayingTrack,
                  leadingStyle: TrackLeadingStyle.trackNumber,
                  displayIndex: track.trackNumber ?? (flatIndex + 1),
                  showSubtitle: false,
                  showQualityBadge: track.isHiRes,
                  onTap: () => ref.read(audioControllerProvider).setQueueAndPlay(
                        sortedTracks,
                        initialIndex: flatIndex,
                        autoPlay: true,
                      ),
                  onLongPress: () => showTrackActionSheet(
                    context,
                    ref,
                    track,
                    showGoToArtist: true,
                    showGoToAlbum: false,
                  ),
                  trailing: TrackMoreButton(
                    onBlue: isPlayingTrack,
                    onTap: () => showTrackActionSheet(
                      context,
                      ref,
                      track,
                      showGoToArtist: true,
                      showGoToAlbum: false,
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  static List<Track> _sortAlbumTracks(List<Track> tracks) {
    final copy = List<Track>.from(tracks);
    copy.sort((a, b) {
      final discCmp = (a.discNumber ?? 1).compareTo(b.discNumber ?? 1);
      if (discCmp != 0) return discCmp;
      final numA = a.trackNumber ?? 9999;
      final numB = b.trackNumber ?? 9999;
      final numCmp = numA.compareTo(numB);
      if (numCmp != 0) return numCmp;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return copy;
  }

  static List<_AlbumListEntry> _buildTrackListItems(
    List<Track> tracks, {
    required bool hasMultipleDiscs,
  }) {
    final entries = <_AlbumListEntry>[];
    int? currentDisc;
    for (var i = 0; i < tracks.length; i++) {
      final track = tracks[i];
      if (hasMultipleDiscs) {
        final disc = track.discNumber ?? 1;
        if (disc != currentDisc) {
          currentDisc = disc;
          entries.add(_AlbumListEntry.disc(disc));
        }
      }
      entries.add(_AlbumListEntry.track(track, i));
    }
    return entries;
  }

  static String? _firstNonEmptyPath(List<Track> tracks) {
    for (final t in tracks) {
      if (t.artworkPath != null && t.artworkPath!.trim().isNotEmpty) {
        return t.artworkPath;
      }
    }
    return null;
  }

  static Uint8List? _firstNonEmptyBytes(List<Track> tracks) {
    for (final t in tracks) {
      if (t.artworkBytes != null && t.artworkBytes!.isNotEmpty) {
        return t.artworkBytes;
      }
    }
    return null;
  }
}

class _AlbumListEntry {
  const _AlbumListEntry.disc(this.discHeader)
      : track = null,
        flatIndex = null;

  const _AlbumListEntry.track(this.track, this.flatIndex) : discHeader = null;

  final int? discHeader;
  final Track? track;
  final int? flatIndex;
}

class _AlbumHeroHeader extends StatelessWidget {
  const _AlbumHeroHeader({
    required this.artistName,
    required this.albumName,
    required this.year,
    required this.trackCount,
    required this.totalDuration,
    required this.sampleTrack,
    required this.formatFallback,
    required this.artworkPath,
    required this.artworkBytes,
    required this.onArtistTap,
    required this.onPlayAll,
    required this.onShuffle,
  });

  final String artistName;
  final String albumName;
  final int? year;
  final int trackCount;
  final Duration totalDuration;
  final Track? sampleTrack;
  final String? formatFallback;
  final String? artworkPath;
  final Uint8List? artworkBytes;
  final VoidCallback onArtistTap;
  final VoidCallback? onPlayAll;
  final VoidCallback? onShuffle;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final metaParts = <String>[
      if (year != null) '$year',
      '$trackCount ${trackCount == 1 ? 'Song' : 'Songs'}',
      if (totalDuration.inSeconds > 0)
        DurationFormatter.formatSummary(totalDuration),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 2, 6, 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(PocketPodRadii.card),
              boxShadow: colors.cardShadow,
            ),
            child: AlbumArtwork(
              artworkPath: artworkPath,
              artworkBytes: artworkBytes,
              title: albumName,
              artist: artistName,
              size: 88,
              borderRadius: PocketPodRadii.card,
            ),
          ),
          const SizedBox(width: PocketPodSpacing.space14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: onArtistTap,
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          artistName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PocketPodTypography.captionMeta(
                            color: PocketPodPalette.brandBlueStart,
                            weight: FontWeight.w600,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 14,
                        color: PocketPodPalette.brandBlueStart,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  albumName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.detailTitle(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: PocketPodSpacing.space4),
                Wrap(
                  spacing: PocketPodSpacing.space6,
                  runSpacing: PocketPodSpacing.space4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (metaParts.isNotEmpty)
                      Text(
                        metaParts.join(' · '),
                        style: PocketPodTypography.captionMeta(
                          color: colors.textSecondary,
                          tabular: true,
                        ),
                      ),
                    if (sampleTrack != null)
                      QualityBadge.fromTrack(
                        sampleTrack!,
                        style: QualityBadgeStyle.accent,
                      )
                    else if (formatFallback != null &&
                        formatFallback!.trim().isNotEmpty)
                      QualityBadge(
                        label: formatFallback!,
                        style: QualityBadgeStyle.accent,
                      ),
                  ],
                ),
                const SizedBox(height: PocketPodSpacing.space8),
                Wrap(
                  spacing: PocketPodSpacing.space8,
                  runSpacing: PocketPodSpacing.space6,
                  children: [
                    PocketPodChip(
                      label: 'Play',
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
