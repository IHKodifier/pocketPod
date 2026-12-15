import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/theme.dart';
import 'album_artwork.dart';
import 'artist_avatar.dart';
import 'duration_formatter.dart';
import 'pocket_pod_card.dart';
import 'quality_badge.dart';

/// Leading visual mode for [TrackListTile].
enum TrackLeadingStyle {
  none,
  trackNumber,
  artwork,
  artistAvatar,
}

/// Stitch-faithful song row supporting both standalone cards (Detail, Queue)
/// and grouped rows (Songs A–Z, Search Results) with active Apple Blue styling.
class TrackListTile extends StatelessWidget {
  const TrackListTile({
    super.key,
    required this.track,
    this.isPlaying = false,
    this.isSelected = false,
    this.standaloneCard = false,
    this.cardBorderRadius = PocketPodRadii.cardSm,
    this.leadingStyle = TrackLeadingStyle.none,
    this.displayIndex,
    this.customLeading,
    this.subtitle,
    this.showSubtitle = true,
    this.showQualityBadge = false,
    this.showDuration = true,
    this.trailing,
    this.onTap,
    this.onLongPress,
  });

  final Track track;

  /// True when this track is the active playing/loaded item.
  final bool isPlaying;

  /// Highlights the row in Apple Blue 2026 gradient (defaults to [isPlaying]).
  final bool isSelected;

  /// Wraps the row in a standalone [PocketPodCard] when true; otherwise renders
  /// a full-bleed row suitable for placing inside [PocketPodGroupedCard].
  final bool standaloneCard;
  final double cardBorderRadius;
  final TrackLeadingStyle leadingStyle;

  /// Optional 1-based track number displayed when [leadingStyle] is `trackNumber`.
  final int? displayIndex;
  final Widget? customLeading;
  final String? subtitle;
  final bool showSubtitle;
  final bool showQualityBadge;
  final bool showDuration;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final active = isSelected || isPlaying;

    final titleColor =
        active ? PocketPodPalette.pureWhite : colors.textPrimary;
    final subtitleColor =
        active ? PocketPodPalette.whiteSubtle : colors.textSecondary;
    final durationColor =
        active ? PocketPodPalette.whiteBright : colors.textSecondary;

    final resolvedSubtitle = subtitle ?? '${track.artist} · ${track.album}';
    final leadingWidget = _buildLeading(colors, active);

    final rowContent = Row(
      children: [
        if (leadingWidget != null) ...[
          leadingWidget,
          const SizedBox(width: PocketPodSpacing.space12),
        ] else if (active && !standaloneCard) ...[
          const Icon(
            Icons.equalizer_rounded,
            size: 17,
            color: PocketPodPalette.pureWhite,
          ),
          const SizedBox(width: 9),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: standaloneCard
                    ? PocketPodTypography.trackRowTitle(
                        color: titleColor,
                        weight: active ? FontWeight.w700 : FontWeight.w600,
                      )
                    : PocketPodTypography.bodyMedium(
                        color: titleColor,
                        weight: active ? FontWeight.w700 : FontWeight.w600,
                      ),
              ),
              if (showSubtitle && resolvedSubtitle.isNotEmpty) ...[
                const SizedBox(height: PocketPodSpacing.space2),
                Text(
                  resolvedSubtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.captionMeta(color: subtitleColor),
                ),
              ],
            ],
          ),
        ),
        if (showQualityBadge && (track.isHiRes || track.isLossless)) ...[
          const SizedBox(width: 8),
          QualityBadge.fromTrack(
            track,
            compact: true,
            style: active
                ? QualityBadgeStyle.onBlue
                : QualityBadgeStyle.neutral,
          ),
        ],
        if (showDuration) ...[
          const SizedBox(width: 8),
          Text(
            DurationFormatter.formatMs(track.durationMs),
            style: PocketPodTypography.captionMeta(
              color: durationColor,
              weight: active ? FontWeight.w600 : FontWeight.w500,
              tabular: true,
            ),
          ),
        ],
        if (trailing != null) ...[
          const SizedBox(width: 6),
          trailing!,
        ],
      ],
    );

    if (standaloneCard) {
      return PocketPodCard(
        selected: active,
        borderRadius: cardBorderRadius,
        padding: const EdgeInsets.symmetric(
          horizontal: PocketPodSpacing.space14,
          vertical: 11,
        ),
        onTap: onTap,
        onLongPress: onLongPress,
        child: rowContent,
      );
    }

    return AnimatedContainer(
      duration: PocketPodMotion.rowSelection,
      curve: PocketPodMotion.pressCurve,
      decoration: active
          ? BoxDecoration(gradient: colors.appleBlueGradient)
          : null,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          splashColor: active
              ? PocketPodPalette.whiteGlass20
              : colors.accentText.withValues(alpha: 0.08),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            child: rowContent,
          ),
        ),
      ),
    );
  }

  Widget? _buildLeading(PocketPodColors colors, bool active) {
    if (customLeading != null) return customLeading;

    switch (leadingStyle) {
      case TrackLeadingStyle.none:
        return null;
      case TrackLeadingStyle.trackNumber:
        final number = displayIndex ?? track.trackNumber;
        return SizedBox(
          width: 22,
          child: Center(
            child: active
                ? const Icon(
                    Icons.equalizer_rounded,
                    size: 18,
                    color: PocketPodPalette.pureWhite,
                  )
                : Text(
                    number != null ? number.toString().padLeft(2, '0') : '–',
                    style: PocketPodTypography.inputBody(
                      color: colors.textSecondary,
                      weight: FontWeight.w600,
                      tabular: true,
                    ),
                  ),
          ),
        );
      case TrackLeadingStyle.artwork:
        if (active) {
          return Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: PocketPodPalette.whiteGlass20,
              borderRadius: BorderRadius.circular(PocketPodRadii.md),
              border: Border.all(color: PocketPodPalette.whiteGlass30),
            ),
            child: const Icon(
              Icons.equalizer_rounded,
              size: 20,
              color: PocketPodPalette.pureWhite,
            ),
          );
        }
        return AlbumArtwork(
          artworkPath: track.artworkPath,
          artworkBytes: track.artworkBytes,
          title: track.album,
          artist: track.artist,
          size: 38,
          borderRadius: PocketPodRadii.md,
        );
      case TrackLeadingStyle.artistAvatar:
        return ArtistAvatar(
          artistName: track.artist,
          size: 40,
          borderRadius: PocketPodRadii.md,
          selected: active,
          imagePath: track.artworkPath,
          imageBytes: track.artworkBytes,
        );
    }
  }
}
