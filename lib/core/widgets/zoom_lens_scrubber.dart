import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'duration_formatter.dart';

/// Tactile Stitch progress scrubber featuring:
/// - Apple Blue 2026 gradient active fill (`#058CF5 -> #015DE6`)
/// - Smoothly expanding grab handle (`16 dp` resting → `26 dp` elevated handle
///   with Apple Blue halo ring while dragging)
/// - Generous `40 dp` vertical touch target
/// - Floating frosted-glass Zoom Lens Timer Pill anchored above the active
///   thumb X position (clamped to horizontal bounds) showing live magnified
///   tabular elapsed / total timestamps while dragging.
///
/// Built on Flutter's standard [Slider] so accessibility semantics and widget
/// tests remain 100% compatible.
class ZoomLensScrubber extends StatefulWidget {
  const ZoomLensScrubber({
    super.key,
    required this.value,
    required this.duration,
    required this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.showRemainingInLens = false,
  });

  /// Normalized playback progress in `[0.0, 1.0]`.
  final double value;

  /// Total track duration used to compute the magnified Zoom Lens timestamp.
  final Duration duration;

  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeStart;
  final ValueChanged<double>? onChangeEnd;

  /// When true, displays remaining time (`-2:44`) as the secondary lens label;
  /// defaults to total duration (`/ 4:58`).
  final bool showRemainingInLens;

  @override
  State<ZoomLensScrubber> createState() => _ZoomLensScrubberState();
}

class _ZoomLensScrubberState extends State<ZoomLensScrubber>
    with SingleTickerProviderStateMixin {
  static const double _trackHorizontalInset = 10.0;
  static const double _lensPillWidth = 128.0;
  static const double _lensPillHeight = 36.0;

  late final AnimationController _dragController;
  late final Animation<double> _dragAnimation;
  bool _isDragging = false;
  double? _localDragValue;

  @override
  void initState() {
    super.initState();
    _dragController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
      reverseDuration: const Duration(milliseconds: 120),
    );
    _dragAnimation = CurvedAnimation(
      parent: _dragController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void dispose() {
    _dragController.dispose();
    super.dispose();
  }

  void _handleChangeStart(double value) {
    setState(() {
      _isDragging = true;
      _localDragValue = value.clamp(0.0, 1.0);
    });
    _dragController.forward();
    widget.onChangeStart?.call(value);
  }

  void _handleChanged(double value) {
    final clamped = value.clamp(0.0, 1.0);
    if (_isDragging) {
      setState(() => _localDragValue = clamped);
    }
    widget.onChanged?.call(clamped);
  }

  void _handleChangeEnd(double value) {
    final clamped = value.clamp(0.0, 1.0);
    setState(() {
      _isDragging = false;
      _localDragValue = null;
    });
    _dragController.reverse();
    widget.onChangeEnd?.call(clamped);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final effectiveValue =
        (_isDragging ? (_localDragValue ?? widget.value) : widget.value)
            .clamp(0.0, 1.0);
    final totalMs = widget.duration.inMilliseconds;
    final displayPosition = totalMs > 0
        ? Duration(milliseconds: (effectiveValue * totalMs).round())
        : Duration.zero;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 240.0;
        final trackWidth =
            (maxWidth - (_trackHorizontalInset * 2)).clamp(1.0, double.infinity);
        final thumbCenterX =
            _trackHorizontalInset + (effectiveValue * trackWidth);
        final maxPillLeft = (maxWidth - _lensPillWidth).clamp(0.0, maxWidth);
        final pillLeft =
            (thumbCenterX - (_lensPillWidth / 2)).clamp(0.0, maxPillLeft);
        final arrowOffsetFromPillLeft =
            (thumbCenterX - pillLeft).clamp(16.0, _lensPillWidth - 16.0);

        return SizedBox(
          height: 40,
          child: AnimatedBuilder(
            animation: _dragAnimation,
            builder: (context, _) {
              final progress = _dragAnimation.value;
              final showLens = _isDragging || progress > 0.001;
              final trackHeight = lerpDouble(5.0, 6.2, progress)!;

              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: trackHeight,
                      activeTrackColor: colors.brandBlueStart,
                      inactiveTrackColor: colors.sliderTrackBg,
                      thumbColor: PocketPodPalette.pureWhite,
                      overlayColor: Colors.transparent,
                      overlayShape: SliderComponentShape.noOverlay,
                      trackShape: _AppleBlueGradientSliderTrackShape(
                        horizontalInset: _trackHorizontalInset,
                        inactiveColor: colors.sliderTrackBg,
                      ),
                      thumbShape: _ZoomLensThumbShape(
                        dragProgress: progress,
                        haloColor: colors.brandBlueStart,
                        isDark: colors.isDark,
                      ),
                    ),
                    child: SizedBox(
                      height: 40,
                      width: double.infinity,
                      child: Slider(
                        value: effectiveValue,
                        onChangeStart: widget.onChanged == null
                            ? null
                            : _handleChangeStart,
                        onChanged:
                            widget.onChanged == null ? null : _handleChanged,
                        onChangeEnd: widget.onChanged == null
                            ? null
                            : _handleChangeEnd,
                      ),
                    ),
                  ),
                  if (showLens)
                    Positioned(
                      left: pillLeft,
                      top: -(_lensPillHeight + 10) + ((1.0 - progress) * 8.0),
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: progress.clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: lerpDouble(0.86, 1.0, progress)!,
                            alignment: Alignment.bottomCenter,
                            child: _ZoomLensTimerPill(
                              width: _lensPillWidth,
                              height: _lensPillHeight,
                              arrowCenterX: arrowOffsetFromPillLeft,
                              position: displayPosition,
                              totalDuration: widget.duration,
                              showRemaining: widget.showRemainingInLens,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _ZoomLensTimerPill extends StatelessWidget {
  const _ZoomLensTimerPill({
    required this.width,
    required this.height,
    required this.arrowCenterX,
    required this.position,
    required this.totalDuration,
    required this.showRemaining,
  });

  final double width;
  final double height;
  final double arrowCenterX;
  final Duration position;
  final Duration totalDuration;
  final bool showRemaining;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final primaryText = DurationFormatter.format(position);
    final secondaryText = showRemaining
        ? DurationFormatter.formatRemaining(position, totalDuration)
        : '/ ${DurationFormatter.format(totalDuration)}';

    final pillBg = colors.isDark
        ? const Color(0xEB1D202A)
        : const Color(0xF5FFFFFF);
    final pillBorder = colors.isDark
        ? const Color(0x4060A5FA)
        : const Color(0x40058CF5);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PocketPodRadii.full),
            boxShadow: [
              BoxShadow(
                color: colors.isDark
                    ? const Color(0xA6000000)
                    : const Color(0x330F172A),
                blurRadius: 16,
                spreadRadius: -3,
                offset: const Offset(0, 6),
              ),
              BoxShadow(
                color: colors.brandBlueStart.withValues(
                  alpha: colors.isDark ? 0.24 : 0.16,
                ),
                blurRadius: 12,
                spreadRadius: -4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(PocketPodRadii.full),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
                width: width,
                height: height,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(PocketPodRadii.full),
                  border: Border.all(color: pillBorder, width: 1.2),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: colors.isDark
                        ? const [Color(0xF2252A38), Color(0xEB171A23)]
                        : const [Color(0xFAFFFFFF), Color(0xF0EEF5FF)],
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      primaryText,
                      style: PocketPodTypography.trackRowTitle(
                        color: colors.isDark
                            ? PocketPodPalette.pureWhite
                            : colors.brandBlueEnd,
                        weight: FontWeight.w700,
                      ).copyWith(
                        fontSize: 14.5,
                        fontFeatures: PocketPodTypography.tabularFeatures,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        secondaryText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PocketPodTypography.microLabel(
                          color: colors.textSecondary,
                          weight: FontWeight.w600,
                          tabular: true,
                        ).copyWith(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(left: (arrowCenterX - 5).clamp(8.0, width - 18.0)),
          child: CustomPaint(
            size: const Size(10, 5),
            painter: _LensPointerPainter(
              fillColor: pillBg,
              borderColor: pillBorder,
            ),
          ),
        ),
      ],
    );
  }
}

class _LensPointerPainter extends CustomPainter {
  const _LensPointerPainter({
    required this.fillColor,
    required this.borderColor,
  });

  final Color fillColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );

    final edgePath = Path()
      ..moveTo(0.5, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width - 0.5, 0);
    canvas.drawPath(
      edgePath,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant _LensPointerPainter oldDelegate) {
    return oldDelegate.fillColor != fillColor ||
        oldDelegate.borderColor != borderColor;
  }
}

/// Custom Stitch rounded slider track painting the signature Apple Blue 2026
/// horizontal gradient (`#058CF5 -> #015DE6`) across the active segment.
class _AppleBlueGradientSliderTrackShape extends SliderTrackShape {
  const _AppleBlueGradientSliderTrackShape({
    required this.horizontalInset,
    required this.inactiveColor,
  });

  final double horizontalInset;
  final Color inactiveColor;

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final trackHeight = sliderTheme.trackHeight ?? 5.0;
    final trackLeft = offset.dx + horizontalInset;
    final trackTop =
        offset.dy + (parentBox.size.height - trackHeight) / 2.0;
    final trackWidth =
        (parentBox.size.width - (horizontalInset * 2)).clamp(1.0, double.infinity);
    return Rect.fromLTWH(trackLeft, trackTop, trackWidth, trackHeight);
  }

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
  }) {
    final trackRect = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );
    final radius = Radius.circular(trackRect.height / 2);
    final canvas = context.canvas;

    // Inactive full pill track
    canvas.drawRRect(
      RRect.fromRectAndRadius(trackRect, radius),
      Paint()..color = inactiveColor,
    );

    // Active Apple Blue 2026 gradient segment
    final clampedThumbX =
        thumbCenter.dx.clamp(trackRect.left, trackRect.right);
    final activeRect = textDirection == TextDirection.rtl
        ? Rect.fromLTRB(
            clampedThumbX,
            trackRect.top,
            trackRect.right,
            trackRect.bottom,
          )
        : Rect.fromLTRB(
            trackRect.left,
            trackRect.top,
            clampedThumbX,
            trackRect.bottom,
          );

    if (activeRect.width > 0.5) {
      final activePaint = Paint()
        ..shader = kPocketPodScrubberGradient.createShader(trackRect);
      canvas.drawRRect(
        RRect.fromRectAndRadius(activeRect, radius),
        activePaint,
      );
    }
  }
}

/// Custom tactile scrubber thumb scaling smoothly from `16 dp` resting to
/// `26 dp` elevated grab handle with an Apple Blue halo ring while dragging.
class _ZoomLensThumbShape extends SliderComponentShape {
  const _ZoomLensThumbShape({
    required this.dragProgress,
    required this.haloColor,
    required this.isDark,
  });

  final double dragProgress;
  final Color haloColor;
  final bool isDark;

  static const double _restingRadius = 8.0; // 16 dp diameter
  static const double _draggingRadius = 13.0; // 26 dp diameter

  double get _currentRadius =>
      lerpDouble(_restingRadius, _draggingRadius, dragProgress)!;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) {
    final d = _currentRadius * 2;
    return Size(d, d);
  }

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    final radius = _currentRadius;

    // Animated Apple Blue halo ring while dragging
    if (dragProgress > 0.01) {
      final haloRadius = radius + (4.5 * dragProgress);
      canvas.drawCircle(
        center,
        haloRadius,
        Paint()
          ..color = haloColor.withValues(
            alpha: (isDark ? 0.24 : 0.18) * dragProgress,
          ),
      );
      canvas.drawCircle(
        center,
        radius + (1.5 * dragProgress),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * dragProgress
          ..color = haloColor.withValues(alpha: 0.85 * dragProgress),
      );
    }

    // Elevated drop shadow
    final shadowPath = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    canvas.drawShadow(
      shadowPath,
      const Color(0x8A000000),
      lerpDouble(3.0, 6.0, dragProgress)!,
      false,
    );

    // Tactile chrome radial thumb body
    final thumbRect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()..shader = kPocketPodThumbGradient.createShader(thumbRect),
    );

    // Subtle crisp edge definition
    canvas.drawCircle(
      center,
      radius - 0.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = isDark
            ? const Color(0x4DFFFFFF)
            : const Color(0x260F172A),
    );

    // Subtle Apple Blue center grip pip appearing smoothly while dragging
    if (dragProgress > 0.05) {
      canvas.drawCircle(
        center,
        lerpDouble(0.0, 3.2, dragProgress)!,
        Paint()..color = haloColor.withValues(alpha: 0.9 * dragProgress),
      );
    }
  }
}
