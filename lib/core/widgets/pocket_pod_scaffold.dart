import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/theme.dart';

/// Edge-to-edge PocketPod canvas with subtle Stitch ambient radial mesh lighting
/// and smooth 220ms Daylight / Smoked Charcoal transitions.
class PocketPodScaffold extends StatelessWidget {
  const PocketPodScaffold({
    super.key,
    required this.body,
    this.topBar,
    this.bottomNavigationBar,
    this.immersive = false,
    this.extendBody = false,
  });

  final Widget body;
  final Widget? topBar;
  final Widget? bottomNavigationBar;

  /// Uses the deeper `#0E0F13` obsidian-charcoal stage and centered radial glow
  /// used on Now Playing and Up Next Queue.
  final bool immersive;

  /// When true, body flows behind [bottomNavigationBar].
  final bool extendBody;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final baseBg = immersive ? colors.canvasImmersive : colors.canvas;
    final primaryGlow =
        immersive ? colors.meshImmersivePrimary : colors.meshPrimary;
    final secondaryGlow =
        immersive ? colors.meshImmersiveSecondary : colors.meshSecondary;

    final primaryCenter =
        immersive ? const Alignment(0.0, -0.52) : const Alignment(-0.76, -0.88);
    final primaryRadius = immersive ? 0.85 : 0.72;
    final secondaryCenter =
        immersive ? const Alignment(0.70, -0.84) : const Alignment(0.76, -0.64);
    final secondaryRadius = immersive ? 0.70 : 0.74;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayStyleFor(colors.brightness),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: extendBody,
        bottomNavigationBar: bottomNavigationBar,
        body: AnimatedContainer(
          duration: PocketPodMotion.themeCrossfade,
          curve: PocketPodMotion.standardCurve,
          color: baseBg,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Ambient radial mesh glow 1
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: primaryCenter,
                      radius: primaryRadius,
                      colors: [
                        primaryGlow,
                        primaryGlow.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              // Ambient radial mesh glow 2
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: secondaryCenter,
                      radius: secondaryRadius,
                      colors: [
                        secondaryGlow,
                        secondaryGlow.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              // Main vertical layout
              if (topBar != null)
                Column(
                  children: [
                    topBar!,
                    Expanded(child: body),
                  ],
                )
              else
                body,
            ],
          ),
        ),
      ),
    );
  }
}
