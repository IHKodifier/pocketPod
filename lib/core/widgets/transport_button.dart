import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_settings.dart';
import '../theme/theme.dart';

/// Triggers configurable tactile haptic feedback for media transport controls.
///
/// Returns immediately with zero platform calls when [enabled] is false so
/// disabling haptics preserves battery life.
Future<void> triggerMediaHaptic(
  bool enabled,
  HapticIntensity intensity,
) async {
  if (!enabled) return;
  switch (intensity) {
    case HapticIntensity.low:
      await HapticFeedback.selectionClick();
    case HapticIntensity.mid:
      await HapticFeedback.lightImpact();
    case HapticIntensity.high:
      await HapticFeedback.heavyImpact();
  }
}

/// Optional directional micro-motion played when [PocketPodTransportButton]
/// is tapped.
enum TransportButtonMotion {
  /// Pure spring press scale-down and bounce-back without directional nudge.
  none,

  /// Counter-clockwise `-22°` rotation nudge that springs back to rest.
  seekBackward,

  /// Clockwise `+22°` rotation nudge that springs back to rest.
  seekForward,

  /// Subtle `-3px` leftward horizontal slide impulse that springs back.
  skipPrevious,

  /// Subtle `+3px` rightward horizontal slide impulse that springs back.
  skipNext,
}

/// Reusable circular tactile transport control button with crisp circular
/// background, very short visible [InkWell] ripple (`InkRipple.splashFactory`),
/// snappy press-scale feedback (`~90–110ms`), directional micro-motion, and
/// configurable media haptic response across Daylight and Smoked Charcoal.
class PocketPodTransportButton extends StatefulWidget {
  const PocketPodTransportButton({
    super.key,
    this.icon,
    this.child,
    required this.onTap,
    this.size = 48,
    this.iconSize = 24,
    this.heroPrimary = false,
    this.active = false,
    this.immersive = false,
    this.motion = TransportButtonMotion.none,
    this.tooltip,
    this.semanticLabel,
    this.iconColor,
    this.showActiveDot = false,
    this.badgeText,
    this.enableHaptics = true,
    this.hapticEnabled = true,
    this.hapticIntensity = HapticIntensity.mid,
  }) : assert(
          icon != null || child != null,
          'Provide either icon or child to PocketPodTransportButton.',
        );

  final IconData? icon;
  final Widget? child;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;

  /// Renders the signature Apple Blue 2026 (`#058CF5 -> #015DE6`) gradient
  /// surface with blue glow and pure white foreground.
  final bool heroPrimary;

  /// Applies an active Apple Blue tinted circular fill and border (e.g. for
  /// Shuffle or Repeat modes).
  final bool active;

  /// Uses slightly more translucent styling suited for the immersive Now
  /// Playing stage.
  final bool immersive;

  /// Optional directional tap micro-motion (rotation nudge for seek buttons,
  /// horizontal slide impulse for skip buttons).
  final TransportButtonMotion motion;

  final String? tooltip;
  final String? semanticLabel;
  final Color? iconColor;

  /// Displays a subtle active indicator dot beneath the icon when [active] is
  /// true.
  final bool showActiveDot;

  /// Optional tiny corner badge (e.g. `'1'` for Repeat One).
  final String? badgeText;

  /// Whether this button is eligible for media haptics (true ONLY for media
  /// controls: Play/Pause, Seek Back, Seek Forward, Skip Previous, Skip Next).
  final bool enableHaptics;

  /// User setting mirror (`AppSettings.hapticFeedbackEnabled`).
  final bool hapticEnabled;

  /// User setting mirror (`AppSettings.hapticIntensity`).
  final HapticIntensity hapticIntensity;

  @override
  State<PocketPodTransportButton> createState() =>
      _PocketPodTransportButtonState();
}

class _PocketPodTransportButtonState extends State<PocketPodTransportButton>
    with SingleTickerProviderStateMixin {
  static const double _maxSeekNudgeRadians = 22.0 * math.pi / 180.0;
  static const double _maxSkipSlidePx = 3.0;

  late final AnimationController _impulseController;
  late final Animation<double> _impulseAnimation;

  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _impulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _impulseAnimation = TweenSequence<double>([
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 34,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 66,
      ),
    ]).animate(_impulseController);
  }

  @override
  void dispose() {
    _impulseController.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.onTap == null) return;
    if (widget.enableHaptics && widget.hapticEnabled) {
      triggerMediaHaptic(widget.hapticEnabled, widget.hapticIntensity);
    }
    if (widget.motion != TransportButtonMotion.none) {
      _impulseController.forward(from: 0.0);
    }
    widget.onTap!();
  }

  Color _resolveBackgroundColor(PocketPodColors colors) {
    final isDark = colors.isDark;
    if (widget.active) {
      return isDark
          ? const Color(0x2E058CF5)
          : const Color(0xFFDCEBFF);
    }
    if (isDark) {
      return widget.immersive
          ? const Color(0xE623252E)
          : const Color(0xFF23252E);
    }
    return widget.immersive
        ? const Color(0xEBEBF1F9)
        : const Color(0xFFE5ECF6);
  }

  BoxBorder _resolveBorder(PocketPodColors colors) {
    final isDark = colors.isDark;
    if (widget.heroPrimary) {
      return Border.all(
        color: PocketPodPalette.whiteGlass35,
        width: 1,
      );
    }
    if (widget.active) {
      return Border.all(
        color: isDark ? const Color(0x59058CF5) : const Color(0x4D058CF5),
        width: 1,
      );
    }
    return Border.all(
      color: isDark ? const Color(0x1AFFFFFF) : const Color(0x1F2D4463),
      width: 1,
    );
  }

  List<BoxShadow> _resolveShadows(PocketPodColors colors) {
    if (widget.heroPrimary) {
      final compactHero = widget.size < 48;
      return compactHero
          ? const [
              BoxShadow(
                color: Color(0x59015DE6),
                blurRadius: 12,
                spreadRadius: -3,
                offset: Offset(0, 4),
              ),
            ]
          : PocketPodShadows.heroPlayButton;
    }

    if (widget.active) {
      return colors.isDark
          ? const [
              BoxShadow(
                color: Color(0x2E000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ]
          : const [
              BoxShadow(
                color: Color(0x16015DE6),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ];
    }

    return colors.isDark
        ? const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ]
        : const [
            BoxShadow(
              color: Color(0x140F172A),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ];
  }

  Color _resolveForegroundColor(PocketPodColors colors) {
    if (widget.iconColor != null) return widget.iconColor!;
    if (widget.heroPrimary) return PocketPodPalette.pureWhite;
    if (widget.active) {
      return colors.isDark
          ? PocketPodPalette.brandBlueLight
          : colors.brandBlueEnd;
    }
    return colors.textPrimary;
  }

  Widget _applyDirectionalMotion(Widget glyph) {
    if (widget.motion == TransportButtonMotion.none) {
      return glyph;
    }

    return AnimatedBuilder(
      animation: _impulseAnimation,
      child: glyph,
      builder: (context, child) {
        final value = _impulseAnimation.value;
        return switch (widget.motion) {
          TransportButtonMotion.none => child!,
          TransportButtonMotion.seekBackward => Transform.rotate(
              angle: -_maxSeekNudgeRadians * value,
              child: child,
            ),
          TransportButtonMotion.seekForward => Transform.rotate(
              angle: _maxSeekNudgeRadians * value,
              child: child,
            ),
          TransportButtonMotion.skipPrevious => Transform.translate(
              offset: Offset(-_maxSkipSlidePx * value, 0),
              child: child,
            ),
          TransportButtonMotion.skipNext => Transform.translate(
              offset: Offset(_maxSkipSlidePx * value, 0),
              child: child,
            ),
        };
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final fgColor = _resolveForegroundColor(colors);
    final bgColor = _resolveBackgroundColor(colors);
    final border = _resolveBorder(colors);
    final shadows = _resolveShadows(colors);

    final baseGlyph = widget.child ??
        Icon(
          widget.icon!,
          size: widget.iconSize,
          color: fgColor,
        );

    final animatedGlyph = _applyDirectionalMotion(baseGlyph);

    final splashColor = widget.heroPrimary
        ? PocketPodPalette.pureWhite.withValues(alpha: 0.34)
        : colors.brandBlueStart.withValues(alpha: colors.isDark ? 0.32 : 0.24);
    final highlightColor = widget.heroPrimary
        ? PocketPodPalette.pureWhite.withValues(alpha: 0.16)
        : (colors.isDark
            ? PocketPodPalette.pureWhite.withValues(alpha: 0.12)
            : colors.brandBlueStart.withValues(alpha: 0.12));

    final content = SizedBox.square(
      dimension: widget.size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Center(child: animatedGlyph),
          if (widget.showActiveDot && widget.active)
            Positioned(
              bottom: 4,
              child: Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.isDark
                      ? PocketPodPalette.brandBlueLight
                      : colors.brandBlueEnd,
                ),
              ),
            ),
          if (widget.badgeText != null)
            Positioned(
              top: 3,
              right: 3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 1),
                decoration: BoxDecoration(
                  color: colors.brandBlueStart,
                  borderRadius: BorderRadius.circular(PocketPodRadii.full),
                ),
                child: Text(
                  widget.badgeText!,
                  style: PocketPodTypography.microTag(
                    color: PocketPodPalette.pureWhite,
                  ).copyWith(fontSize: 8),
                ),
              ),
            ),
        ],
      ),
    );

    final inkWell = InkWell(
      onTap: widget.onTap == null ? null : _handleTap,
      onHighlightChanged: (highlighted) {
        if (_pressed != highlighted) {
          setState(() => _pressed = highlighted);
        }
      },
      customBorder: const CircleBorder(),
      radius: widget.size * 0.56,
      splashFactory: InkRipple.splashFactory,
      splashColor: splashColor,
      highlightColor: highlightColor,
      child: content,
    );

    final Widget surface = widget.heroPrimary
        ? Material(
            type: MaterialType.circle,
            color: Colors.transparent,
            clipBehavior: Clip.antiAlias,
            child: Ink(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: colors.appleBlueGradient,
              ),
              child: inkWell,
            ),
          )
        : Material(
            type: MaterialType.circle,
            color: bgColor,
            clipBehavior: Clip.antiAlias,
            child: inkWell,
          );

    Widget button = AnimatedScale(
      scale: _pressed ? 0.88 : 1.0,
      duration: Duration(milliseconds: _pressed ? 90 : 110),
      curve: _pressed ? Curves.easeOutCubic : Curves.easeOutBack,
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: shadows,
        ),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: border,
          ),
          child: surface,
        ),
      ),
    );

    if (widget.semanticLabel != null) {
      button = Semantics(
        button: true,
        label: widget.semanticLabel,
        child: button,
      );
    }

    if (widget.tooltip != null) {
      button = Tooltip(
        message: widget.tooltip!,
        child: button,
      );
    }

    return button;
  }
}
