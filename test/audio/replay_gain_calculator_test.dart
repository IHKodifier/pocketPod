import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_pod/data/audio/replay_gain_calculator.dart';

void main() {
  group('ReplayGainCalculator.computeGainMultiplier', () {
    test('returns 1.0 when Sound Check (ReplayGain) is disabled', () {
      expect(
        ReplayGainCalculator.computeGainMultiplier(
          replayGainTrackDb: -9.5,
          enabled: false,
        ),
        1.0,
      );
      expect(
        ReplayGainCalculator.computeGainMultiplier(
          replayGainTrackDb: 6.0,
          enabled: false,
        ),
        1.0,
      );
    });

    test('returns 1.0 when replayGainTrackDb is null or non-finite', () {
      expect(
        ReplayGainCalculator.computeGainMultiplier(
          replayGainTrackDb: null,
          enabled: true,
        ),
        1.0,
      );
      expect(
        ReplayGainCalculator.computeGainMultiplier(
          replayGainTrackDb: double.nan,
          enabled: true,
        ),
        1.0,
      );
      expect(
        ReplayGainCalculator.computeGainMultiplier(
          replayGainTrackDb: double.infinity,
          enabled: true,
        ),
        1.0,
      );
      expect(
        ReplayGainCalculator.computeGainMultiplier(
          replayGainTrackDb: double.negativeInfinity,
          enabled: true,
        ),
        1.0,
      );
    });

    test('computes pow(10, db / 20) accurately for attenuating tracks', () {
      expect(
        ReplayGainCalculator.computeGainMultiplier(
          replayGainTrackDb: 0.0,
          enabled: true,
        ),
        closeTo(1.0, 1e-9),
      );

      expect(
        ReplayGainCalculator.computeGainMultiplier(
          replayGainTrackDb: -6.0,
          enabled: true,
        ),
        closeTo(math.pow(10, -6.0 / 20.0), 1e-6),
      );

      expect(
        ReplayGainCalculator.computeGainMultiplier(
          replayGainTrackDb: -12.0,
          enabled: true,
        ),
        closeTo(math.pow(10, -12.0 / 20.0), 1e-6),
      );
    });

    test('clamps extreme negative dB to minGainMultiplier (0.15)', () {
      expect(
        ReplayGainCalculator.computeGainMultiplier(
          replayGainTrackDb: -20.0,
          enabled: true,
        ),
        ReplayGainCalculator.minGainMultiplier,
      );
      expect(
        ReplayGainCalculator.computeGainMultiplier(
          replayGainTrackDb: -60.0,
          enabled: true,
        ),
        ReplayGainCalculator.minGainMultiplier,
      );
    });

    test('clamps positive dB to unity headroom maxGainMultiplier (1.0)', () {
      expect(
        ReplayGainCalculator.computeGainMultiplier(
          replayGainTrackDb: 3.5,
          enabled: true,
        ),
        ReplayGainCalculator.maxGainMultiplier,
      );
      expect(
        ReplayGainCalculator.computeGainMultiplier(
          replayGainTrackDb: 18.0,
          enabled: true,
        ),
        ReplayGainCalculator.maxGainMultiplier,
      );
    });

    test('applies preampDb offset before clamping', () {
      final expected = math.pow(10, (-6.0 + 3.0) / 20.0).toDouble();
      expect(
        ReplayGainCalculator.computeGainMultiplier(
          replayGainTrackDb: -6.0,
          enabled: true,
          preampDb: 3.0,
        ),
        closeTo(expected, 1e-6),
      );
    });
  });

  group('ReplayGainCalculator.computeEffectiveVolume', () {
    test('multiplies master volume, ReplayGain multiplier, and ducking', () {
      final rgGain = math.pow(10, -6.0 / 20.0).toDouble();
      expect(
        ReplayGainCalculator.computeEffectiveVolume(
          masterVolume: 0.8,
          replayGainTrackDb: -6.0,
          replayGainEnabled: true,
        ),
        closeTo(0.8 * rgGain, 1e-6),
      );

      expect(
        ReplayGainCalculator.computeEffectiveVolume(
          masterVolume: 0.8,
          replayGainTrackDb: -6.0,
          replayGainEnabled: true,
          duckMultiplier: 0.3,
        ),
        closeTo(0.8 * rgGain * 0.3, 1e-6),
      );
    });

    test('clamps invalid master and duck values safely to [0.0, 1.0]', () {
      expect(
        ReplayGainCalculator.computeEffectiveVolume(
          masterVolume: -0.5,
          replayGainTrackDb: 0.0,
          replayGainEnabled: true,
        ),
        0.0,
      );
      expect(
        ReplayGainCalculator.computeEffectiveVolume(
          masterVolume: 1.5,
          replayGainTrackDb: 0.0,
          replayGainEnabled: false,
        ),
        1.0,
      );
      expect(
        ReplayGainCalculator.computeEffectiveVolume(
          masterVolume: double.nan,
          replayGainTrackDb: null,
          replayGainEnabled: true,
        ),
        1.0,
      );
    });
  });
}
