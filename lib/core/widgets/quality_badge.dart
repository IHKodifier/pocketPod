import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/theme.dart';

/// Visual variant for [QualityBadge] matching DESIGN_SYSTEM.md §6.9.
enum QualityBadgeStyle {
  /// Floating translucent dark pill over album artwork (`rgba(0,0,0,0.55)`).
  overlay,

  /// Translucent white pill on an active Apple Blue 2026 row.
  onBlue,

  /// Neutral chip badge on standard surface rows.
  neutral,

  /// Accent-tinted info pill (e.g. `42.6 GB`, `Internal`, `10s / 10s`).
  accent,
}

/// Crisp hi-res / audio format badge (e.g., `24-BIT · FLAC`, `24-BIT`, `FLAC`).
class QualityBadge extends StatelessWidget {
  const QualityBadge({
    super.key,
    required this.label,
    this.style = QualityBadgeStyle.neutral,
    this.uppercase = true,
  });

  /// Builds a concise badge directly from a [Track]'s audio metadata.
  factory QualityBadge.fromTrack(
    Track track, {
    Key? key,
    QualityBadgeStyle style = QualityBadgeStyle.neutral,
    bool compact = false,
  }) {
    final format = track.formatLabel.toUpperCase();
    final String label;
    if (compact) {
      if (track.bitDepth != null && track.bitDepth! >= 24) {
        label = '${track.bitDepth}-BIT';
      } else {
        label = format;
      }
    } else if (track.bitDepth != null) {
      label = '${track.bitDepth}-BIT · $format';
    } else {
      label = format;
    }

    return QualityBadge(
      key: key,
      label: label,
      style: style,
    );
  }

  final String label;
  final QualityBadgeStyle style;
  final bool uppercase;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final text = uppercase ? label.toUpperCase() : label;

    final Color bg;
    final Color fg;
    final double radius;
    final EdgeInsets padding;

    switch (style) {
      case QualityBadgeStyle.overlay:
        bg = PocketPodPalette.badgeOverlayDark;
        fg = PocketPodPalette.pureWhite;
        radius = PocketPodRadii.full;
        padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5);
      case QualityBadgeStyle.onBlue:
        bg = PocketPodPalette.whiteGlass20;
        fg = PocketPodPalette.pureWhite;
        radius = PocketPodRadii.xs;
        padding = const EdgeInsets.symmetric(horizontal: 5, vertical: 2);
      case QualityBadgeStyle.neutral:
        bg = colors.chipBg;
        fg = colors.chipText;
        radius = PocketPodRadii.xs;
        padding = const EdgeInsets.symmetric(horizontal: 5, vertical: 2);
      case QualityBadgeStyle.accent:
        bg = colors.badgeBg;
        fg = colors.badgeText;
        radius = PocketPodRadii.full;
        padding = const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5);
    }

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        style: PocketPodTypography.microTag(color: fg).copyWith(
          fontFeatures: PocketPodTypography.tabularFeatures,
        ),
      ),
    );
  }
}
