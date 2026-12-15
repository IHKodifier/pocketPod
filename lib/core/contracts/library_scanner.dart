import 'package:flutter/foundation.dart';

import '../models/models.dart';

const _unset = Object();

/// Live progress snapshot emitted while scanning local audio directories.
@immutable
class ScanProgress {
  const ScanProgress({
    this.isScanning = false,
    this.currentFolder,
    this.scannedFiles = 0,
    this.totalFiles = 0,
    this.addedTracks = 0,
    this.importedPlaylists = 0,
    this.errorMessage,
  });

  const ScanProgress.idle() : this();

  final bool isScanning;
  final String? currentFolder;
  final int scannedFiles;
  final int totalFiles;
  final int addedTracks;
  final int importedPlaylists;
  final String? errorMessage;

  double get fraction {
    if (totalFiles <= 0) return 0.0;
    return (scannedFiles / totalFiles).clamp(0.0, 1.0);
  }

  ScanProgress copyWith({
    bool? isScanning,
    Object? currentFolder = _unset,
    int? scannedFiles,
    int? totalFiles,
    int? addedTracks,
    int? importedPlaylists,
    Object? errorMessage = _unset,
  }) {
    return ScanProgress(
      isScanning: isScanning ?? this.isScanning,
      currentFolder: identical(currentFolder, _unset)
          ? this.currentFolder
          : currentFolder as String?,
      scannedFiles: scannedFiles ?? this.scannedFiles,
      totalFiles: totalFiles ?? this.totalFiles,
      addedTracks: addedTracks ?? this.addedTracks,
      importedPlaylists: importedPlaylists ?? this.importedPlaylists,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ScanProgress &&
        other.isScanning == isScanning &&
        other.currentFolder == currentFolder &&
        other.scannedFiles == scannedFiles &&
        other.totalFiles == totalFiles &&
        other.addedTracks == addedTracks &&
        other.importedPlaylists == importedPlaylists &&
        other.errorMessage == errorMessage;
  }

  @override
  int get hashCode => Object.hash(
        isScanning,
        currentFolder,
        scannedFiles,
        totalFiles,
        addedTracks,
        importedPlaylists,
        errorMessage,
      );
}

/// Summary returned when a folder or full library scan completes.
@immutable
class ScanResult {
  const ScanResult({
    this.foldersScanned = 0,
    this.tracksFound = 0,
    this.playlistsImported = 0,
    this.errors = const [],
    this.duration = Duration.zero,
  });

  final int foldersScanned;
  final int tracksFound;
  final int playlistsImported;
  final List<String> errors;
  final Duration duration;

  bool get hasErrors => errors.isNotEmpty;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ScanResult &&
        other.foldersScanned == foldersScanned &&
        other.tracksFound == tracksFound &&
        other.playlistsImported == playlistsImported &&
        listEquals(other.errors, errors) &&
        other.duration == duration;
  }

  @override
  int get hashCode => Object.hash(
        foldersScanned,
        tracksFound,
        playlistsImported,
        Object.hashAll(errors),
        duration,
      );
}

/// Contract for local audio file discovery, metadata reading, M3U8 import, and demo seeding.
abstract interface class LibraryScanner {
  Stream<ScanProgress> get progressStream;
  ScanProgress get currentProgress;

  Future<bool> hasStoragePermission();
  Future<bool> requestStoragePermission();

  /// Opens a system folder picker and registers the chosen directory as a watched folder.
  Future<WatchedFolder?> pickAndAddFolder({
    FolderStorageType storageType = FolderStorageType.internal,
  });

  Future<ScanResult> scanFolder(WatchedFolder folder);
  Future<ScanResult> scanAllWatchedFolders();

  /// Seeds or removes the built-in bundled demo library tracks.
  Future<void> seedDemoLibraryIfNeeded({required bool demoEnabled});

  /// Parses an `.m3u` / `.m3u8` playlist file and imports matching local tracks.
  Future<List<String>> importM3u8Playlist(String filePath);

  Future<void> cancelScan();
}
