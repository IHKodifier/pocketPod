import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';

/// 5-Band Hardware Equalizer screen matching Stitch `Equalizer 2026` adapted
/// for genuine 5-band DSP (`60Hz`, `230Hz`, `910Hz`, `3.6kHz`, `14kHz`).
class EqualizerScreen extends ConsumerStatefulWidget {
  const EqualizerScreen({super.key});

  @override
  ConsumerState<EqualizerScreen> createState() => _EqualizerScreenState();
}

class _EqualizerScreenState extends ConsumerState<EqualizerScreen> {
  final Map<int, double> _draggingGains = <int, double>{};

  void _handleBack(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/settings');
    }
  }

  Future<void> _handleReset() async {
    setState(() => _draggingGains.clear());
    await ref.read(settingsControllerProvider.notifier).resetEqualizer();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Equalizer reset to Flat (0.0 dB)')),
    );
  }

  Future<void> _handleApplyPreset(String name, List<double> gains) async {
    setState(() => _draggingGains.clear());
    await ref
        .read(settingsControllerProvider.notifier)
        .applyEqPreset(name, gains);
  }

  String _formatGainDb(double gain) {
    final normalized = gain.abs() < 0.05 ? 0.0 : gain;
    final prefix = normalized > 0 ? '+' : '';
    return '$prefix${normalized.toStringAsFixed(1)} dB';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final settings = ref.watch(settingsControllerProvider);
    final eqState = ref.watch(currentEqualizerStateProvider);

    final defaultBands = EqualizerState.defaultFiveBand().bands;
    final bands = eqState.bands.length >= 5
        ? eqState.bands.take(5).toList(growable: false)
        : defaultBands;

    final isEnabled = settings.eqEnabled;
    final activePreset =
        _draggingGains.isNotEmpty ? 'Custom' : settings.eqPresetName;

    // Resolve live gains clamped cleanly to -12.0..+12.0 dB (and hardware bounds).
    final liveGains = List<double>.generate(bands.length, (i) {
      final band = bands[i];
      final minDb = math.max(band.minDecibels, -12.0);
      final maxDb = math.min(band.maxDecibels, 12.0);
      final raw = _draggingGains[i] ??
          (i < settings.eqBandGains.length
              ? settings.eqBandGains[i]
              : band.gainDecibels);
      return raw.clamp(minDb, maxDb);
    }, growable: false);

    final minScale = bands
        .map((b) => math.max(b.minDecibels, -12.0))
        .reduce(math.max);
    final maxScale = bands
        .map((b) => math.min(b.maxDecibels, 12.0))
        .reduce(math.min);

    final presetNames = EqualizerState.builtInPresets.keys.toList(growable: false);
    final isCustomActive = activePreset == 'Custom';

    return PocketPodScaffold(
      topBar: PocketPodTopBar(
        title: 'Equalizer',
        backLabel: 'Back',
        onBack: () => _handleBack(context),
        showThemeToggle: true,
        trailingTitleWidget: Text(
          isEnabled ? '$activePreset · Active' : 'Bypassed',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: PocketPodTypography.captionMeta(
            color: isEnabled ? colors.brandBlueStart : colors.textSecondary,
            weight: FontWeight.w600,
          ),
        ),
        trailingAction: PocketPodChip(
          label: 'Reset',
          leadingIcon: Icons.refresh_rounded,
          height: 32,
          horizontalPadding: 11,
          iconSize: 15,
          fontSize: 12,
          tooltip: 'Reset all bands to Flat',
          onTap: _handleReset,
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Master Equalizer Enable Switch Card
              PocketPodCard(
                borderRadius: PocketPodRadii.cardLg,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        gradient: isEnabled
                            ? colors.appleBlueGradient
                            : PocketPodSwatches.deepSlate,
                        borderRadius: BorderRadius.circular(PocketPodRadii.md),
                      ),
                      child: const Icon(
                        Icons.graphic_eq_rounded,
                        size: 20,
                        color: PocketPodPalette.pureWhite,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Equalizer',
                            style: PocketPodTypography.trackRowTitle(
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isEnabled
                                ? '5-Band Hardware DSP · $activePreset'
                                : 'Bypassed · Toggle on to shape audio',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PocketPodTypography.captionMeta(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    PocketPodSwitch(
                      value: isEnabled,
                      semanticLabel: 'Enable 5-Band Equalizer',
                      onChanged: (enabled) => ref
                          .read(settingsControllerProvider.notifier)
                          .setEqEnabled(enabled),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Frequency Response Curve Visualizer + 5 Vertical Hardware Sliders
              PocketPodCard(
                borderRadius: PocketPodRadii.cardLg,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '+${maxScale.round()} dB · 0 dB · ${minScale.round()} dB',
                          style: PocketPodTypography.tinyBadge(
                            color: colors.textSecondary,
                            weight: FontWeight.w600,
                            tabular: true,
                          ),
                        ),
                        QualityBadge(
                          label: isEnabled ? activePreset : 'Bypassed',
                          style: isEnabled
                              ? QualityBadgeStyle.accent
                              : QualityBadgeStyle.neutral,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Smooth Custom-Painted Frequency Response Curve
                    SizedBox(
                      height: 112,
                      child: CustomPaint(
                        painter: _EqResponseCurvePainter(
                          gains: liveGains,
                          minDb: minScale,
                          maxDb: maxScale,
                          enabled: isEnabled,
                          strokeColor: isEnabled
                              ? colors.brandBlueStart
                              : colors.textSecondary,
                          gridColor: colors.eqGridLine,
                          dotFillColor: colors.cardSurface,
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),
                    Divider(height: 1, color: colors.rowDivider),
                    const SizedBox(height: 12),

                    // 5 Vertical Band Sliders (60Hz .. 14kHz)
                    AnimatedOpacity(
                      duration: PocketPodMotion.rowSelection,
                      opacity: isEnabled ? 1.0 : 0.45,
                      child: IgnorePointer(
                        ignoring: !isEnabled,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: List<Widget>.generate(bands.length, (i) {
                            final band = bands[i];
                            final bandMin = math.max(band.minDecibels, -12.0);
                            final bandMax = math.min(band.maxDecibels, 12.0);
                            final gain = liveGains[i];
                            final isModified = gain.abs() >= 0.05;

                            return Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _formatGainDb(gain),
                                    maxLines: 1,
                                    softWrap: false,
                                    style: PocketPodTypography.tinyBadge(
                                      color: isModified && isEnabled
                                          ? colors.brandBlueStart
                                          : colors.textSecondary,
                                      weight: FontWeight.w600,
                                      tabular: true,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  SizedBox(
                                    height: 168,
                                    child: Center(
                                      child: RotatedBox(
                                        quarterTurns: 3,
                                        child: SliderTheme(
                                          data: SliderTheme.of(context).copyWith(
                                            trackHeight: 5,
                                            activeTrackColor:
                                                colors.brandBlueStart,
                                            inactiveTrackColor:
                                                colors.sliderTrackBg,
                                            thumbColor:
                                                PocketPodPalette.pureWhite,
                                            overlayColor: colors.brandBlueStart
                                                .withValues(alpha: 0.16),
                                            trackShape:
                                                const RoundedRectSliderTrackShape(),
                                            thumbShape:
                                                const RoundSliderThumbShape(
                                              enabledThumbRadius: 7.5,
                                              elevation: 3,
                                              pressedElevation: 5,
                                            ),
                                            overlayShape:
                                                const RoundSliderOverlayShape(
                                              overlayRadius: 15,
                                            ),
                                          ),
                                          child: Slider(
                                            value: gain,
                                            min: bandMin,
                                            max: bandMax,
                                            onChanged: (value) {
                                              final rounded =
                                                  (value * 2).round() / 2.0;
                                              setState(() {
                                                _draggingGains[i] = rounded;
                                              });
                                              ref
                                                  .read(audioControllerProvider)
                                                  .setEqualizerBandGain(
                                                    i,
                                                    rounded,
                                                  );
                                            },
                                            onChangeEnd: (value) async {
                                              final rounded =
                                                  (value * 2).round() / 2.0;
                                              await ref
                                                  .read(
                                                    settingsControllerProvider
                                                        .notifier,
                                                  )
                                                  .setEqBandGain(i, rounded);
                                              if (mounted) {
                                                setState(() {
                                                  _draggingGains.remove(i);
                                                });
                                              }
                                            },
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    band.label,
                                    maxLines: 1,
                                    softWrap: false,
                                    style: PocketPodTypography.microLabel(
                                      color: colors.textSecondary,
                                      weight: FontWeight.w600,
                                      tabular: true,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Horizontal Scrollable Preset Chips
              SectionLabel(
                title: 'Presets',
                trailingText:
                    isCustomActive ? 'Custom curve active' : 'Tap to apply',
              ),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: presetNames.length + (isCustomActive ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    if (isCustomActive && index == 0) {
                      return PocketPodChip(
                        label: 'Custom',
                        leadingIcon: Icons.tune_rounded,
                        primary: isEnabled,
                        height: 34,
                        horizontalPadding: 13,
                        iconSize: 15,
                        fontSize: 12,
                        onTap: () {},
                      );
                    }
                    final presetIndex = isCustomActive ? index - 1 : index;
                    final presetName = presetNames[presetIndex];
                    final gains = EqualizerState.builtInPresets[presetName]!;
                    final selected = activePreset == presetName;

                    return PocketPodChip(
                      label: presetName,
                      trailingIcon: selected ? Icons.check_rounded : null,
                      primary: selected && isEnabled,
                      height: 34,
                      horizontalPadding: 13,
                      iconSize: 15,
                      fontSize: 12,
                      onTap: () => _handleApplyPreset(presetName, gains),
                    );
                  },
                ),
              ),

              const SizedBox(height: 12),

              // 2-Column Preset Detail Cards (matching Stitch Equalizer 2026)
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: presetNames.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  mainAxisExtent: 48,
                ),
                itemBuilder: (context, index) {
                  final presetName = presetNames[index];
                  final descriptor =
                      EqualizerState.presetDescriptors[presetName] ?? '';
                  final gains = EqualizerState.builtInPresets[presetName]!;
                  final selected = activePreset == presetName && isEnabled;

                  return PocketPodCard(
                    selected: selected,
                    borderRadius: PocketPodRadii.cardSm,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    onTap: () => _handleApplyPreset(presetName, gains),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            presetName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PocketPodTypography.bodyMedium(
                              color: selected
                                  ? PocketPodPalette.pureWhite
                                  : colors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (selected)
                          const Icon(
                            Icons.check_rounded,
                            size: 16,
                            color: PocketPodPalette.pureWhite,
                          )
                        else
                          Text(
                            descriptor,
                            style: PocketPodTypography.microLabel(
                              color: colors.textSecondary,
                              weight: FontWeight.w500,
                              tabular: true,
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Smooth quadratic/cubic spline frequency response curve painter reflecting
/// the 5 live equalizer band gains.
class _EqResponseCurvePainter extends CustomPainter {
  const _EqResponseCurvePainter({
    required this.gains,
    required this.minDb,
    required this.maxDb,
    required this.enabled,
    required this.strokeColor,
    required this.gridColor,
    required this.dotFillColor,
  });

  final List<double> gains;
  final double minDb;
  final double maxDb;
  final bool enabled;
  final Color strokeColor;
  final Color gridColor;
  final Color dotFillColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (gains.isEmpty || size.width <= 0 || size.height <= 0) return;

    const topPad = 12.0;
    const bottomPad = 12.0;
    final usableHeight = (size.height - topPad - bottomPad).clamp(1.0, size.height);
    final midY = topPad + usableHeight / 2;

    // 1. Horizontal reference gridlines: dashed +max / -max, solid 0 dB
    final solidGridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.0;

    _drawDashedLine(canvas, Offset(0, topPad), Offset(size.width, topPad), solidGridPaint);
    canvas.drawLine(Offset(0, midY), Offset(size.width, midY), solidGridPaint);
    _drawDashedLine(
      canvas,
      Offset(0, topPad + usableHeight),
      Offset(size.width, topPad + usableHeight),
      solidGridPaint,
    );

    // 2. Compute band point coordinates aligned with the 5 equal-width slider columns
    final range = (maxDb - minDb).abs();
    final safeRange = range > 0.001 ? range : 24.0;
    final columnWidth = size.width / gains.length;

    final points = <Offset>[];
    for (var i = 0; i < gains.length; i++) {
      final x = columnWidth * (i + 0.5);
      final normalized = ((gains[i] - minDb) / safeRange).clamp(0.0, 1.0);
      final y = topPad + (1.0 - normalized) * usableHeight;
      points.add(Offset(x, y));

      // Subtle vertical frequency guide line
      canvas.drawLine(
        Offset(x, topPad),
        Offset(x, topPad + usableHeight),
        Paint()
          ..color = gridColor.withValues(alpha: 0.55)
          ..strokeWidth = 1.0,
      );
    }

    // 3. Build smooth spline path extending gently to edges
    final curvePath = Path();
    final leftAnchor = Offset(0, points.first.dy);
    final rightAnchor = Offset(size.width, points.last.dy);
    final allPoints = <Offset>[leftAnchor, ...points, rightAnchor];

    curvePath.moveTo(allPoints.first.dx, allPoints.first.dy);
    for (var i = 0; i < allPoints.length - 1; i++) {
      final p0 = allPoints[i];
      final p1 = allPoints[i + 1];
      final controlX = (p0.dx + p1.dx) / 2.0;
      curvePath.cubicTo(controlX, p0.dy, controlX, p1.dy, p1.dx, p1.dy);
    }

    // 4. Translucent vertical gradient area fill underneath curve
    final fillPath = Path.from(curvePath)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: enabled
            ? const [Color(0x38058CF5), Color(0x05015DE6)]
            : [
                strokeColor.withValues(alpha: 0.14),
                strokeColor.withValues(alpha: 0.01),
              ],
      ).createShader(Rect.fromLTWH(0, topPad, size.width, usableHeight + bottomPad));
    canvas.drawPath(fillPath, fillPaint);

    // 5. Crisp 2.4dp frequency curve stroke
    final strokePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(curvePath, strokePaint);

    // 6. Band node indicators
    final glowPaint = Paint()
      ..color = strokeColor.withValues(alpha: enabled ? 0.22 : 0.10);
    final fillDotPaint = Paint()..color = dotFillColor;
    final ringPaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;

    for (final pt in points) {
      canvas.drawCircle(pt, 7.5, glowPaint);
      canvas.drawCircle(pt, 4.2, fillDotPaint);
      canvas.drawCircle(pt, 4.2, ringPaint);
    }
  }

  void _drawDashedLine(Canvas canvas, Offset start, Offset end, Paint paint) {
    const dashWidth = 4.0;
    const dashSpace = 4.0;
    var currentX = start.dx;
    while (currentX < end.dx) {
      final nextX = math.min(currentX + dashWidth, end.dx);
      canvas.drawLine(Offset(currentX, start.dy), Offset(nextX, start.dy), paint);
      currentX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _EqResponseCurvePainter oldDelegate) {
    if (oldDelegate.enabled != enabled ||
        oldDelegate.minDb != minDb ||
        oldDelegate.maxDb != maxDb ||
        oldDelegate.strokeColor != strokeColor ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.dotFillColor != dotFillColor ||
        oldDelegate.gains.length != gains.length) {
      return true;
    }
    for (var i = 0; i < gains.length; i++) {
      if ((oldDelegate.gains[i] - gains[i]).abs() > 0.001) {
        return true;
      }
    }
    return false;
  }
}
