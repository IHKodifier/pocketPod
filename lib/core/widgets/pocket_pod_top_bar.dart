import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../theme/theme.dart';
import 'pocket_pod_controls.dart';

/// Frosted Stitch top app bar supporting:
/// - Root library mode (Settings + Search circular chips)
/// - Drill-down mode (Back arrow + parent breadcrumb, or `‹ Library` pill)
/// - Compact Now Playing mode (56 dp single-row with centered queue/format info)
/// - Quick Daylight / Smoked Charcoal theme toggle pill
/// - Signature Apple Blue 2026 `Now Playing >` pill or custom trailing action
class PocketPodTopBar extends StatelessWidget {
  const PocketPodTopBar({
    super.key,
    this.title,
    this.titleBadge,
    this.subtitle,
    this.trailingTitleText,
    this.trailingTitleWidget,
    this.leading,
    this.onBack,
    this.backLabel,
    this.pillBackButton = false,
    this.onSettingsTap,
    this.onSearchTap,
    this.showThemeToggle = true,
    this.onToggleTheme,
    this.showNowPlaying = false,
    this.onNowPlayingTap,
    this.trailingAction,
    this.bottomChild,
    this.immersive = false,
    this.compact = false,
    this.bottomPadding,
  });

  /// Page display title (26 sp Bold in standard mode; centered 12 sp SemiBold in compact mode).
  final String? title;

  /// Optional baseline-aligned count/badge next to [title] (e.g. `486 tracks`).
  final String? titleBadge;

  /// Optional secondary caption beneath [title] (standard or compact mode).
  final String? subtitle;

  /// Optional right-aligned metadata caption in Row 2 (e.g. `7 Artists · FLAC`, `PocketPod · v1.0`).
  final String? trailingTitleText;

  /// Optional right-aligned action widget in Row 2 (e.g. `+ New`, `Sort A–Z`, `Shuffle All`).
  final Widget? trailingTitleWidget;

  /// Custom leading widget override.
  final Widget? leading;

  /// When non-null, renders a Back navigation control on the left.
  final VoidCallback? onBack;

  /// Breadcrumb label next to the back arrow (e.g. `Artists`, `Library`, `Settings`).
  final String? backLabel;

  /// Renders a pill chip back button (`‹ Library`) used on Global Search Results.
  final bool pillBackButton;

  /// Root-tab Settings icon button callback.
  final VoidCallback? onSettingsTap;

  /// Root-tab Search icon button callback.
  final VoidCallback? onSearchTap;

  /// Displays the quick `Charcoal` / `Daylight` theme toggle pill.
  final bool showThemeToggle;

  /// Optional override for theme toggling; when omitted, automatically toggles
  /// [settingsControllerProvider] when inside a [ProviderScope].
  final VoidCallback? onToggleTheme;

  /// Shows the signature Apple Blue 2026 `Now Playing >` pill when true
  /// and [trailingAction] is null.
  final bool showNowPlaying;

  /// Callback when tapping the `Now Playing >` pill.
  final VoidCallback? onNowPlayingTap;

  /// Screen-specific trailing action replacing `Now Playing >` (e.g. `Add Folder`,
  /// Master EQ switch, `Clear`, or Now Playing Queue button).
  final Widget? trailingAction;

  /// Optional expanded content inside the frosted top chrome (e.g. Detail Hero
  /// header, inline Quick Search bar, or Search Scope chips).
  final Widget? bottomChild;

  /// Uses translucent obsidian-charcoal top bar styling (Now Playing / Up Next).
  final bool immersive;

  /// Compact 56 dp single-row layout used on Now Playing.
  final bool compact;

  /// Optional bottom padding override.
  final double? bottomPadding;

  void _handleThemeToggle(BuildContext context, Brightness currentBrightness) {
    if (onToggleTheme != null) {
      onToggleTheme!();
      return;
    }
    try {
      final container = ProviderScope.containerOf(context, listen: false);
      container
          .read(settingsControllerProvider.notifier)
          .toggleQuickTheme(currentBrightness: currentBrightness);
    } catch (_) {
      // Rendered outside a ProviderScope without a custom callback.
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final bg = immersive ? colors.topBarImmersiveBg : colors.topBarBg;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: AnimatedContainer(
          duration: PocketPodMotion.themeCrossfade,
          curve: PocketPodMotion.standardCurve,
          decoration: BoxDecoration(
            color: bg,
            border: Border(
              bottom: BorderSide(color: colors.topBarBorder, width: 1),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: compact
                ? _buildCompactBar(context, colors)
                : _buildStandardBar(context, colors),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactBar(BuildContext context, PocketPodColors colors) {
    return SizedBox(
      height: 56,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: PocketPodSpacing.space12,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxRightWidth = (constraints.maxWidth * 0.46).clamp(
              110.0,
              220.0,
            );
            return Row(
              children: [
                _buildLeadingSlot(context, colors, compactMode: true),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (title != null)
                        Text(
                          title!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: subtitle == null
                              ? PocketPodTypography.cardTitleLarge(
                                  color: colors.textPrimary,
                                  weight: FontWeight.w700,
                                ).copyWith(letterSpacing: -0.2)
                              : PocketPodTypography.captionMeta(
                                  color: colors.textPrimary,
                                  weight: FontWeight.w600,
                                  letterSpacing: 0.2,
                                  tabular: true,
                                ),
                        ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 1),
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PocketPodTypography.tinyBadge(
                            color: colors.textSecondary,
                            weight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxRightWidth),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (showThemeToggle)
                          _buildThemePill(context, colors, compactSize: true),
                        if (trailingAction != null) ...[
                          if (showThemeToggle) const SizedBox(width: 6),
                          trailingAction!,
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildStandardBar(BuildContext context, PocketPodColors colors) {
    final resolvedBottomPadding =
        bottomPadding ?? (bottomChild != null ? 10.0 : 12.0);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        PocketPodSpacing.space12,
        PocketPodSpacing.space6,
        PocketPodSpacing.space12,
        resolvedBottomPadding,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Row 1 — Utility bar (never overflows even on compact 360px widths)
          LayoutBuilder(
            builder: (context, constraints) {
              final hasTwoRootButtons =
                  leading == null &&
                  onBack == null &&
                  onSettingsTap != null &&
                  onSearchTap != null;
              final reservedLeading = hasTwoRootButtons ? 84.0 : 48.0;
              final maxRightWidth =
                  (constraints.maxWidth - reservedLeading).clamp(120.0, 400.0);
              final hasRightControls =
                  showThemeToggle || trailingAction != null || showNowPlaying;

              return Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _buildLeadingSlot(
                        context,
                        colors,
                        compactMode: false,
                      ),
                    ),
                  ),
                  if (hasRightControls) ...[
                    const SizedBox(width: 6),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxRightWidth),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (showThemeToggle)
                              _buildThemePill(
                                context,
                                colors,
                                compactSize: immersive,
                              ),
                            if (trailingAction != null) ...[
                              if (showThemeToggle) const SizedBox(width: 6),
                              trailingAction!,
                            ] else if (showNowPlaying) ...[
                              if (showThemeToggle) const SizedBox(width: 6),
                              _buildNowPlayingPill(),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),

          // Row 2 — Page title row
          if (title != null) ...[
            const SizedBox(height: PocketPodSpacing.space8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                crossAxisAlignment: trailingTitleWidget != null
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Flexible(
                              child: Text(
                                title!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PocketPodTypography.displayTitle(
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            if (titleBadge != null) ...[
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  titleBadge!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: PocketPodTypography.captionMeta(
                                    color: colors.textSecondary,
                                    weight: FontWeight.w500,
                                    tabular: true,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: PocketPodTypography.captionMeta(
                              color: colors.textSecondary,
                              weight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (trailingTitleWidget != null) ...[
                    const SizedBox(width: 8),
                    trailingTitleWidget!,
                  ] else if (trailingTitleText != null) ...[
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 190),
                      child: Text(
                        trailingTitleText!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PocketPodTypography.captionMeta(
                          color: colors.textSecondary,
                          weight: FontWeight.w500,
                          tabular: true,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          // Optional expanded bottom content (Hero header / Search input / Chips)
          if (bottomChild != null) ...[
            const SizedBox(height: PocketPodSpacing.space8),
            bottomChild!,
          ],
        ],
      ),
    );
  }

  Widget _buildLeadingSlot(
    BuildContext context,
    PocketPodColors colors, {
    required bool compactMode,
  }) {
    if (leading != null) return leading!;

    if (onBack != null) {
      if (pillBackButton) {
        return PocketPodChip(
          label: backLabel ?? 'Library',
          leadingIcon: Icons.chevron_left_rounded,
          height: 34,
          horizontalPadding: 10,
          iconSize: 18,
          fontSize: 12,
          immersive: immersive,
          onTap: onBack,
        );
      }

      return GestureDetector(
        onTap: onBack,
        behavior: HitTestBehavior.opaque,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PocketPodChip.icon(
              icon: Icons.arrow_back_rounded,
              size: compactMode ? 38 : 36,
              iconSize: 21,
              immersive: immersive,
              tooltip: 'Back',
              onTap: onBack,
            ),
            if (!compactMode && backLabel != null && backLabel!.isNotEmpty) ...[
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  backLabel!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.bodyMedium(
                    color: colors.textSecondary,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (onSettingsTap != null || onSearchTap != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onSettingsTap != null)
            PocketPodChip.icon(
              icon: Icons.settings_outlined,
              size: 36,
              iconSize: 19,
              immersive: immersive,
              tooltip: 'Settings',
              onTap: onSettingsTap,
            ),
          if (onSettingsTap != null && onSearchTap != null)
            const SizedBox(width: PocketPodSpacing.space6),
          if (onSearchTap != null)
            PocketPodChip.icon(
              icon: Icons.search_rounded,
              size: 36,
              iconSize: 19,
              immersive: immersive,
              tooltip: 'Search library',
              onTap: onSearchTap,
            ),
        ],
      );
    }

    return const SizedBox(width: 36);
  }

  Widget _buildThemePill(
    BuildContext context,
    PocketPodColors colors, {
    required bool compactSize,
  }) {
    final label = colors.isDark ? 'Daylight' : 'Charcoal';
    final dotSize = compactSize ? 7.0 : 8.0;

    return PocketPodChip(
      label: label,
      height: compactSize ? 30 : 32,
      horizontalPadding: compactSize ? 9 : 10,
      fontSize: compactSize ? 11 : 11.5,
      immersive: immersive,
      tooltip: colors.isDark
          ? 'Switch to Daylight theme'
          : 'Switch to Smoked Charcoal theme',
      leadingWidget: Container(
        width: dotSize,
        height: dotSize,
        decoration: BoxDecoration(
          color: colors.themeDotColor,
          shape: BoxShape.circle,
        ),
      ),
      onTap: () => _handleThemeToggle(context, colors.brightness),
    );
  }

  Widget _buildNowPlayingPill() {
    return PocketPodChip(
      label: 'Now Playing',
      leadingIcon: Icons.equalizer_rounded,
      trailingIcon: Icons.chevron_right_rounded,
      primary: true,
      height: 32,
      horizontalPadding: 10,
      iconSize: 15,
      fontSize: 11.5,
      tooltip: 'Open Now Playing',
      onTap: onNowPlayingTap,
    );
  }
}
