import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Tactile Stitch pill or circular chip (`m3-chip` & `apple-blue-2026`).
class PocketPodChip extends StatefulWidget {
  const PocketPodChip({
    super.key,
    this.label,
    this.leadingIcon,
    this.trailingIcon,
    this.leadingWidget,
    this.onTap,
    this.primary = false,
    this.immersive = false,
    this.height = 32,
    this.horizontalPadding = 11,
    this.iconSize = 16,
    this.fontSize = 12,
    this.circular = false,
    this.tooltip,
  });

  /// Circular icon-only Stitch `m3-chip` (e.g. 36x36 Settings, Search, Mini-Player).
  const PocketPodChip.icon({
    super.key,
    required IconData icon,
    this.onTap,
    this.primary = false,
    this.immersive = false,
    double size = 36,
    this.iconSize = 19,
    this.tooltip,
  })  : label = null,
        leadingIcon = icon,
        trailingIcon = null,
        leadingWidget = null,
        height = size,
        horizontalPadding = 0,
        fontSize = 12,
        circular = true;

  final String? label;
  final IconData? leadingIcon;
  final IconData? trailingIcon;
  final Widget? leadingWidget;
  final VoidCallback? onTap;
  final bool primary;
  final bool immersive;
  final double height;
  final double horizontalPadding;
  final double iconSize;
  final double fontSize;
  final bool circular;
  final String? tooltip;

  @override
  State<PocketPodChip> createState() => _PocketPodChipState();
}

class _PocketPodChipState extends State<PocketPodChip> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final fg = widget.primary ? PocketPodPalette.pureWhite : colors.chipText;
    final bg = widget.immersive ? colors.chipBgImmersive : colors.chipBg;

    final decoration = widget.primary
        ? BoxDecoration(
            gradient: colors.appleBlueGradient,
            borderRadius: BorderRadius.circular(PocketPodRadii.full),
            border: Border.all(
              color: PocketPodPalette.whiteGlass30,
              width: 0.75,
            ),
            boxShadow: PocketPodShadows.appleBluePill,
          )
        : BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(PocketPodRadii.full),
          );

    Widget inner;
    if (widget.circular) {
      inner = SizedBox(
        width: widget.height,
        height: widget.height,
        child: Center(
          child: widget.leadingWidget ??
              (widget.leadingIcon != null
                  ? Icon(widget.leadingIcon, size: widget.iconSize, color: fg)
                  : const SizedBox.shrink()),
        ),
      );
    } else {
      inner = Container(
        height: widget.height,
        padding: EdgeInsets.symmetric(horizontal: widget.horizontalPadding),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.leadingWidget != null) ...[
              widget.leadingWidget!,
              if (widget.label != null) const SizedBox(width: 5),
            ] else if (widget.leadingIcon != null) ...[
              Icon(widget.leadingIcon, size: widget.iconSize, color: fg),
              if (widget.label != null) const SizedBox(width: 4),
            ],
            if (widget.label != null)
              Flexible(
                child: Text(
                  widget.label!,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: PocketPodTypography.fontFamily,
                    fontFamilyFallback: PocketPodTypography.fontFamilyFallback,
                    fontSize: widget.fontSize,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                    color: fg,
                  ),
                ),
              ),
            if (widget.trailingIcon != null) ...[
              const SizedBox(width: 2),
              Icon(widget.trailingIcon, size: widget.iconSize, color: fg),
            ],
          ],
        ),
      );
    }

    Widget button = AnimatedScale(
      scale: _pressed ? 0.96 : 1.0,
      duration: PocketPodMotion.chipPress,
      curve: PocketPodMotion.pressCurve,
      child: DecoratedBox(
        decoration: decoration,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(PocketPodRadii.full),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            onHighlightChanged: (v) {
              if (_pressed != v) setState(() => _pressed = v);
            },
            borderRadius: BorderRadius.circular(PocketPodRadii.full),
            child: inner,
          ),
        ),
      ),
    );

    if (widget.tooltip != null) {
      button = Tooltip(message: widget.tooltip!, child: button);
    }
    return button;
  }
}

/// Exact 46x26 dp Stitch `ios-switch` with Apple Blue 2026 active gradient track.
class PocketPodSwitch extends StatelessWidget {
  const PocketPodSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final enabled = onChanged != null;

    return Semantics(
      toggled: value,
      enabled: enabled,
      label: semanticLabel,
      child: GestureDetector(
        onTap: enabled ? () => onChanged!(!value) : null,
        behavior: HitTestBehavior.opaque,
        child: Opacity(
          opacity: enabled ? 1.0 : 0.45,
          child: AnimatedContainer(
            duration: PocketPodMotion.switchToggle,
            curve: PocketPodMotion.standardCurve,
            width: 46,
            height: 26,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(PocketPodRadii.full),
              gradient: value ? colors.appleBlueGradient : null,
              color: value ? null : colors.toggleOff,
            ),
            child: AnimatedAlign(
              duration: PocketPodMotion.switchToggle,
              curve: PocketPodMotion.standardCurve,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 22,
                height: 22,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: PocketPodPalette.pureWhite,
                  boxShadow: PocketPodShadows.switchKnob,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Option entry for [PocketPodSegmentedControl].
@immutable
class PocketPodSegmentOption<T> {
  const PocketPodSegmentOption({
    required this.value,
    required this.label,
    this.icon,
  });

  final T value;
  final String label;
  final IconData? icon;
}

/// Exact 34 dp Stitch pill segmented control (e.g. `Light | Charcoal | System`).
class PocketPodSegmentedControl<T> extends StatelessWidget {
  const PocketPodSegmentedControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.height = 34,
  });

  final List<PocketPodSegmentOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;

    return Container(
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.chipBg,
        borderRadius: BorderRadius.circular(PocketPodRadii.full),
      ),
      child: Row(
        children: options.map((option) {
          final isSelected = option.value == selected;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(option.value),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: PocketPodMotion.rowSelection,
                curve: PocketPodMotion.pressCurve,
                alignment: Alignment.center,
                decoration: isSelected
                    ? BoxDecoration(
                        gradient: colors.appleBlueGradient,
                        borderRadius: BorderRadius.circular(PocketPodRadii.full),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x52015DE6),
                            blurRadius: 10,
                            spreadRadius: -3,
                            offset: Offset(0, 3),
                          ),
                        ],
                      )
                    : null,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (option.icon != null) ...[
                      Icon(
                        option.icon,
                        size: 14,
                        color: isSelected
                            ? PocketPodPalette.pureWhite
                            : colors.chipText,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      option.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PocketPodTypography.captionMeta(
                        color: isSelected
                            ? PocketPodPalette.pureWhite
                            : colors.chipText,
                        weight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(growable: false),
      ),
    );
  }
}
