import '../../core/contracts/library_repository.dart';
import '../../core/models/models.dart';
import '../db/pocket_pod_database.dart';
import '../db/sqflite_library_repository.dart';

class _DemoTrackSpec {
  const _DemoTrackSpec({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.year,
    required this.trackNumber,
    required this.durationMs,
    required this.assetIndex,
    required this.formatLabel,
    this.bitrateKbps,
    this.sampleRateHz,
    this.bitDepth,
    required this.fileSizeBytes,
    required this.replayGainTrackDb,
    required this.playCount,
    required this.folderId,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final int year;
  final int trackNumber;
  final int durationMs;
  final int assetIndex; // 1..6 -> assets/demo_audio/track_0X.wav
  final String formatLabel;
  final int? bitrateKbps;
  final int? sampleRateHz;
  final int? bitDepth;
  final int fileSizeBytes;
  final double replayGainTrackDb;
  final int playCount;
  final String folderId;
}

/// Seeds and cleans up PocketPod's Stitch-faithful bundled Demo Library.
///
/// Every demo track points to one of the 6 real bundled WAV audio clips in
/// `assets/demo_audio/track_01.wav`..`track_06.wav` so playback, scrubbing,
/// gapless queue transitions, ReplayGain, and EQ all work out of the box.
class DemoLibrarySeeder {
  DemoLibrarySeeder(this._repository);

  static const String internalFolderId = 'demo_folder_internal';
  static const String sdCardFolderId = 'demo_folder_sd';
  static const String usbFolderId = 'demo_folder_usb';

  static const String lateNightSynthPlaylistId = 'demo_pl_late_night_synth';
  static const String roadtripLosslessPlaylistId = 'demo_pl_roadtrip_lossless';
  static const String acousticMorningsPlaylistId = 'demo_pl_acoustic_mornings';

  static const List<String> demoFolderIds = [
    internalFolderId,
    sdCardFolderId,
    usbFolderId,
  ];

  static const List<String> demoPlaylistIds = [
    lateNightSynthPlaylistId,
    roadtripLosslessPlaylistId,
    acousticMorningsPlaylistId,
  ];

  static const List<String> bundledAudioAssets = [
    'assets/demo_audio/track_01.wav',
    'assets/demo_audio/track_02.wav',
    'assets/demo_audio/track_03.wav',
    'assets/demo_audio/track_04.wav',
    'assets/demo_audio/track_05.wav',
    'assets/demo_audio/track_06.wav',
  ];

  final LibraryRepository _repository;

  /// Ensures the Demo Library matches [demoEnabled].
  ///
  /// - When `demoEnabled == true`: seeds the demo watched folders, 34 demo
  ///   tracks, and demo playlists if not already present (idempotent).
  /// - When `demoEnabled == false`: removes all demo tracks, demo playlists,
  ///   and demo watched folders without affecting real user data.
  Future<void> seedIfNeeded({required bool demoEnabled}) async {
    if (!demoEnabled) {
      await removeDemoLibrary();
      return;
    }

    if (_repository is SqfliteLibraryRepository) {
      await _seedAll();
      return;
    }

    final existingTracks = await _repository.getAllTracks(includeDemo: true);
    final alreadySeeded = existingTracks.any((track) => track.isDemo);
    if (alreadySeeded) {
      return;
    }

    await _seedAll();
  }

  /// Removes all seeded demo tracks, demo playlists, and demo watched folders.
  Future<void> removeDemoLibrary() async {
    final repo = _repository;
    if (repo is SqfliteLibraryRepository) {
      await repo.deleteDemoData();
      return;
    }

    await repo.deleteDemoTracks();
    for (final playlistId in demoPlaylistIds) {
      await repo.deletePlaylist(playlistId);
    }
    for (final folderId in demoFolderIds) {
      await repo.removeWatchedFolder(folderId);
    }
  }

  /// Builds the full deterministic catalog of 34 Stitch-faithful demo tracks.
  static List<Track> buildDemoTracks({int? baseTimestampMs}) {
    final anchorMs = baseTimestampMs ?? DateTime.now().millisecondsSinceEpoch;
    final tracks = <Track>[];

    for (var i = 0; i < _specs.length; i++) {
      final spec = _specs[i];
      final assetPath = bundledAudioAssets[(spec.assetIndex - 1) % bundledAudioAssets.length];
      final mimeType = spec.formatLabel == 'FLAC' ? 'audio/flac' : 'audio/mpeg';
      // Stagger dateAddedMs by 1 hour per track so Recently Added order is deterministic.
      final dateAddedMs = anchorMs - ((_specs.length - 1 - i) * 3600 * 1000);

      tracks.add(
        Track(
          id: spec.id,
          title: spec.title,
          artist: spec.artist,
          album: spec.album,
          albumArtist: spec.artist,
          trackNumber: spec.trackNumber,
          discNumber: 1,
          durationMs: spec.durationMs,
          filePath: null,
          assetPath: assetPath,
          mimeType: mimeType,
          formatLabel: spec.formatLabel,
          bitrateKbps: spec.bitrateKbps,
          sampleRateHz: spec.sampleRateHz,
          bitDepth: spec.bitDepth,
          fileSizeBytes: spec.fileSizeBytes,
          artworkPath: null,
          replayGainTrackDb: spec.replayGainTrackDb,
          playCount: spec.playCount,
          dateAddedMs: dateAddedMs,
          folderId: spec.folderId,
          isDemo: true,
        ),
      );
    }

    return List<Track>.unmodifiable(tracks);
  }

  /// Release year map keyed by demo track ID for [AlbumSummary.year].
  static Map<String, int> buildDemoTrackYears() => {
        for (final spec in _specs) spec.id: spec.year,
      };

  Future<void> _seedAll() async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final tracks = buildDemoTracks(baseTimestampMs: nowMs);
    final yearsByTrackId = buildDemoTrackYears();

    final countByFolder = <String, int>{};
    for (final track in tracks) {
      final folderId = track.folderId;
      if (folderId != null) {
        countByFolder[folderId] = (countByFolder[folderId] ?? 0) + 1;
      }
    }

    final demoFolders = <WatchedFolder>[
      WatchedFolder(
        id: internalFolderId,
        path: '/Internal/Music',
        displayName: 'Internal Storage / Music',
        storageType: FolderStorageType.internal,
        trackCount: countByFolder[internalFolderId] ?? 0,
        lastScannedMs: nowMs,
        isEnabled: true,
      ),
      WatchedFolder(
        id: sdCardFolderId,
        path: '/SDCard/Lossless FLAC',
        displayName: 'SD Card / Lossless FLAC',
        storageType: FolderStorageType.sdCard,
        trackCount: countByFolder[sdCardFolderId] ?? 0,
        lastScannedMs: nowMs,
        isEnabled: true,
      ),
      WatchedFolder(
        id: usbFolderId,
        path: '/USB-OTG/Laptop Sync',
        displayName: 'USB OTG / Laptop Sync',
        storageType: FolderStorageType.usb,
        trackCount: countByFolder[usbFolderId] ?? 0,
        lastScannedMs: nowMs,
        isEnabled: true,
      ),
    ];

    final repo = _repository;
    const onTheGoTrackIds = [
      'demo_track_03', // Digital Love
      'demo_track_04', // Harder, Better, Faster, Stronger
      'demo_track_18', // D.A.N.C.E.
      'demo_track_21', // 1901
      'demo_track_26', // Weird Fishes / Arpeggi
      'demo_track_33', // Reptilia
    ];

    const demoPlaylists = <({
      String id,
      String name,
      PlaylistKind kind,
      String? sourcePath,
      List<String> trackIds,
    })>[
      (
        id: lateNightSynthPlaylistId,
        name: 'Late Night Synth',
        kind: PlaylistKind.custom,
        sourcePath: null,
        trackIds: [
          'demo_track_03', // Digital Love
          'demo_track_05', // Something About Us
          'demo_track_07', // Instant Crush
          'demo_track_11', // La Femme d'Argent
          'demo_track_12', // Sexy Boy
          'demo_track_16', // Genesis
          'demo_track_29', // Everything in Its Right Place
          'demo_track_30', // Idioteque
        ],
      ),
      (
        id: roadtripLosslessPlaylistId,
        name: 'Roadtrip Lossless',
        kind: PlaylistKind.m3u8,
        sourcePath: '/SDCard/Lossless FLAC/Roadtrip Lossless.m3u8',
        trackIds: [
          'demo_track_01', // One More Time
          'demo_track_02', // Aerodynamic
          'demo_track_03', // Digital Love
          'demo_track_04', // Harder, Better, Faster, Stronger
          'demo_track_06', // Give Life Back to Music
          'demo_track_08', // Get Lucky
          'demo_track_09', // Da Funk
          'demo_track_10', // Around the World
          'demo_track_18', // D.A.N.C.E.
          'demo_track_28', // Paranoid Android
        ],
      ),
      (
        id: acousticMorningsPlaylistId,
        name: 'Acoustic Mornings',
        kind: PlaylistKind.custom,
        sourcePath: null,
        trackIds: [
          'demo_track_13', // All I Need
          'demo_track_14', // Venus
          'demo_track_15', // Cherry Blossom Girl
          'demo_track_05', // Something About Us
          'demo_track_25', // 15 Step
          'demo_track_26', // Weird Fishes / Arpeggi
        ],
      ),
    ];

    if (repo is SqfliteLibraryRepository) {
      await repo.seedDemoCatalog(
        folders: demoFolders,
        tracks: tracks,
        yearsByTrackId: yearsByTrackId,
        onTheGoTrackIds: onTheGoTrackIds,
        playlists: demoPlaylists,
        nowMs: nowMs,
      );
      return;
    }

    for (final folder in demoFolders) {
      await repo.upsertWatchedFolder(folder);
    }
    await repo.upsertTracks(tracks);

    // Seed On-The-Go only when empty so user-curated items are preserved.
    final existingOnTheGo =
        await repo.getPlaylistTracks(PocketPodDatabase.onTheGoPlaylistId);
    if (existingOnTheGo.isEmpty) {
      await repo.addTracksToPlaylist(
        PocketPodDatabase.onTheGoPlaylistId,
        onTheGoTrackIds,
      );
    }

    for (final playlist in demoPlaylists) {
      await _seedPlaylist(
        name: playlist.name,
        kind: playlist.kind,
        sourcePath: playlist.sourcePath,
        trackIds: playlist.trackIds,
      );
    }
  }

  Future<void> _seedPlaylist({
    required String name,
    required PlaylistKind kind,
    String? sourcePath,
    required List<String> trackIds,
  }) async {
    final created = await _repository.createPlaylist(
      name: name,
      kind: kind,
      sourcePath: sourcePath,
    );
    await _repository.addTracksToPlaylist(created.id, trackIds);
  }

  static const List<_DemoTrackSpec> _specs = [
    // Daft Punk — Discovery (2001) · 24-bit / 96 kHz FLAC (SD Card)
    _DemoTrackSpec(
      id: 'demo_track_01',
      title: 'One More Time',
      artist: 'Daft Punk',
      album: 'Discovery',
      year: 2001,
      trackNumber: 1,
      durationMs: 320000,
      assetIndex: 1,
      formatLabel: 'FLAC',
      bitrateKbps: 2840,
      sampleRateHz: 96000,
      bitDepth: 24,
      fileSizeBytes: 113600000,
      replayGainTrackDb: -7.8,
      playCount: 42,
      folderId: sdCardFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_02',
      title: 'Aerodynamic',
      artist: 'Daft Punk',
      album: 'Discovery',
      year: 2001,
      trackNumber: 2,
      durationMs: 207000,
      assetIndex: 2,
      formatLabel: 'FLAC',
      bitrateKbps: 2790,
      sampleRateHz: 96000,
      bitDepth: 24,
      fileSizeBytes: 72200000,
      replayGainTrackDb: -8.1,
      playCount: 31,
      folderId: sdCardFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_03',
      title: 'Digital Love',
      artist: 'Daft Punk',
      album: 'Discovery',
      year: 2001,
      trackNumber: 3,
      durationMs: 298000,
      assetIndex: 3,
      formatLabel: 'FLAC',
      bitrateKbps: 2910,
      sampleRateHz: 96000,
      bitDepth: 24,
      fileSizeBytes: 108400000,
      replayGainTrackDb: -7.4,
      playCount: 48,
      folderId: sdCardFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_04',
      title: 'Harder, Better, Faster, Stronger',
      artist: 'Daft Punk',
      album: 'Discovery',
      year: 2001,
      trackNumber: 4,
      durationMs: 224000,
      assetIndex: 4,
      formatLabel: 'FLAC',
      bitrateKbps: 2880,
      sampleRateHz: 96000,
      bitDepth: 24,
      fileSizeBytes: 80600000,
      replayGainTrackDb: -8.6,
      playCount: 39,
      folderId: sdCardFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_05',
      title: 'Something About Us',
      artist: 'Daft Punk',
      album: 'Discovery',
      year: 2001,
      trackNumber: 9,
      durationMs: 231000,
      assetIndex: 5,
      formatLabel: 'FLAC',
      bitrateKbps: 2620,
      sampleRateHz: 96000,
      bitDepth: 24,
      fileSizeBytes: 75600000,
      replayGainTrackDb: -5.2,
      playCount: 27,
      folderId: sdCardFolderId,
    ),

    // Daft Punk — Random Access Memories (2013) · 24-bit / 88.2 kHz FLAC (SD Card)
    _DemoTrackSpec(
      id: 'demo_track_06',
      title: 'Give Life Back to Music',
      artist: 'Daft Punk',
      album: 'Random Access Memories',
      year: 2013,
      trackNumber: 1,
      durationMs: 274000,
      assetIndex: 6,
      formatLabel: 'FLAC',
      bitrateKbps: 2680,
      sampleRateHz: 88200,
      bitDepth: 24,
      fileSizeBytes: 91800000,
      replayGainTrackDb: -6.9,
      playCount: 22,
      folderId: sdCardFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_07',
      title: 'Instant Crush',
      artist: 'Daft Punk',
      album: 'Random Access Memories',
      year: 2013,
      trackNumber: 5,
      durationMs: 337000,
      assetIndex: 1,
      formatLabel: 'FLAC',
      bitrateKbps: 2710,
      sampleRateHz: 88200,
      bitDepth: 24,
      fileSizeBytes: 114200000,
      replayGainTrackDb: -7.1,
      playCount: 36,
      folderId: sdCardFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_08',
      title: 'Get Lucky',
      artist: 'Daft Punk',
      album: 'Random Access Memories',
      year: 2013,
      trackNumber: 8,
      durationMs: 369000,
      assetIndex: 2,
      formatLabel: 'FLAC',
      bitrateKbps: 2740,
      sampleRateHz: 88200,
      bitDepth: 24,
      fileSizeBytes: 126400000,
      replayGainTrackDb: -7.5,
      playCount: 45,
      folderId: sdCardFolderId,
    ),

    // Daft Punk — Homework (1997) · 16-bit / 44.1 kHz FLAC (SD Card)
    _DemoTrackSpec(
      id: 'demo_track_09',
      title: 'Da Funk',
      artist: 'Daft Punk',
      album: 'Homework',
      year: 1997,
      trackNumber: 4,
      durationMs: 328000,
      assetIndex: 3,
      formatLabel: 'FLAC',
      bitrateKbps: 980,
      sampleRateHz: 44100,
      bitDepth: 16,
      fileSizeBytes: 40200000,
      replayGainTrackDb: -8.3,
      playCount: 29,
      folderId: sdCardFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_10',
      title: 'Around the World',
      artist: 'Daft Punk',
      album: 'Homework',
      year: 1997,
      trackNumber: 7,
      durationMs: 429000,
      assetIndex: 4,
      formatLabel: 'FLAC',
      bitrateKbps: 995,
      sampleRateHz: 44100,
      bitDepth: 16,
      fileSizeBytes: 53400000,
      replayGainTrackDb: -8.0,
      playCount: 33,
      folderId: sdCardFolderId,
    ),

    // Air — Moon Safari (1998) · 16-bit / 44.1 kHz FLAC (Internal)
    _DemoTrackSpec(
      id: 'demo_track_11',
      title: "La Femme d'Argent",
      artist: 'Air',
      album: 'Moon Safari',
      year: 1998,
      trackNumber: 1,
      durationMs: 430000,
      assetIndex: 5,
      formatLabel: 'FLAC',
      bitrateKbps: 890,
      sampleRateHz: 44100,
      bitDepth: 16,
      fileSizeBytes: 47800000,
      replayGainTrackDb: -5.6,
      playCount: 24,
      folderId: internalFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_12',
      title: 'Sexy Boy',
      artist: 'Air',
      album: 'Moon Safari',
      year: 1998,
      trackNumber: 2,
      durationMs: 298000,
      assetIndex: 6,
      formatLabel: 'FLAC',
      bitrateKbps: 930,
      sampleRateHz: 44100,
      bitDepth: 16,
      fileSizeBytes: 34600000,
      replayGainTrackDb: -6.4,
      playCount: 28,
      folderId: internalFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_13',
      title: 'All I Need',
      artist: 'Air',
      album: 'Moon Safari',
      year: 1998,
      trackNumber: 3,
      durationMs: 268000,
      assetIndex: 1,
      formatLabel: 'FLAC',
      bitrateKbps: 860,
      sampleRateHz: 44100,
      bitDepth: 16,
      fileSizeBytes: 28800000,
      replayGainTrackDb: -4.9,
      playCount: 19,
      folderId: internalFolderId,
    ),

    // Air — Talkie Walkie (2004) · 16-bit / 44.1 kHz FLAC (Internal)
    _DemoTrackSpec(
      id: 'demo_track_14',
      title: 'Venus',
      artist: 'Air',
      album: 'Talkie Walkie',
      year: 2004,
      trackNumber: 1,
      durationMs: 244000,
      assetIndex: 2,
      formatLabel: 'FLAC',
      bitrateKbps: 875,
      sampleRateHz: 44100,
      bitDepth: 16,
      fileSizeBytes: 26700000,
      replayGainTrackDb: -5.3,
      playCount: 14,
      folderId: internalFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_15',
      title: 'Cherry Blossom Girl',
      artist: 'Air',
      album: 'Talkie Walkie',
      year: 2004,
      trackNumber: 2,
      durationMs: 219000,
      assetIndex: 3,
      formatLabel: 'FLAC',
      bitrateKbps: 840,
      sampleRateHz: 44100,
      bitDepth: 16,
      fileSizeBytes: 23000000,
      replayGainTrackDb: -4.6,
      playCount: 26,
      folderId: internalFolderId,
    ),

    // Justice — Cross (2007) · 16-bit / 44.1 kHz FLAC (SD Card)
    _DemoTrackSpec(
      id: 'demo_track_16',
      title: 'Genesis',
      artist: 'Justice',
      album: 'Cross',
      year: 2007,
      trackNumber: 1,
      durationMs: 234000,
      assetIndex: 4,
      formatLabel: 'FLAC',
      bitrateKbps: 1020,
      sampleRateHz: 44100,
      bitDepth: 16,
      fileSizeBytes: 29800000,
      replayGainTrackDb: -9.4,
      playCount: 25,
      folderId: sdCardFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_17',
      title: 'Let There Be Light',
      artist: 'Justice',
      album: 'Cross',
      year: 2007,
      trackNumber: 2,
      durationMs: 295000,
      assetIndex: 5,
      formatLabel: 'FLAC',
      bitrateKbps: 1010,
      sampleRateHz: 44100,
      bitDepth: 16,
      fileSizeBytes: 37200000,
      replayGainTrackDb: -9.1,
      playCount: 12,
      folderId: sdCardFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_18',
      title: 'D.A.N.C.E.',
      artist: 'Justice',
      album: 'Cross',
      year: 2007,
      trackNumber: 3,
      durationMs: 242000,
      assetIndex: 6,
      formatLabel: 'FLAC',
      bitrateKbps: 1045,
      sampleRateHz: 44100,
      bitDepth: 16,
      fileSizeBytes: 31600000,
      replayGainTrackDb: -8.9,
      playCount: 37,
      folderId: sdCardFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_19',
      title: 'DVNO',
      artist: 'Justice',
      album: 'Cross',
      year: 2007,
      trackNumber: 6,
      durationMs: 236000,
      assetIndex: 1,
      formatLabel: 'FLAC',
      bitrateKbps: 990,
      sampleRateHz: 44100,
      bitDepth: 16,
      fileSizeBytes: 29200000,
      replayGainTrackDb: -8.7,
      playCount: 16,
      folderId: sdCardFolderId,
    ),

    // Phoenix — Wolfgang Amadeus Phoenix (2009) · 320 kbps MP3 (Internal)
    _DemoTrackSpec(
      id: 'demo_track_20',
      title: 'Lisztomania',
      artist: 'Phoenix',
      album: 'Wolfgang Amadeus Phoenix',
      year: 2009,
      trackNumber: 1,
      durationMs: 241000,
      assetIndex: 2,
      formatLabel: 'MP3',
      bitrateKbps: 320,
      sampleRateHz: 44100,
      fileSizeBytes: 9640000,
      replayGainTrackDb: -8.2,
      playCount: 34,
      folderId: internalFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_21',
      title: '1901',
      artist: 'Phoenix',
      album: 'Wolfgang Amadeus Phoenix',
      year: 2009,
      trackNumber: 2,
      durationMs: 193000,
      assetIndex: 3,
      formatLabel: 'MP3',
      bitrateKbps: 320,
      sampleRateHz: 44100,
      fileSizeBytes: 7720000,
      replayGainTrackDb: -8.5,
      playCount: 40,
      folderId: internalFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_22',
      title: 'Lasso',
      artist: 'Phoenix',
      album: 'Wolfgang Amadeus Phoenix',
      year: 2009,
      trackNumber: 4,
      durationMs: 167000,
      assetIndex: 4,
      formatLabel: 'MP3',
      bitrateKbps: 320,
      sampleRateHz: 44100,
      fileSizeBytes: 6680000,
      replayGainTrackDb: -7.9,
      playCount: 15,
      folderId: internalFolderId,
    ),

    // Phoenix — Bankrupt! (2013) · 320 kbps MP3 (Internal)
    _DemoTrackSpec(
      id: 'demo_track_23',
      title: 'Entertainment',
      artist: 'Phoenix',
      album: 'Bankrupt!',
      year: 2013,
      trackNumber: 1,
      durationMs: 219000,
      assetIndex: 5,
      formatLabel: 'MP3',
      bitrateKbps: 320,
      sampleRateHz: 44100,
      fileSizeBytes: 8760000,
      replayGainTrackDb: -8.4,
      playCount: 18,
      folderId: internalFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_24',
      title: 'Trying to Be Cool',
      artist: 'Phoenix',
      album: 'Bankrupt!',
      year: 2013,
      trackNumber: 3,
      durationMs: 227000,
      assetIndex: 6,
      formatLabel: 'MP3',
      bitrateKbps: 320,
      sampleRateHz: 44100,
      fileSizeBytes: 9080000,
      replayGainTrackDb: -7.6,
      playCount: 13,
      folderId: internalFolderId,
    ),

    // Radiohead — In Rainbows (2007) · 24-bit / 48 kHz FLAC (USB OTG)
    _DemoTrackSpec(
      id: 'demo_track_25',
      title: '15 Step',
      artist: 'Radiohead',
      album: 'In Rainbows',
      year: 2007,
      trackNumber: 1,
      durationMs: 237000,
      assetIndex: 1,
      formatLabel: 'FLAC',
      bitrateKbps: 1680,
      sampleRateHz: 48000,
      bitDepth: 24,
      fileSizeBytes: 49800000,
      replayGainTrackDb: -6.8,
      playCount: 21,
      folderId: usbFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_26',
      title: 'Weird Fishes / Arpeggi',
      artist: 'Radiohead',
      album: 'In Rainbows',
      year: 2007,
      trackNumber: 4,
      durationMs: 318000,
      assetIndex: 2,
      formatLabel: 'FLAC',
      bitrateKbps: 1620,
      sampleRateHz: 48000,
      bitDepth: 24,
      fileSizeBytes: 64400000,
      replayGainTrackDb: -6.1,
      playCount: 35,
      folderId: usbFolderId,
    ),

    // Radiohead — OK Computer (1997) · 16-bit / 44.1 kHz FLAC (USB OTG)
    _DemoTrackSpec(
      id: 'demo_track_27',
      title: 'Airbag',
      artist: 'Radiohead',
      album: 'OK Computer',
      year: 1997,
      trackNumber: 1,
      durationMs: 284000,
      assetIndex: 3,
      formatLabel: 'FLAC',
      bitrateKbps: 960,
      sampleRateHz: 44100,
      bitDepth: 16,
      fileSizeBytes: 34100000,
      replayGainTrackDb: -7.7,
      playCount: 17,
      folderId: usbFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_28',
      title: 'Paranoid Android',
      artist: 'Radiohead',
      album: 'OK Computer',
      year: 1997,
      trackNumber: 2,
      durationMs: 383000,
      assetIndex: 4,
      formatLabel: 'FLAC',
      bitrateKbps: 940,
      sampleRateHz: 44100,
      bitDepth: 16,
      fileSizeBytes: 45000000,
      replayGainTrackDb: -7.3,
      playCount: 38,
      folderId: usbFolderId,
    ),

    // Radiohead — Kid A (2000) · 16-bit / 44.1 kHz FLAC (USB OTG)
    _DemoTrackSpec(
      id: 'demo_track_29',
      title: 'Everything in Its Right Place',
      artist: 'Radiohead',
      album: 'Kid A',
      year: 2000,
      trackNumber: 1,
      durationMs: 251000,
      assetIndex: 5,
      formatLabel: 'FLAC',
      bitrateKbps: 810,
      sampleRateHz: 44100,
      bitDepth: 16,
      fileSizeBytes: 25400000,
      replayGainTrackDb: -5.4,
      playCount: 30,
      folderId: usbFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_30',
      title: 'Idioteque',
      artist: 'Radiohead',
      album: 'Kid A',
      year: 2000,
      trackNumber: 8,
      durationMs: 309000,
      assetIndex: 6,
      formatLabel: 'FLAC',
      bitrateKbps: 920,
      sampleRateHz: 44100,
      bitDepth: 16,
      fileSizeBytes: 35500000,
      replayGainTrackDb: -6.7,
      playCount: 23,
      folderId: usbFolderId,
    ),

    // The Strokes — Is This It (2001) · 320 kbps MP3 (Internal)
    _DemoTrackSpec(
      id: 'demo_track_31',
      title: 'Someday',
      artist: 'The Strokes',
      album: 'Is This It',
      year: 2001,
      trackNumber: 3,
      durationMs: 183000,
      assetIndex: 1,
      formatLabel: 'MP3',
      bitrateKbps: 320,
      sampleRateHz: 44100,
      fileSizeBytes: 7320000,
      replayGainTrackDb: -7.9,
      playCount: 27,
      folderId: internalFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_32',
      title: 'Last Nite',
      artist: 'The Strokes',
      album: 'Is This It',
      year: 2001,
      trackNumber: 7,
      durationMs: 193000,
      assetIndex: 2,
      formatLabel: 'MP3',
      bitrateKbps: 320,
      sampleRateHz: 44100,
      fileSizeBytes: 7720000,
      replayGainTrackDb: -8.1,
      playCount: 32,
      folderId: internalFolderId,
    ),

    // The Strokes — Room on Fire (2003) · 320 kbps MP3 (USB OTG)
    _DemoTrackSpec(
      id: 'demo_track_33',
      title: 'Reptilia',
      artist: 'The Strokes',
      album: 'Room on Fire',
      year: 2003,
      trackNumber: 2,
      durationMs: 219000,
      assetIndex: 3,
      formatLabel: 'MP3',
      bitrateKbps: 320,
      sampleRateHz: 44100,
      fileSizeBytes: 8760000,
      replayGainTrackDb: -8.8,
      playCount: 29,
      folderId: usbFolderId,
    ),
    _DemoTrackSpec(
      id: 'demo_track_34',
      title: '12:51',
      artist: 'The Strokes',
      album: 'Room on Fire',
      year: 2003,
      trackNumber: 4,
      durationMs: 153000,
      assetIndex: 4,
      formatLabel: 'MP3',
      bitrateKbps: 320,
      sampleRateHz: 44100,
      fileSizeBytes: 6120000,
      replayGainTrackDb: -7.4,
      playCount: 11,
      folderId: usbFolderId,
    ),
  ];
}
