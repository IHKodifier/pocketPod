import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/data/settings/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPrefsSettingsRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    repository = SharedPrefsSettingsRepository();
  });

  tearDown(() async {
    await repository.dispose();
  });

  test('loads expected default settings when storage is empty', () async {
    final settings = await repository.loadSettings();
    expect(settings, const AppSettings());
    expect(settings.themePreference, AppThemePreference.system);
    expect(settings.usbSdAutoScan, isTrue);
    expect(settings.gaplessPlayback, isTrue);
    expect(settings.replayGainEnabled, isTrue);
    expect(settings.seekStepSeconds, 10);
    expect(settings.demoLibraryEnabled, isTrue);
    expect(settings.eqEnabled, isFalse);
    expect(settings.eqPresetName, 'Flat');
    expect(settings.eqBandGains, const [0.0, 0.0, 0.0, 0.0, 0.0]);
  });

  test('saves, reloads, and streams all AppSettings fields accurately',
      () async {
    final emitted = <AppSettings>[];
    final sub = repository.watchSettings().listen(emitted.add);

    const custom = AppSettings(
      themePreference: AppThemePreference.charcoal,
      usbSdAutoScan: false,
      gaplessPlayback: false,
      replayGainEnabled: false,
      seekStepSeconds: 30,
      demoLibraryEnabled: false,
      eqEnabled: true,
      eqPresetName: 'Electronic',
      eqBandGains: [5.0, 2.5, -1.0, 3.5, 5.0],
    );

    await repository.saveSettings(custom);
    final reloaded = await repository.loadSettings();
    expect(reloaded, custom);

    final updated = await repository.updateSettings(
      (current) => current.copyWith(
        themePreference: AppThemePreference.light,
        seekStepSeconds: 15,
      ),
    );
    expect(updated.themePreference, AppThemePreference.light);
    expect(updated.seekStepSeconds, 15);
    expect(updated.eqPresetName, 'Electronic');

    await Future<void>.delayed(Duration.zero);
    expect(emitted, hasLength(2));
    expect(emitted.first, custom);
    expect(emitted.last, updated);

    await sub.cancel();
  });

  test('sanitizes invalid persisted seek step and malformed EQ gains',
      () async {
    SharedPreferences.setMockInitialValues({
      'pocketpod.theme_preference': 'unknown_theme',
      'pocketpod.seek_step_seconds': 99,
      'pocketpod.eq_band_gains': ['3.5', 'bad', '-1.5'],
    });
    final freshRepo = SharedPrefsSettingsRepository();
    addTearDown(freshRepo.dispose);

    final loaded = await freshRepo.loadSettings();
    expect(loaded.themePreference, AppThemePreference.system);
    expect(loaded.seekStepSeconds, 10);
    expect(loaded.eqBandGains, const [3.5, 0.0, -1.5, 0.0, 0.0]);
  });

  test('resetToDefaults restores factory settings and notifies listeners',
      () async {
    await repository.saveSettings(
      const AppSettings(
        themePreference: AppThemePreference.charcoal,
        demoLibraryEnabled: false,
        seekStepSeconds: 5,
        eqEnabled: true,
        eqPresetName: 'Bass Boost',
        eqBandGains: [6.0, 4.0, 0.0, 0.0, 0.0],
      ),
    );

    final resetFuture = repository.watchSettings().first;
    final defaults = await repository.resetToDefaults();
    expect(defaults, const AppSettings());
    expect(await resetFuture, const AppSettings());
    expect(await repository.loadSettings(), const AppSettings());
  });
}
