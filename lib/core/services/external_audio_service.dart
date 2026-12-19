import 'dart:io';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/track.dart';
import 'platform_bridge.dart';

/// Handles tracks opened externally from Android file browsers (`ACTION_VIEW`)
/// and sharing the currently playing track via the native OS share sheet.
abstract final class ExternalAudioService {
  /// Builds a playable [Track] from an [IncomingAudioFile] handed off by
  /// Android, extracting embedded tags and artwork when available and falling
  /// back gracefully to the filename.
  static Future<Track> buildTrackFromIncomingFile(
    IncomingAudioFile incoming,
  ) async {
    final filePath = p.normalize(incoming.filePath);
    final file = File(filePath);
    final ext = p.extension(filePath).toLowerCase();
    final formatLabel = formatLabelForExtension(ext);
    final mimeType = normalizeMimeType(incoming.mimeType, ext);

    int? fileSizeBytes = incoming.sizeBytes;
    if (fileSizeBytes == null) {
      try {
        if (await file.exists()) {
          fileSizeBytes = await file.length();
        }
      } catch (_) {
        fileSizeBytes = null;
      }
    }

    AudioMetadata? metadata;
    try {
      if (await file.exists()) {
        metadata = readMetadata(file, getImage: true);
      }
    } catch (_) {
      metadata = null;
    }

    final baseName = incoming.displayName?.trim().isNotEmpty == true
        ? incoming.displayName!.trim()
        : p.basename(filePath);
    final fallbackTitle = _cleanFilenameTitle(baseName);
    final title = _nonEmptyOrFallback(metadata?.title, fallbackTitle);
    final artist = _nonEmptyOrFallback(
      metadata?.artist,
      _nonEmptyOrFallback(metadata?.albumArtist, 'Unknown Artist'),
    );
    final album = _nonEmptyOrFallback(metadata?.album, 'External File');
    final albumArtist = _trimOrNull(metadata?.albumArtist);

    final rawBitrate = metadata?.bitrate;
    final bitrateKbps = rawBitrate == null
        ? null
        : (rawBitrate > 10000 ? (rawBitrate / 1000).round() : rawBitrate);

    Uint8List? artworkBytes;
    final pictures = metadata?.pictures;
    if (pictures != null && pictures.isNotEmpty) {
      final bytes = pictures.first.bytes;
      if (bytes.isNotEmpty) {
        artworkBytes = Uint8List.fromList(bytes);
      }
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    return Track(
      id: 'ext_${filePath.hashCode.abs()}',
      title: title,
      artist: artist,
      album: album,
      albumArtist: albumArtist,
      durationMs: metadata?.duration?.inMilliseconds ?? 0,
      filePath: filePath,
      mimeType: mimeType,
      formatLabel: formatLabel,
      bitrateKbps: bitrateKbps,
      sampleRateHz: metadata?.sampleRate,
      fileSizeBytes: fileSizeBytes,
      artworkBytes: artworkBytes,
      dateAddedMs: nowMs,
      isDemo: false,
    );
  }

  /// Opens the native Android share sheet for [track].
  ///
  /// For local filesystem tracks, shares the file directly via `FileProvider`.
  /// For bundled demo tracks (`assetPath`), extracts the asset into
  /// `<tempDir>/share_cache/` first so it can be shared identically.
  static Future<bool> shareTrack(Track track) async {
    final shareTitle = _buildShareTitle(track);
    final localPath = track.filePath?.trim();
    if (localPath != null && localPath.isNotEmpty) {
      final ext = p.extension(localPath).toLowerCase();
      return PocketPodPlatformBridge.shareAudioFile(
        filePath: localPath,
        mimeType: normalizeMimeType(track.mimeType, ext),
        title: shareTitle,
      );
    }

    final assetPath = track.assetPath?.trim();
    if (assetPath != null && assetPath.isNotEmpty) {
      try {
        final byteData = await rootBundle.load(assetPath);
        final tempDir = await getTemporaryDirectory();
        final cacheDir = Directory(p.join(tempDir.path, 'share_cache'));
        if (!await cacheDir.exists()) {
          await cacheDir.create(recursive: true);
        }
        final ext = p.extension(assetPath).toLowerCase();
        final safeName = _sanitizeFileName(
          '${track.artist} - ${track.title}${ext.isNotEmpty ? ext : '.mp3'}',
        );
        final outFile = File(p.join(cacheDir.path, safeName));
        final bytes = byteData.buffer.asUint8List(
          byteData.offsetInBytes,
          byteData.lengthInBytes,
        );
        await outFile.writeAsBytes(bytes, flush: true);
        return PocketPodPlatformBridge.shareAudioFile(
          filePath: outFile.path,
          mimeType: normalizeMimeType(track.mimeType, ext),
          title: shareTitle,
        );
      } catch (_) {
        return false;
      }
    }

    return false;
  }

  static String _buildShareTitle(Track track) {
    final title = track.title.trim();
    final artist = track.artist.trim();
    if (artist.isNotEmpty && artist.toLowerCase() != 'unknown artist') {
      return '$title — $artist';
    }
    return title.isNotEmpty ? title : 'Audio Track';
  }

  static String formatLabelForExtension(String ext) {
    return switch (ext.toLowerCase()) {
      '.flac' => 'FLAC',
      '.mp3' => 'MP3',
      '.m4a' => 'M4A',
      '.aac' => 'AAC',
      '.ogg' => 'OGG',
      '.opus' => 'OPUS',
      '.wav' => 'WAV',
      '.alac' => 'ALAC',
      '.aiff' || '.aif' => 'AIFF',
      _ => ext.replaceFirst('.', '').toUpperCase().isEmpty
          ? 'AUDIO'
          : ext.replaceFirst('.', '').toUpperCase(),
    };
  }

  static String normalizeMimeType(String? rawMime, String ext) {
    final trimmed = rawMime?.trim().toLowerCase() ?? '';
    if (trimmed.startsWith('audio/') && trimmed != 'audio/*') {
      return trimmed;
    }
    return switch (ext.toLowerCase()) {
      '.mp3' => 'audio/mpeg',
      '.flac' => 'audio/flac',
      '.m4a' || '.mp4' || '.alac' => 'audio/mp4',
      '.aac' => 'audio/aac',
      '.ogg' => 'audio/ogg',
      '.opus' => 'audio/opus',
      '.wav' => 'audio/wav',
      '.aiff' || '.aif' => 'audio/aiff',
      _ => 'audio/*',
    };
  }

  static String _cleanFilenameTitle(String fileName) {
    final withoutExt = p.basenameWithoutExtension(fileName);
    final cleaned = withoutExt.replaceAll('_', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned.isNotEmpty ? cleaned : 'Untitled Track';
  }

  static String _sanitizeFileName(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')
        .replaceAll('..', '_')
        .trim();
    return cleaned.isNotEmpty ? cleaned : 'PocketPod_Track.mp3';
  }

  static String? _trimOrNull(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  static String _nonEmptyOrFallback(String? value, String fallback) {
    return _trimOrNull(value) ?? fallback;
  }
}