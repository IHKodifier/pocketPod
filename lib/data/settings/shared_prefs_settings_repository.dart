import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/contracts/settings_repository.dart';
import '../../core/models/models.dart';

/// SharedPreferences-backed implementation of [SettingsRepository].
class SharedPrefsSettingsRepository implements SettingsRepository {
  SharedPrefsSettingsRepository({this._preferences});

  static const String _keyThemePreference = 'pocketpod.theme_preference';
  static const String _keyUsbSdAutoScan = 'pocketpod.usb_sd_auto_scan';
  static const String _keyGaplessPlayback = 'pocketpod.gapless_playback';
  static const String _keyReplayGainEnabled = 'pocketpod.replay_gain_enabled';
  static const String _keySeekStepSeconds = 'pocketpod.seek_step_seconds';
  static const String _keyDemoLibraryEnabled = 'pocketpod.demo_library_enabled';
  static const String _keyEqEnabled = 'pocketpod.eq_enabled';
  static const String _keyEqPresetName = 'pocketpod.eq_preset_name';
  static const String _keyEqBandGains = 'pocketpod.eq_band_gains';
  static const String _keyRememberTrackPosition =
      'pocketpod.remember_track_position';
  static const String _keyHapticFeedbackEnabled =
      'pocketpod.haptic_feedback_enabled';
  static const String _keyHapticIntensity = 'pocketpod.haptic_intensity';
  static const String _keyHasCompletedInitialDemoSeed =
      'pocketpod.has_completed_initial_demo_seed';

  static const List<String> _allKeys = [
    _keyThemePreference,
    _keyUsbSdAutoScan,
    _keyGaplessPlayback,
    _keyReplayGainEnabled,
    _keySeekStepSeconds,
    _keyDemoLibraryEnabled,
    _keyEqEnabled,
    _keyEqPresetName,
    _keyEqBandGains,
    _keyRememberTrackPosition,
    _keyHapticFeedbackEnabled,
    _keyHapticIntensity,
    _keyHasCompletedInitialDemoSeed,
  ];

  SharedPreferences? _preferences;
  final StreamController<AppSettings> _controller =
      StreamController<AppSettings>.broadcast();

  Future<SharedPreferences> get _prefs async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  @override
  Future<AppSettings> loadSettings() async {
    final prefs = await _prefs;
    const defaults = AppSettings();

    final themeName = prefs.getString(_keyThemePreference);
    final themePreference = AppThemePreference.values.firstWhere(
      (value) => value.name == themeName,
      orElse: () => defaults.themePreference,
    );

    final rawSeekStep =
        prefs.getInt(_keySeekStepSeconds) ?? defaults.seekStepSeconds;
    final seekStepSeconds = AppSettings.allowedSeekSteps.contains(rawSeekStep)
        ? rawSeekStep
        : defaults.seekStepSeconds;

    final rawBandStrings = prefs.getStringList(_keyEqBandGains);
    final eqBandGains = _parseBandGains(rawBandStrings, defaults.eqBandGains);

    final presetName = prefs.getString(_keyEqPresetName);
    final resolvedPresetName =
        (presetName == null || presetName.trim().isEmpty)
            ? defaults.eqPresetName
            : presetName;

    final hapticIntensityName = prefs.getString(_keyHapticIntensity);
    final hapticIntensity = HapticIntensity.values.firstWhere(
      (value) => value.name == hapticIntensityName,
      orElse: () => defaults.hapticIntensity,
    );

    return AppSettings(
      themePreference: themePreference,
      usbSdAutoScan: prefs.getBool(_keyUsbSdAutoScan) ?? defaults.usbSdAutoScan,
      gaplessPlayback:
          prefs.getBool(_keyGaplessPlayback) ?? defaults.gaplessPlayback,
      replayGainEnabled:
          prefs.getBool(_keyReplayGainEnabled) ?? defaults.replayGainEnabled,
      seekStepSeconds: seekStepSeconds,
      demoLibraryEnabled:
          prefs.getBool(_keyDemoLibraryEnabled) ?? defaults.demoLibraryEnabled,
      eqEnabled: prefs.getBool(_keyEqEnabled) ?? defaults.eqEnabled,
      eqPresetName: resolvedPresetName,
      eqBandGains: eqBandGains,
      rememberTrackPosition: prefs.getBool(_keyRememberTrackPosition) ??
          defaults.rememberTrackPosition,
      hapticFeedbackEnabled: prefs.getBool(_keyHapticFeedbackEnabled) ??
          defaults.hapticFeedbackEnabled,
      hapticIntensity: hapticIntensity,
      hasCompletedInitialDemoSeed:
          prefs.getBool(_keyHasCompletedInitialDemoSeed) ??
              defaults.hasCompletedInitialDemoSeed,
    );
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await _prefs;
    final normalized = _normalizeSettings(settings);

    await prefs.setString(_keyThemePreference, normalized.themePreference.name);
    await prefs.setBool(_keyUsbSdAutoScan, normalized.usbSdAutoScan);
    await prefs.setBool(_keyGaplessPlayback, normalized.gaplessPlayback);
    await prefs.setBool(_keyReplayGainEnabled, normalized.replayGainEnabled);
    await prefs.setInt(_keySeekStepSeconds, normalized.seekStepSeconds);
    await prefs.setBool(_keyDemoLibraryEnabled, normalized.demoLibraryEnabled);
    await prefs.setBool(_keyEqEnabled, normalized.eqEnabled);
    await prefs.setString(_keyEqPresetName, normalized.eqPresetName);
    await prefs.setStringList(
      _keyEqBandGains,
      normalized.eqBandGains
          .map((gain) => gain.toStringAsFixed(2))
          .toList(growable: false),
    );
    await prefs.setBool(
      _keyRememberTrackPosition,
      normalized.rememberTrackPosition,
    );
    await prefs.setBool(
      _keyHapticFeedbackEnabled,
      normalized.hapticFeedbackEnabled,
    );
    await prefs.setString(
      _keyHapticIntensity,
      normalized.hapticIntensity.name,
    );
    await prefs.setBool(
      _keyHasCompletedInitialDemoSeed,
      normalized.hasCompletedInitialDemoSeed,
    );

    if (!_controller.isClosed) {
      _controller.add(normalized);
    }
  }

  @override
  Future<AppSettings> updateSettings(
    AppSettings Function(AppSettings current) updater,
  ) async {
    final current = await loadSettings();
    final updated = _normalizeSettings(updater(current));
    await saveSettings(updated);
    return updated;
  }

  @override
  Future<AppSettings> resetToDefaults() async {
    final prefs = await _prefs;
    for (final key in _allKeys) {
      await prefs.remove(key);
    }
    const defaults = AppSettings();
    await saveSettings(defaults);
    return defaults;
  }

  @override
  Stream<AppSettings> watchSettings() => _controller.stream;

  /// Releases the settings broadcast stream controller.
  Future<void> dispose() async {
    if (!_controller.isClosed) {
      await _controller.close();
    }
  }

  AppSettings _normalizeSettings(AppSettings settings) {
    final seekStep =
        AppSettings.allowedSeekSteps.contains(settings.seekStepSeconds)
            ? settings.seekStepSeconds
            : 10;
    final gains = List<double>.generate(
      5,
      (i) => i < settings.eqBandGains.length ? settings.eqBandGains[i] : 0.0,
      growable: false,
    );
    return AppSettings(
      themePreference: settings.themePreference,
      usbSdAutoScan: settings.usbSdAutoScan,
      gaplessPlayback: settings.gaplessPlayback,
      replayGainEnabled: settings.replayGainEnabled,
      seekStepSeconds: seekStep,
      demoLibraryEnabled: settings.demoLibraryEnabled,
      eqEnabled: settings.eqEnabled,
      eqPresetName: settings.eqPresetName.trim().isEmpty
          ? 'Flat'
          : settings.eqPresetName.trim(),
      eqBandGains: List<double>.unmodifiable(gains),
      rememberTrackPosition: settings.rememberTrackPosition,
      hapticFeedbackEnabled: settings.hapticFeedbackEnabled,
      hapticIntensity: settings.hapticIntensity,
      hasCompletedInitialDemoSeed: settings.hasCompletedInitialDemoSeed,
    );
  }

  List<double> _parseBandGains(
    List<String>? rawValues,
    List<double> fallback,
  ) {
    if (rawValues == null || rawValues.isEmpty) {
      return fallback;
    }
    final parsed = List<double>.generate(
      5,
      (i) {
        if (i >= rawValues.length) return 0.0;
        return double.tryParse(rawValues[i]) ?? 0.0;
      },
      growable: false,
    );
    return List<double>.unmodifiable(parsed);
  }
}
