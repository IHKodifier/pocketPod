import 'package:flutter/material.dart';

/// Pure-Flutter horizontal news-ticker marquee text widget.
///
/// - Measures text width against available [LayoutBuilder] constraints via
///   [TextPainter].
/// - When the text fits within `maxWidth`, renders a plain static [Text] with
///   zero animation overhead and zero scheduled frames.
/// - When the text overflows `maxWidth`, pauses cleanly at the leading edge,
///   scrolls continuously at [velocity] px/s with a [gap] separating the
///   seamless repeated copy, and applies a soft edge fade via [ShaderMask].
class MarqueeText extends StatefulWidget {
  const MarqueeText(
    this.text, {
    super.key,
    this.style,
    this.textAlign = TextAlign.start,
    this.velocity = 36.0,
    this.startPause = const Duration(milliseconds: 1400),
    this.gap = 48.0,
    this.fadeWidth = 18.0,
  });

  final String text;
  final TextStyle? style;
  final TextAlign textAlign;

  /// Horizontal scroll speed in logical pixels per second.
  final double velocity;

  /// Pause duration at the start position before each scroll pass begins.
  final Duration startPause;

  /// Horizontal gap in logical pixels between the end of the text and the
  /// repeated trailing copy.
  final double gap;

  /// Width of the soft edge fade gradient when text overflows.
  final double fadeWidth;

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool _isOverflowing = false;
  int _activeTotalMs = 0;
  double _activeTextWidth = 0;
  bool _pendingSync = false;

  // Target values captured during layout to synchronize in a post-frame step.
  bool _targetOverflowing = false;
  int _targetTotalMs = 0;
  double _targetTextWidth = 0;
  bool _forceRestart = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
  }

  @override
  void didUpdateWidget(covariant MarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text ||
        oldWidget.velocity != widget.velocity ||
        oldWidget.startPause != widget.startPause ||
        oldWidget.gap != widget.gap) {
      _forceRestart = true;
      if (_controller.isAnimating) {
        _controller.stop();
        _controller.value = 0.0;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _scheduleAnimationSync({
    required bool overflows,
    required int totalMs,
    required double textWidth,
  }) {
    final changed = overflows != _isOverflowing ||
        totalMs != _activeTotalMs ||
        (textWidth - _activeTextWidth).abs() > 0.5 ||
        _forceRestart;

    if (!changed) return;

    _targetOverflowing = overflows;
    _targetTotalMs = totalMs;
    _targetTextWidth = textWidth;

    if (_pendingSync) return;
    _pendingSync = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pendingSync = false;
      if (!mounted) return;
      _applyAnimationSync();
    });
  }

  void _applyAnimationSync() {
    final shouldScroll = _targetOverflowing && _targetTotalMs > 0;
    final restart = _forceRestart ||
        shouldScroll != _isOverflowing ||
        _targetTotalMs != _activeTotalMs;

    _isOverflowing = shouldScroll;
    _activeTotalMs = _targetTotalMs;
    _activeTextWidth = _targetTextWidth;
    _forceRestart = false;

    if (!shouldScroll) {
      if (_controller.isAnimating || _controller.value != 0.0) {
        _controller.stop();
        _controller.value = 0.0;
      }
      return;
    }

    if (restart || !_controller.isAnimating) {
      _controller.stop();
      _controller.duration = Duration(milliseconds: _targetTotalMs);
      _controller.value = 0.0;
      _controller.repeat();
    }
  }

  @override
  Widget build(BuildContext context) {
    final defaultStyle = DefaultTextStyle.of(context).style;
    final effectiveStyle = defaultStyle.merge(widget.style);
    final textDirection = Directionality.of(context);
    final textScaler = MediaQuery.textScalerOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final canMeasure =
            widget.text.isNotEmpty && maxWidth.isFinite && maxWidth > 0;

        if (!canMeasure) {
          _scheduleAnimationSync(overflows: false, totalMs: 0, textWidth: 0);
          return Text(
            widget.text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            textAlign: widget.textAlign,
            style: widget.style,
          );
        }

        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: effectiveStyle),
          maxLines: 1,
          textDirection: textDirection,
          textScaler: textScaler,
        )..layout();

        final textWidth = painter.width;
        final textHeight = painter.height;
        final overflows = textWidth > maxWidth + 0.5;

        if (!overflows) {
          painter.dispose();
          _scheduleAnimationSync(overflows: false, totalMs: 0, textWidth: 0);
          return SizedBox(
            width: maxWidth,
            child: Text(
              widget.text,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              textAlign: widget.textAlign,
              style: widget.style,
            ),
          );
        }

        final safeVelocity = widget.velocity.clamp(8.0, 240.0);
        final cycleDistance = textWidth + widget.gap;
        final scrollMs =
            ((cycleDistance / safeVelocity) * 1000.0).round().clamp(400, 600000);
        final pauseMs = widget.startPause.inMilliseconds.clamp(0, 10000);
        final totalMs = pauseMs + scrollMs;
        final pauseFraction = totalMs > 0 ? pauseMs / totalMs : 0.0;
        final fadeFraction = (widget.fadeWidth / maxWidth).clamp(0.02, 0.22);
        final isRtl = textDirection == TextDirection.rtl;

        _scheduleAnimationSync(
          overflows: true,
          totalMs: totalMs,
          textWidth: textWidth,
        );

        // Dispose our layout probe painter now that measurements are complete.
        painter.dispose();

        final primaryText = Text(
          widget.text,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          style: widget.style,
        );

        final trailingCopy = ExcludeSemantics(
          child: SizedBox(
            width: textWidth,
            height: textHeight,
            child: CustomPaint(
              painter: _MarqueeTextCopyPainter(
                text: widget.text,
                style: effectiveStyle,
                textDirection: textDirection,
                textScaler: textScaler,
              ),
            ),
          ),
        );

        final strip = Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            primaryText,
            SizedBox(width: widget.gap),
            trailingCopy,
          ],
        );

        return RepaintBoundary(
          child: SizedBox(
            width: maxWidth,
            height: textHeight,
            child: AnimatedBuilder(
              animation: _controller,
              child: strip,
              builder: (context, child) {
                final t = _controller.value;
                final double offset;
                if (t <= pauseFraction || pauseFraction >= 1.0) {
                  offset = 0.0;
                } else {
                  final progress = (t - pauseFraction) / (1.0 - pauseFraction);
                  offset = progress * cycleDistance;
                }

                // Fade leading edge in smoothly as scrolling begins so there is
                // no abrupt visual pop when the start pause ends.
                final leadingOpaque =
                    (1.0 - (offset / 16.0)).clamp(0.0, 1.0);
                final leadingColor =
                    Colors.black.withValues(alpha: leadingOpaque);

                final leftEdgeColor = isRtl ? Colors.transparent : leadingColor;
                final rightEdgeColor =
                    isRtl ? leadingColor : Colors.transparent;

                return ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (bounds) {
                    return LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      stops: [
                        0.0,
                        fadeFraction,
                        1.0 - fadeFraction,
                        1.0,
                      ],
                      colors: [
                        leftEdgeColor,
                        Colors.black,
                        Colors.black,
                        rightEdgeColor,
                      ],
                    ).createShader(bounds);
                  },
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: isRtl
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      minWidth: 0,
                      maxWidth: double.infinity,
                      minHeight: textHeight,
                      maxHeight: textHeight,
                      child: Transform.translate(
                        offset: Offset(isRtl ? offset : -offset, 0),
                        child: child,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// Paints the trailing seamless copy of the marquee text without duplicating
/// a second [Text] widget in the widget or semantics tree.
class _MarqueeTextCopyPainter extends CustomPainter {
  _MarqueeTextCopyPainter({
    required this.text,
    required this.style,
    required this.textDirection,
    required this.textScaler,
  });

  final String text;
  final TextStyle style;
  final TextDirection textDirection;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: textDirection,
      textScaler: textScaler,
    )..layout();
    painter.paint(canvas, Offset.zero);
    painter.dispose();
  }

  @override
  bool shouldRepaint(covariant _MarqueeTextCopyPainter oldDelegate) {
    return oldDelegate.text != text ||
        oldDelegate.style != style ||
        oldDelegate.textDirection != textDirection ||
        oldDelegate.textScaler != textScaler;
  }
}
