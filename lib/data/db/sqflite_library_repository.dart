import 'dart:async';

import 'package:sqflite/sqflite.dart';

import '../../core/contracts/library_repository.dart';
import '../../core/models/models.dart';
import 'pocket_pod_database.dart';

/// SQLite implementation of [LibraryRepository] backed by [PocketPodDatabase].
class SqfliteLibraryRepository implements LibraryRepository {
  SqfliteLibraryRepository({PocketPodDatabase? database})
      : _database = database ?? PocketPodDatabase();

  final PocketPodDatabase _database;
  final StreamController<void> _changesController =
      StreamController<void>.broadcast();
  int _idCounter = 0;

  static const String _effectiveArtistExpr =
      "COALESCE(NULLIF(TRIM(t.album_artist), ''), t.artist)";

  static const String _activeFolderFilter =
      '(t.folder_id IS NULL OR NOT EXISTS ('
      'SELECT 1 FROM ${PocketPodDatabase.tableWatchedFolders} wf '
      'WHERE wf.id = t.folder_id AND wf.is_enabled = 0))';

  Future<Database> get _db async => _database.open();

  void _notifyChanged() {
    if (!_changesController.isClosed) {
      _changesController.add(null);
    }
  }

  String _generateId(String prefix) {
    _idCounter += 1;
    final micros = DateTime.now().microsecondsSinceEpoch;
    return '${prefix}_${micros}_$_idCounter';
  }

  @override
  Future<void> initialize() async {
    final db = await _db;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await db.insert(
      PocketPodDatabase.tablePlaylists,
      {
        'id': PocketPodDatabase.onTheGoPlaylistId,
        'name': 'On-The-Go',
        'kind': PlaylistKind.onTheGo.name,
        'source_path': null,
        'created_at_ms': nowMs,
        'updated_at_ms': nowMs,
        'is_demo': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  @override
  Future<void> close() async {
    await _database.close();
    if (!_changesController.isClosed) {
      await _changesController.close();
    }
  }

  @override
  Stream<void> watchLibraryChanges() => _changesController.stream;

  // ---------------------------------------------------------------------------
  // Tracks
  // ---------------------------------------------------------------------------

  @override
  Future<List<Track>> getAllTracks({bool includeDemo = true}) async {
    final db = await _db;
    final whereClauses = <String>[_activeFolderFilter];
    if (!includeDemo) {
      whereClauses.add('t.is_demo = 0');
    }
    final rows = await db.rawQuery('''
      SELECT t.*
      FROM ${PocketPodDatabase.tableTracks} t
      WHERE ${whereClauses.join(' AND ')}
      ORDER BY t.title COLLATE NOCASE ASC, t.artist COLLATE NOCASE ASC
    ''');
    return rows.map(_trackFromRow).toList(growable: false);
  }

  @override
  Future<Track?> getTrackById(String id) async {
    final db = await _db;
    final rows = await db.query(
      PocketPodDatabase.tableTracks,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _trackFromRow(rows.first);
  }

  /// Looks up a track by its local filesystem [filePath].
  Future<Track?> getTrackByFilePath(String filePath) async {
    final db = await _db;
    final rows = await db.query(
      PocketPodDatabase.tableTracks,
      where: 'file_path = ?',
      whereArgs: [filePath],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _trackFromRow(rows.first);
  }

  @override
  Future<List<Track>> getTracksByArtist(
    String artist, {
    bool includeDemo = true,
  }) async {
    final db = await _db;
    final whereClauses = <String>[
      _activeFolderFilter,
      '(LOWER($_effectiveArtistExpr) = LOWER(?) OR LOWER(t.artist) = LOWER(?))',
    ];
    if (!includeDemo) {
      whereClauses.add('t.is_demo = 0');
    }
    final rows = await db.rawQuery(
      '''
      SELECT t.*
      FROM ${PocketPodDatabase.tableTracks} t
      WHERE ${whereClauses.join(' AND ')}
      ORDER BY t.album COLLATE NOCASE ASC,
               COALESCE(t.disc_number, 1) ASC,
               COALESCE(t.track_number, 9999) ASC,
               t.title COLLATE NOCASE ASC
      ''',
      [artist, artist],
    );
    return rows.map(_trackFromRow).toList(growable: false);
  }

  @override
  Future<List<Track>> getTracksByAlbum(
    String album, {
    String? artist,
    bool includeDemo = true,
  }) async {
    final db = await _db;
    final whereClauses = <String>[
      _activeFolderFilter,
      'LOWER(t.album) = LOWER(?)',
    ];
    final args = <Object?>[album];

    if (artist != null && artist.trim().isNotEmpty) {
      whereClauses.add(
        '(LOWER($_effectiveArtistExpr) = LOWER(?) OR LOWER(t.artist) = LOWER(?))',
      );
      args.addAll([artist, artist]);
    }
    if (!includeDemo) {
      whereClauses.add('t.is_demo = 0');
    }

    final rows = await db.rawQuery(
      '''
      SELECT t.*
      FROM ${PocketPodDatabase.tableTracks} t
      WHERE ${whereClauses.join(' AND ')}
      ORDER BY COALESCE(t.disc_number, 1) ASC,
               COALESCE(t.track_number, 9999) ASC,
               t.title COLLATE NOCASE ASC
      ''',
      args,
    );
    return rows.map(_trackFromRow).toList(growable: false);
  }

  @override
  Future<List<Track>> getTracksByFolder(String folderId) async {
    final db = await _db;
    final rows = await db.query(
      PocketPodDatabase.tableTracks,
      where: 'folder_id = ?',
      whereArgs: [folderId],
      orderBy: 'album COLLATE NOCASE ASC, '
          'COALESCE(disc_number, 1) ASC, '
          'COALESCE(track_number, 9999) ASC, '
          'title COLLATE NOCASE ASC',
    );
    return rows.map(_trackFromRow).toList(growable: false);
  }

  @override
  Future<List<Track>> getMostPlayedTracks({
    int limit = 50,
    bool includeDemo = true,
  }) async {
    final db = await _db;
    final whereClauses = <String>[
      _activeFolderFilter,
      't.play_count > 0',
    ];
    if (!includeDemo) {
      whereClauses.add('t.is_demo = 0');
    }
    final rows = await db.rawQuery(
      '''
      SELECT t.*
      FROM ${PocketPodDatabase.tableTracks} t
      WHERE ${whereClauses.join(' AND ')}
      ORDER BY t.play_count DESC, t.title COLLATE NOCASE ASC
      LIMIT ?
      ''',
      [limit],
    );
    return rows.map(_trackFromRow).toList(growable: false);
  }

  @override
  Future<List<Track>> getRecentlyAddedTracks({
    int limit = 50,
    bool includeDemo = true,
  }) async {
    final db = await _db;
    final whereClauses = <String>[_activeFolderFilter];
    if (!includeDemo) {
      whereClauses.add('t.is_demo = 0');
    }
    final rows = await db.rawQuery(
      '''
      SELECT t.*
      FROM ${PocketPodDatabase.tableTracks} t
      WHERE ${whereClauses.join(' AND ')}
      ORDER BY t.date_added_ms DESC, t.title COLLATE NOCASE ASC
      LIMIT ?
      ''',
      [limit],
    );
    return rows.map(_trackFromRow).toList(growable: false);
  }

  @override
  Future<void> upsertTracks(List<Track> tracks) =>
      upsertTracksWithYears(tracks);

  @override
  Future<Track> updateTrackMetadata(Track updatedTrack, {int? year}) async {
    final db = await _db;
    final values = <String, Object?>{
      'title': updatedTrack.title,
      'artist': updatedTrack.artist,
      'album': updatedTrack.album,
      'album_artist': updatedTrack.albumArtist,
      'track_number': updatedTrack.trackNumber,
      'disc_number': updatedTrack.discNumber,
      'year': year,
      if (updatedTrack.fileSizeBytes != null)
        'file_size_bytes': updatedTrack.fileSizeBytes,
    };

    final affected = await db.update(
      PocketPodDatabase.tableTracks,
      values,
      where: 'id = ?',
      whereArgs: [updatedTrack.id],
    );

    if (affected == 0) {
      throw StateError('Track not found in library: ${updatedTrack.id}');
    }

    final reloaded = await getTrackById(updatedTrack.id);
    _notifyChanged();
    return reloaded ?? updatedTrack;
  }

  /// Returns the persisted release year for [trackId], if recorded.
  Future<int?> getTrackYear(String trackId) async {
    final db = await _db;
    final rows = await db.query(
      PocketPodDatabase.tableTracks,
      columns: ['year'],
      where: 'id = ?',
      whereArgs: [trackId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['year'] as int?;
  }

  /// Upserts [tracks] in a single transaction, optionally persisting album
  /// release [yearsByTrackId] for [AlbumSummary.year].
  ///
  /// Uses a single lookup query + batched UPDATE/INSERT instead of
  /// `INSERT OR REPLACE` so foreign-key cascade deletes are never triggered on
  /// `playlist_tracks` or `play_history` and the SQLite lock is held briefly.
  Future<void> upsertTracksWithYears(
    List<Track> tracks, {
    Map<String, int>? yearsByTrackId,
  }) async {
    if (tracks.isEmpty) return;
    final db = await _db;

    await db.transaction((txn) async {
      final existingRows = await txn.query(
        PocketPodDatabase.tableTracks,
        columns: [
          'id',
          'file_path',
          'play_count',
          'date_added_ms',
          'year',
          'last_position_ms',
        ],
      );
      final existingById = <String, Map<String, Object?>>{};
      final existingByPath = <String, Map<String, Object?>>{};
      for (final row in existingRows) {
        final id = row['id']! as String;
        existingById[id] = row;
        final filePath = row['file_path'] as String?;
        if (filePath != null && filePath.isNotEmpty) {
          existingByPath[filePath] = row;
        }
      }

      final batch = txn.batch();
      for (final track in tracks) {
        final year = yearsByTrackId?[track.id];

        Map<String, Object?>? existing = existingById[track.id];
        if (existing == null &&
            track.filePath != null &&
            track.filePath!.isNotEmpty) {
          existing = existingByPath[track.filePath!];
        }

        if (existing != null) {
          final existingId = existing['id']! as String;
          final existingPlayCount = (existing['play_count'] as int?) ?? 0;
          final existingDateAdded = (existing['date_added_ms'] as int?) ?? 0;
          final existingYear = existing['year'] as int?;
          final existingLastPositionMs =
              (existing['last_position_ms'] as int?) ?? 0;

          final resolvedPlayCount =
              track.playCount == 0 && existingPlayCount > 0
                  ? existingPlayCount
                  : track.playCount;
          final resolvedDateAdded =
              existingId != track.id && existingDateAdded > 0
                  ? existingDateAdded
                  : track.dateAddedMs;
          final resolvedLastPositionMs =
              track.lastPositionMs == 0 && existingLastPositionMs > 0
                  ? existingLastPositionMs
                  : (track.lastPositionMs < 0 ? 0 : track.lastPositionMs);

          final values = _trackToRow(
            track.copyWith(
              id: existingId,
              playCount: resolvedPlayCount,
              dateAddedMs: resolvedDateAdded,
              lastPositionMs: resolvedLastPositionMs,
            ),
            year: year ?? existingYear,
          );
          values.remove('id');

          batch.update(
            PocketPodDatabase.tableTracks,
            values,
            where: 'id = ?',
            whereArgs: [existingId],
          );

          final updatedMeta = <String, Object?>{
            'id': existingId,
            'file_path': track.filePath,
            'play_count': resolvedPlayCount,
            'date_added_ms': resolvedDateAdded,
            'year': year ?? existingYear,
            'last_position_ms': resolvedLastPositionMs,
          };
          existingById[existingId] = updatedMeta;
          if (track.filePath != null && track.filePath!.isNotEmpty) {
            existingByPath[track.filePath!] = updatedMeta;
          }
        } else {
          final row = _trackToRow(track, year: year);
          batch.insert(PocketPodDatabase.tableTracks, row);
          existingById[track.id] = row;
          if (track.filePath != null && track.filePath!.isNotEmpty) {
            existingByPath[track.filePath!] = row;
          }
        }
      }

      await batch.commit(noResult: true);
    });

    _notifyChanged();
  }

  /// Atomically seeds the complete demo library (watched folders, tracks,
  /// custom/M3U8 playlists, and optional initial On-The-Go tracks) in a single
  /// batched transaction and emits one change notification on completion.
  ///
  /// Returns `true` if demo rows were inserted, or `false` if demo tracks were
  /// already present.
  Future<bool> seedDemoCatalog({
    required List<WatchedFolder> folders,
    required List<Track> tracks,
    required Map<String, int> yearsByTrackId,
    required List<String> onTheGoTrackIds,
    required List<
            ({
              String id,
              String name,
              PlaylistKind kind,
              String? sourcePath,
              List<String> trackIds,
            })>
        playlists,
    required int nowMs,
  }) async {
    final db = await _db;

    final inserted = await db.transaction<bool>((txn) async {
      final existingDemo = await txn.query(
        PocketPodDatabase.tableTracks,
        columns: ['id'],
        where: 'is_demo = 1',
        limit: 1,
      );
      if (existingDemo.isNotEmpty) {
        return false;
      }

      final existingOnTheGo = await txn.query(
        PocketPodDatabase.tablePlaylistTracks,
        columns: ['track_id'],
        where: 'playlist_id = ?',
        whereArgs: [PocketPodDatabase.onTheGoPlaylistId],
        limit: 1,
      );

      final batch = txn.batch();

      // Ensure built-in On-The-Go playlist exists before adding tracks to it.
      batch.insert(
        PocketPodDatabase.tablePlaylists,
        {
          'id': PocketPodDatabase.onTheGoPlaylistId,
          'name': 'On-The-Go',
          'kind': PlaylistKind.onTheGo.name,
          'source_path': null,
          'created_at_ms': nowMs,
          'updated_at_ms': nowMs,
          'is_demo': 0,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

      for (final folder in folders) {
        batch.insert(
          PocketPodDatabase.tableWatchedFolders,
          {
            'id': folder.id,
            'path': folder.path,
            'display_name': folder.displayName,
            'storage_type': folder.storageType.name,
            'track_count': folder.trackCount,
            'last_scanned_ms': folder.lastScannedMs,
            'is_enabled': folder.isEnabled ? 1 : 0,
            'is_demo': 1,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final track in tracks) {
        batch.insert(
          PocketPodDatabase.tableTracks,
          _trackToRow(track, year: yearsByTrackId[track.id]),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      if (existingOnTheGo.isEmpty && onTheGoTrackIds.isNotEmpty) {
        for (var i = 0; i < onTheGoTrackIds.length; i++) {
          batch.insert(
            PocketPodDatabase.tablePlaylistTracks,
            {
              'playlist_id': PocketPodDatabase.onTheGoPlaylistId,
              'track_id': onTheGoTrackIds[i],
              'position': i,
              'added_at_ms': nowMs,
            },
          );
        }
        batch.update(
          PocketPodDatabase.tablePlaylists,
          {'updated_at_ms': nowMs},
          where: 'id = ?',
          whereArgs: [PocketPodDatabase.onTheGoPlaylistId],
        );
      }

      for (final playlist in playlists) {
        batch.insert(
          PocketPodDatabase.tablePlaylists,
          {
            'id': playlist.id,
            'name': playlist.name,
            'kind': playlist.kind.name,
            'source_path': playlist.sourcePath,
            'created_at_ms': nowMs,
            'updated_at_ms': nowMs,
            'is_demo': 1,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        batch.delete(
          PocketPodDatabase.tablePlaylistTracks,
          where: 'playlist_id = ?',
          whereArgs: [playlist.id],
        );
        for (var i = 0; i < playlist.trackIds.length; i++) {
          batch.insert(
            PocketPodDatabase.tablePlaylistTracks,
            {
              'playlist_id': playlist.id,
              'track_id': playlist.trackIds[i],
              'position': i,
              'added_at_ms': nowMs,
            },
          );
        }
      }

      await batch.commit(noResult: true);
      return true;
    });

    if (inserted) {
      _notifyChanged();
    }
    return inserted;
  }

  @override
  Future<void> deleteTracksByFolder(String folderId) async {
    final db = await _db;
    await db.delete(
      PocketPodDatabase.tableTracks,
      where: 'folder_id = ?',
      whereArgs: [folderId],
    );
    _notifyChanged();
  }

  /// Deletes specific tracks by their [trackIds] in a single batched transaction.
  Future<void> deleteTracksByIds(List<String> trackIds) async {
    if (trackIds.isEmpty) return;
    final db = await _db;
    final batch = db.batch();
    for (final trackId in trackIds) {
      batch.delete(
        PocketPodDatabase.tableTracks,
        where: 'id = ?',
        whereArgs: [trackId],
      );
    }
    await batch.commit(noResult: true);
    _notifyChanged();
  }

  @override
  Future<void> deleteDemoTracks() async {
    final db = await _db;
    await db.delete(
      PocketPodDatabase.tableTracks,
      where: 'is_demo = 1',
    );
    _notifyChanged();
  }

  /// Removes all seeded demo tracks, demo playlists, and demo watched folders
  /// while leaving all real user tracks, playlists, and folders untouched.
  Future<void> deleteDemoData() async {
    final db = await _db;
    final batch = db.batch();
    batch.delete(
      PocketPodDatabase.tableTracks,
      where: 'is_demo = 1',
    );
    batch.delete(
      PocketPodDatabase.tablePlaylists,
      where: 'is_demo = 1 AND id != ?',
      whereArgs: [PocketPodDatabase.onTheGoPlaylistId],
    );
    batch.delete(
      PocketPodDatabase.tableWatchedFolders,
      where: 'is_demo = 1',
    );
    await batch.commit(noResult: true);
    _notifyChanged();
  }

  @override
  Future<void> incrementPlayCount(String trackId) async {
    final db = await _db;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final updated = await db.transaction<int>((txn) async {
      final count = await txn.rawUpdate(
        '''
        UPDATE ${PocketPodDatabase.tableTracks}
        SET play_count = play_count + 1
        WHERE id = ?
        ''',
        [trackId],
      );
      if (count > 0) {
        await txn.insert(
          PocketPodDatabase.tablePlayHistory,
          {
            'track_id': trackId,
            'played_at_ms': nowMs,
          },
        );
      }
      return count;
    });
    if (updated > 0) {
      _notifyChanged();
    }
  }

  @override
  Future<void> saveTrackPosition(String trackId, int positionMs) async {
    final db = await _db;
    final safeMs = positionMs < 0 ? 0 : positionMs;
    await db.update(
      PocketPodDatabase.tableTracks,
      {'last_position_ms': safeMs},
      where: 'id = ?',
      whereArgs: [trackId],
    );
    // Intentionally do NOT call _notifyChanged() so periodic playback position
    // saves never trigger full library list rebuilds or UI jitter.
  }

  @override
  Future<int> getTrackPosition(String trackId) async {
    final db = await _db;
    final rows = await db.query(
      PocketPodDatabase.tableTracks,
      columns: ['last_position_ms'],
      where: 'id = ?',
      whereArgs: [trackId],
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    final value = (rows.first['last_position_ms'] as int?) ?? 0;
    return value < 0 ? 0 : value;
  }

  /// Returns recorded play history entries ordered newest first.
  Future<List<Map<String, Object?>>> getPlayHistory({
    String? trackId,
    int limit = 100,
  }) async {
    final db = await _db;
    return db.query(
      PocketPodDatabase.tablePlayHistory,
      where: trackId != null ? 'track_id = ?' : null,
      whereArgs: trackId != null ? [trackId] : null,
      orderBy: 'played_at_ms DESC, id DESC',
      limit: limit,
    );
  }

  // ---------------------------------------------------------------------------
  // Aggregations & Search
  // ---------------------------------------------------------------------------

  @override
  Future<List<ArtistSummary>> getArtists({bool includeDemo = true}) async {
    final db = await _db;
    final whereClauses = <String>[_activeFolderFilter];
    if (!includeDemo) {
      whereClauses.add('t.is_demo = 0');
    }
    final rows = await db.rawQuery('''
      SELECT
        $_effectiveArtistExpr AS artist_name,
        COUNT(DISTINCT t.album) AS album_count,
        COUNT(*) AS track_count,
        MAX(CASE WHEN COALESCE(t.sample_rate_hz, 0) > 48000 OR COALESCE(t.bit_depth, 0) >= 24 THEN 1 ELSE 0 END) AS is_hi_res,
        MIN(t.artwork_path) AS sample_artwork
      FROM ${PocketPodDatabase.tableTracks} t
      WHERE ${whereClauses.join(' AND ')}
      GROUP BY LOWER($_effectiveArtistExpr)
      ORDER BY artist_name COLLATE NOCASE ASC
    ''');

    return rows.map((row) {
      final name = (row['artist_name'] as String?)?.trim();
      final resolvedName =
          (name == null || name.isEmpty) ? 'Unknown Artist' : name;
      return ArtistSummary(
        name: resolvedName,
        albumCount: (row['album_count'] as int?) ?? 0,
        trackCount: (row['track_count'] as int?) ?? 0,
        isHiRes: ((row['is_hi_res'] as int?) ?? 0) == 1,
        initials: ArtistSummary.computeInitials(resolvedName),
        sampleArtwork: row['sample_artwork'] as String?,
      );
    }).toList(growable: false);
  }

  @override
  Future<List<AlbumSummary>> getAlbums({
    String? artist,
    bool includeDemo = true,
  }) async {
    final db = await _db;
    final whereClauses = <String>[_activeFolderFilter];
    final args = <Object?>[];

    if (artist != null && artist.trim().isNotEmpty) {
      whereClauses.add(
        '(LOWER($_effectiveArtistExpr) = LOWER(?) OR LOWER(t.artist) = LOWER(?))',
      );
      args.addAll([artist, artist]);
    }
    if (!includeDemo) {
      whereClauses.add('t.is_demo = 0');
    }

    final rows = await db.rawQuery(
      '''
      SELECT
        t.album AS album_name,
        $_effectiveArtistExpr AS artist_name,
        MAX(t.year) AS album_year,
        COUNT(*) AS track_count,
        COALESCE(SUM(t.duration_ms), 0) AS total_duration_ms,
        MIN(t.artwork_path) AS artwork_path,
        MIN(t.format_label) AS format_label,
        MAX(CASE WHEN UPPER(t.format_label) = 'FLAC' THEN 1 ELSE 0 END) AS has_flac,
        MAX(CASE WHEN UPPER(t.format_label) = 'ALAC' THEN 1 ELSE 0 END) AS has_alac,
        MAX(CASE WHEN UPPER(t.format_label) = 'WAV' THEN 1 ELSE 0 END) AS has_wav
      FROM ${PocketPodDatabase.tableTracks} t
      WHERE ${whereClauses.join(' AND ')}
      GROUP BY LOWER(t.album), LOWER($_effectiveArtistExpr)
      ORDER BY t.album COLLATE NOCASE ASC, artist_name COLLATE NOCASE ASC
      ''',
      args,
    );

    return rows.map((row) {
      final hasFlac = ((row['has_flac'] as int?) ?? 0) == 1;
      final hasAlac = ((row['has_alac'] as int?) ?? 0) == 1;
      final hasWav = ((row['has_wav'] as int?) ?? 0) == 1;
      final fallbackFormat = (row['format_label'] as String?) ?? 'AUDIO';
      final formatLabel = hasFlac
          ? 'FLAC'
          : hasAlac
              ? 'ALAC'
              : hasWav
                  ? 'WAV'
                  : fallbackFormat.toUpperCase();

      return AlbumSummary(
        name: (row['album_name'] as String?) ?? 'Unknown Album',
        artist: (row['artist_name'] as String?) ?? 'Unknown Artist',
        year: row['album_year'] as int?,
        trackCount: (row['track_count'] as int?) ?? 0,
        totalDurationMs: (row['total_duration_ms'] as int?) ?? 0,
        artworkPath: row['artwork_path'] as String?,
        formatLabel: formatLabel,
      );
    }).toList(growable: false);
  }

  /// Convenience alias for [getAlbums] filtered by [artist].
  Future<List<AlbumSummary>> getAlbumsByArtist(
    String artist, {
    bool includeDemo = true,
  }) =>
      getAlbums(artist: artist, includeDemo: includeDemo);

  @override
  Future<LibrarySearchResult> search(
    String query, {
    bool includeDemo = true,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const LibrarySearchResult.empty();
    }

    final db = await _db;
    final escaped = _escapeLike(trimmed.toLowerCase());
    final containsPattern = '%$escaped%';
    final prefixPattern = '$escaped%';

    final whereClauses = <String>[
      _activeFolderFilter,
      "(LOWER(t.title) LIKE ? ESCAPE '\\' "
          "OR LOWER(t.artist) LIKE ? ESCAPE '\\' "
          "OR LOWER(COALESCE(t.album_artist, '')) LIKE ? ESCAPE '\\' "
          "OR LOWER(t.album) LIKE ? ESCAPE '\\')",
    ];
    if (!includeDemo) {
      whereClauses.add('t.is_demo = 0');
    }

    final trackRows = await db.rawQuery(
      '''
      SELECT t.*
      FROM ${PocketPodDatabase.tableTracks} t
      WHERE ${whereClauses.join(' AND ')}
      ORDER BY
        CASE
          WHEN LOWER(t.title) LIKE ? ESCAPE '\\' THEN 0
          WHEN LOWER(t.artist) LIKE ? ESCAPE '\\' THEN 1
          WHEN LOWER(t.album) LIKE ? ESCAPE '\\' THEN 2
          ELSE 3
        END ASC,
        t.title COLLATE NOCASE ASC
      ''',
      [
        containsPattern,
        containsPattern,
        containsPattern,
        containsPattern,
        prefixPattern,
        prefixPattern,
        prefixPattern,
      ],
    );

    final tracks = trackRows.map(_trackFromRow).toList(growable: false);

    final lowerQuery = trimmed.toLowerCase();
    final allArtists = await getArtists(includeDemo: includeDemo);
    final artists = allArtists
        .where((a) => a.name.toLowerCase().contains(lowerQuery))
        .toList(growable: false);

    final allAlbums = await getAlbums(includeDemo: includeDemo);
    final albums = allAlbums
        .where(
          (a) =>
              a.name.toLowerCase().contains(lowerQuery) ||
              a.artist.toLowerCase().contains(lowerQuery),
        )
        .toList(growable: false);

    final allPlaylists = await getPlaylists(includeDemo: includeDemo);
    final playlists = allPlaylists
        .where((p) => p.name.toLowerCase().contains(lowerQuery))
        .toList(growable: false);

    return LibrarySearchResult(
      tracks: tracks,
      artists: artists,
      albums: albums,
      playlists: playlists,
    );
  }

  // ---------------------------------------------------------------------------
  // Playlists
  // ---------------------------------------------------------------------------

  @override
  Future<List<Playlist>> getPlaylists({bool includeDemo = true}) async {
    final db = await _db;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    final onTheGo = await _loadPersistedPlaylist(
      db,
      PocketPodDatabase.onTheGoPlaylistId,
      includeDemo: includeDemo,
    );

    final mostPlayed = await _buildSmartPlaylist(
      id: PocketPodDatabase.smartMostPlayedPlaylistId,
      name: 'Top 25 Most Played',
      kind: PlaylistKind.smartMostPlayed,
      tracks: await getMostPlayedTracks(limit: 25, includeDemo: includeDemo),
      nowMs: nowMs,
    );

    final recentlyAdded = await _buildSmartPlaylist(
      id: PocketPodDatabase.smartRecentlyAddedPlaylistId,
      name: 'Recently Added',
      kind: PlaylistKind.smartRecentlyAdded,
      tracks: await getRecentlyAddedTracks(limit: 50, includeDemo: includeDemo),
      nowMs: nowMs,
    );

    final demoFilter = includeDemo ? '' : 'AND p.is_demo = 0';
    final trackDemoFilter = includeDemo ? '' : 'AND t.is_demo = 0';
    final customRows = await db.rawQuery(
      '''
      SELECT
        p.id,
        p.name,
        p.kind,
        p.source_path,
        p.created_at_ms,
        p.updated_at_ms,
        COUNT(t.id) AS track_count,
        COALESCE(SUM(t.duration_ms), 0) AS total_duration_ms
      FROM ${PocketPodDatabase.tablePlaylists} p
      LEFT JOIN ${PocketPodDatabase.tablePlaylistTracks} pt
        ON pt.playlist_id = p.id
      LEFT JOIN ${PocketPodDatabase.tableTracks} t
        ON t.id = pt.track_id
        AND $_activeFolderFilter
        $trackDemoFilter
      WHERE p.id != ?
        $demoFilter
      GROUP BY p.id
      ORDER BY p.updated_at_ms DESC, p.name COLLATE NOCASE ASC
      ''',
      [PocketPodDatabase.onTheGoPlaylistId],
    );

    final results = <Playlist>[
      onTheGo ??
          Playlist(
            id: PocketPodDatabase.onTheGoPlaylistId,
            name: 'On-The-Go',
            kind: PlaylistKind.onTheGo,
            trackCount: 0,
            totalDurationMs: 0,
            createdAtMs: nowMs,
            updatedAtMs: nowMs,
          ),
      mostPlayed,
      recentlyAdded,
      ...customRows.map(_playlistFromRow),
    ];

    return List<Playlist>.unmodifiable(results);
  }

  @override
  Future<Playlist?> getPlaylistById(
    String id, {
    bool includeDemo = true,
  }) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (id == PocketPodDatabase.smartMostPlayedPlaylistId) {
      final tracks =
          await getMostPlayedTracks(limit: 25, includeDemo: includeDemo);
      return _buildSmartPlaylist(
        id: id,
        name: 'Top 25 Most Played',
        kind: PlaylistKind.smartMostPlayed,
        tracks: tracks,
        nowMs: nowMs,
      );
    }
    if (id == PocketPodDatabase.smartRecentlyAddedPlaylistId) {
      final tracks =
          await getRecentlyAddedTracks(limit: 50, includeDemo: includeDemo);
      return _buildSmartPlaylist(
        id: id,
        name: 'Recently Added',
        kind: PlaylistKind.smartRecentlyAdded,
        tracks: tracks,
        nowMs: nowMs,
      );
    }

    final db = await _db;
    return _loadPersistedPlaylist(db, id, includeDemo: includeDemo);
  }

  @override
  Future<List<Track>> getPlaylistTracks(
    String playlistId, {
    bool includeDemo = true,
  }) async {
    if (playlistId == PocketPodDatabase.smartMostPlayedPlaylistId) {
      return getMostPlayedTracks(limit: 25, includeDemo: includeDemo);
    }
    if (playlistId == PocketPodDatabase.smartRecentlyAddedPlaylistId) {
      return getRecentlyAddedTracks(limit: 50, includeDemo: includeDemo);
    }

    final db = await _db;
    final whereClauses = <String>[
      'pt.playlist_id = ?',
      _activeFolderFilter,
    ];
    if (!includeDemo) {
      whereClauses.add('t.is_demo = 0');
    }

    final rows = await db.rawQuery(
      '''
      SELECT t.*
      FROM ${PocketPodDatabase.tablePlaylistTracks} pt
      INNER JOIN ${PocketPodDatabase.tableTracks} t
        ON t.id = pt.track_id
      WHERE ${whereClauses.join(' AND ')}
      ORDER BY pt.position ASC
      ''',
      [playlistId],
    );
    return rows.map(_trackFromRow).toList(growable: false);
  }

  @override
  Future<Playlist> createPlaylist({
    required String name,
    PlaylistKind kind = PlaylistKind.custom,
    String? sourcePath,
    String? id,
    bool isDemo = false,
  }) async {
    if (kind == PlaylistKind.smartMostPlayed ||
        kind == PlaylistKind.smartRecentlyAdded) {
      throw ArgumentError.value(
        kind,
        'kind',
        'Smart playlists are computed dynamically and cannot be manually created.',
      );
    }

    final db = await _db;
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Playlist name cannot be empty.');
    }

    final resolvedId = kind == PlaylistKind.onTheGo
        ? PocketPodDatabase.onTheGoPlaylistId
        : (id ?? _generateId('pl'));
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    final existing = await db.query(
      PocketPodDatabase.tablePlaylists,
      where: 'id = ?',
      whereArgs: [resolvedId],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      await db.update(
        PocketPodDatabase.tablePlaylists,
        {
          'name': trimmedName,
          'kind': kind.name,
          'source_path': sourcePath,
          'updated_at_ms': nowMs,
          'is_demo': isDemo ? 1 : 0,
        },
        where: 'id = ?',
        whereArgs: [resolvedId],
      );
    } else {
      await db.insert(
        PocketPodDatabase.tablePlaylists,
        {
          'id': resolvedId,
          'name': trimmedName,
          'kind': kind.name,
          'source_path': sourcePath,
          'created_at_ms': nowMs,
          'updated_at_ms': nowMs,
          'is_demo': isDemo ? 1 : 0,
        },
      );
    }

    final created = (await getPlaylistById(resolvedId))!;
    _notifyChanged();
    return created;
  }

  @override
  Future<void> renamePlaylist(String playlistId, String newName) async {
    if (_isSmartPlaylistId(playlistId) ||
        playlistId == PocketPodDatabase.onTheGoPlaylistId) {
      return;
    }
    final trimmed = newName.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
        newName,
        'newName',
        'Playlist name cannot be empty.',
      );
    }
    final db = await _db;
    final updated = await db.update(
      PocketPodDatabase.tablePlaylists,
      {
        'name': trimmed,
        'updated_at_ms': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [playlistId],
    );
    if (updated > 0) {
      _notifyChanged();
    }
  }

  @override
  Future<void> deletePlaylist(String playlistId) async {
    if (_isSmartPlaylistId(playlistId) ||
        playlistId == PocketPodDatabase.onTheGoPlaylistId) {
      return;
    }
    final db = await _db;
    final deleted = await db.delete(
      PocketPodDatabase.tablePlaylists,
      where: 'id = ?',
      whereArgs: [playlistId],
    );
    if (deleted > 0) {
      _notifyChanged();
    }
  }

  @override
  Future<void> addTrackToPlaylist(String playlistId, String trackId) =>
      addTracksToPlaylist(playlistId, [trackId]);

  @override
  Future<void> addTracksToPlaylist(
    String playlistId,
    List<String> trackIds,
  ) async {
    if (trackIds.isEmpty || _isSmartPlaylistId(playlistId)) return;
    final db = await _db;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    await db.transaction((txn) async {
      final maxPosRows = await txn.rawQuery(
        '''
        SELECT COALESCE(MAX(position), -1) AS max_pos
        FROM ${PocketPodDatabase.tablePlaylistTracks}
        WHERE playlist_id = ?
        ''',
        [playlistId],
      );
      var nextPosition = ((maxPosRows.first['max_pos'] as int?) ?? -1) + 1;

      final batch = txn.batch();
      for (final trackId in trackIds) {
        batch.insert(
          PocketPodDatabase.tablePlaylistTracks,
          {
            'playlist_id': playlistId,
            'track_id': trackId,
            'position': nextPosition,
            'added_at_ms': nowMs,
          },
        );
        nextPosition += 1;
      }

      batch.update(
        PocketPodDatabase.tablePlaylists,
        {'updated_at_ms': nowMs},
        where: 'id = ?',
        whereArgs: [playlistId],
      );
      await batch.commit(noResult: true);
    });

    _notifyChanged();
  }

  /// Replaces all track entries for [playlistId] with [trackIds] in order.
  Future<void> replacePlaylistTracks(
    String playlistId,
    List<String> trackIds,
  ) async {
    if (_isSmartPlaylistId(playlistId)) return;
    final db = await _db;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    final batch = db.batch();
    batch.delete(
      PocketPodDatabase.tablePlaylistTracks,
      where: 'playlist_id = ?',
      whereArgs: [playlistId],
    );
    for (var i = 0; i < trackIds.length; i++) {
      batch.insert(
        PocketPodDatabase.tablePlaylistTracks,
        {
          'playlist_id': playlistId,
          'track_id': trackIds[i],
          'position': i,
          'added_at_ms': nowMs,
        },
      );
    }
    batch.update(
      PocketPodDatabase.tablePlaylists,
      {'updated_at_ms': nowMs},
      where: 'id = ?',
      whereArgs: [playlistId],
    );
    await batch.commit(noResult: true);

    _notifyChanged();
  }

  @override
  Future<void> removeTrackFromPlaylist(
    String playlistId,
    String trackId,
  ) async {
    if (_isSmartPlaylistId(playlistId)) return;
    final db = await _db;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    await db.transaction((txn) async {
      final rows = await txn.query(
        PocketPodDatabase.tablePlaylistTracks,
        columns: ['track_id', 'added_at_ms'],
        where: 'playlist_id = ?',
        whereArgs: [playlistId],
        orderBy: 'position ASC',
      );
      final remaining = rows.where((r) => r['track_id'] != trackId).toList();
      if (remaining.length == rows.length) return;

      final batch = txn.batch();
      batch.delete(
        PocketPodDatabase.tablePlaylistTracks,
        where: 'playlist_id = ?',
        whereArgs: [playlistId],
      );

      for (var i = 0; i < remaining.length; i++) {
        batch.insert(
          PocketPodDatabase.tablePlaylistTracks,
          {
            'playlist_id': playlistId,
            'track_id': remaining[i]['track_id'],
            'position': i,
            'added_at_ms': remaining[i]['added_at_ms'],
          },
        );
      }

      batch.update(
        PocketPodDatabase.tablePlaylists,
        {'updated_at_ms': nowMs},
        where: 'id = ?',
        whereArgs: [playlistId],
      );
      await batch.commit(noResult: true);
    });

    _notifyChanged();
  }

  @override
  Future<void> reorderPlaylistTracks(
    String playlistId,
    int oldIndex,
    int newIndex,
  ) async {
    if (_isSmartPlaylistId(playlistId)) return;
    final db = await _db;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    final didChange = await db.transaction<bool>((txn) async {
      final rows = List<Map<String, Object?>>.from(
        await txn.query(
          PocketPodDatabase.tablePlaylistTracks,
          columns: ['track_id', 'added_at_ms'],
          where: 'playlist_id = ?',
          whereArgs: [playlistId],
          orderBy: 'position ASC',
        ),
      );

      if (oldIndex < 0 || oldIndex >= rows.length) return false;
      final clampedTarget = newIndex.clamp(0, rows.length - 1);
      if (oldIndex == clampedTarget) return false;

      final moved = rows.removeAt(oldIndex);
      rows.insert(clampedTarget, moved);

      final batch = txn.batch();
      batch.delete(
        PocketPodDatabase.tablePlaylistTracks,
        where: 'playlist_id = ?',
        whereArgs: [playlistId],
      );

      for (var i = 0; i < rows.length; i++) {
        batch.insert(
          PocketPodDatabase.tablePlaylistTracks,
          {
            'playlist_id': playlistId,
            'track_id': rows[i]['track_id'],
            'position': i,
            'added_at_ms': rows[i]['added_at_ms'],
          },
        );
      }

      batch.update(
        PocketPodDatabase.tablePlaylists,
        {'updated_at_ms': nowMs},
        where: 'id = ?',
        whereArgs: [playlistId],
      );
      await batch.commit(noResult: true);
      return true;
    });

    if (didChange) {
      _notifyChanged();
    }
  }

  /// Convenience alias for [reorderPlaylistTracks].
  Future<void> reorderPlaylistTrack(
    String playlistId,
    int oldIndex,
    int newIndex,
  ) =>
      reorderPlaylistTracks(playlistId, oldIndex, newIndex);

  @override
  Future<void> clearPlaylist(String playlistId) async {
    if (_isSmartPlaylistId(playlistId)) return;
    final db = await _db;
    final batch = db.batch();
    batch.delete(
      PocketPodDatabase.tablePlaylistTracks,
      where: 'playlist_id = ?',
      whereArgs: [playlistId],
    );
    batch.update(
      PocketPodDatabase.tablePlaylists,
      {'updated_at_ms': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [playlistId],
    );
    await batch.commit(noResult: true);
    _notifyChanged();
  }

  /// Copies the current `On-The-Go` tracks into a newly saved custom playlist.
  Future<Playlist> saveOnTheGoAsPlaylist(String name) async {
    final onTheGoTracks =
        await getPlaylistTracks(PocketPodDatabase.onTheGoPlaylistId);
    final created = await createPlaylist(
      name: name,
      kind: PlaylistKind.custom,
    );
    if (onTheGoTracks.isNotEmpty) {
      await addTracksToPlaylist(
        created.id,
        onTheGoTracks.map((t) => t.id).toList(growable: false),
      );
    }
    return (await getPlaylistById(created.id))!;
  }

  /// Removes all tracks from the built-in `On-The-Go` playlist.
  Future<void> clearOnTheGo() =>
      clearPlaylist(PocketPodDatabase.onTheGoPlaylistId);

  /// Finds an imported `.m3u8` playlist by its normalized [sourcePath].
  Future<Playlist?> getPlaylistBySourcePath(String sourcePath) async {
    final db = await _db;
    final rows = await db.query(
      PocketPodDatabase.tablePlaylists,
      columns: ['id'],
      where: 'source_path = ?',
      whereArgs: [sourcePath],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return getPlaylistById(rows.first['id']! as String);
  }

  // ---------------------------------------------------------------------------
  // Watched Folders
  // ---------------------------------------------------------------------------

  @override
  Future<List<WatchedFolder>> getWatchedFolders() async {
    final db = await _db;
    final rows = await db.query(
      PocketPodDatabase.tableWatchedFolders,
      orderBy: 'display_name COLLATE NOCASE ASC',
    );
    return rows.map(_folderFromRow).toList(growable: false);
  }

  @override
  Future<WatchedFolder> upsertWatchedFolder(
    WatchedFolder folder, {
    bool isDemo = false,
  }) async {
    final db = await _db;

    final resolvedId = await db.transaction<String>((txn) async {
      Map<String, Object?>? existing;
      final byId = await txn.query(
        PocketPodDatabase.tableWatchedFolders,
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [folder.id],
        limit: 1,
      );
      if (byId.isNotEmpty) {
        existing = byId.first;
      } else {
        final byPath = await txn.query(
          PocketPodDatabase.tableWatchedFolders,
          columns: ['id'],
          where: 'path = ?',
          whereArgs: [folder.path],
          limit: 1,
        );
        if (byPath.isNotEmpty) {
          existing = byPath.first;
        }
      }

      if (existing != null) {
        final targetId = existing['id']! as String;
        await txn.update(
          PocketPodDatabase.tableWatchedFolders,
          {
            'path': folder.path,
            'display_name': folder.displayName,
            'storage_type': folder.storageType.name,
            'track_count': folder.trackCount,
            'last_scanned_ms': folder.lastScannedMs,
            'is_enabled': folder.isEnabled ? 1 : 0,
            'is_demo': isDemo ? 1 : 0,
          },
          where: 'id = ?',
          whereArgs: [targetId],
        );
        return targetId;
      } else {
        await txn.insert(
          PocketPodDatabase.tableWatchedFolders,
          {
            'id': folder.id,
            'path': folder.path,
            'display_name': folder.displayName,
            'storage_type': folder.storageType.name,
            'track_count': folder.trackCount,
            'last_scanned_ms': folder.lastScannedMs,
            'is_enabled': folder.isEnabled ? 1 : 0,
            'is_demo': isDemo ? 1 : 0,
          },
        );
        return folder.id;
      }
    });

    final rows = await db.query(
      PocketPodDatabase.tableWatchedFolders,
      where: 'id = ?',
      whereArgs: [resolvedId],
      limit: 1,
    );
    _notifyChanged();
    return _folderFromRow(rows.first);
  }

  /// Convenience alias for [upsertWatchedFolder].
  Future<WatchedFolder> addWatchedFolder(
    WatchedFolder folder, {
    bool isDemo = false,
  }) =>
      upsertWatchedFolder(folder, isDemo: isDemo);

  @override
  Future<void> removeWatchedFolder(String folderId) async {
    final db = await _db;
    final batch = db.batch();
    batch.delete(
      PocketPodDatabase.tableTracks,
      where: 'folder_id = ?',
      whereArgs: [folderId],
    );
    batch.delete(
      PocketPodDatabase.tableWatchedFolders,
      where: 'id = ?',
      whereArgs: [folderId],
    );
    await batch.commit(noResult: true);
    _notifyChanged();
  }

  @override
  Future<void> setWatchedFolderEnabled(String folderId, bool enabled) async {
    final db = await _db;
    final updated = await db.update(
      PocketPodDatabase.tableWatchedFolders,
      {'is_enabled': enabled ? 1 : 0},
      where: 'id = ?',
      whereArgs: [folderId],
    );
    if (updated > 0) {
      _notifyChanged();
    }
  }

  /// Convenience alias for [setWatchedFolderEnabled].
  Future<void> toggleWatchedFolder(String folderId, bool enabled) =>
      setWatchedFolderEnabled(folderId, enabled);

  /// Updates the indexed track count and scan timestamp for a watched folder.
  Future<void> updateFolderStats(
    String folderId, {
    required int trackCount,
    int? lastScannedMs,
  }) async {
    final db = await _db;
    final updated = await db.update(
      PocketPodDatabase.tableWatchedFolders,
      {
        'track_count': trackCount,
        'last_scanned_ms':
            lastScannedMs ?? DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [folderId],
    );
    if (updated > 0) {
      _notifyChanged();
    }
  }

  // ---------------------------------------------------------------------------
  // Private helpers & row mapping
  // ---------------------------------------------------------------------------

  bool _isSmartPlaylistId(String id) =>
      id == PocketPodDatabase.smartMostPlayedPlaylistId ||
      id == PocketPodDatabase.smartRecentlyAddedPlaylistId;

  Future<Playlist?> _loadPersistedPlaylist(
    Database db,
    String id, {
    required bool includeDemo,
  }) async {
    final trackDemoFilter = includeDemo ? '' : 'AND t.is_demo = 0';
    final rows = await db.rawQuery(
      '''
      SELECT
        p.id,
        p.name,
        p.kind,
        p.source_path,
        p.created_at_ms,
        p.updated_at_ms,
        COUNT(t.id) AS track_count,
        COALESCE(SUM(t.duration_ms), 0) AS total_duration_ms
      FROM ${PocketPodDatabase.tablePlaylists} p
      LEFT JOIN ${PocketPodDatabase.tablePlaylistTracks} pt
        ON pt.playlist_id = p.id
      LEFT JOIN ${PocketPodDatabase.tableTracks} t
        ON t.id = pt.track_id
        AND $_activeFolderFilter
        $trackDemoFilter
      WHERE p.id = ?
      GROUP BY p.id
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) return null;
    return _playlistFromRow(rows.first);
  }

  Future<Playlist> _buildSmartPlaylist({
    required String id,
    required String name,
    required PlaylistKind kind,
    required List<Track> tracks,
    required int nowMs,
  }) async {
    var totalDurationMs = 0;
    for (final track in tracks) {
      totalDurationMs += track.durationMs;
    }
    return Playlist(
      id: id,
      name: name,
      kind: kind,
      trackCount: tracks.length,
      totalDurationMs: totalDurationMs,
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );
  }

  String _escapeLike(String input) => input
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');

  Map<String, Object?> _trackToRow(Track track, {int? year}) {
    return {
      'id': track.id,
      'title': track.title,
      'artist': track.artist,
      'album': track.album,
      'album_artist': track.albumArtist,
      'track_number': track.trackNumber,
      'disc_number': track.discNumber,
      'year': year,
      'duration_ms': track.durationMs,
      'file_path': track.filePath,
      'asset_path': track.assetPath,
      'mime_type': track.mimeType,
      'format_label': track.formatLabel,
      'bitrate_kbps': track.bitrateKbps,
      'sample_rate_hz': track.sampleRateHz,
      'bit_depth': track.bitDepth,
      'file_size_bytes': track.fileSizeBytes,
      'artwork_path': track.artworkPath,
      'replay_gain_track_db': track.replayGainTrackDb,
      'play_count': track.playCount,
      'date_added_ms': track.dateAddedMs,
      'folder_id': track.folderId,
      'is_demo': track.isDemo ? 1 : 0,
      'last_position_ms': track.lastPositionMs < 0 ? 0 : track.lastPositionMs,
    };
  }

  Track _trackFromRow(Map<String, Object?> row) {
    return Track(
      id: row['id']! as String,
      title: row['title']! as String,
      artist: row['artist']! as String,
      album: row['album']! as String,
      albumArtist: row['album_artist'] as String?,
      trackNumber: row['track_number'] as int?,
      discNumber: row['disc_number'] as int?,
      durationMs: (row['duration_ms'] as int?) ?? 0,
      filePath: row['file_path'] as String?,
      assetPath: row['asset_path'] as String?,
      mimeType: row['mime_type'] as String?,
      formatLabel: (row['format_label'] as String?) ?? 'AUDIO',
      bitrateKbps: row['bitrate_kbps'] as int?,
      sampleRateHz: row['sample_rate_hz'] as int?,
      bitDepth: row['bit_depth'] as int?,
      fileSizeBytes: row['file_size_bytes'] as int?,
      artworkPath: row['artwork_path'] as String?,
      replayGainTrackDb: (row['replay_gain_track_db'] as num?)?.toDouble(),
      playCount: (row['play_count'] as int?) ?? 0,
      dateAddedMs: (row['date_added_ms'] as int?) ?? 0,
      folderId: row['folder_id'] as String?,
      isDemo: ((row['is_demo'] as int?) ?? 0) == 1,
      lastPositionMs: (row['last_position_ms'] as int?) ?? 0,
    );
  }

  Playlist _playlistFromRow(Map<String, Object?> row) {
    final kindName = row['kind'] as String?;
    final kind = PlaylistKind.values.firstWhere(
      (k) => k.name == kindName,
      orElse: () => PlaylistKind.custom,
    );
    return Playlist(
      id: row['id']! as String,
      name: row['name']! as String,
      kind: kind,
      sourcePath: row['source_path'] as String?,
      trackCount: (row['track_count'] as int?) ?? 0,
      totalDurationMs: (row['total_duration_ms'] as int?) ?? 0,
      createdAtMs: (row['created_at_ms'] as int?) ?? 0,
      updatedAtMs: (row['updated_at_ms'] as int?) ?? 0,
    );
  }

  WatchedFolder _folderFromRow(Map<String, Object?> row) {
    final storageName = row['storage_type'] as String?;
    final storageType = FolderStorageType.values.firstWhere(
      (s) => s.name == storageName,
      orElse: () => FolderStorageType.internal,
    );
    return WatchedFolder(
      id: row['id']! as String,
      path: row['path']! as String,
      displayName: row['display_name']! as String,
      storageType: storageType,
      trackCount: (row['track_count'] as int?) ?? 0,
      lastScannedMs: row['last_scanned_ms'] as int?,
      isEnabled: ((row['is_enabled'] as int?) ?? 1) == 1,
    );
  }
}
