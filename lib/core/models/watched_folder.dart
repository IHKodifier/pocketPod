import 'package:flutter/foundation.dart';

const _unset = Object();

/// Storage volume category for a local watched folder.
enum FolderStorageType {
  internal,
  sdCard,
  usb,
}

/// Immutable representation of a local directory watched for audio files.
@immutable
class WatchedFolder {
  const WatchedFolder({
    required this.id,
    required this.path,
    required this.displayName,
    required this.storageType,
    this.trackCount = 0,
    this.lastScannedMs,
    this.isEnabled = true,
  });

  final String id;
  final String path;
  final String displayName;
  final FolderStorageType storageType;
  final int trackCount;
  final int? lastScannedMs;
  final bool isEnabled;

  WatchedFolder copyWith({
    String? id,
    String? path,
    String? displayName,
    FolderStorageType? storageType,
    int? trackCount,
    Object? lastScannedMs = _unset,
    bool? isEnabled,
  }) {
    return WatchedFolder(
      id: id ?? this.id,
      path: path ?? this.path,
      displayName: displayName ?? this.displayName,
      storageType: storageType ?? this.storageType,
      trackCount: trackCount ?? this.trackCount,
      lastScannedMs: identical(lastScannedMs, _unset)
          ? this.lastScannedMs
          : lastScannedMs as int?,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WatchedFolder &&
        other.id == id &&
        other.path == path &&
        other.displayName == displayName &&
        other.storageType == storageType &&
        other.trackCount == trackCount &&
        other.lastScannedMs == lastScannedMs &&
        other.isEnabled == isEnabled;
  }

  @override
  int get hashCode => Object.hash(
        id,
        path,
        displayName,
        storageType,
        trackCount,
        lastScannedMs,
        isEnabled,
      );

  @override
  String toString() =>
      'WatchedFolder(id: $id, displayName: $displayName, storageType: ${storageType.name}, tracks: $trackCount)';
}
