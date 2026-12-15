import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'quality_badge.dart';

/// Displays local file artwork, embedded memory bytes, asset image, or a
/// deterministic high-craft PocketPod gradient cover with crisp typography
/// and an optional Now Playing mirror reflection.
class AlbumArtwork extends StatelessWidget {
  const AlbumArtwork({
    super.key,
    this.artworkPath,
    this.artworkBytes,
    this.title,
    this.artist,
    this.size,
    this.borderRadius = PocketPodRadii.lg,
    this.showReflection = false,
    this.reflectionHeight = 28,
    this.hiResBadge,
    this.fallbackIcon,
    this.selected = false,
    this.showShadow = false,
    this.gradientOverride,
  });

  final String? artworkPath;
  final Uint8List? artworkBytes;
  final String? title;
  final String? artist;

  /// Fixed width & height; when null, sizes to parent constraints (e.g. `AspectRatio(1)`).
  final double? size;
  final double borderRadius;

  /// Adds the subtle vertically-flipped bottom mirror reflection used on Now Playing.
  final bool showReflection;
  final double reflectionHeight;

  /// Optional floating hi-res overlay badge (e.g. `24-BIT` or `FLAC`).
  final String? hiResBadge;
  final IconData? fallbackIcon;

  /// Renders a translucent white glass frame when placed inside an Apple Blue card.
  final bool selected;
  final bool showShadow;
  final LinearGradient? gradientOverride;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final artTile = _buildArtworkBox(context, colors);

    if (!showReflection) {
      return artTile;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        artTile,
        Transform.translate(
          offset: const Offset(0, -4),
          child: SizedBox(
            width: size,
            height: reflectionHeight,
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(borderRadius),
              ),
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.0, 0.55, 1.0],
                  colors: [
                    Color(0xA6000000),
                    Color(0x00000000),
                    Color(0x00000000),
                  ],
                ).createShader(bounds),
                child: Opacity(
                  opacity: 0.24,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final dim = size ??
                          (constraints.maxWidth.isFinite
                              ? constraints.maxWidth
                              : 264.0);
                      return ClipRect(
                        child: OverflowBox(
                          minWidth: dim,
                          maxWidth: dim,
                          minHeight: dim,
                          maxHeight: dim,
                          alignment: Alignment.topCenter,
                          child: Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.diagonal3Values(1.0, -1.0, 1.0),
                            child: SizedBox.square(
                              dimension: dim,
                              child: _buildRawArtworkContent(colors),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildArtworkBox(BuildContext context, PocketPodColors colors) {
    final radius = BorderRadius.circular(borderRadius);
    final borderColor = selected
        ? PocketPodPalette.whiteGlass30
        : (colors.isDark
            ? const Color(0x1AFFFFFF)
            : const Color(0x140F172A));

    Widget box = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: borderColor, width: 1),
        boxShadow: showShadow ? colors.heroArtworkShadow : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          (borderRadius - 1).clamp(0.0, borderRadius),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildRawArtworkContent(colors),
            if (hiResBadge != null && hiResBadge!.trim().isNotEmpty)
              Positioned(
                top: 6,
                right: 6,
                child: QualityBadge(
                  label: hiResBadge!,
                  style: QualityBadgeStyle.overlay,
                ),
              ),
          ],
        ),
      ),
    );

    if (size == null) {
      box = AspectRatio(aspectRatio: 1, child: box);
    }
    return box;
  }

  Widget _buildRawArtworkContent(PocketPodColors colors) {
    if (artworkBytes != null && artworkBytes!.isNotEmpty) {
      return Image.memory(
        artworkBytes!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _buildFallbackCover(colors),
      );
    }

    final path = artworkPath?.trim();
    if (path != null && path.isNotEmpty) {
      if (path.startsWith('assets/')) {
        return Image.asset(
          path,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildFallbackCover(colors),
        );
      }
      final file = File(path);
      if (file.existsSync()) {
        return Image.file(
          file,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => _buildFallbackCover(colors),
        );
      }
    }

    return _buildFallbackCover(colors);
  }

  Widget _buildFallbackCover(PocketPodColors colors) {
    final seed = '${artist ?? ''}|${title ?? ''}';
    final gradient = gradientOverride ??
        (selected
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  PocketPodPalette.whiteGlass20,
                  PocketPodPalette.whiteGlass20,
                ],
              )
            : (seed == '|'
                ? PocketPodSwatches.discoveryMidnight
                : PocketPodSwatches.forKey(seed)));

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveSize =
            size ?? (constraints.biggest.shortestSide.isFinite
                ? constraints.biggest.shortestSide
                : 88.0);
        final isCompact = effectiveSize < 64;
        final isHero = effectiveSize >= 140;

        return DecoratedBox(
          decoration: BoxDecoration(gradient: gradient),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Subtle top-left metallic chrome highlight
              if (!selected)
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(-0.55, -0.55),
                      radius: 0.95,
                      colors: [
                        PocketPodPalette.brandBlueSoft.withValues(alpha: 0.24),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              // Concentric vinyl/iPod click-wheel subtle ring on medium/large covers
              if (!isCompact)
                Center(
                  child: Container(
                    width: effectiveSize * 0.56,
                    height: effectiveSize * 0.56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: PocketPodPalette.pureWhite.withValues(alpha: 0.12),
                        width: isHero ? 1.5 : 1,
                      ),
                    ),
                  ),
                ),
              // Center icon or crisp album typography
              if (isCompact || (title == null && artist == null))
                Center(
                  child: Icon(
                    fallbackIcon ?? Icons.music_note_rounded,
                    size: (effectiveSize * 0.46).clamp(16.0, 42.0),
                    color: PocketPodPalette.pureWhite,
                  ),
                )
              else
                Padding(
                  padding: EdgeInsets.all(isHero ? 20 : 10),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        fallbackIcon ?? Icons.album_rounded,
                        size: isHero ? 28 : 18,
                        color: PocketPodPalette.whiteSubtle,
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (artist != null && artist!.trim().isNotEmpty)
                            Text(
                              artist!.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PocketPodTypography.microTag(
                                color: PocketPodPalette.whiteSubtle,
                              ).copyWith(
                                fontSize: isHero ? 11 : 8.5,
                                letterSpacing: 0.8,
                              ),
                            ),
                          if (title != null && title!.trim().isNotEmpty) ...[
                            SizedBox(height: isHero ? 4 : 2),
                            Text(
                              title!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: PocketPodTypography.fontFamily,
                                fontFamilyFallback:
                                    PocketPodTypography.fontFamilyFallback,
                                fontSize: isHero ? 22 : 12,
                                fontWeight: FontWeight.w700,
                                height: 1.12,
                                letterSpacing: isHero ? -0.4 : -0.1,
                                color: PocketPodPalette.pureWhite,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
