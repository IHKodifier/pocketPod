import 'package:flutter/foundation.dart';

const _unset = Object();

/// Immutable summary of an album aggregated from local tracks.
@immutable
class AlbumSummary {
  const AlbumSummary({
    required this.name,
    required this.artist,
    this.year,
    required this.trackCount,
    required this.totalDurationMs,
    this.artworkPath,
    this.artworkBytes,
    required this.formatLabel,
  });

  final String name;
  final String artist;
  final int? year;
  final int trackCount;
  final int totalDurationMs;
  final String? artworkPath;
  final Uint8List? artworkBytes;
  final String formatLabel;

  Duration get totalDuration => Duration(milliseconds: totalDurationMs);

  AlbumSummary copyWith({
    String? name,
    String? artist,
    Object? year = _unset,
    int? trackCount,
    int? totalDurationMs,
    Object? artworkPath = _unset,
    Object? artworkBytes = _unset,
    String? formatLabel,
  }) {
    return AlbumSummary(
      name: name ?? this.name,
      artist: artist ?? this.artist,
      year: identical(year, _unset) ? this.year : year as int?,
      trackCount: trackCount ?? this.trackCount,
      totalDurationMs: totalDurationMs ?? this.totalDurationMs,
      artworkPath: identical(artworkPath, _unset)
          ? this.artworkPath
          : artworkPath as String?,
      artworkBytes: identical(artworkBytes, _unset)
          ? this.artworkBytes
          : artworkBytes as Uint8List?,
      formatLabel: formatLabel ?? this.formatLabel,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AlbumSummary &&
        other.name == name &&
        other.artist == artist &&
        other.year == year &&
        other.trackCount == trackCount &&
        other.totalDurationMs == totalDurationMs &&
        other.artworkPath == artworkPath &&
        listEquals(other.artworkBytes, artworkBytes) &&
        other.formatLabel == formatLabel;
  }

  @override
  int get hashCode => Object.hash(
        name,
        artist,
        year,
        trackCount,
        totalDurationMs,
        artworkPath,
        artworkBytes == null ? null : Object.hashAll(artworkBytes!),
        formatLabel,
      );

  @override
  String toString() =>
      'AlbumSummary(name: $name, artist: $artist, tracks: $trackCount, format: $formatLabel)';
}
