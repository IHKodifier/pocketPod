import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';

import '../../core/contracts/library_repository.dart';
import '../../core/models/models.dart';
import '../db/sqflite_library_repository.dart';

/// Reads and writes ID3 / container audio tags on local files and synchronizes
/// edits directly into PocketPod's SQLite [LibraryRepository].
class TagEditorService {
  const TagEditorService({
    required this._repository,
  });

  static const String defaultArtist = 'Unknown Artist';
  static const String defaultAlbum = 'Unknown Album';

  final LibraryRepository _repository;

  /// Parses an optional positive integer field (e.g., track # or disc #).
  static int? parseOptionalPositiveInt(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed <= 0) return null;
    return parsed;
  }

  /// Parses an optional 4-digit release year (`1000`..`2999`).
  static int? parseOptionalYear(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed < 1000 || parsed > 2999) return null;
    return parsed;
  }

  /// Loads initial editable tag values for [track], enriching the cached DB
  /// fields with persisted SQLite `year` and on-disk `genre` / `year` tags
  /// when a local audio file is accessible.
  Future<TrackTagEdit> loadInitialTags(Track track) async {
    int? year;
    String? genre;
    String? albumArtist = track.albumArtist;
    int? trackNumber = track.trackNumber;
    int? discNumber = track.discNumber;

    final repo = _repository;
    if (repo is SqfliteLibraryRepository) {
      try {
        year = await repo.getTrackYear(track.id);
      } catch (_) {
        // Ignore DB year lookup failure; fall back to file metadata if present.
      }
    }

    final filePath = track.filePath?.trim();
    if (!track.isDemo && filePath != null && filePath.isNotEmpty) {
      final file = File(filePath);
      if (file.existsSync()) {
        try {
          final metadata = readMetadata(file, getImage: false);
          final fileYear = _extractValidYear(metadata.year);
          year ??= fileYear;

          if (metadata.genres.isNotEmpty) {
            final firstGenre = metadata.genres.first.trim();
            if (firstGenre.isNotEmpty) {
              genre = firstGenre;
            }
          }

          if (albumArtist == null || albumArtist.trim().isEmpty) {
            final fileAlbumArtist = metadata.albumArtist?.trim();
            if (fileAlbumArtist != null && fileAlbumArtist.isNotEmpty) {
              albumArtist = fileAlbumArtist;
            }
          }
          trackNumber ??= metadata.trackNumber;
          discNumber ??= metadata.discNumber;
        } catch (_) {
          // Non-fatal: continue with persisted SQLite metadata.
        }
      }
    }

    return TrackTagEdit(
      title: track.title,
      artist: track.artist,
      album: track.album,
      albumArtist: albumArtist,
      trackNumber: trackNumber,
      discNumber: discNumber,
      year: year,
      genre: genre,
    );
  }

  /// Validates [edit], writes metadata to the local audio file when writable,
  /// and persists the updated [Track] (and optional `year`) in SQLite.
  Future<TagSaveResult> updateTrackTags(
    Track track,
    TrackTagEdit edit,
  ) async {
    final normalizedTitle = edit.title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError.value(
        edit.title,
        'title',
        'Track title cannot be empty.',
      );
    }

    final trimmedArtist = edit.artist.trim();
    final normalizedArtist =
        trimmedArtist.isEmpty ? defaultArtist : trimmedArtist;

    final trimmedAlbum = edit.album.trim();
    final normalizedAlbum = trimmedAlbum.isEmpty ? defaultAlbum : trimmedAlbum;

    final normalizedAlbumArtist = _trimOrNull(edit.albumArtist);
    final normalizedTrackNumber =
        edit.trackNumber != null && edit.trackNumber! > 0
            ? edit.trackNumber
            : null;
    final normalizedDiscNumber =
        edit.discNumber != null && edit.discNumber! > 0
            ? edit.discNumber
            : null;
    final normalizedYear =
        edit.year != null && edit.year! >= 1000 && edit.year! <= 2999
            ? edit.year
            : null;
    final normalizedGenre = _trimOrNull(edit.genre);

    var wroteToFile = false;
    String? warningMessage;
    int? updatedFileSizeBytes = track.fileSizeBytes;

    final filePath = track.filePath?.trim();
    if (track.isDemo) {
      warningMessage = 'Demo track — updated in PocketPod library';
    } else if (filePath == null || filePath.isEmpty) {
      warningMessage =
          'No local audio file linked — updated in PocketPod library';
    } else {
      final file = File(filePath);
      if (!file.existsSync()) {
        warningMessage =
            'Audio file not found on device — updated in PocketPod library';
      } else {
        try {
          final handledWav = _writeWavInfoMetadataIfApplicable(
            file: file,
            title: normalizedTitle,
            artist: normalizedArtist,
            album: normalizedAlbum,
            trackNumber: normalizedTrackNumber,
            year: normalizedYear,
            genre: normalizedGenre,
          );
          if (!handledWav) {
            updateMetadata(file, (metadata) {
              metadata.setTitle(normalizedTitle);
              metadata.setArtist(normalizedArtist);
              metadata.setAlbum(normalizedAlbum);
              if (normalizedTrackNumber != null) {
                metadata.setTrackNumber(normalizedTrackNumber);
              }
              if (normalizedDiscNumber != null) {
                metadata.setCD(normalizedDiscNumber, null);
              }
              if (normalizedYear != null) {
                metadata.setYear(DateTime(normalizedYear));
              }
              if (normalizedGenre != null) {
                metadata.setGenres([normalizedGenre]);
              }
              if (metadata is VorbisMetadata) {
                metadata.albumArtist = normalizedAlbumArtist != null
                    ? <String>[normalizedAlbumArtist]
                    : <String>[];
              }
            });
          }
          wroteToFile = true;
          try {
            updatedFileSizeBytes = file.lengthSync();
          } catch (_) {
            // Keep existing fileSizeBytes if stat fails after write.
          }
        } on FileSystemException catch (e) {
          wroteToFile = false;
          warningMessage =
              'Could not write tags to audio file (${e.message}) — updated in PocketPod library';
        } on UnsupportedError catch (e) {
          wroteToFile = false;
          final detail = e.message ?? track.formatLabel;
          warningMessage =
              'Format does not support tag writing ($detail) — updated in PocketPod library';
        } catch (e) {
          wroteToFile = false;
          warningMessage =
              'Could not write tags to ${track.formatLabel} file ($e) — updated in PocketPod library';
        }
      }
    }

    final candidateTrack = track.copyWith(
      title: normalizedTitle,
      artist: normalizedArtist,
      album: normalizedAlbum,
      albumArtist: normalizedAlbumArtist,
      trackNumber: normalizedTrackNumber,
      discNumber: normalizedDiscNumber,
      fileSizeBytes: updatedFileSizeBytes,
    );

    final persistedTrack = await _repository.updateTrackMetadata(
      candidateTrack,
      year: normalizedYear,
    );

    return TagSaveResult(
      updatedTrack: persistedTrack,
      wroteToFile: wroteToFile,
      wroteToDatabase: true,
      warningMessage: warningMessage,
    );
  }

  String? _trimOrNull(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  int? _extractValidYear(DateTime? date) {
    if (date == null) return null;
    final year = date.year;
    if (year < 1000 || year > 2999) return null;
    return year;
  }

  /// Directly writes RIFF/WAVE `LIST/INFO` metadata chunks for `.wav` files.
  ///
  /// `audio_metadata_reader 1.8.1`'s `RiffWriter` only replaces an existing
  /// `LIST/INFO` chunk (silently skipping WAV files without one) and restricts
  /// text encoding to strict ASCII. Writing the `LIST/INFO` chunk directly
  /// preserves all audio and unknown chunks byte-for-byte, supports UTF-8, and
  /// formats `ICRD` as `YYYY-01-01` so `RiffParser` reads `year` back cleanly.
  ///
  /// Returns `true` if [file] was a valid RIFF/WAVE file and was updated, or
  /// `false` if the caller should delegate to `audio_metadata_reader`.
  bool _writeWavInfoMetadataIfApplicable({
    required File file,
    required String title,
    required String artist,
    required String album,
    required int? trackNumber,
    required int? year,
    required String? genre,
  }) {
    if (!file.path.toLowerCase().endsWith('.wav')) return false;

    final bytes = file.readAsBytesSync();
    if (bytes.length < 12) return false;

    // Verify RIFF....WAVE container header.
    if (bytes[0] != 0x52 ||
        bytes[1] != 0x49 ||
        bytes[2] != 0x46 ||
        bytes[3] != 0x46 ||
        bytes[8] != 0x57 ||
        bytes[9] != 0x41 ||
        bytes[10] != 0x56 ||
        bytes[11] != 0x45) {
      return false;
    }

    const managedInfoIds = <String>{
      'INAM',
      'IART',
      'IPRD',
      'ICRD',
      'ITRK',
      'IGNR',
    };

    final view = ByteData.sublistView(bytes);
    final bodyBuilder = BytesBuilder();
    final preservedExtraInfo = <String, String>{};

    var offset = 12;
    while (offset + 8 <= bytes.length) {
      final chunkId = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final chunkSize = view.getUint32(offset + 4, Endian.little);
      final dataStart = offset + 8;
      final dataEnd = dataStart + chunkSize;
      if (dataEnd > bytes.length) {
        return false;
      }

      final isListInfo = chunkId == 'LIST' &&
          chunkSize >= 4 &&
          bytes[dataStart] == 0x49 && // I
          bytes[dataStart + 1] == 0x4E && // N
          bytes[dataStart + 2] == 0x46 && // F
          bytes[dataStart + 3] == 0x4F; // O

      if (isListInfo) {
        _collectExtraRiffInfoFields(
          bytes.sublist(dataStart + 4, dataEnd),
          managedInfoIds,
          preservedExtraInfo,
        );
      } else {
        bodyBuilder.add(bytes.sublist(offset, dataEnd));
        if (chunkSize.isOdd) {
          bodyBuilder.addByte(0);
        }
      }

      offset = dataEnd;
      if (chunkSize.isOdd && offset < bytes.length) {
        offset += 1;
      }
    }

    final infoBuilder = BytesBuilder();
    _appendRiffInfoSubchunk(infoBuilder, 'INAM', title);
    _appendRiffInfoSubchunk(infoBuilder, 'IART', artist);
    _appendRiffInfoSubchunk(infoBuilder, 'IPRD', album);
    if (year != null) {
      _appendRiffInfoSubchunk(infoBuilder, 'ICRD', '$year-01-01');
    }
    if (trackNumber != null) {
      _appendRiffInfoSubchunk(infoBuilder, 'ITRK', trackNumber.toString());
    }
    if (genre != null) {
      _appendRiffInfoSubchunk(infoBuilder, 'IGNR', genre);
    }
    for (final entry in preservedExtraInfo.entries) {
      _appendRiffInfoSubchunk(infoBuilder, entry.key, entry.value);
    }

    final infoPayload = infoBuilder.takeBytes();
    final listChunkSize = 4 + infoPayload.length;
    bodyBuilder.add(ascii.encode('LIST'));
    bodyBuilder.add(_uint32LE(listChunkSize));
    bodyBuilder.add(ascii.encode('INFO'));
    bodyBuilder.add(infoPayload);
    if (listChunkSize.isOdd) {
      bodyBuilder.addByte(0);
    }

    final body = bodyBuilder.takeBytes();
    final output = Uint8List(12 + body.length);
    output.setRange(0, 4, const <int>[0x52, 0x49, 0x46, 0x46]); // RIFF
    ByteData.sublistView(output).setUint32(4, 4 + body.length, Endian.little);
    output.setRange(8, 12, const <int>[0x57, 0x41, 0x56, 0x45]); // WAVE
    output.setRange(12, output.length, body);

    file.writeAsBytesSync(output, flush: true);
    return true;
  }

  void _collectExtraRiffInfoFields(
    Uint8List infoPayload,
    Set<String> managedIds,
    Map<String, String> out,
  ) {
    final byteData = ByteData.sublistView(infoPayload);
    var offset = 0;
    while (offset + 8 <= infoPayload.length) {
      final subId = String.fromCharCodes(
        infoPayload.sublist(offset, offset + 4),
      );
      final subSize = byteData.getUint32(offset + 4, Endian.little);
      final valueStart = offset + 8;
      final valueEnd = valueStart + subSize;
      if (valueEnd > infoPayload.length) break;

      if (!managedIds.contains(subId)) {
        final raw = infoPayload.sublist(valueStart, valueEnd);
        final decoded = utf8
            .decode(raw, allowMalformed: true)
            .replaceAll('\x00', '')
            .trim();
        if (decoded.isNotEmpty) {
          out[subId] = decoded;
        }
      }

      offset = valueEnd;
      if (subSize.isOdd && offset < infoPayload.length) {
        offset += 1;
      }
    }
  }

  void _appendRiffInfoSubchunk(
    BytesBuilder builder,
    String fourCc,
    String value,
  ) {
    if (fourCc.length != 4) return;
    final encoded = utf8.encode(value);
    final payloadSize = encoded.length + 1; // Include NUL terminator
    builder.add(ascii.encode(fourCc));
    builder.add(_uint32LE(payloadSize));
    builder.add(encoded);
    builder.addByte(0);
    if (payloadSize.isOdd) {
      builder.addByte(0); // Word-align RIFF subchunk
    }
  }

  Uint8List _uint32LE(int value) {
    final bytes = Uint8List(4);
    ByteData.sublistView(bytes).setUint32(0, value, Endian.little);
    return bytes;
  }
}
