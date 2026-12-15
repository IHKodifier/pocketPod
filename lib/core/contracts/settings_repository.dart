import '../models/models.dart';

/// Persistence contract for user-facing application preferences.
abstract interface class SettingsRepository {
  Future<AppSettings> loadSettings();
  Future<void> saveSettings(AppSettings settings);
  Future<AppSettings> updateSettings(
    AppSettings Function(AppSettings current) updater,
  );
  Future<AppSettings> resetToDefaults();
  Stream<AppSettings> watchSettings();
}
