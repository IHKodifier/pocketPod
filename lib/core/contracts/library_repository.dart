import 'package:flutter/foundation.dart';

import '../models/models.dart';

/// Aggregated local library search results across entities.
@immutable
class LibrarySearchResult {
  const LibrarySearchResult({
    this.tracks = const [],
    this.artists = const [],
    this.albums = const [],
    this.playlists = const [],
  });

  const LibrarySearchResult.empty() : this();

  final List<Track> tracks;
  final List<ArtistSummary> artists;
  final List<AlbumSummary> albums;
  final List<Playlist> playlists;

  bool get isEmpty =>
      tracks.isEmpty &&
      artists.isEmpty &&
      albums.isEmpty &&
      playlists.isEmpty;

  int get totalMatches =>
      tracks.length + artists.length + albums.length + playlists.length;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LibrarySearchResult &&
        listEquals(other.tracks, tracks) &&
        listEquals(other.artists, artists) &&
        listEquals(other.albums, albums) &&
        listEquals(other.playlists, playlists);
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAll(tracks),
        Object.hashAll(artists),
        Object.hashAll(albums),
        Object.hashAll(playlists),
      );
}

/// Persistence contract for tracks, artists, albums, playlists, and watched folders.
abstract interface class LibraryRepository {
  Future<void> initialize();
  Future<void> close();

  /// Broadcast stream emitting whenever persisted library data mutates.
  Stream<void> watchLibraryChanges();

  // Tracks
  Future<List<Track>> getAllTracks({bool includeDemo = true});
  Future<Track?> getTrackById(String id);
  Future<List<Track>> getTracksByArtist(
    String artist, {
    bool includeDemo = true,
  });
  Future<List<Track>> getTracksByAlbum(
    String album, {
    String? artist,
    bool includeDemo = true,
  });
  Future<List<Track>> getTracksByFolder(String folderId);
  Future<List<Track>> getMostPlayedTracks({
    int limit = 50,
    bool includeDemo = true,
  });
  Future<List<Track>> getRecentlyAddedTracks({
    int limit = 50,
    bool includeDemo = true,
  });
  Future<void> upsertTracks(List<Track> tracks);
  Future<Track> updateTrackMetadata(Track updatedTrack, {int? year});
  Future<void> deleteTracksByFolder(String folderId);
  Future<void> deleteDemoTracks();
  Future<void> incrementPlayCount(String trackId);
  Future<void> saveTrackPosition(String trackId, int positionMs);
  Future<int> getTrackPosition(String trackId);

  // Aggregations & search
  Future<List<ArtistSummary>> getArtists({bool includeDemo = true});
  Future<List<AlbumSummary>> getAlbums({
    String? artist,
    bool includeDemo = true,
  });
  Future<LibrarySearchResult> search(
    String query, {
    bool includeDemo = true,
  });

  // Playlists
  Future<List<Playlist>> getPlaylists();
  Future<Playlist?> getPlaylistById(String id);
  Future<List<Track>> getPlaylistTracks(
    String playlistId, {
    bool includeDemo = true,
  });
  Future<Playlist> createPlaylist({
    required String name,
    PlaylistKind kind = PlaylistKind.custom,
    String? sourcePath,
  });
  Future<void> renamePlaylist(String playlistId, String newName);
  Future<void> deletePlaylist(String playlistId);
  Future<void> addTrackToPlaylist(String playlistId, String trackId);
  Future<void> addTracksToPlaylist(String playlistId, List<String> trackIds);
  Future<void> removeTrackFromPlaylist(String playlistId, String trackId);
  Future<void> reorderPlaylistTracks(
    String playlistId,
    int oldIndex,
    int newIndex,
  );
  Future<void> clearPlaylist(String playlistId);

  // Watched folders
  Future<List<WatchedFolder>> getWatchedFolders();
  Future<WatchedFolder> upsertWatchedFolder(WatchedFolder folder);
  Future<void> removeWatchedFolder(String folderId);
  Future<void> setWatchedFolderEnabled(String folderId, bool enabled);
}
