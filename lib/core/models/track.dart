import 'package:flutter/foundation.dart';

const _unset = Object();

/// Immutable domain representation of an audio track in PocketPod.
@immutable
class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    this.albumArtist,
    this.trackNumber,
    this.discNumber,
    required this.durationMs,
    this.filePath,
    this.assetPath,
    this.mimeType,
    required this.formatLabel,
    this.bitrateKbps,
    this.sampleRateHz,
    this.bitDepth,
    this.fileSizeBytes,
    this.artworkPath,
    this.artworkBytes,
    this.replayGainTrackDb,
    this.playCount = 0,
    required this.dateAddedMs,
    this.folderId,
    this.isDemo = false,
    this.lastPositionMs = 0,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final String? albumArtist;
  final int? trackNumber;
  final int? discNumber;
  final int durationMs;
  final String? filePath;
  final String? assetPath;
  final String? mimeType;
  final String formatLabel;
  final int? bitrateKbps;
  final int? sampleRateHz;
  final int? bitDepth;
  final int? fileSizeBytes;
  final String? artworkPath;
  final Uint8List? artworkBytes;
  final double? replayGainTrackDb;
  final int playCount;
  final int dateAddedMs;
  final String? folderId;
  final bool isDemo;
  final int lastPositionMs;

  Duration get duration => Duration(milliseconds: durationMs);

  bool get isLossless {
    final upper = formatLabel.toUpperCase();
    return upper == 'FLAC' ||
        upper == 'ALAC' ||
        upper == 'WAV' ||
        upper == 'AIFF' ||
        upper == 'DSD';
  }

  bool get isHiRes {
    final highSampleRate = sampleRateHz != null && sampleRateHz! > 48000;
    final highBitDepth = bitDepth != null && bitDepth! >= 24;
    return highSampleRate || highBitDepth;
  }

  String get audioSpecsSummary {
    final parts = <String>[formatLabel.toUpperCase()];
    if (bitDepth != null && sampleRateHz != null) {
      final khz = sampleRateHz! / 1000.0;
      final khzText = khz == khz.roundToDouble()
          ? khz.toInt().toString()
          : khz.toStringAsFixed(1);
      parts.add('$bitDepth-bit / $khzText kHz');
    } else if (bitrateKbps != null) {
      parts.add('$bitrateKbps kbps');
    } else if (sampleRateHz != null) {
      final khz = sampleRateHz! / 1000.0;
      final khzText = khz == khz.roundToDouble()
          ? khz.toInt().toString()
          : khz.toStringAsFixed(1);
      parts.add('$khzText kHz');
    }
    return parts.join(' · ');
  }

  Track copyWith({
    String? id,
    String? title,
    String? artist,
    String? album,
    Object? albumArtist = _unset,
    Object? trackNumber = _unset,
    Object? discNumber = _unset,
    int? durationMs,
    Object? filePath = _unset,
    Object? assetPath = _unset,
    Object? mimeType = _unset,
    String? formatLabel,
    Object? bitrateKbps = _unset,
    Object? sampleRateHz = _unset,
    Object? bitDepth = _unset,
    Object? fileSizeBytes = _unset,
    Object? artworkPath = _unset,
    Object? artworkBytes = _unset,
    Object? replayGainTrackDb = _unset,
    int? playCount,
    int? dateAddedMs,
    Object? folderId = _unset,
    bool? isDemo,
    int? lastPositionMs,
  }) {
    return Track(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      albumArtist: identical(albumArtist, _unset)
          ? this.albumArtist
          : albumArtist as String?,
      trackNumber: identical(trackNumber, _unset)
          ? this.trackNumber
          : trackNumber as int?,
      discNumber: identical(discNumber, _unset)
          ? this.discNumber
          : discNumber as int?,
      durationMs: durationMs ?? this.durationMs,
      filePath:
          identical(filePath, _unset) ? this.filePath : filePath as String?,
      assetPath:
          identical(assetPath, _unset) ? this.assetPath : assetPath as String?,
      mimeType:
          identical(mimeType, _unset) ? this.mimeType : mimeType as String?,
      formatLabel: formatLabel ?? this.formatLabel,
      bitrateKbps: identical(bitrateKbps, _unset)
          ? this.bitrateKbps
          : bitrateKbps as int?,
      sampleRateHz: identical(sampleRateHz, _unset)
          ? this.sampleRateHz
          : sampleRateHz as int?,
      bitDepth:
          identical(bitDepth, _unset) ? this.bitDepth : bitDepth as int?,
      fileSizeBytes: identical(fileSizeBytes, _unset)
          ? this.fileSizeBytes
          : fileSizeBytes as int?,
      artworkPath: identical(artworkPath, _unset)
          ? this.artworkPath
          : artworkPath as String?,
      artworkBytes: identical(artworkBytes, _unset)
          ? this.artworkBytes
          : artworkBytes as Uint8List?,
      replayGainTrackDb: identical(replayGainTrackDb, _unset)
          ? this.replayGainTrackDb
          : replayGainTrackDb as double?,
      playCount: playCount ?? this.playCount,
      dateAddedMs: dateAddedMs ?? this.dateAddedMs,
      folderId:
          identical(folderId, _unset) ? this.folderId : folderId as String?,
      isDemo: isDemo ?? this.isDemo,
      lastPositionMs: lastPositionMs ?? this.lastPositionMs,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Track &&
        other.id == id &&
        other.title == title &&
        other.artist == artist &&
        other.album == album &&
        other.albumArtist == albumArtist &&
        other.trackNumber == trackNumber &&
        other.discNumber == discNumber &&
        other.durationMs == durationMs &&
        other.filePath == filePath &&
        other.assetPath == assetPath &&
        other.mimeType == mimeType &&
        other.formatLabel == formatLabel &&
        other.bitrateKbps == bitrateKbps &&
        other.sampleRateHz == sampleRateHz &&
        other.bitDepth == bitDepth &&
        other.fileSizeBytes == fileSizeBytes &&
        other.artworkPath == artworkPath &&
        listEquals(other.artworkBytes, artworkBytes) &&
        other.replayGainTrackDb == replayGainTrackDb &&
        other.playCount == playCount &&
        other.dateAddedMs == dateAddedMs &&
        other.folderId == folderId &&
        other.isDemo == isDemo &&
        other.lastPositionMs == lastPositionMs;
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        title,
        artist,
        album,
        albumArtist,
        trackNumber,
        discNumber,
        durationMs,
        filePath,
        assetPath,
        mimeType,
        formatLabel,
        bitrateKbps,
        sampleRateHz,
        bitDepth,
        fileSizeBytes,
        artworkPath,
        artworkBytes == null ? null : Object.hashAll(artworkBytes!),
        replayGainTrackDb,
        playCount,
        dateAddedMs,
        folderId,
        isDemo,
        lastPositionMs,
      ]);

  @override
  String toString() =>
      'Track(id: $id, title: $title, artist: $artist, album: $album, format: $formatLabel)';
}
