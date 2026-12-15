import 'package:flutter/foundation.dart';

const _unset = Object();

/// Immutable summary of an artist aggregated from local tracks.
@immutable
class ArtistSummary {
  const ArtistSummary({
    required this.name,
    required this.albumCount,
    required this.trackCount,
    required this.isHiRes,
    required this.initials,
    this.sampleArtwork,
    this.sampleArtworkBytes,
  });

  final String name;
  final int albumCount;
  final int trackCount;
  final bool isHiRes;
  final String initials;

  /// Optional path or asset reference for a representative artwork image.
  final String? sampleArtwork;

  /// Optional embedded artwork bytes when no file path is cached.
  final Uint8List? sampleArtworkBytes;

  static String computeInitials(String artistName) {
    final trimmed = artistName.trim();
    if (trimmed.isEmpty) return '?';
    final words = trimmed.split(RegExp(r'\s+'));
    if (words.length == 1) {
      final word = words.first;
      return word.substring(0, word.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }

  ArtistSummary copyWith({
    String? name,
    int? albumCount,
    int? trackCount,
    bool? isHiRes,
    String? initials,
    Object? sampleArtwork = _unset,
    Object? sampleArtworkBytes = _unset,
  }) {
    return ArtistSummary(
      name: name ?? this.name,
      albumCount: albumCount ?? this.albumCount,
      trackCount: trackCount ?? this.trackCount,
      isHiRes: isHiRes ?? this.isHiRes,
      initials: initials ?? this.initials,
      sampleArtwork: identical(sampleArtwork, _unset)
          ? this.sampleArtwork
          : sampleArtwork as String?,
      sampleArtworkBytes: identical(sampleArtworkBytes, _unset)
          ? this.sampleArtworkBytes
          : sampleArtworkBytes as Uint8List?,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ArtistSummary &&
        other.name == name &&
        other.albumCount == albumCount &&
        other.trackCount == trackCount &&
        other.isHiRes == isHiRes &&
        other.initials == initials &&
        other.sampleArtwork == sampleArtwork &&
        listEquals(other.sampleArtworkBytes, sampleArtworkBytes);
  }

  @override
  int get hashCode => Object.hash(
        name,
        albumCount,
        trackCount,
        isHiRes,
        initials,
        sampleArtwork,
        sampleArtworkBytes == null ? null : Object.hashAll(sampleArtworkBytes!),
      );

  @override
  String toString() =>
      'ArtistSummary(name: $name, albums: $albumCount, tracks: $trackCount, hiRes: $isHiRes)';
}
