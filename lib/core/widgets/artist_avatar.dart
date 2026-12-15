import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/artist_summary.dart';
import '../theme/theme.dart';

/// Displays a Stitch artist initial tile (rounded square or circle) using the
/// 6 deterministic metallic-blue / charcoal swatches, or optional artwork.
class ArtistAvatar extends StatelessWidget {
  const ArtistAvatar({
    super.key,
    required this.artistName,
    this.initials,
    this.size = 44,
    this.borderRadius = PocketPodRadii.lg,
    this.circular = false,
    this.selected = false,
    this.imagePath,
    this.imageBytes,
    this.gradientOverride,
  });

  final String artistName;
  final String? initials;
  final double size;
  final double borderRadius;
  final bool circular;

  /// Switches to translucent white glass styling inside a selected Apple Blue card.
  final bool selected;
  final String? imagePath;
  final Uint8List? imageBytes;
  final LinearGradient? gradientOverride;

  @override
  Widget build(BuildContext context) {
    final resolvedInitials = (initials != null && initials!.trim().isNotEmpty)
        ? initials!.trim().toUpperCase()
        : ArtistSummary.computeInitials(artistName);

    final effectiveRadius =
        circular ? BorderRadius.circular(PocketPodRadii.full) : BorderRadius.circular(borderRadius);

    final hasBytes = imageBytes != null && imageBytes!.isNotEmpty;
    final trimmedPath = imagePath?.trim();
    final hasAsset = trimmedPath != null && trimmedPath.startsWith('assets/');
    final hasFile = trimmedPath != null &&
        trimmedPath.isNotEmpty &&
        !hasAsset &&
        File(trimmedPath).existsSync();

    final fontSize = (size * 0.34).clamp(11.0, 26.0);

    Widget buildFallback() {
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: selected
              ? null
              : (gradientOverride ?? PocketPodSwatches.forKey(artistName)),
          color: selected ? PocketPodPalette.whiteGlass20 : null,
          borderRadius: effectiveRadius,
          border: selected
              ? Border.all(color: PocketPodPalette.whiteGlass30, width: 1)
              : null,
        ),
        child: Center(
          child: Text(
            resolvedInitials,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontFamily: PocketPodTypography.fontFamily,
              fontFamilyFallback: PocketPodTypography.fontFamilyFallback,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
              color: PocketPodPalette.pureWhite,
            ),
          ),
        ),
      );
    }

    Widget content;
    if (selected) {
      content = buildFallback();
    } else if (hasBytes) {
      content = ClipRRect(
        borderRadius: effectiveRadius,
        child: Image.memory(
          imageBytes!,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => buildFallback(),
        ),
      );
    } else if (hasAsset) {
      content = ClipRRect(
        borderRadius: effectiveRadius,
        child: Image.asset(
          trimmedPath,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => buildFallback(),
        ),
      );
    } else if (hasFile) {
      content = ClipRRect(
        borderRadius: effectiveRadius,
        child: Image.file(
          File(trimmedPath),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => buildFallback(),
        ),
      );
    } else {
      content = buildFallback();
    }

    return SizedBox(
      width: size,
      height: size,
      child: content,
    );
  }
}
