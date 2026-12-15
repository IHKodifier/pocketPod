import 'package:flutter/foundation.dart';

/// User theme selection for PocketPod.
enum AppThemePreference {
  light,
  charcoal,
  system,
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
        listEquals(other.eqBandGains, eqBandGains);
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
      );

  @override
  String toString() =>
      'AppSettings(theme: ${themePreference.name}, gapless: $gaplessPlayback, replayGain: $replayGainEnabled, seekStep: ${seekStepSeconds}s, demo: $demoLibraryEnabled, eq: $eqEnabled/$eqPresetName)';
}
