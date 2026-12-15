import 'package:flutter/foundation.dart';

const _unset = Object();

/// Distinguishes built-in, smart, user-created, and imported playlists.
enum PlaylistKind {
  onTheGo,
  smartMostPlayed,
  smartRecentlyAdded,
  custom,
  m3u8,
}

/// Immutable representation of a PocketPod playlist.
@immutable
class Playlist {
  const Playlist({
    required this.id,
    required this.name,
    required this.kind,
    this.sourcePath,
    required this.trackCount,
    required this.totalDurationMs,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final String id;
  final String name;
  final PlaylistKind kind;
  final String? sourcePath;
  final int trackCount;
  final int totalDurationMs;
  final int createdAtMs;
  final int updatedAtMs;

  Duration get totalDuration => Duration(milliseconds: totalDurationMs);

  bool get isSmart =>
      kind == PlaylistKind.smartMostPlayed ||
      kind == PlaylistKind.smartRecentlyAdded;

  bool get isEditable => !isSmart;

  Playlist copyWith({
    String? id,
    String? name,
    PlaylistKind? kind,
    Object? sourcePath = _unset,
    int? trackCount,
    int? totalDurationMs,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return Playlist(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      sourcePath: identical(sourcePath, _unset)
          ? this.sourcePath
          : sourcePath as String?,
      trackCount: trackCount ?? this.trackCount,
      totalDurationMs: totalDurationMs ?? this.totalDurationMs,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Playlist &&
        other.id == id &&
        other.name == name &&
        other.kind == kind &&
        other.sourcePath == sourcePath &&
        other.trackCount == trackCount &&
        other.totalDurationMs == totalDurationMs &&
        other.createdAtMs == createdAtMs &&
        other.updatedAtMs == updatedAtMs;
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        kind,
        sourcePath,
        trackCount,
        totalDurationMs,
        createdAtMs,
        updatedAtMs,
      );

  @override
  String toString() =>
      'Playlist(id: $id, name: $name, kind: ${kind.name}, tracks: $trackCount)';
}
