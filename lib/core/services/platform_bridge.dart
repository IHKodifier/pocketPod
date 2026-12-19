import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/app_settings.dart';

/// Represents a local audio file handed off to PocketPod from an external
/// Android file browser (`ACTION_VIEW` intent).
@immutable
class IncomingAudioFile {
  const IncomingAudioFile({
    required this.filePath,
    this.displayName,
    this.mimeType,
    this.sizeBytes,
  });

  final String filePath;
  final String? displayName;
  final String? mimeType;
  final int? sizeBytes;

  static IncomingAudioFile? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final path = (raw['filePath'] as String?)?.trim();
    if (path == null || path.isEmpty) return null;
    final sizeRaw = raw['sizeBytes'];
    return IncomingAudioFile(
      filePath: path,
      displayName: (raw['displayName'] as String?)?.trim(),
      mimeType: (raw['mimeType'] as String?)?.trim(),
      sizeBytes: sizeRaw is int ? sizeRaw : (sizeRaw is num ? sizeRaw.toInt() : null),
    );
  }
}

/// Native platform channel bridge for PocketPod capabilities that must work
/// reliably outside an active FlutterView (background/lock-screen haptics) or
/// delegate directly to native Android intents without adding third-party
/// network permissions (external links, email, incoming audio files, sharing).
abstract final class PocketPodPlatformBridge {
  static const MethodChannel _channel = MethodChannel(
    'com.pocketpod.app/platform',
  );

  /// Optional test override for [triggerBackgroundHaptic].
  @visibleForTesting
  static Future<bool> Function(HapticIntensity intensity)?
      debugBackgroundHapticHandler;

  /// Optional test override for [openExternalUrl].
  @visibleForTesting
  static Future<bool> Function(String url)? debugExternalUrlLauncher;

  /// Optional test override for [getInitialAudioIntent].
  @visibleForTesting
  static Future<IncomingAudioFile?> Function()? debugInitialAudioIntentLoader;

  /// Optional test override for [shareAudioFile].
  @visibleForTesting
  static Future<bool> Function({
    required String filePath,
    String? mimeType,
    String? title,
    String? text,
  })? debugShareAudioFileHandler;

  /// Triggers a native haptic pulse via Android's `VibratorManager`/`Vibrator`
  /// using `applicationContext`, so lock-screen and notification media controls
  /// vibrate reliably even when the Flutter Activity is paused or detached.
  ///
  /// Returns `false` silently when disabled, unsupported, or running in
  /// headless/unit tests without a native Android engine.
  static Future<bool> triggerBackgroundHaptic({
    required bool enabled,
    required HapticIntensity intensity,
  }) async {
    if (!enabled) return false;

    final override = debugBackgroundHapticHandler;
    if (override != null) {
      return override(intensity);
    }

    try {
      final result = await _channel.invokeMethod<bool>(
        'triggerHaptic',
        <String, Object?>{'intensity': intensity.name},
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Launches an external URL (`https://...` or `mailto:...`) via native OS
  /// intent handling. Returns `true` if the OS accepted the intent.
  static Future<bool> openExternalUrl(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return false;

    final override = debugExternalUrlLauncher;
    if (override != null) {
      return override(trimmed);
    }

    try {
      final result = await _channel.invokeMethod<bool>(
        'openExternalUrl',
        <String, Object?>{'url': trimmed},
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Consumes any audio file `ACTION_VIEW` intent that cold-launched PocketPod.
  /// Returns `null` when launched normally from the launcher or in tests.
  static Future<IncomingAudioFile?> getInitialAudioIntent() async {
    final override = debugInitialAudioIntentLoader;
    if (override != null) {
      return override();
    }

    try {
      final raw = await _channel.invokeMethod<Object?>('getInitialAudioIntent');
      return IncomingAudioFile.fromMap(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Registers a listener for warm `onNewIntent` audio files opened from an
  /// Android file browser while PocketPod is already running.
  static void setIncomingAudioFileHandler(
    FutureOr<void> Function(IncomingAudioFile file)? handler,
  ) {
    if (handler == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onIncomingAudioFile') {
        final file = IncomingAudioFile.fromMap(call.arguments);
        if (file != null) {
          await handler(file);
        }
      }
      return null;
    });
  }

  /// Opens the native Android share sheet (`Intent.ACTION_SEND`) for a local
  /// audio file via `FileProvider`. Returns `true` if the share sheet opened.
  static Future<bool> shareAudioFile({
    required String filePath,
    String? mimeType,
    String? title,
    String? text,
  }) async {
    final trimmedPath = filePath.trim();
    if (trimmedPath.isEmpty) return false;

    final override = debugShareAudioFileHandler;
    if (override != null) {
      return override(
        filePath: trimmedPath,
        mimeType: mimeType,
        title: title,
        text: text,
      );
    }

    try {
      final result = await _channel.invokeMethod<bool>(
        'shareAudioFile',
        <String, Object?>{
          'filePath': trimmedPath,
          'mimeType': mimeType,
          'title': title,
          'text': text,
        },
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}