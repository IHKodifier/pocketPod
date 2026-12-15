import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Standalone Stitch surface card (`row-card` / `surface-card`) supporting
/// both default translucent-bordered state and selected Apple Blue 2026 state.
class PocketPodCard extends StatelessWidget {
  const PocketPodCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(
      horizontal: PocketPodSpacing.space14,
      vertical: 11,
    ),
    this.margin,
    this.borderRadius = PocketPodRadii.card,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.backgroundColor,
    this.showShadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? backgroundColor;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final radius = BorderRadius.circular(borderRadius);

    final decoration = selected
        ? BoxDecoration(
            gradient: colors.appleBlueGradient,
            borderRadius: radius,
            border: Border.all(
              color: PocketPodPalette.whiteGlass24,
              width: 1,
            ),
            boxShadow: showShadow ? PocketPodShadows.selectedRow : null,
          )
        : BoxDecoration(
            color: backgroundColor ?? colors.cardSurface,
            borderRadius: radius,
            border: Border.all(
              color: colors.hairlineBorder,
              width: 1,
            ),
            boxShadow: showShadow ? colors.cardShadow : null,
          );

    Widget content = AnimatedContainer(
      duration: PocketPodMotion.rowSelection,
      curve: PocketPodMotion.pressCurve,
      decoration: decoration,
      child: Material(
        type: MaterialType.transparency,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: radius,
          splashColor: selected
              ? PocketPodPalette.whiteGlass20
              : colors.accentText.withValues(alpha: 0.08),
          highlightColor: selected
              ? PocketPodPalette.whiteGlass20
              : colors.elevatedSurface.withValues(alpha: 0.55),
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );

    if (margin != null) {
      content = Padding(padding: margin!, child: content);
    }
    return content;
  }
}

/// iOS/Stitch-inspired grouped surface card that inserts crisp 1px hairline
/// dividers between its child rows (used in Settings, Songs A–Z, Search).
class PocketPodGroupedCard extends StatelessWidget {
  const PocketPodGroupedCard({
    super.key,
    required this.children,
    this.borderRadius = PocketPodRadii.card,
    this.dividerIndent = 0,
    this.margin,
    this.showShadow = true,
  });

  final List<Widget> children;
  final double borderRadius;
  final double dividerIndent;
  final EdgeInsetsGeometry? margin;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final radius = BorderRadius.circular(borderRadius);

    final interleaved = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      interleaved.add(children[i]);
      if (i < children.length - 1) {
        interleaved.add(
          Divider(
            height: 1,
            thickness: 1,
            indent: dividerIndent,
            color: colors.rowDivider,
          ),
        );
      }
    }

    Widget card = AnimatedContainer(
      duration: PocketPodMotion.themeCrossfade,
      curve: PocketPodMotion.standardCurve,
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: radius,
        border: Border.all(color: colors.hairlineBorder, width: 1),
        boxShadow: showShadow ? colors.cardShadow : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: interleaved,
        ),
      ),
    );

    if (margin != null) {
      card = Padding(padding: margin!, child: card);
    }
    return card;
  }
}
