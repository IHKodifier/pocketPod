import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_pod/core/models/models.dart';
import 'package:pocket_pod/data/audio/fake_audio_controller.dart';

void main() {
  group('EqualizerState 5-band defaults & approved presets', () {
    test('defaultFiveBand exposes 5 hardware bands from 60Hz to 14kHz', () {
      final eq = EqualizerState.defaultFiveBand();

      expect(eq.enabled, isFalse);
      expect(eq.presetName, 'Flat');
      expect(eq.bands.length, 5);
      expect(
        eq.bands.map((b) => b.label).toList(),
        ['60Hz', '230Hz', '910Hz', '3.6kHz', '14kHz'],
      );
      expect(
        eq.bands.map((b) => b.centerFreqHz).toList(),
        [60, 230, 910, 3600, 14000],
      );
      expect(eq.bandGains, [0.0, 0.0, 0.0, 0.0, 0.0]);
      for (final band in eq.bands) {
        expect(band.minDecibels, -15.0);
        expect(band.maxDecibels, 15.0);
      }
    });

    test('contains all 7 approved presets with valid 5-band curves', () {
      const expectedPresets = <String, List<double>>{
        'Flat': [0.0, 0.0, 0.0, 0.0, 0.0],
        'Rock': [4.5, 2.0, -1.5, 3.0, 4.5],
        'Acoustic': [3.0, 1.5, 1.0, 3.0, 1.5],
        'Bass Boost': [6.0, 4.0, 0.0, 0.0, 0.0],
        'Jazz': [2.5, 1.0, -1.0, 2.0, 3.0],
        'Vocal': [-2.0, 1.0, 4.5, 3.5, -1.0],
        'Electronic': [5.0, 2.5, -1.0, 3.5, 5.0],
      };

      expect(EqualizerState.builtInPresets.keys, expectedPresets.keys);
      for (final entry in expectedPresets.entries) {
        expect(EqualizerState.builtInPresets[entry.key], entry.value);
        expect(EqualizerState.presetDescriptors[entry.key], isNotEmpty);
      }
    });
  });

  group('5-band equalizer controller interactions', () {
    late FakeAudioController controller;
    late List<EqualizerState> callbackStates;

    setUp(() async {
      callbackStates = <EqualizerState>[];
      controller = FakeAudioController(
        onEqualizerChanged: callbackStates.add,
      );
      await controller.initialize();
    });

    tearDown(() async {
      await controller.dispose();
    });

    test('setEqualizerEnabled toggles master EQ bypass and emits updates',
        () async {
      final streamEvents = <EqualizerState>[];
      final sub = controller.equalizerStateStream.listen(streamEvents.add);

      await controller.setEqualizerEnabled(true);
      await Future<void>.delayed(Duration.zero);

      expect(controller.currentEqualizerState.enabled, isTrue);
      expect(streamEvents.last.enabled, isTrue);
      expect(callbackStates.length, 1);

      await controller.setEqualizerEnabled(false);
      expect(controller.currentEqualizerState.enabled, isFalse);
      expect(callbackStates.length, 2);

      await sub.cancel();
    });

    test('applyEqualizerPreset applies gains and clamps out-of-range values',
        () async {
      final rockGains = EqualizerState.builtInPresets['Rock']!;
      await controller.applyEqualizerPreset('Rock', rockGains);

      expect(controller.currentEqualizerState.presetName, 'Rock');
      expect(controller.currentEqualizerState.bandGains, rockGains);

      // Clamping test beyond hardware [-15.0, 15.0] bounds.
      await controller.applyEqualizerPreset(
        'Extreme',
        const [25.0, -30.0, 0.0, 15.0, -15.0],
      );
      expect(
        controller.currentEqualizerState.bandGains,
        [15.0, -15.0, 0.0, 15.0, -15.0],
      );
    });

    test('setEqualizerBandGain adjusts single band and switches to Custom',
        () async {
      await controller.applyEqualizerPreset(
        'Jazz',
        EqualizerState.builtInPresets['Jazz']!,
      );

      await controller.setEqualizerBandGain(2, 4.5);

      expect(controller.currentEqualizerState.presetName, 'Custom');
      expect(controller.currentEqualizerState.bandGains[2], 4.5);
      expect(controller.currentEqualizerState.bandGains[0], 2.5);

      // Out-of-bounds gain is clamped; invalid band index is ignored safely.
      await controller.setEqualizerBandGain(0, 99.0);
      expect(controller.currentEqualizerState.bandGains[0], 15.0);

      await controller.setEqualizerBandGain(9, 5.0);
      expect(controller.currentEqualizerState.bands.length, 5);
    });

    test('resetEqualizer zeroes all bands to Flat while keeping enabled state',
        () async {
      await controller.setEqualizerEnabled(true);
      await controller.applyEqualizerPreset(
        'Electronic',
        EqualizerState.builtInPresets['Electronic']!,
      );

      await controller.resetEqualizer();

      expect(controller.currentEqualizerState.enabled, isTrue);
      expect(controller.currentEqualizerState.presetName, 'Flat');
      expect(
        controller.currentEqualizerState.bandGains,
        [0.0, 0.0, 0.0, 0.0, 0.0],
      );
    });

    test('applySettings syncs EQ state without firing onEqualizerChanged loop',
        () async {
      const settings = AppSettings(
        eqEnabled: true,
        eqPresetName: 'Bass Boost',
        eqBandGains: [6.0, 4.0, 0.0, 0.0, 0.0],
      );

      await controller.applySettings(settings);

      expect(controller.currentEqualizerState.enabled, isTrue);
      expect(controller.currentEqualizerState.presetName, 'Bass Boost');
      expect(
        controller.currentEqualizerState.bandGains,
        [6.0, 4.0, 0.0, 0.0, 0.0],
      );
      expect(callbackStates, isEmpty);
    });
  });
}
