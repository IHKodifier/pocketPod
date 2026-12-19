import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/scanner/tag_editor_service.dart';
import '../contracts/contracts.dart';
import '../models/models.dart';

// =============================================================================
// Core Dependency Injection Providers (overridden in main.dart and tests)
// =============================================================================

final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  throw UnimplementedError(
    'libraryRepositoryProvider must be overridden in ProviderScope.',
  );
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  throw UnimplementedError(
    'settingsRepositoryProvider must be overridden in ProviderScope.',
  );
});

final audioControllerProvider = Provider<AudioController>((ref) {
  throw UnimplementedError(
    'audioControllerProvider must be overridden in ProviderScope.',
  );
});

final libraryScannerProvider = Provider<LibraryScanner>((ref) {
  throw UnimplementedError(
    'libraryScannerProvider must be overridden in ProviderScope.',
  );
});

final tagEditorServiceProvider = Provider<TagEditorService>((ref) {
  return TagEditorService(
    repository: ref.watch(libraryRepositoryProvider),
  );
});

/// Optional pre-loaded [AppSettings] injected by `main.dart` so the first frame
/// renders with the user's saved theme without flicker.
final initialSettingsProvider = Provider<AppSettings?>((ref) => null);

// =============================================================================
// Settings & Theme State
// =============================================================================

/// Manages PocketPod user settings, syncing mutations to [SettingsRepository],
/// [AudioController], and [LibraryScanner] when available.
class SettingsController extends Notifier<AppSettings> {
  StreamSubscription<AppSettings>? _subscription;
  int _mutationEpoch = 0;

  @override
  AppSettings build() {
    _subscription?.cancel();
    _subscription = null;
    _mutationEpoch = 0;

    final repo = _tryReadSettingsRepository();
    if (repo != null) {
      _subscription = repo.watchSettings().listen((updated) {
        if (state != updated) {
          state = updated;
        }
      });
      ref.onDispose(() {
        _subscription?.cancel();
        _subscription = null;
      });
      unawaited(_hydrate(repo));
    }

    return ref.read(initialSettingsProvider) ?? const AppSettings();
  }

  /// Explicitly reloads settings from [SettingsRepository].
  Future<AppSettings> reload() async {
    final repo = _tryReadSettingsRepository();
    if (repo == null) return state;
    final loaded = await repo.loadSettings();
    state = loaded;
    await _syncAudioSettings(loaded);
    return loaded;
  }

  Future<void> setThemePreference(AppThemePreference preference) async {
    await _mutate((s) => s.copyWith(themePreference: preference));
  }

  /// Instant top-bar Daylight <-> Smoked Charcoal toggle.
  Future<void> toggleQuickTheme({required Brightness currentBrightness}) async {
    final next = currentBrightness == Brightness.dark
        ? AppThemePreference.light
        : AppThemePreference.charcoal;
    await setThemePreference(next);
  }

  Future<void> setGaplessPlayback(bool enabled) async {
    final updated = await _mutate((s) => s.copyWith(gaplessPlayback: enabled));
    await _syncAudioSettings(updated);
  }

  Future<void> setReplayGainEnabled(bool enabled) async {
    final updated = await _mutate(
      (s) => s.copyWith(replayGainEnabled: enabled),
    );
    await _syncAudioSettings(updated);
  }

  Future<void> setUsbSdAutoScan(bool enabled) async {
    await _mutate((s) => s.copyWith(usbSdAutoScan: enabled));
  }

  Future<void> setSeekStepSeconds(int seconds) async {
    final updated = await _mutate((s) => s.copyWith(seekStepSeconds: seconds));
    await _syncAudioSettings(updated);
  }

  /// Cycles seek step interval across `5s -> 10s -> 15s -> 30s -> 5s`.
  Future<void> cycleSeekStepSeconds() async {
    const steps = AppSettings.allowedSeekSteps;
    final currentIdx = steps.indexOf(state.seekStepSeconds);
    final nextStep = steps[(currentIdx + 1) % steps.length];
    await setSeekStepSeconds(nextStep);
  }

  Future<void> setDemoLibraryEnabled(bool enabled) async {
    await _mutate(
      (s) => s.copyWith(
        demoLibraryEnabled: enabled,
        hasCompletedInitialDemoSeed: true,
      ),
    );
    final scanner = _tryReadLibraryScanner();
    if (scanner != null) {
      await scanner.seedDemoLibraryIfNeeded(demoEnabled: enabled);
    } else if (!enabled) {
      final repo = _tryReadLibraryRepository();
      if (repo != null) {
        await repo.deleteDemoTracks();
      }
    }
    ref.read(libraryRevisionProvider.notifier).state++;
  }

  Future<void> setRememberTrackPosition(bool enabled) async {
    final updated = await _mutate(
      (s) => s.copyWith(rememberTrackPosition: enabled),
    );
    await _syncAudioSettings(updated);
  }

  Future<void> setHapticFeedbackEnabled(bool enabled) async {
    final updated = await _mutate(
      (s) => s.copyWith(hapticFeedbackEnabled: enabled),
    );
    await _syncAudioSettings(updated);
  }

  Future<void> setHapticIntensity(HapticIntensity intensity) async {
    final updated = await _mutate(
      (s) => s.copyWith(hapticIntensity: intensity),
    );
    await _syncAudioSettings(updated);
  }

  Future<void> setEqEnabled(bool enabled) async {
    await _mutate((s) => s.copyWith(eqEnabled: enabled));
    final audio = _tryReadAudioController();
    if (audio != null) {
      await audio.setEqualizerEnabled(enabled);
    }
  }

  Future<void> applyEqPreset(
    String presetName,
    List<double> bandGains,
  ) async {
    final normalized = List<double>.unmodifiable(bandGains);
    await _mutate(
      (s) => s.copyWith(
        eqEnabled: true,
        eqPresetName: presetName,
        eqBandGains: normalized,
      ),
    );
    final audio = _tryReadAudioController();
    if (audio != null) {
      await audio.setEqualizerEnabled(true);
      await audio.applyEqualizerPreset(presetName, normalized);
    }
  }

  Future<void> setEqBandGain(int bandIndex, double gainDecibels) async {
    final nextGains = List<double>.from(state.eqBandGains);
    while (nextGains.length < 5) {
      nextGains.add(0.0);
    }
    if (bandIndex >= 0 && bandIndex < nextGains.length) {
      nextGains[bandIndex] = gainDecibels;
    }
    await _mutate(
      (s) => s.copyWith(
        eqEnabled: true,
        eqPresetName: 'Custom',
        eqBandGains: List<double>.unmodifiable(nextGains),
      ),
    );
    final audio = _tryReadAudioController();
    if (audio != null) {
      await audio.setEqualizerEnabled(true);
      await audio.setEqualizerBandGain(bandIndex, gainDecibels);
    }
  }

  Future<void> resetEqualizer() async {
    const flatGains = [0.0, 0.0, 0.0, 0.0, 0.0];
    await _mutate(
      (s) => s.copyWith(
        eqPresetName: 'Flat',
        eqBandGains: flatGains,
      ),
    );
    final audio = _tryReadAudioController();
    if (audio != null) {
      await audio.resetEqualizer();
    }
  }

  Future<void> resetToDefaults() async {
    _mutationEpoch++;
    final repo = _tryReadSettingsRepository();
    final defaults = repo != null
        ? await repo.resetToDefaults()
        : const AppSettings();
    state = defaults;
    await _syncAudioSettings(defaults);
    ref.read(libraryRevisionProvider.notifier).state++;
  }

  Future<AppSettings> _mutate(
    AppSettings Function(AppSettings current) updater,
  ) async {
    _mutationEpoch++;
    final next = updater(state);
    state = next;
    final repo = _tryReadSettingsRepository();
    if (repo != null) {
      await repo.saveSettings(next);
    }
    return next;
  }

  Future<void> _hydrate(SettingsRepository repo) async {
    final startEpoch = _mutationEpoch;
    try {
      final loaded = await repo.loadSettings();
      if (_mutationEpoch == startEpoch) {
        state = loaded;
        await _syncAudioSettings(loaded);
      }
    } catch (_) {
      // Keep default settings if initial read fails.
    }
  }

  Future<void> _syncAudioSettings(AppSettings settings) async {
    final audio = _tryReadAudioController();
    if (audio == null) return;
    try {
      await audio.applySettings(settings);
    } catch (_) {
      // Audio controller may not yet be initialized.
    }
  }

  SettingsRepository? _tryReadSettingsRepository() {
    try {
      return ref.read(settingsRepositoryProvider);
    } catch (_) {
      return null;
    }
  }

  AudioController? _tryReadAudioController() {
    try {
      return ref.read(audioControllerProvider);
    } catch (_) {
      return null;
    }
  }

  LibraryScanner? _tryReadLibraryScanner() {
    try {
      return ref.read(libraryScannerProvider);
    } catch (_) {
      return null;
    }
  }

  LibraryRepository? _tryReadLibraryRepository() {
    try {
      return ref.read(libraryRepositoryProvider);
    } catch (_) {
      return null;
    }
  }
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

/// Resolves [AppThemePreference] into Flutter's [ThemeMode].
final themeModeProvider = Provider<ThemeMode>((ref) {
  final pref = ref.watch(
    settingsControllerProvider.select((s) => s.themePreference),
  );
  return switch (pref) {
    AppThemePreference.light => ThemeMode.light,
    AppThemePreference.charcoal => ThemeMode.dark,
    AppThemePreference.system => ThemeMode.system,
  };
});

// =============================================================================
// Reactive Library Revision & Queries
// =============================================================================

/// Increment whenever library tracks, playlists, or watched folders mutate so
/// all library [FutureProvider]s refresh reactively.
final libraryRevisionProvider = StateProvider<int>((ref) => 0);

/// Bridges [LibraryRepository.watchLibraryChanges] into a monotonically
/// increasing integer tick without triggering redundant startup fetches.
final libraryChangeTickProvider = StreamProvider<int>((ref) async* {
  final repo = ref.watch(libraryRepositoryProvider);
  var tick = 0;
  yield tick;
  await for (final _ in repo.watchLibraryChanges()) {
    tick++;
    yield tick;
  }
});

void _watchLibraryDependencies(Ref ref) {
  ref.watch(libraryRevisionProvider);
  ref.watch(
    libraryChangeTickProvider.select((asyncTick) => asyncTick.valueOrNull ?? 0),
  );
}

final artistsProvider = FutureProvider<List<ArtistSummary>>((ref) {
  _watchLibraryDependencies(ref);
  final includeDemo = ref.watch(
    settingsControllerProvider.select((s) => s.demoLibraryEnabled),
  );
  return ref.watch(libraryRepositoryProvider).getArtists(
        includeDemo: includeDemo,
      );
});

final albumsProvider = FutureProvider<List<AlbumSummary>>((ref) {
  _watchLibraryDependencies(ref);
  final includeDemo = ref.watch(
    settingsControllerProvider.select((s) => s.demoLibraryEnabled),
  );
  return ref.watch(libraryRepositoryProvider).getAlbums(
        includeDemo: includeDemo,
      );
});

final songsProvider = FutureProvider<List<Track>>((ref) {
  _watchLibraryDependencies(ref);
  final includeDemo = ref.watch(
    settingsControllerProvider.select((s) => s.demoLibraryEnabled),
  );
  return ref.watch(libraryRepositoryProvider).getAllTracks(
        includeDemo: includeDemo,
      );
});

final playlistsProvider = FutureProvider<List<Playlist>>((ref) {
  _watchLibraryDependencies(ref);
  return ref.watch(libraryRepositoryProvider).getPlaylists();
});

final playlistByIdProvider =
    FutureProvider.family<Playlist?, String>((ref, playlistId) {
  _watchLibraryDependencies(ref);
  return ref.watch(libraryRepositoryProvider).getPlaylistById(playlistId);
});

final watchedFoldersProvider = FutureProvider<List<WatchedFolder>>((ref) {
  _watchLibraryDependencies(ref);
  return ref.watch(libraryRepositoryProvider).getWatchedFolders();
});

final artistAlbumsProvider =
    FutureProvider.family<List<AlbumSummary>, String>((ref, artist) {
  _watchLibraryDependencies(ref);
  final includeDemo = ref.watch(
    settingsControllerProvider.select((s) => s.demoLibraryEnabled),
  );
  return ref.watch(libraryRepositoryProvider).getAlbums(
        artist: artist,
        includeDemo: includeDemo,
      );
});

final artistTracksProvider =
    FutureProvider.family<List<Track>, String>((ref, artist) {
  _watchLibraryDependencies(ref);
  final includeDemo = ref.watch(
    settingsControllerProvider.select((s) => s.demoLibraryEnabled),
  );
  return ref.watch(libraryRepositoryProvider).getTracksByArtist(
        artist,
        includeDemo: includeDemo,
      );
});

final albumTracksProvider = FutureProvider.family<List<Track>,
    (String album, String artist)>((ref, key) {
  _watchLibraryDependencies(ref);
  final includeDemo = ref.watch(
    settingsControllerProvider.select((s) => s.demoLibraryEnabled),
  );
  final (album, artist) = key;
  return ref.watch(libraryRepositoryProvider).getTracksByAlbum(
        album,
        artist: artist.isEmpty ? null : artist,
        includeDemo: includeDemo,
      );
});

final playlistTracksProvider =
    FutureProvider.family<List<Track>, String>((ref, playlistId) {
  _watchLibraryDependencies(ref);
  final includeDemo = ref.watch(
    settingsControllerProvider.select((s) => s.demoLibraryEnabled),
  );
  return ref.watch(libraryRepositoryProvider).getPlaylistTracks(
        playlistId,
        includeDemo: includeDemo,
      );
});

// =============================================================================
// Search & Scanner State
// =============================================================================

final searchQueryProvider = StateProvider<String>((ref) => '');

final searchResultsProvider = FutureProvider<LibrarySearchResult>((ref) async {
  _watchLibraryDependencies(ref);
  final query = ref.watch(searchQueryProvider).trim();
  if (query.isEmpty) {
    return const LibrarySearchResult.empty();
  }
  final includeDemo = ref.watch(
    settingsControllerProvider.select((s) => s.demoLibraryEnabled),
  );
  return ref.watch(libraryRepositoryProvider).search(
        query,
        includeDemo: includeDemo,
      );
});

final scanProgressProvider = StreamProvider<ScanProgress>((ref) async* {
  final scanner = ref.watch(libraryScannerProvider);
  yield scanner.currentProgress;
  yield* scanner.progressStream;
});

// =============================================================================
// Audio Playback & 5-Band Hardware Equalizer Streams
// =============================================================================

final playbackStateProvider = StreamProvider<PlaybackStateSnapshot>((ref) async* {
  final controller = ref.watch(audioControllerProvider);
  yield controller.currentState;
  yield* controller.playbackStateStream;
});

final equalizerStateProvider = StreamProvider<EqualizerState>((ref) async* {
  final controller = ref.watch(audioControllerProvider);
  yield controller.currentEqualizerState;
  yield* controller.equalizerStateStream;
});

/// Convenience synchronous selector returning the latest playback snapshot.
final currentPlaybackStateProvider = Provider<PlaybackStateSnapshot>((ref) {
  final asyncState = ref.watch(playbackStateProvider);
  return asyncState.valueOrNull ?? const PlaybackStateSnapshot.idle();
});

/// Convenience synchronous selector returning the latest 5-band EQ snapshot.
final currentEqualizerStateProvider = Provider<EqualizerState>((ref) {
  final asyncEq = ref.watch(equalizerStateProvider);
  return asyncEq.valueOrNull ?? EqualizerState.defaultFiveBand();
});
