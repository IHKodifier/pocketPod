import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Manages the local SQLite database schema and lifecycle for PocketPod.
///
/// Accepts an optional [databaseFactory] and [databasePath] so unit tests can
/// run cleanly with `sqflite_common_ffi` and `inMemoryDatabasePath`.
class PocketPodDatabase {
  PocketPodDatabase({
    this._databaseFactory,
    this._databasePath,
    this.databaseName = 'pocket_pod.db',
  });

  static const int schemaVersion = 2;

  static const String tableWatchedFolders = 'watched_folders';
  static const String tableTracks = 'tracks';
  static const String tablePlaylists = 'playlists';
  static const String tablePlaylistTracks = 'playlist_tracks';
  static const String tablePlayHistory = 'play_history';

  static const String onTheGoPlaylistId = 'builtin_on_the_go';
  static const String smartMostPlayedPlaylistId = 'smart_most_played';
  static const String smartRecentlyAddedPlaylistId = 'smart_recently_added';

  final DatabaseFactory? _databaseFactory;
  final String? _databasePath;
  final String databaseName;

  Database? _db;
  Future<Database>? _openFuture;

  bool get isOpen => _db?.isOpen ?? false;

  /// Opens (or returns the already-open) PocketPod SQLite database.
  Future<Database> open() async {
    final existing = _db;
    if (existing != null && existing.isOpen) {
      return existing;
    }

    final pending = _openFuture;
    if (pending != null) {
      return pending;
    }

    final future = _openInternal();
    _openFuture = future;
    try {
      final db = await future;
      _db = db;
      return db;
    } finally {
      if (identical(_openFuture, future)) {
        _openFuture = null;
      }
    }
  }

  Future<Database> _openInternal() async {
    final factory = _databaseFactory ?? databaseFactory;
    final resolvedPath = await _resolvePath(factory);

    return factory.openDatabase(
      resolvedPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        singleInstance: resolvedPath != inMemoryDatabasePath,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  Future<String> _resolvePath(DatabaseFactory factory) async {
    if (_databasePath != null && _databasePath.isNotEmpty) {
      return _databasePath;
    }
    final dbDir = await factory.getDatabasesPath();
    return p.join(dbDir, databaseName);
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();

    batch.execute('''
      CREATE TABLE $tableWatchedFolders (
        id TEXT PRIMARY KEY,
        path TEXT NOT NULL UNIQUE,
        display_name TEXT NOT NULL,
        storage_type TEXT NOT NULL,
        track_count INTEGER NOT NULL DEFAULT 0,
        last_scanned_ms INTEGER,
        is_enabled INTEGER NOT NULL DEFAULT 1,
        is_demo INTEGER NOT NULL DEFAULT 0
      )
    ''');

    batch.execute('''
      CREATE TABLE $tableTracks (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        artist TEXT NOT NULL,
        album TEXT NOT NULL,
        album_artist TEXT,
        track_number INTEGER,
        disc_number INTEGER,
        year INTEGER,
        duration_ms INTEGER NOT NULL,
        file_path TEXT,
        asset_path TEXT,
        mime_type TEXT,
        format_label TEXT NOT NULL,
        bitrate_kbps INTEGER,
        sample_rate_hz INTEGER,
        bit_depth INTEGER,
        file_size_bytes INTEGER,
        artwork_path TEXT,
        replay_gain_track_db REAL,
        play_count INTEGER NOT NULL DEFAULT 0,
        date_added_ms INTEGER NOT NULL,
        folder_id TEXT,
        is_demo INTEGER NOT NULL DEFAULT 0,
        last_position_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');

    batch.execute('''
      CREATE TABLE $tablePlaylists (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        kind TEXT NOT NULL,
        source_path TEXT,
        created_at_ms INTEGER NOT NULL,
        updated_at_ms INTEGER NOT NULL,
        is_demo INTEGER NOT NULL DEFAULT 0
      )
    ''');

    batch.execute('''
      CREATE TABLE $tablePlaylistTracks (
        playlist_id TEXT NOT NULL,
        track_id TEXT NOT NULL,
        position INTEGER NOT NULL,
        added_at_ms INTEGER NOT NULL,
        PRIMARY KEY (playlist_id, position),
        FOREIGN KEY (playlist_id) REFERENCES $tablePlaylists(id) ON DELETE CASCADE,
        FOREIGN KEY (track_id) REFERENCES $tableTracks(id) ON DELETE CASCADE
      )
    ''');

    batch.execute('''
      CREATE TABLE $tablePlayHistory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        track_id TEXT NOT NULL,
        played_at_ms INTEGER NOT NULL,
        FOREIGN KEY (track_id) REFERENCES $tableTracks(id) ON DELETE CASCADE
      )
    ''');

    // Indexes for fast library queries, sorting, and search
    batch.execute(
      'CREATE UNIQUE INDEX idx_tracks_file_path ON $tableTracks(file_path) WHERE file_path IS NOT NULL',
    );
    batch.execute(
      'CREATE INDEX idx_tracks_artist ON $tableTracks(artist COLLATE NOCASE)',
    );
    batch.execute(
      'CREATE INDEX idx_tracks_album_artist ON $tableTracks(album_artist COLLATE NOCASE)',
    );
    batch.execute(
      'CREATE INDEX idx_tracks_album ON $tableTracks(album COLLATE NOCASE)',
    );
    batch.execute(
      'CREATE INDEX idx_tracks_title ON $tableTracks(title COLLATE NOCASE)',
    );
    batch.execute(
      'CREATE INDEX idx_tracks_folder_id ON $tableTracks(folder_id)',
    );
    batch.execute(
      'CREATE INDEX idx_tracks_play_count ON $tableTracks(play_count DESC)',
    );
    batch.execute(
      'CREATE INDEX idx_tracks_date_added ON $tableTracks(date_added_ms DESC)',
    );
    batch.execute(
      'CREATE INDEX idx_tracks_is_demo ON $tableTracks(is_demo)',
    );
    batch.execute(
      'CREATE INDEX idx_playlist_tracks_playlist_pos ON $tablePlaylistTracks(playlist_id, position)',
    );
    batch.execute(
      'CREATE INDEX idx_playlist_tracks_track_id ON $tablePlaylistTracks(track_id)',
    );
    batch.execute(
      'CREATE INDEX idx_play_history_track_time ON $tablePlayHistory(track_id, played_at_ms DESC)',
    );

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    batch.insert(
      tablePlaylists,
      {
        'id': onTheGoPlaylistId,
        'name': 'On-The-Go',
        'kind': 'onTheGo',
        'source_path': null,
        'created_at_ms': nowMs,
        'updated_at_ms': nowMs,
        'is_demo': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    await batch.commit(noResult: true);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      final columns = await db.rawQuery('PRAGMA table_info($tableTracks)');
      final hasLastPosition =
          columns.any((col) => col['name'] == 'last_position_ms');
      if (!hasLastPosition) {
        await db.execute(
          'ALTER TABLE $tableTracks ADD COLUMN last_position_ms INTEGER NOT NULL DEFAULT 0',
        );
      }
    }
  }

  /// Closes the underlying SQLite connection if open.
  Future<void> close() async {
    final db = _db;
    _db = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }
}
