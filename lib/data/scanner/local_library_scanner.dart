import 'dart:async';
import 'dart:io';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/contracts/library_repository.dart';
import '../../core/contracts/library_scanner.dart';
import '../../core/models/models.dart';
import '../db/sqflite_library_repository.dart';
import '../demo/demo_library_seeder.dart';
import 'm3u8_parser.dart';

/// Optional callback for injecting directory picking in tests.
typedef DirectoryPickerFn = Future<String?> Function();

/// Optional callback for injecting permission checks in tests.
typedef PermissionCheckFn = Future<bool> Function();

/// Local filesystem audio scanner, metadata extractor, and M3U8 importer.
class LocalLibraryScanner implements LibraryScanner {
  LocalLibraryScanner({
    required LibraryRepository repository,
    M3u8Parser? m3u8Parser,
    DemoLibrarySeeder? demoSeeder,
    this._artworkCacheDirectory,
    this._pickDirectoryOverride,
    this._hasPermissionOverride,
    this._requestPermissionOverride,
  })  : _repository = repository,
        _m3u8Parser = m3u8Parser ?? const M3u8Parser(),
        _demoSeeder = demoSeeder ?? DemoLibrarySeeder(repository);

  /// Audio file extensions supported for local library indexing.
  static const Set<String> supportedAudioExtensions = {
    '.flac',
    '.mp3',
    '.m4a',
    '.aac',
    '.ogg',
    '.opus',
    '.wav',
    '.alac',
  };

  /// Playlist file extensions auto-imported during folder scans.
  static const Set<String> supportedPlaylistExtensions = {
    '.m3u',
    '.m3u8',
  };

  final LibraryRepository _repository;
  final M3u8Parser _m3u8Parser;
  final DemoLibrarySeeder _demoSeeder;
  Directory? _artworkCacheDirectory;
  final DirectoryPickerFn? _pickDirectoryOverride;
  final PermissionCheckFn? _hasPermissionOverride;
  final PermissionCheckFn? _requestPermissionOverride;

  final StreamController<ScanProgress> _progressController =
      StreamController<ScanProgress>.broadcast();
  ScanProgress _currentProgress = const ScanProgress.idle();
  bool _cancelRequested = false;
  bool _isScanning = false;

  @override
  Stream<ScanProgress> get progressStream => _progressController.stream;

  @override
  ScanProgress get currentProgress => _currentProgress;

  void _emitProgress(ScanProgress next) {
    _currentProgress = next;
    if (!_progressController.isClosed) {
      _progressController.add(next);
    }
  }

  // ---------------------------------------------------------------------------
  // Permissions
  // ---------------------------------------------------------------------------

  @override
  Future<bool> hasStoragePermission() async {
    if (_hasPermissionOverride != null) {
      return _hasPermissionOverride();
    }
    if (kIsWeb) return false;
    if (!Platform.isAndroid) return true;

    final audioGranted = await Permission.audio.isGranted;
    if (audioGranted) return true;

    final storageGranted = await Permission.storage.isGranted;
    return storageGranted;
  }

  @override
  Future<bool> requestStoragePermission() async {
    if (_requestPermissionOverride != null) {
      return _requestPermissionOverride();
    }
    if (kIsWeb) return false;
    if (!Platform.isAndroid) return true;

    if (await hasStoragePermission()) {
      return true;
    }

    final audioStatus = await Permission.audio.request();
    if (audioStatus.isGranted || audioStatus.isLimited) {
      return true;
    }

    final storageStatus = await Permission.storage.request();
    return storageStatus.isGranted || storageStatus.isLimited;
  }

  // ---------------------------------------------------------------------------
  // Folder Picking & Classification
  // ---------------------------------------------------------------------------

  @override
  Future<WatchedFolder?> pickAndAddFolder({
    FolderStorageType storageType = FolderStorageType.internal,
  }) async {
    final String? pickedPath;
    if (_pickDirectoryOverride != null) {
      pickedPath = await _pickDirectoryOverride();
    } else {
      final uri = await FilePicker.pickDirectory(
        dialogTitle: 'Select Music Folder',
      );
      pickedPath = uri == null ? null : resolveDirectoryUri(uri);
    }

    if (pickedPath == null || pickedPath.trim().isEmpty) {
      return null;
    }

    final normalizedPath = p.normalize(pickedPath.trim());
    final resolvedStorage = classifyStorageType(
      normalizedPath,
      fallback: storageType,
    );
    final displayName = buildFolderDisplayName(normalizedPath, resolvedStorage);
    final folder = WatchedFolder(
      id: 'folder_${_stableHashHex(normalizedPath.toLowerCase())}',
      path: normalizedPath,
      displayName: displayName,
      storageType: resolvedStorage,
      trackCount: 0,
      lastScannedMs: null,
      isEnabled: true,
    );

    return _repository.upsertWatchedFolder(folder);
  }

  /// Resolves a [Uri] returned by `FilePicker.pickDirectory()` to a local path.
  ///
  /// Handles both standard `file://` URIs and Android Storage Access Framework
  /// `content://com.android.externalstorage.documents/tree/...` URIs.
  static String? resolveDirectoryUri(Uri uri) {
    if (uri.scheme == 'file') {
      try {
        return uri.toFilePath();
      } catch (_) {
        return Uri.decodeFull(uri.path);
      }
    }

    if (uri.scheme == 'content') {
      final decoded = Uri.decodeFull(uri.toString());
      final treeMarker = '/tree/';
      final treeIndex = decoded.indexOf(treeMarker);
      if (treeIndex >= 0) {
        var docId = decoded.substring(treeIndex + treeMarker.length);
        final docMarker = '/document/';
        final docIndex = docId.indexOf(docMarker);
        if (docIndex >= 0) {
          docId = docId.substring(0, docIndex);
        }

        if (docId.startsWith('raw:')) {
          return docId.substring('raw:'.length);
        }
        if (docId.startsWith('primary:')) {
          final rel = docId.substring('primary:'.length);
          return rel.isEmpty
              ? '/storage/emulated/0'
              : '/storage/emulated/0/$rel';
        }
        final colonIndex = docId.indexOf(':');
        if (colonIndex > 0) {
          final volume = docId.substring(0, colonIndex);
          final rel = docId.substring(colonIndex + 1);
          return rel.isEmpty ? '/storage/$volume' : '/storage/$volume/$rel';
        }
      }
      return decoded;
    }

    final text = uri.toString().trim();
    return text.isEmpty ? null : text;
  }

  /// Classifies a directory path into [FolderStorageType] heuristically.
  static FolderStorageType classifyStorageType(
    String path, {
    FolderStorageType fallback = FolderStorageType.internal,
  }) {
    final normalized = path.replaceAll('\\', '/').toLowerCase();

    if (normalized.contains('/usb') ||
        normalized.contains('usb-otg') ||
        normalized.contains('usbotg') ||
        normalized.contains('mass_storage') ||
        normalized.contains('/mnt/media_rw/usb')) {
      return FolderStorageType.usb;
    }

    final sdVolumeRegex = RegExp(r'/storage/[0-9a-f]{4}-[0-9a-f]{4}(/|$)');
    if (sdVolumeRegex.hasMatch(normalized) ||
        normalized.contains('sdcard') ||
        normalized.contains('sd_card') ||
        normalized.contains('extsd') ||
        normalized.contains('external_sd') ||
        normalized.contains('removable')) {
      return FolderStorageType.sdCard;
    }

    if (normalized.contains('/storage/emulated/0') ||
        normalized.contains('/internal/')) {
      return FolderStorageType.internal;
    }

    return fallback;
  }

  /// Builds a clean human-readable folder label for the Watched Folders UI.
  static String buildFolderDisplayName(
    String path,
    FolderStorageType storageType,
  ) {
    final trimmed = path.replaceAll(RegExp(r'[\\/]+$'), '');
    final base = p.basename(trimmed);
    final label = base.isEmpty ? trimmed : base;
    return switch (storageType) {
      FolderStorageType.internal => 'Internal / $label',
      FolderStorageType.sdCard => 'SD Card / $label',
      FolderStorageType.usb => 'USB / $label',
    };
  }

  // ---------------------------------------------------------------------------
  // Scanning
  // ---------------------------------------------------------------------------

  @override
  Future<ScanResult> scanFolder(WatchedFolder folder) async {
    return _scanFolders([folder]);
  }

  @override
  Future<ScanResult> scanAllWatchedFolders() async {
    final folders = await _repository.getWatchedFolders();
    final enabledFolders =
        folders.where((folder) => folder.isEnabled).toList(growable: false);
    return _scanFolders(enabledFolders);
  }

  Future<ScanResult> _scanFolders(List<WatchedFolder> folders) async {
    if (_isScanning) {
      return const ScanResult(
        errors: ['A library scan is already in progress.'],
      );
    }

    _isScanning = true;
    _cancelRequested = false;
    final stopwatch = Stopwatch()..start();
    final errors = <String>[];
    var foldersScanned = 0;
    var totalAddedTracks = 0;
    var totalImportedPlaylists = 0;

    try {
      // Phase 1: Discover audio & playlist files across target folders.
      final folderAudioFiles = <String, List<File>>{};
      final folderPlaylistFiles = <String, List<File>>{};
      var totalFilesToScan = 0;

      for (final folder in folders) {
        if (_cancelRequested) break;
        final dir = Directory(folder.path);
        final exists = await dir.exists();
        if (!exists) {
          // Virtual demo folders do not exist on disk; skip quietly.
          if (!DemoLibrarySeeder.demoFolderIds.contains(folder.id)) {
            errors.add('Folder not accessible: ${folder.path}');
          }
          continue;
        }

        final audioFiles = <File>[];
        final playlistFiles = <File>[];
        await _collectFiles(
          dir,
          audioFiles: audioFiles,
          playlistFiles: playlistFiles,
          errors: errors,
        );
        folderAudioFiles[folder.id] = audioFiles;
        folderPlaylistFiles[folder.id] = playlistFiles;
        totalFilesToScan += audioFiles.length;
      }

      var scannedFiles = 0;
      _emitProgress(
        ScanProgress(
          isScanning: true,
          currentFolder: folders.isNotEmpty ? folders.first.displayName : null,
          scannedFiles: 0,
          totalFiles: totalFilesToScan,
          addedTracks: 0,
          importedPlaylists: 0,
        ),
      );

      // Phase 2: Extract metadata, upsert tracks, and import M3U8 playlists.
      final artworkCacheDir = await _resolveArtworkCacheDir();
      final artworkPathByAlbumKey = <String, String>{};

      for (final folder in folders) {
        if (_cancelRequested) break;
        final audioFiles = folderAudioFiles[folder.id];
        if (audioFiles == null) continue;

        foldersScanned += 1;
        final discoveredTracks = <Track>[];
        final yearsByTrackId = <String, int>{};
        final nowMs = DateTime.now().millisecondsSinceEpoch;

        for (final file in audioFiles) {
          if (_cancelRequested) break;

          final extracted = await _extractTrack(
            file: file,
            folderId: folder.id,
            nowMs: nowMs,
            artworkCacheDir: artworkCacheDir,
            artworkPathByAlbumKey: artworkPathByAlbumKey,
            errors: errors,
          );

          scannedFiles += 1;
          if (extracted != null) {
            discoveredTracks.add(extracted.$1);
            if (extracted.$2 != null) {
              yearsByTrackId[extracted.$1.id] = extracted.$2!;
            }
            totalAddedTracks += 1;
          }

          _emitProgress(
            ScanProgress(
              isScanning: true,
              currentFolder: folder.displayName,
              scannedFiles: scannedFiles,
              totalFiles: totalFilesToScan,
              addedTracks: totalAddedTracks,
              importedPlaylists: totalImportedPlaylists,
            ),
          );
        }

        if (_cancelRequested) break;

        // Upsert discovered tracks and prune removed files for this folder.
        await _syncFolderTracks(
          folder: folder,
          discoveredTracks: discoveredTracks,
          yearsByTrackId: yearsByTrackId,
        );

        // Import discovered .m3u / .m3u8 playlists inside this folder.
        final playlistFiles = folderPlaylistFiles[folder.id] ?? const [];
        for (final playlistFile in playlistFiles) {
          if (_cancelRequested) break;
          try {
            final matchedIds = await importM3u8Playlist(playlistFile.path);
            if (matchedIds.isNotEmpty) {
              totalImportedPlaylists += 1;
            }
          } catch (e) {
            errors.add('Failed to import playlist ${playlistFile.path}: $e');
          }

          _emitProgress(
            ScanProgress(
              isScanning: true,
              currentFolder: folder.displayName,
              scannedFiles: scannedFiles,
              totalFiles: totalFilesToScan,
              addedTracks: totalAddedTracks,
              importedPlaylists: totalImportedPlaylists,
            ),
          );
        }
      }

      stopwatch.stop();
      return ScanResult(
        foldersScanned: foldersScanned,
        tracksFound: totalAddedTracks,
        playlistsImported: totalImportedPlaylists,
        errors: List<String>.unmodifiable(errors),
        duration: stopwatch.elapsed,
      );
    } finally {
      _isScanning = false;
      _emitProgress(
        ScanProgress(
          isScanning: false,
          currentFolder: null,
          scannedFiles: _currentProgress.scannedFiles,
          totalFiles: _currentProgress.totalFiles,
          addedTracks: totalAddedTracks,
          importedPlaylists: totalImportedPlaylists,
          errorMessage: errors.isEmpty ? null : errors.first,
        ),
      );
    }
  }

  Future<void> _collectFiles(
    Directory dir, {
    required List<File> audioFiles,
    required List<File> playlistFiles,
    required List<String> errors,
  }) async {
    try {
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (_cancelRequested) break;
        if (entity is! File) continue;

        final ext = p.extension(entity.path).toLowerCase();
        if (supportedAudioExtensions.contains(ext)) {
          audioFiles.add(entity);
        } else if (supportedPlaylistExtensions.contains(ext)) {
          playlistFiles.add(entity);
        }
      }
    } on FileSystemException catch (e) {
      errors.add('Unable to read directory ${dir.path}: ${e.message}');
    }
  }

  Future<(Track, int?)?> _extractTrack({
    required File file,
    required String folderId,
    required int nowMs,
    required Directory? artworkCacheDir,
    required Map<String, String> artworkPathByAlbumKey,
    required List<String> errors,
  }) async {
    final normalizedPath = p.normalize(file.path);
    final ext = p.extension(normalizedPath).toLowerCase();
    final formatLabel = _formatLabelForExtension(ext);
    final mimeType = _mimeTypeForExtension(ext);

    int? fileSizeBytes;
    try {
      fileSizeBytes = await file.length();
    } catch (_) {
      fileSizeBytes = null;
    }

    AudioMetadata? metadata;
    try {
      metadata = readMetadata(file, getImage: true);
    } on MetadataParserException catch (e) {
      errors.add('Metadata fallback for ${p.basename(normalizedPath)}: ${e.message}');
    } catch (e) {
      errors.add('Metadata fallback for ${p.basename(normalizedPath)}: $e');
    }

    final replayGainDb = _tryReadReplayGainDb(file);

    final fallbackTitle = _cleanFilenameTitle(normalizedPath);
    final parentDirName = p.basename(p.dirname(normalizedPath));
    final title = _nonEmptyOrFallback(metadata?.title, fallbackTitle);
    final artist = _nonEmptyOrFallback(
      metadata?.artist,
      _nonEmptyOrFallback(metadata?.albumArtist, 'Unknown Artist'),
    );
    final album = _nonEmptyOrFallback(
      metadata?.album,
      parentDirName.isNotEmpty ? parentDirName : 'Unknown Album',
    );
    final albumArtist = _trimOrNull(metadata?.albumArtist);

    final rawBitrate = metadata?.bitrate;
    final bitrateKbps = rawBitrate == null
        ? null
        : (rawBitrate > 10000 ? (rawBitrate / 1000).round() : rawBitrate);

    final sampleRateHz = metadata?.sampleRate;
    final bitDepth = _inferBitDepth(
      formatLabel: formatLabel,
      sampleRateHz: sampleRateHz,
      bitrateKbps: bitrateKbps,
    );

    final durationMs = metadata?.duration?.inMilliseconds ?? 0;
    final year = _extractValidYear(metadata?.year);

    String? artworkPath;
    final pictures = metadata?.pictures;
    if (pictures != null && pictures.isNotEmpty && artworkCacheDir != null) {
      final albumKey = '${(albumArtist ?? artist).toLowerCase()}::${album.toLowerCase()}';
      artworkPath = artworkPathByAlbumKey[albumKey];
      if (artworkPath == null) {
        final chosen = _selectPrimaryPicture(pictures);
        artworkPath = await _cacheArtwork(
          cacheDir: artworkCacheDir,
          albumKey: albumKey,
          picture: chosen,
        );
        if (artworkPath != null) {
          artworkPathByAlbumKey[albumKey] = artworkPath;
        }
      }
    }

    final track = Track(
      id: 'local_${_stableHashHex(normalizedPath.toLowerCase())}',
      title: title,
      artist: artist,
      album: album,
      albumArtist: albumArtist,
      trackNumber: metadata?.trackNumber,
      discNumber: metadata?.discNumber,
      durationMs: durationMs,
      filePath: normalizedPath,
      assetPath: null,
      mimeType: mimeType,
      formatLabel: formatLabel,
      bitrateKbps: bitrateKbps,
      sampleRateHz: sampleRateHz,
      bitDepth: bitDepth,
      fileSizeBytes: fileSizeBytes,
      artworkPath: artworkPath,
      replayGainTrackDb: replayGainDb,
      playCount: 0,
      dateAddedMs: nowMs,
      folderId: folderId,
      isDemo: false,
    );

    return (track, year);
  }

  Future<void> _syncFolderTracks({
    required WatchedFolder folder,
    required List<Track> discoveredTracks,
    required Map<String, int> yearsByTrackId,
  }) async {
    final repo = _repository;

    final existingFolderTracks = await repo.getTracksByFolder(folder.id);
    final discoveredPaths = discoveredTracks
        .map((t) => t.filePath?.toLowerCase())
        .whereType<String>()
        .toSet();

    // If files were deleted from disk, remove stale tracks cleanly without
    // losing play counts or playlist memberships for surviving tracks.
    final staleTrackIds = existingFolderTracks
        .where(
          (existing) =>
              existing.filePath != null &&
              !discoveredPaths.contains(existing.filePath!.toLowerCase()),
        )
        .map((existing) => existing.id)
        .toList(growable: false);

    if (repo is SqfliteLibraryRepository) {
      if (staleTrackIds.isNotEmpty) {
        await repo.deleteTracksByIds(staleTrackIds);
      }
      await repo.upsertTracksWithYears(
        discoveredTracks,
        yearsByTrackId: yearsByTrackId,
      );
      await repo.updateFolderStats(
        folder.id,
        trackCount: discoveredTracks.length,
        lastScannedMs: DateTime.now().millisecondsSinceEpoch,
      );
    } else {
      if (staleTrackIds.isNotEmpty && discoveredTracks.isEmpty) {
        await repo.deleteTracksByFolder(folder.id);
      }
      await repo.upsertTracks(discoveredTracks);
      await repo.upsertWatchedFolder(
        folder.copyWith(
          trackCount: discoveredTracks.length,
          lastScannedMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Demo Library & M3U8 Import
  // ---------------------------------------------------------------------------

  @override
  Future<void> seedDemoLibraryIfNeeded({required bool demoEnabled}) =>
      _demoSeeder.seedIfNeeded(demoEnabled: demoEnabled);

  @override
  Future<List<String>> importM3u8Playlist(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      return const [];
    }

    final parsed = await _m3u8Parser.parseFile(file);
    final localEntries = parsed.entries
        .where((entry) => !entry.isRemote)
        .toList(growable: false);
    if (localEntries.isEmpty) {
      return const [];
    }

    final allTracks = await _repository.getAllTracks(includeDemo: true);
    final byNormalizedPath = <String, Track>{};
    final byBasename = <String, List<Track>>{};

    for (final track in allTracks) {
      final path = track.filePath;
      if (path == null || path.isEmpty) continue;
      final normalized = _canonicalPathKey(path);
      byNormalizedPath[normalized] = track;
      final base = p.basename(path).toLowerCase();
      byBasename.putIfAbsent(base, () => <Track>[]).add(track);
    }

    final matchedTrackIds = <String>[];
    for (final entry in localEntries) {
      final canonical = _canonicalPathKey(entry.resolvedPath);
      var match = byNormalizedPath[canonical];

      if (match == null) {
        final base = p.basename(entry.resolvedPath).toLowerCase();
        final candidates = byBasename[base];
        if (candidates != null && candidates.length == 1) {
          match = candidates.first;
        }
      }

      if (match != null) {
        matchedTrackIds.add(match.id);
      }
    }

    if (matchedTrackIds.isEmpty) {
      return const [];
    }

    final normalizedSourcePath = p.normalize(filePath);
    final playlistName = parsed.playlistName?.trim().isNotEmpty == true
        ? parsed.playlistName!.trim()
        : p.basenameWithoutExtension(normalizedSourcePath);

    final repo = _repository;
    if (repo is SqfliteLibraryRepository) {
      final existing = await repo.getPlaylistBySourcePath(normalizedSourcePath);
      final playlist = existing ??
          await repo.createPlaylist(
            id: 'm3u8_${_stableHashHex(normalizedSourcePath.toLowerCase())}',
            name: playlistName,
            kind: PlaylistKind.m3u8,
            sourcePath: normalizedSourcePath,
          );
      await repo.replacePlaylistTracks(playlist.id, matchedTrackIds);
    } else {
      final created = await repo.createPlaylist(
        name: playlistName,
        kind: PlaylistKind.m3u8,
        sourcePath: normalizedSourcePath,
      );
      await repo.addTracksToPlaylist(created.id, matchedTrackIds);
    }

    return List<String>.unmodifiable(matchedTrackIds);
  }

  @override
  Future<void> cancelScan() async {
    _cancelRequested = true;
  }

  /// Releases the scan progress broadcast stream controller.
  Future<void> dispose() async {
    if (!_progressController.isClosed) {
      await _progressController.close();
    }
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  Future<Directory?> _resolveArtworkCacheDir() async {
    if (_artworkCacheDirectory != null) {
      if (!await _artworkCacheDirectory!.exists()) {
        await _artworkCacheDirectory!.create(recursive: true);
      }
      return _artworkCacheDirectory;
    }

    try {
      final supportDir = await getApplicationSupportDirectory();
      final cacheDir = Directory(p.join(supportDir.path, 'artwork_cache'));
      if (!await cacheDir.exists()) {
        await cacheDir.create(recursive: true);
      }
      _artworkCacheDirectory = cacheDir;
      return cacheDir;
    } catch (_) {
      return null;
    }
  }

  Picture _selectPrimaryPicture(List<Picture> pictures) {
    for (final picture in pictures) {
      if (picture.pictureType == PictureType.coverFront) {
        return picture;
      }
    }
    return pictures.first;
  }

  Future<String?> _cacheArtwork({
    required Directory cacheDir,
    required String albumKey,
    required Picture picture,
  }) async {
    if (picture.bytes.isEmpty) return null;
    final ext = _imageExtensionForMime(picture.mimetype);
    final fileName = 'art_${_stableHashHex(albumKey)}$ext';
    final target = File(p.join(cacheDir.path, fileName));
    try {
      if (!await target.exists()) {
        await target.writeAsBytes(picture.bytes, flush: true);
      }
      return target.path;
    } catch (_) {
      return null;
    }
  }

  double? _tryReadReplayGainDb(File file) {
    try {
      final raw = readAllMetadata(file, getImage: false);
      if (raw is VorbisMetadata) {
        final rawGain = raw.replayGainTrackGain.isEmpty
            ? null
            : raw.replayGainTrackGain.first;
        return _parseReplayGainValue(rawGain);
      }
      if (raw is Mp3Metadata) {
        for (final entry in raw.customMetadata.entries) {
          if (entry.key.toUpperCase() == 'REPLAYGAIN_TRACK_GAIN') {
            return _parseReplayGainValue(entry.value);
          }
        }
      }
    } catch (_) {
      // Optional tag; ignore files without ReplayGain metadata.
    }
    return null;
  }

  double? _parseReplayGainValue(String? rawValue) {
    if (rawValue == null || rawValue.trim().isEmpty) return null;
    final match = RegExp(r'[-+]?\d+(?:\.\d+)?').firstMatch(rawValue);
    if (match == null) return null;
    return double.tryParse(match.group(0)!);
  }

  int? _extractValidYear(DateTime? date) {
    if (date == null) return null;
    final year = date.year;
    if (year < 1900 || year > 2100) return null;
    return year;
  }

  int? _inferBitDepth({
    required String formatLabel,
    required int? sampleRateHz,
    required int? bitrateKbps,
  }) {
    if (formatLabel != 'FLAC' &&
        formatLabel != 'ALAC' &&
        formatLabel != 'WAV') {
      return null;
    }
    if (sampleRateHz != null && sampleRateHz > 48000) {
      return 24;
    }
    if (bitrateKbps != null && bitrateKbps >= 1500) {
      return 24;
    }
    return 16;
  }

  String _cleanFilenameTitle(String filePath) {
    var name = p.basenameWithoutExtension(filePath).trim();
    name = name.replaceFirst(RegExp(r'^\d{1,2}\s*[-._)]\s*'), '').trim();
    return name.isEmpty ? 'Untitled Track' : name;
  }

  String _nonEmptyOrFallback(String? value, String fallback) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return fallback;
    return trimmed;
  }

  String? _trimOrNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  String _canonicalPathKey(String path) =>
      p.normalize(path).replaceAll('\\', '/').toLowerCase();

  String _formatLabelForExtension(String ext) {
    return switch (ext) {
      '.flac' => 'FLAC',
      '.mp3' => 'MP3',
      '.m4a' => 'M4A',
      '.aac' => 'AAC',
      '.ogg' => 'OGG',
      '.opus' => 'OPUS',
      '.wav' => 'WAV',
      '.alac' => 'ALAC',
      _ => ext.replaceFirst('.', '').toUpperCase(),
    };
  }

  String _mimeTypeForExtension(String ext) {
    return switch (ext) {
      '.flac' => 'audio/flac',
      '.mp3' => 'audio/mpeg',
      '.m4a' => 'audio/mp4',
      '.aac' => 'audio/aac',
      '.ogg' => 'audio/ogg',
      '.opus' => 'audio/opus',
      '.wav' => 'audio/wav',
      '.alac' => 'audio/mp4',
      _ => 'audio/*',
    };
  }

  String _imageExtensionForMime(String mimeType) {
    final lower = mimeType.toLowerCase();
    if (lower.contains('png')) return '.png';
    if (lower.contains('webp')) return '.webp';
    return '.jpg';
  }

  /// Deterministic 64-bit unsigned hex digest built from two 32-bit FNV-1a
  /// passes so output is always positive lowercase hex across all platforms.
  static String _stableHashHex(String input) {
    var h1 = 0x811c9dc5;
    var h2 = 0x9e3779b9;
    for (final unit in input.codeUnits) {
      h1 ^= unit;
      h1 = (h1 * 0x01000193) & 0xFFFFFFFF;
      h2 ^= (unit + 31);
      h2 = (h2 * 0x01000193) & 0xFFFFFFFF;
    }
    return h1.toRadixString(16).padLeft(8, '0') +
        h2.toRadixString(16).padLeft(8, '0');
  }
}
