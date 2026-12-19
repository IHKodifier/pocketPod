import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_info.dart';
import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';

/// PocketPod Settings Hub screen matching the 2026 Stitch Daylight & Smoked
/// Charcoal designs with v1.0 adaptations (`PocketPod · v1.0`, 5-band EQ,
/// Demo Library toggle, and 3-way Theme Mode selector).
class SettingsHubScreen extends ConsumerStatefulWidget {
  const SettingsHubScreen({super.key});

  @override
  ConsumerState<SettingsHubScreen> createState() => _SettingsHubScreenState();
}

class _SettingsHubScreenState extends ConsumerState<SettingsHubScreen> {
  bool _isTogglingDemo = false;

  void _handleBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go('/artists');
      }
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _pushRoute(BuildContext context, String route) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push(route);
    }
  }

  Future<void> _handleToggleDemoLibrary(bool enabled) async {
    if (_isTogglingDemo) return;
    setState(() => _isTogglingDemo = true);
    try {
      await ref
          .read(settingsControllerProvider.notifier)
          .setDemoLibraryEnabled(enabled);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not update Demo Library: $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isTogglingDemo = false);
      }
    }
  }

  Future<void> _cycleSeekStep() async {
    await ref.read(settingsControllerProvider.notifier).cycleSeekStepSeconds();
  }

  Future<void> _selectHapticIntensity(HapticIntensity intensity) async {
    await ref
        .read(settingsControllerProvider.notifier)
        .setHapticIntensity(intensity);
    switch (intensity) {
      case HapticIntensity.low:
        HapticFeedback.selectionClick();
      case HapticIntensity.mid:
        HapticFeedback.lightImpact();
      case HapticIntensity.high:
        HapticFeedback.heavyImpact();
    }
  }

  Future<void> _showSeekStepPicker(int currentSeconds) async {
    final colors = context.pocketPodColors;
    final selected = await showModalBottomSheet<int>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              PocketPodSpacing.space16,
              PocketPodSpacing.space4,
              PocketPodSpacing.space16,
              PocketPodSpacing.space16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Seek Step Interval',
                  style: PocketPodTypography.cardTitleLarge(
                    color: colors.textPrimary,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: PocketPodSpacing.space4),
                Text(
                  'Choose how far forward and backward skip buttons jump.',
                  style: PocketPodTypography.captionMeta(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: PocketPodSpacing.space12),
                PocketPodGroupedCard(
                  showShadow: false,
                  children: [
                    for (final step in AppSettings.allowedSeekSteps)
                      InkWell(
                        onTap: () => Navigator.of(sheetContext).pop(step),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: PocketPodSpacing.space14,
                            vertical: PocketPodSpacing.space12,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${step}s / ${step}s',
                                  style: PocketPodTypography.bodyMedium(
                                    color: colors.textPrimary,
                                    weight: step == currentSeconds
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    tabular: true,
                                  ),
                                ),
                              ),
                              if (step == currentSeconds)
                                Icon(
                                  Icons.check_rounded,
                                  size: 20,
                                  color: colors.accentText,
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted) return;
    if (selected != null && selected != currentSeconds) {
      await ref
          .read(settingsControllerProvider.notifier)
          .setSeekStepSeconds(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final settings = ref.watch(settingsControllerProvider);
    final foldersAsync = ref.watch(watchedFoldersProvider);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    final watchedFoldersSubtitle = foldersAsync.when(
      data: (folders) {
        final activeFolders = folders.where((f) => f.isEnabled);
        final activeCount = activeFolders.length;
        final indexedTracks = activeFolders.fold<int>(
          0,
          (sum, f) => sum + f.trackCount,
        );
        final trackWord = indexedTracks == 1 ? 'track' : 'tracks';
        return '$activeCount active · ${_formatCount(indexedTracks)} $trackWord indexed';
      },
      loading: () => 'Loading watched folders…',
      error: (_, _) => '0 active · 0 tracks indexed',
    );

    final eqPresetLabel = settings.eqPresetName.trim().isEmpty
        ? 'Flat'
        : settings.eqPresetName;

    return PocketPodScaffold(
      topBar: PocketPodTopBar(
        onBack: () => _handleBack(context),
        backLabel: 'Library',
        showThemeToggle: true,
        showNowPlaying: true,
        onNowPlayingTap: () => _pushRoute(context, '/now-playing'),
        title: 'Settings',
        trailingTitleText: PocketPodAppInfo.headerVersionLabel,
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          PocketPodSpacing.space16,
          PocketPodSpacing.space12,
          PocketPodSpacing.space16,
          PocketPodSpacing.space16 + bottomInset,
        ),
        children: [
          // Section 1 — Library & Storage
          const SectionLabel(title: 'Library & Storage'),
          PocketPodGroupedCard(
            children: [
              _SettingsRow(
                icon: Icons.folder_open_rounded,
                iconGradient: PocketPodSwatches.appleBlue,
                title: 'Watched Folders',
                subtitle: watchedFoldersSubtitle,
                subtitleTabular: true,
                onTap: () => _pushRoute(context, '/settings/folders'),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: colors.textSecondary,
                ),
              ),
              _SettingsRow(
                icon: Icons.usb_rounded,
                iconGradient: PocketPodSwatches.steelBlue,
                title: 'USB / SD Auto-Scan',
                subtitle: 'Sync new files dropped from laptop',
                onTap: () => ref
                    .read(settingsControllerProvider.notifier)
                    .setUsbSdAutoScan(!settings.usbSdAutoScan),
                trailing: PocketPodSwitch(
                  value: settings.usbSdAutoScan,
                  semanticLabel: 'USB / SD Auto-Scan',
                  onChanged: (value) => ref
                      .read(settingsControllerProvider.notifier)
                      .setUsbSdAutoScan(value),
                ),
              ),
              _SettingsRow(
                icon: Icons.library_music_outlined,
                iconGradient: PocketPodSwatches.deepSlate,
                title: 'Demo Library',
                subtitle: 'Built-in playable sample tracks',
                onTap: _isTogglingDemo
                    ? null
                    : () => _handleToggleDemoLibrary(
                          !settings.demoLibraryEnabled,
                        ),
                trailing: PocketPodSwitch(
                  value: settings.demoLibraryEnabled,
                  semanticLabel: 'Demo Library',
                  onChanged:
                      _isTogglingDemo ? null : _handleToggleDemoLibrary,
                ),
              ),
            ],
          ),

          const SizedBox(height: PocketPodSpacing.space14),

          // Section 2 — Playback & Audio
          const SectionLabel(title: 'Playback & Audio'),
          PocketPodGroupedCard(
            children: [
              _SettingsRow(
                icon: Icons.graphic_eq_rounded,
                iconGradient: PocketPodSwatches.deepSlate,
                title: 'Equalizer (EQ)',
                subtitle: '5-band · Rock, Acoustic, Flat',
                onTap: () => _pushRoute(context, '/equalizer'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _SettingsPillBadge(
                      label: eqPresetLabel,
                      accent: settings.eqEnabled,
                    ),
                    const SizedBox(width: PocketPodSpacing.space6),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: colors.textSecondary,
                    ),
                  ],
                ),
              ),
              _SettingsRow(
                icon: Icons.all_inclusive_rounded,
                iconGradient: PocketPodSwatches.smokedCharcoal,
                title: 'Gapless Playback',
                subtitle: 'Seamless live & concept albums',
                onTap: () => ref
                    .read(settingsControllerProvider.notifier)
                    .setGaplessPlayback(!settings.gaplessPlayback),
                trailing: PocketPodSwitch(
                  value: settings.gaplessPlayback,
                  semanticLabel: 'Gapless Playback',
                  onChanged: (value) => ref
                      .read(settingsControllerProvider.notifier)
                      .setGaplessPlayback(value),
                ),
              ),
              _SettingsRow(
                icon: Icons.volume_up_rounded,
                iconGradient: PocketPodSwatches.steelBlue,
                title: 'Sound Check (ReplayGain)',
                subtitle: 'Normalize volume across tracks',
                onTap: () => ref
                    .read(settingsControllerProvider.notifier)
                    .setReplayGainEnabled(!settings.replayGainEnabled),
                trailing: PocketPodSwitch(
                  value: settings.replayGainEnabled,
                  semanticLabel: 'Sound Check (ReplayGain)',
                  onChanged: (value) => ref
                      .read(settingsControllerProvider.notifier)
                      .setReplayGainEnabled(value),
                ),
              ),
              _SettingsRow(
                icon: Icons.forward_10_rounded,
                iconGradient: PocketPodSwatches.appleBlue,
                title: 'Seek Step Interval',
                subtitle: 'Forward & backward skip buttons',
                onTap: _cycleSeekStep,
                onLongPress: () => _showSeekStepPicker(
                  settings.seekStepSeconds,
                ),
                trailing: _SettingsPillBadge(
                  label:
                      '${settings.seekStepSeconds}s / ${settings.seekStepSeconds}s',
                  accent: true,
                ),
              ),
              _SettingsRow(
                icon: Icons.history_rounded,
                iconGradient: PocketPodSwatches.deepCobalt,
                title: 'Remember Playback Position',
                subtitle: 'Resume each track from where you last paused it',
                onTap: () => ref
                    .read(settingsControllerProvider.notifier)
                    .setRememberTrackPosition(!settings.rememberTrackPosition),
                trailing: PocketPodSwitch(
                  value: settings.rememberTrackPosition,
                  semanticLabel: 'Remember Playback Position',
                  onChanged: (value) => ref
                      .read(settingsControllerProvider.notifier)
                      .setRememberTrackPosition(value),
                ),
              ),
            ],
          ),

          const SizedBox(height: PocketPodSpacing.space14),

          // Section 3 — Appearance & Controls
          const SectionLabel(title: 'Appearance & Controls'),
          PocketPodGroupedCard(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  PocketPodSpacing.space14,
                  PocketPodSpacing.space12,
                  PocketPodSpacing.space14,
                  PocketPodSpacing.space12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const _SettingsIconBadge(
                          icon: Icons.contrast_rounded,
                          gradient: PocketPodSwatches.zincGraphite,
                        ),
                        const SizedBox(width: PocketPodSpacing.space12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Theme Mode',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PocketPodTypography.bodyMedium(
                                  color: colors.textPrimary,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: PocketPodSpacing.space2),
                              Text(
                                'Syncs with the top-bar quick switch',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PocketPodTypography.microLabel(
                                  color: colors.textSecondary,
                                  weight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: PocketPodSpacing.space10),
                    PocketPodSegmentedControl<AppThemePreference>(
                      selected: settings.themePreference,
                      onChanged: (preference) => ref
                          .read(settingsControllerProvider.notifier)
                          .setThemePreference(preference),
                      options: const [
                        PocketPodSegmentOption(
                          value: AppThemePreference.light,
                          label: 'Light',
                        ),
                        PocketPodSegmentOption(
                          value: AppThemePreference.charcoal,
                          label: 'Charcoal',
                        ),
                        PocketPodSegmentOption(
                          value: AppThemePreference.system,
                          label: 'System',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              _SettingsRow(
                icon: Icons.vibration_rounded,
                iconGradient: PocketPodSwatches.steelBlue,
                title: 'Media Button Haptics',
                subtitle:
                    'Tactile feedback on media buttons only · off saves battery',
                onTap: () => ref
                    .read(settingsControllerProvider.notifier)
                    .setHapticFeedbackEnabled(!settings.hapticFeedbackEnabled),
                trailing: PocketPodSwitch(
                  value: settings.hapticFeedbackEnabled,
                  semanticLabel: 'Media Button Haptics',
                  onChanged: (value) => ref
                      .read(settingsControllerProvider.notifier)
                      .setHapticFeedbackEnabled(value),
                ),
              ),
              AnimatedOpacity(
                opacity: settings.hapticFeedbackEnabled ? 1.0 : 0.42,
                duration: PocketPodMotion.rowSelection,
                child: IgnorePointer(
                  ignoring: !settings.hapticFeedbackEnabled,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      PocketPodSpacing.space14,
                      PocketPodSpacing.space12,
                      PocketPodSpacing.space14,
                      PocketPodSpacing.space12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Haptic Intensity',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PocketPodTypography.bodyMedium(
                                  color: colors.textPrimary,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (!settings.hapticFeedbackEnabled)
                              Text(
                                'Disabled',
                                style: PocketPodTypography.microLabel(
                                  color: colors.textSecondary,
                                  weight: FontWeight.w500,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: PocketPodSpacing.space10),
                        PocketPodSegmentedControl<HapticIntensity>(
                          selected: settings.hapticIntensity,
                          onChanged: _selectHapticIntensity,
                          options: const [
                            PocketPodSegmentOption(
                              value: HapticIntensity.low,
                              label: 'Low',
                            ),
                            PocketPodSegmentOption(
                              value: HapticIntensity.mid,
                              label: 'Mid',
                            ),
                            PocketPodSegmentOption(
                              value: HapticIntensity.high,
                              label: 'High',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: PocketPodSpacing.space14),

          // Section 4 — About
          const SectionLabel(title: 'About'),
          PocketPodGroupedCard(
            children: [
              _SettingsRow(
                icon: Icons.info_outline_rounded,
                iconGradient: PocketPodSwatches.appleBlue,
                title: 'About PocketPod',
                subtitle: 'Author, source code, privacy & GPL v3.0',
                onTap: () => _pushRoute(context, '/settings/about'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const _SettingsPillBadge(
                      label: PocketPodAppInfo.versionTag,
                      accent: true,
                    ),
                    const SizedBox(width: PocketPodSpacing.space6),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: colors.textSecondary,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: PocketPodSpacing.space16),

          // Local-first privacy footer
          Center(
            child: Padding(
              padding: const EdgeInsets.only(
                top: PocketPodSpacing.space2,
                bottom: PocketPodSpacing.space8,
              ),
              child: Text(
                '100% Local · No Account Required',
                style: PocketPodTypography.microLabel(
                  color: colors.textSecondary,
                  weight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.iconGradient,
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.onTap,
    this.onLongPress,
    this.subtitleTabular = false,
  });

  final IconData icon;
  final LinearGradient iconGradient;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool subtitleTabular;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        splashColor: colors.accentText.withValues(alpha: 0.08),
        highlightColor: colors.elevatedSurface.withValues(alpha: 0.55),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: PocketPodSpacing.space14,
            vertical: 11,
          ),
          child: Row(
            children: [
              _SettingsIconBadge(icon: icon, gradient: iconGradient),
              const SizedBox(width: PocketPodSpacing.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PocketPodTypography.bodyMedium(
                        color: colors.textPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: PocketPodSpacing.space2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PocketPodTypography.microLabel(
                        color: colors.textSecondary,
                        weight: FontWeight.w400,
                        tabular: subtitleTabular,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: PocketPodSpacing.space8),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsIconBadge extends StatelessWidget {
  const _SettingsIconBadge({
    required this.icon,
    required this.gradient,
  });

  final IconData icon;
  final LinearGradient gradient;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(PocketPodRadii.md),
      ),
      child: Icon(
        icon,
        size: 18,
        color: PocketPodPalette.pureWhite,
      ),
    );
  }
}

class _SettingsPillBadge extends StatelessWidget {
  const _SettingsPillBadge({
    required this.label,
    this.accent = true,
  });

  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: accent ? colors.badgeBg : colors.sdBadgeBg,
        borderRadius: BorderRadius.circular(PocketPodRadii.full),
      ),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        style: PocketPodTypography.microLabel(
          color: accent ? colors.badgeText : colors.sdBadgeText,
          weight: FontWeight.w600,
          tabular: true,
        ),
      ),
    );
  }
}

String _formatCount(int value) {
  final raw = value.toString();
  if (raw.length <= 3) return raw;
  final buffer = StringBuffer();
  final firstGroup = raw.length % 3;
  if (firstGroup > 0) {
    buffer.write(raw.substring(0, firstGroup));
    if (firstGroup < raw.length) buffer.write(',');
  }
  for (var i = firstGroup; i < raw.length; i += 3) {
    buffer.write(raw.substring(i, i + 3));
    if (i + 3 < raw.length) buffer.write(',');
  }
  return buffer.toString();
}
