import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../core/models/models.dart';

/// A single media entry parsed from an `.m3u` or `.m3u8` playlist file.
@immutable
class M3u8Entry {
  const M3u8Entry({
    required this.rawLocation,
    required this.resolvedPath,
    this.title,
    this.durationSeconds,
    this.isRemote = false,
  });

  /// Original location line as written in the playlist file.
  final String rawLocation;

  /// Resolved filesystem path (or original URL when [isRemote] is `true`).
  final String resolvedPath;

  /// Optional display title parsed from `#EXTINF`.
  final String? title;

  /// Optional duration in seconds parsed from `#EXTINF` (`-1` omitted as `null`).
  final int? durationSeconds;

  /// Whether the entry points to an HTTP/HTTPS/stream URI rather than a local file.
  final bool isRemote;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is M3u8Entry &&
        other.rawLocation == rawLocation &&
        other.resolvedPath == resolvedPath &&
        other.title == title &&
        other.durationSeconds == durationSeconds &&
        other.isRemote == isRemote;
  }

  @override
  int get hashCode => Object.hash(
        rawLocation,
        resolvedPath,
        title,
        durationSeconds,
        isRemote,
      );

  @override
  String toString() =>
      'M3u8Entry(path: $resolvedPath, title: $title, durationSec: $durationSeconds)';
}

/// Structured output of parsing an `.m3u` / `.m3u8` playlist document.
@immutable
class ParsedM3u8Playlist {
  const ParsedM3u8Playlist({
    this.playlistName,
    this.entries = const [],
  });

  /// Optional name declared via `#PLAYLIST:<name>`.
  final String? playlistName;

  /// Ordered entries discovered in the playlist.
  final List<M3u8Entry> entries;

  /// Convenience view of local-only resolved file paths in playlist order.
  List<String> get localPaths => entries
      .where((entry) => !entry.isRemote)
      .map((entry) => entry.resolvedPath)
      .toList(growable: false);
}

/// Parses and exports UTF-8 `.m3u` / `.m3u8` playlists.
class M3u8Parser {
  const M3u8Parser();

  static final RegExp _remoteSchemePattern = RegExp(
    r'^(https?|rtsp|rtmp|mms)://',
    caseSensitive: false,
  );
  static final RegExp _windowsDrivePattern = RegExp(r'^[a-zA-Z]:[\\/]');

  /// Reads and parses an `.m3u` / `.m3u8` file from disk.
  Future<ParsedM3u8Playlist> parseFile(File file) async {
    final content = await file.readAsString();
    final baseDir = p.dirname(file.path);
    return parse(content, baseDirectory: baseDir);
  }

  /// Parses raw `.m3u` / `.m3u8` text content.
  ///
  /// When [baseDirectory] is provided, relative track paths are resolved
  /// against it.
  ParsedM3u8Playlist parse(
    String content, {
    String? baseDirectory,
  }) {
    final cleaned = content.startsWith('\uFEFF')
        ? content.substring(1)
        : content;

    final lines = cleaned.split(RegExp(r'\r?\n'));
    String? playlistName;
    int? pendingDuration;
    String? pendingTitle;
    final entries = <M3u8Entry>[];

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      if (line.startsWith('#')) {
        final upper = line.toUpperCase();
        if (upper.startsWith('#EXTINF:')) {
          final parsedInfo = _parseExtInf(line.substring('#EXTINF:'.length));
          pendingDuration = parsedInfo.$1;
          pendingTitle = parsedInfo.$2;
        } else if (upper.startsWith('#PLAYLIST:')) {
          final declared = line.substring('#PLAYLIST:'.length).trim();
          if (declared.isNotEmpty) {
            playlistName = declared;
          }
        }
        // Ignore #EXTM3U, other directives, and comments.
        continue;
      }

      final isRemote = _remoteSchemePattern.hasMatch(line);
      final resolved = isRemote
          ? line
          : _resolveLocalPath(line, baseDirectory: baseDirectory);

      entries.add(
        M3u8Entry(
          rawLocation: line,
          resolvedPath: resolved,
          title: pendingTitle,
          durationSeconds: pendingDuration,
          isRemote: isRemote,
        ),
      );
      pendingDuration = null;
      pendingTitle = null;
    }

    return ParsedM3u8Playlist(
      playlistName: playlistName,
      entries: List<M3u8Entry>.unmodifiable(entries),
    );
  }

  /// Exports [tracks] to valid UTF-8 `#EXTM3U` playlist text.
  ///
  /// When [relativeToDirectory] is provided, track file paths inside or
  /// adjacent to that directory are serialized as relative POSIX paths.
  String export(
    List<Track> tracks, {
    String? playlistName,
    String? relativeToDirectory,
  }) {
    final buffer = StringBuffer()..writeln('#EXTM3U');
    if (playlistName != null && playlistName.trim().isNotEmpty) {
      buffer.writeln('#PLAYLIST:${playlistName.trim()}');
    }

    for (final track in tracks) {
      final rawPath = track.filePath ?? track.assetPath;
      if (rawPath == null || rawPath.trim().isEmpty) continue;

      final durationSec = (track.durationMs / 1000).round();
      final displayTitle = track.artist.trim().isNotEmpty
          ? '${track.artist} - ${track.title}'
          : track.title;

      buffer.writeln('#EXTINF:$durationSec,$displayTitle');

      String serializedPath = rawPath;
      if (relativeToDirectory != null &&
          relativeToDirectory.trim().isNotEmpty &&
          track.filePath != null) {
        try {
          final useWindowsStyle =
              _windowsDrivePattern.hasMatch(relativeToDirectory) ||
                  relativeToDirectory.startsWith(r'\\');
          final context = useWindowsStyle ? p.windows : p.posix;
          serializedPath = context.relative(rawPath, from: relativeToDirectory);
        } catch (_) {
          serializedPath = rawPath;
        }
      }
      buffer.writeln(serializedPath.replaceAll('\\', '/'));
    }

    return buffer.toString();
  }

  (int?, String?) _parseExtInf(String payload) {
    final commaIndex = payload.indexOf(',');
    String durationPart;
    String? titlePart;

    if (commaIndex >= 0) {
      durationPart = payload.substring(0, commaIndex).trim();
      final rawTitle = payload.substring(commaIndex + 1).trim();
      titlePart = rawTitle.isEmpty ? null : rawTitle;
    } else {
      durationPart = payload.trim();
      titlePart = null;
    }

    // Handle optional key="value" attributes after duration token.
    final firstToken = durationPart.split(RegExp(r'\s+')).first;
    final parsedNum = double.tryParse(firstToken);
    final durationSec =
        (parsedNum != null && parsedNum >= 0) ? parsedNum.round() : null;

    return (durationSec, titlePart);
  }

  String _resolveLocalPath(String rawLocation, {String? baseDirectory}) {
    var location = rawLocation;

    if (location.toLowerCase().startsWith('file://')) {
      try {
        final uri = Uri.parse(location);
        final isWindowsPath = uri.path.length >= 3 &&
            uri.path[0] == '/' &&
            uri.path[2] == ':';
        location = uri.toFilePath(windows: isWindowsPath);
      } catch (_) {
        location = Uri.decodeFull(location.replaceFirst(RegExp(r'^file://', caseSensitive: false), ''));
      }
    }

    final isWindowsDrive = _windowsDrivePattern.hasMatch(location);
    final isUnixAbsolute = location.startsWith('/');
    final isUncPath = location.startsWith(r'\\');

    if (isWindowsDrive || isUnixAbsolute || isUncPath) {
      return _normalizePath(location);
    }

    if (baseDirectory != null && baseDirectory.trim().isNotEmpty) {
      final useWindowsStyle = _windowsDrivePattern.hasMatch(baseDirectory) ||
          baseDirectory.startsWith(r'\\');
      final context = useWindowsStyle ? p.windows : p.posix;
      final normalizedRel = useWindowsStyle
          ? location.replaceAll('/', '\\')
          : location.replaceAll('\\', '/');
      return context.normalize(context.join(baseDirectory, normalizedRel));
    }

    return _normalizePath(location);
  }

  String _normalizePath(String path) {
    final useWindowsStyle =
        _windowsDrivePattern.hasMatch(path) || path.startsWith(r'\\');
    final context = useWindowsStyle ? p.windows : p.posix;
    return context.normalize(path);
  }
}
