import 'dart:math' as math;

/// Pure Dart helper for Sound Check (ReplayGain) volume normalization.
///
/// Converts track-level ReplayGain decibel offsets into linear gain multipliers
/// (`10^(dB / 20)`), safely clamped to `[minGainMultiplier, maxGainMultiplier]`
/// so quiet tracks do not clip past unity headroom and heavily attenuated
/// tracks remain audible.
abstract final class ReplayGainCalculator {
  /// Minimum safe linear multiplier (~ -16.5 dB) so tracks stay audible.
  static const double minGainMultiplier = 0.15;

  /// Maximum safe linear multiplier (0 dB unity headroom) to prevent clipping.
  static const double maxGainMultiplier = 1.0;

  /// Computes the linear gain multiplier for a track's ReplayGain tag value.
  ///
  /// Returns `1.0` when [enabled] is `false`, or when [replayGainTrackDb] is
  /// `null` or non-finite (`NaN`, `infinity`).
  ///
  /// When [enabled] is `true`, calculates `pow(10, (replayGainTrackDb + preampDb) / 20)`
  /// and clamps the result to `[minGainMultiplier, maxGainMultiplier]`.
  static double computeGainMultiplier({
    required double? replayGainTrackDb,
    required bool enabled,
    double preampDb = 0.0,
  }) {
    if (!enabled || replayGainTrackDb == null || !replayGainTrackDb.isFinite) {
      return 1.0;
    }

    final safePreampDb = preampDb.isFinite ? preampDb : 0.0;
    final effectiveDb = replayGainTrackDb + safePreampDb;
    final linearGain = math.pow(10.0, effectiveDb / 20.0).toDouble();

    if (!linearGain.isFinite) {
      return effectiveDb < 0 ? minGainMultiplier : maxGainMultiplier;
    }

    return linearGain.clamp(minGainMultiplier, maxGainMultiplier);
  }

  /// Combines the user's [masterVolume] (`0.0..1.0`) with the track's
  /// ReplayGain multiplier and an optional [duckMultiplier] (e.g. `0.3` during
  /// transient audio focus ducking).
  static double computeEffectiveVolume({
    required double masterVolume,
    required double? replayGainTrackDb,
    required bool replayGainEnabled,
    double preampDb = 0.0,
    double duckMultiplier = 1.0,
  }) {
    final safeMaster = masterVolume.isFinite
        ? masterVolume.clamp(0.0, 1.0)
        : 1.0;
    final safeDuck = duckMultiplier.isFinite
        ? duckMultiplier.clamp(0.0, 1.0)
        : 1.0;
    final gain = computeGainMultiplier(
      replayGainTrackDb: replayGainTrackDb,
      enabled: replayGainEnabled,
      preampDb: preampDb,
    );

    return (safeMaster * gain * safeDuck).clamp(0.0, 1.0);
  }
}
