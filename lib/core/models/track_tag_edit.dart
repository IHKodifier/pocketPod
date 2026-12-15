import 'package:flutter/foundation.dart';

import 'track.dart';

const _unset = Object();

/// User-edited ID3 / audio metadata payload for a [Track].
@immutable
class TrackTagEdit {
  const TrackTagEdit({
    required this.title,
    required this.artist,
    required this.album,
    this.albumArtist,
    this.trackNumber,
    this.discNumber,
    this.year,
    this.genre,
  });

  /// Builds an initial [TrackTagEdit] seeded from an existing [Track].
  factory TrackTagEdit.fromTrack(
    Track track, {
    int? year,
    String? genre,
  }) {
    return TrackTagEdit(
      title: track.title,
      artist: track.artist,
      album: track.album,
      albumArtist: track.albumArtist,
      trackNumber: track.trackNumber,
      discNumber: track.discNumber,
      year: year,
      genre: genre,
    );
  }

  final String title;
  final String artist;
  final String album;
  final String? albumArtist;
  final int? trackNumber;
  final int? discNumber;
  final int? year;
  final String? genre;

  TrackTagEdit copyWith({
    String? title,
    String? artist,
    String? album,
    Object? albumArtist = _unset,
    Object? trackNumber = _unset,
    Object? discNumber = _unset,
    Object? year = _unset,
    Object? genre = _unset,
  }) {
    return TrackTagEdit(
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
      year: identical(year, _unset) ? this.year : year as int?,
      genre: identical(genre, _unset) ? this.genre : genre as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TrackTagEdit &&
        other.title == title &&
        other.artist == artist &&
        other.album == album &&
        other.albumArtist == albumArtist &&
        other.trackNumber == trackNumber &&
        other.discNumber == discNumber &&
        other.year == year &&
        other.genre == genre;
  }

  @override
  int get hashCode => Object.hash(
        title,
        artist,
        album,
        albumArtist,
        trackNumber,
        discNumber,
        year,
        genre,
      );

  @override
  String toString() =>
      'TrackTagEdit(title: $title, artist: $artist, album: $album, '
      'albumArtist: $albumArtist, track: $trackNumber, disc: $discNumber, '
      'year: $year, genre: $genre)';
}

/// Outcome of persisting edited audio metadata to disk and SQLite.
@immutable
class TagSaveResult {
  const TagSaveResult({
    required this.updatedTrack,
    required this.wroteToFile,
    required this.wroteToDatabase,
    this.warningMessage,
  });

  final Track updatedTrack;
  final bool wroteToFile;
  final bool wroteToDatabase;
  final String? warningMessage;

  bool get hasWarning =>
      warningMessage != null && warningMessage!.trim().isNotEmpty;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TagSaveResult &&
        other.updatedTrack == updatedTrack &&
        other.wroteToFile == wroteToFile &&
        other.wroteToDatabase == wroteToDatabase &&
        other.warningMessage == warningMessage;
  }

  @override
  int get hashCode => Object.hash(
        updatedTrack,
        wroteToFile,
        wroteToDatabase,
        warningMessage,
      );

  @override
  String toString() =>
      'TagSaveResult(trackId: ${updatedTrack.id}, wroteToFile: $wroteToFile, '
      'wroteToDatabase: $wroteToDatabase, warning: $warningMessage)';
}
