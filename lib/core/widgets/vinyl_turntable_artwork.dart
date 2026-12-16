import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'album_artwork.dart';
import 'quality_badge.dart';

/// Option A continuous circular spinning vinyl turntable artwork widget.
///
/// Renders album artwork clipped to a circular center label inside a tactile
/// dark vinyl platter with concentric micro-grooves, a stationary angled
/// studio light sheen, and a brushed center spindle detail.
///
/// Rotates smoothly at [rotationPeriod] per revolution while [isPlaying] is
/// true, pauses in-place at its exact current angle when playback pauses, and
/// isolates GPU repaints via [RepaintBoundary].
class VinylTurntableArtwork extends StatefulWidget {
  const VinylTurntableArtwork({
    super.key,
    this.artworkPath,
    this.artworkBytes,
    this.title,
    this.artist,
    required this.size,
    required this.isPlaying,
    this.hiResBadge,
    this.rotationPeriod = const Duration(seconds: 12),
  });

  final String? artworkPath;
  final Uint8List? artworkBytes;
  final String? title;
  final String? artist;
  final double size;
  final bool isPlaying;
  final String? hiResBadge;
  final Duration rotationPeriod;

  @override
  State<VinylTurntableArtwork> createState() => _VinylTurntableArtworkState();
}

class _VinylTurntableArtworkState extends State<VinylTurntableArtwork>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rotationController;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: widget.rotationPeriod,
    )..addStatusListener(_handleRotationStatus);
    if (widget.isPlaying) {
      _startOrResumeRotation();
    }
  }

  void _handleRotationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && widget.isPlaying && mounted) {
      _rotationController.repeat();
    }
  }

  void _startOrResumeRotation() {
    if (_rotationController.value > 0.0 && _rotationController.value < 1.0) {
      // Continues from the exact paused angle to 1.0 at constant angular speed;
      // _handleRotationStatus seamlessly transitions into continuous repeat().
      _rotationController.forward();
    } else {
      _rotationController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant VinylTurntableArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.rotationPeriod != widget.rotationPeriod) {
      final currentAngle = _rotationController.value;
      _rotationController.stop(canceled: false);
      _rotationController.duration = widget.rotationPeriod;
      _rotationController.value = currentAngle;
      if (widget.isPlaying) {
        _startOrResumeRotation();
      }
      return;
    }

    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        _startOrResumeRotation();
      } else {
        // Pauses cleanly at the current angle and stops scheduling frames.
        _rotationController.stop(canceled: false);
      }
    }
  }

  @override
  void dispose() {
    _rotationController.removeStatusListener(_handleRotationStatus);
    _rotationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final discSize = widget.size;
    final labelSize = discSize * 0.68;
    final spindleOuterSize = (discSize * 0.145).clamp(24.0, 38.0);
    final spindleHoleSize = (spindleOuterSize * 0.42).clamp(10.0, 16.0);

    return RepaintBoundary(
      child: SizedBox.square(
        dimension: discSize,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // Platter drop shadow & tactile outer rim bezel (stationary)
            Container(
              width: discSize,
              height: discSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.isDark
                    ? const Color(0xFF0A0B0F)
                    : const Color(0xFF16181F),
                border: Border.all(
                  color: colors.isDark
                      ? const Color(0x26FFFFFF)
                      : const Color(0x330F172A),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: colors.isDark
                        ? const Color(0xCC000000)
                        : const Color(0x4D0F172A),
                    blurRadius: colors.isDark ? 42 : 34,
                    spreadRadius: -10,
                    offset: Offset(0, colors.isDark ? 20 : 16),
                  ),
                  if (widget.isPlaying)
                    BoxShadow(
                      color: colors.brandBlueStart.withValues(
                        alpha: colors.isDark ? 0.22 : 0.14,
                      ),
                      blurRadius: 28,
                      spreadRadius: -8,
                      offset: const Offset(0, 6),
                    ),
                ],
              ),
            ),

            // Rotating vinyl disc + circular album artwork center label
            RepaintBoundary(
              child: RotationTransition(
                turns: _rotationController,
                child: SizedBox.square(
                  dimension: discSize - 3,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Dark vinyl record base with concentric micro-grooves
                      CustomPaint(
                        size: Size.square(discSize - 3),
                        painter: _VinylGroovesPainter(
                          labelRadiusFraction: labelSize / discSize,
                        ),
                      ),

                      // Circular album artwork center label
                      Container(
                        width: labelSize,
                        height: labelSize,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x66000000),
                              blurRadius: 8,
                              spreadRadius: 0.5,
                            ),
                          ],
                        ),
                        child: DecoratedBox(
                          position: DecorationPosition.foreground,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0x38FFFFFF),
                              width: 1.2,
                            ),
                          ),
                          child: ClipOval(
                            child: AlbumArtwork(
                              artworkPath: widget.artworkPath,
                              artworkBytes: widget.artworkBytes,
                              title: widget.title,
                              artist: widget.artist,
                              size: labelSize,
                              borderRadius: 0,
                              showReflection: false,
                              showShadow: false,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Stationary studio light sheen reflecting realistically as disc turns
            IgnorePointer(
              child: CustomPaint(
                size: Size.square(discSize - 3),
                painter: _VinylStudioSheenPainter(
                  isDark: colors.isDark,
                  labelRadiusFraction: labelSize / discSize,
                ),
              ),
            ),

            // Stationary center vinyl spindle collar & turntable pin hole
            IgnorePointer(
              child: Container(
                width: spindleOuterSize,
                height: spindleOuterSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-0.3, -0.35),
                    radius: 0.95,
                    colors: colors.isDark
                        ? const [
                            Color(0xFF3E424F),
                            Color(0xFF1F2129),
                            Color(0xFF121318),
                          ]
                        : const [
                            Color(0xFFF8FAFC),
                            Color(0xFFCBD5E1),
                            Color(0xFF64748B),
                          ],
                    stops: const [0.0, 0.58, 1.0],
                  ),
                  border: Border.all(
                    color: colors.isDark
                        ? const Color(0x4DFFFFFF)
                        : const Color(0x80FFFFFF),
                    width: 1.2,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x73000000),
                      blurRadius: 6,
                      offset: Offset(0, 1.5),
                    ),
                  ],
                ),
                child: Center(
                  child: Container(
                    width: spindleHoleSize,
                    height: spindleHoleSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.canvasImmersive,
                      border: Border.all(
                        color: colors.isDark
                            ? const Color(0x33FFFFFF)
                            : const Color(0x330F172A),
                        width: 1,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x66000000),
                          blurRadius: 2,
                          spreadRadius: -0.5,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Optional upright hi-res badge anchored cleanly on outer rim
            if (widget.hiResBadge != null &&
                widget.hiResBadge!.trim().isNotEmpty)
              Positioned(
                bottom: 8,
                child: QualityBadge(
                  label: widget.hiResBadge!,
                  style: QualityBadgeStyle.overlay,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Paints the dark vinyl record surface and subtle concentric micro-grooves
/// that rotate with the platter.
class _VinylGroovesPainter extends CustomPainter {
  const _VinylGroovesPainter({required this.labelRadiusFraction});

  final double labelRadiusFraction;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.shortestSide / 2;
    final innerRadius = outerRadius * labelRadiusFraction;

    // Deep charcoal-obsidian vinyl base
    final basePaint = Paint()
      ..shader = const RadialGradient(
        colors: [
          Color(0xFF191B22),
          Color(0xFF101218),
          Color(0xFF0A0B0F),
        ],
        stops: [0.55, 0.85, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: outerRadius));
    canvas.drawCircle(center, outerRadius, basePaint);

    // Concentric micro-grooves between artwork rim and outer platter edge
    final grooveSpan = (outerRadius - innerRadius - 3).clamp(4.0, outerRadius);
    const grooveCount = 13;
    final grooveStep = grooveSpan / grooveCount;

    for (var i = 0; i < grooveCount; i++) {
      final r = innerRadius + 2.5 + (i * grooveStep);
      final isLeadIn = i == 0 || i == grooveCount - 1;
      final isTrackGap = i == 4 || i == 9;
      final alpha = isLeadIn
          ? 0.14
          : (isTrackGap ? 0.11 : (i.isEven ? 0.065 : 0.035));
      final groovePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isTrackGap ? 1.1 : 0.7
        ..color = Colors.white.withValues(alpha: alpha);
      canvas.drawCircle(center, r, groovePaint);
    }

    // Subtle rotation reference notch arcs so vinyl movement is unmistakable
    final markerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.10);
    final midGrooveR = innerRadius + grooveSpan * 0.52;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: midGrooveR),
      -math.pi * 0.15,
      math.pi * 0.28,
      false,
      markerPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: midGrooveR),
      math.pi * 0.85,
      math.pi * 0.28,
      false,
      markerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _VinylGroovesPainter oldDelegate) {
    return oldDelegate.labelRadiusFraction != labelRadiusFraction;
  }
}

/// Paints a stationary anisotropic vinyl studio sheen and top-left rim highlight
/// so light reflects realistically as the disc spins beneath it.
class _VinylStudioSheenPainter extends CustomPainter {
  const _VinylStudioSheenPainter({
    required this.isDark,
    required this.labelRadiusFraction,
  });

  final bool isDark;
  final double labelRadiusFraction;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.shortestSide / 2;
    final rect = Rect.fromCircle(center: center, radius: outerRadius);

    // Classic vinyl dual-cone anisotropic reflection sweep across the rim
    canvas.save();
    final ringPath = Path()
      ..addOval(rect)
      ..addOval(
        Rect.fromCircle(
          center: center,
          radius: outerRadius * labelRadiusFraction,
        ),
      )
      ..fillType = PathFillType.evenOdd;
    canvas.clipPath(ringPath);

    final sweepPaint = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        colors: [
          Colors.transparent,
          Colors.white.withValues(alpha: isDark ? 0.15 : 0.19),
          Colors.transparent,
          Colors.transparent,
          Colors.white.withValues(alpha: isDark ? 0.11 : 0.14),
          Colors.transparent,
        ],
        stops: const [0.06, 0.14, 0.24, 0.56, 0.64, 0.74],
        transform: const GradientRotation(-math.pi / 4),
      ).createShader(rect);
    canvas.drawCircle(center, outerRadius, sweepPaint);
    canvas.restore();

    // Soft glass dome reflection across the upper-left quadrant of the platter
    final glassPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: isDark ? 0.10 : 0.14),
          Colors.transparent,
          Colors.black.withValues(alpha: isDark ? 0.14 : 0.08),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(rect);
    canvas.drawCircle(center, outerRadius, glassPaint);

    // Crisp outer rim specular bevel
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: isDark ? 0.22 : 0.28),
          Colors.transparent,
          Colors.white.withValues(alpha: isDark ? 0.08 : 0.10),
        ],
      ).createShader(rect);
    canvas.drawCircle(center, outerRadius - 0.5, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _VinylStudioSheenPainter oldDelegate) {
    return oldDelegate.isDark != isDark ||
        oldDelegate.labelRadiusFraction != labelRadiusFraction;
  }
}
