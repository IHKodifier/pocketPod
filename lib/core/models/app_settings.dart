import 'package:flutter/foundation.dart';

/// User theme selection for PocketPod.
enum AppThemePreference {
  light,
  charcoal,
  system,
}

/// Tactile feedback intensity for PocketPod media control buttons.
enum HapticIntensity {
  low,
  mid,
  high;

  /// Human-readable label shown in Settings Hub.
  String get label => switch (this) {
        HapticIntensity.low => 'Low',
        HapticIntensity.mid => 'Mid',
        HapticIntensity.high => 'High',
      };
}

/// Immutable user preferences persisted locally via SharedPreferences.
@immutable
class AppSettings {
  const AppSettings({
    this.themePreference = AppThemePreference.system,
    this.usbSdAutoScan = true,
    this.gaplessPlayback = true,
    this.replayGainEnabled = true,
    this.seekStepSeconds = 10,
    this.demoLibraryEnabled = true,
    this.eqEnabled = false,
    this.eqPresetName = 'Flat',
    this.eqBandGains = const [0.0, 0.0, 0.0, 0.0, 0.0],
    this.rememberTrackPosition = true,
    this.hapticFeedbackEnabled = true,
    this.hapticIntensity = HapticIntensity.mid,
    this.hasCompletedInitialDemoSeed = false,
  });

  static const List<int> allowedSeekSteps = [5, 10, 15, 30];

  final AppThemePreference themePreference;
  final bool usbSdAutoScan;
  final bool gaplessPlayback;
  final bool replayGainEnabled;
  final int seekStepSeconds;
  final bool demoLibraryEnabled;
  final bool eqEnabled;
  final String eqPresetName;
  final List<double> eqBandGains;
  final bool rememberTrackPosition;
  final bool hapticFeedbackEnabled;
  final HapticIntensity hapticIntensity;
  final bool hasCompletedInitialDemoSeed;

  AppSettings copyWith({
    AppThemePreference? themePreference,
    bool? usbSdAutoScan,
    bool? gaplessPlayback,
    bool? replayGainEnabled,
    int? seekStepSeconds,
    bool? demoLibraryEnabled,
    bool? eqEnabled,
    String? eqPresetName,
    List<double>? eqBandGains,
    bool? rememberTrackPosition,
    bool? hapticFeedbackEnabled,
    HapticIntensity? hapticIntensity,
    bool? hasCompletedInitialDemoSeed,
  }) {
    final nextSeekStep = seekStepSeconds ?? this.seekStepSeconds;
    return AppSettings(
      themePreference: themePreference ?? this.themePreference,
      usbSdAutoScan: usbSdAutoScan ?? this.usbSdAutoScan,
      gaplessPlayback: gaplessPlayback ?? this.gaplessPlayback,
      replayGainEnabled: replayGainEnabled ?? this.replayGainEnabled,
      seekStepSeconds:
          allowedSeekSteps.contains(nextSeekStep) ? nextSeekStep : 10,
      demoLibraryEnabled: demoLibraryEnabled ?? this.demoLibraryEnabled,
      eqEnabled: eqEnabled ?? this.eqEnabled,
      eqPresetName: eqPresetName ?? this.eqPresetName,
      eqBandGains: eqBandGains ?? this.eqBandGains,
      rememberTrackPosition:
          rememberTrackPosition ?? this.rememberTrackPosition,
      hapticFeedbackEnabled:
          hapticFeedbackEnabled ?? this.hapticFeedbackEnabled,
      hapticIntensity: hapticIntensity ?? this.hapticIntensity,
      hasCompletedInitialDemoSeed:
          hasCompletedInitialDemoSeed ?? this.hasCompletedInitialDemoSeed,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppSettings &&
        other.themePreference == themePreference &&
        other.usbSdAutoScan == usbSdAutoScan &&
        other.gaplessPlayback == gaplessPlayback &&
        other.replayGainEnabled == replayGainEnabled &&
        other.seekStepSeconds == seekStepSeconds &&
        other.demoLibraryEnabled == demoLibraryEnabled &&
        other.eqEnabled == eqEnabled &&
        other.eqPresetName == eqPresetName &&
        listEquals(other.eqBandGains, eqBandGains) &&
        other.rememberTrackPosition == rememberTrackPosition &&
        other.hapticFeedbackEnabled == hapticFeedbackEnabled &&
        other.hapticIntensity == hapticIntensity &&
        other.hasCompletedInitialDemoSeed == hasCompletedInitialDemoSeed;
  }

  @override
  int get hashCode => Object.hash(
        themePreference,
        usbSdAutoScan,
        gaplessPlayback,
        replayGainEnabled,
        seekStepSeconds,
        demoLibraryEnabled,
        eqEnabled,
        eqPresetName,
        Object.hashAll(eqBandGains),
        rememberTrackPosition,
        hapticFeedbackEnabled,
        hapticIntensity,
        hasCompletedInitialDemoSeed,
      );

  @override
  String toString() =>
      'AppSettings(theme: ${themePreference.name}, gapless: $gaplessPlayback, replayGain: $replayGainEnabled, seekStep: ${seekStepSeconds}s, demo: $demoLibraryEnabled, eq: $eqEnabled/$eqPresetName, rememberPos: $rememberTrackPosition, haptics: $hapticFeedbackEnabled/${hapticIntensity.name}, seeded: $hasCompletedInitialDemoSeed)';
}
