import 'package:flutter/foundation.dart';

/// Immutable representation of a single equalizer frequency band.
@immutable
class EqualizerBand {
  const EqualizerBand({
    required this.index,
    required this.centerFreqHz,
    required this.label,
    required this.minDecibels,
    required this.maxDecibels,
    required this.gainDecibels,
  });

  final int index;
  final int centerFreqHz;
  final String label;
  final double minDecibels;
  final double maxDecibels;
  final double gainDecibels;

  EqualizerBand copyWith({
    int? index,
    int? centerFreqHz,
    String? label,
    double? minDecibels,
    double? maxDecibels,
    double? gainDecibels,
  }) {
    return EqualizerBand(
      index: index ?? this.index,
      centerFreqHz: centerFreqHz ?? this.centerFreqHz,
      label: label ?? this.label,
      minDecibels: minDecibels ?? this.minDecibels,
      maxDecibels: maxDecibels ?? this.maxDecibels,
      gainDecibels: gainDecibels ?? this.gainDecibels,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EqualizerBand &&
        other.index == index &&
        other.centerFreqHz == centerFreqHz &&
        other.label == label &&
        other.minDecibels == minDecibels &&
        other.maxDecibels == maxDecibels &&
        other.gainDecibels == gainDecibels;
  }

  @override
  int get hashCode => Object.hash(
        index,
        centerFreqHz,
        label,
        minDecibels,
        maxDecibels,
        gainDecibels,
      );

  @override
  String toString() =>
      'EqualizerBand(index: $index, label: $label, gainDb: $gainDecibels)';
}

/// Immutable snapshot of the 5-band hardware equalizer state.
@immutable
class EqualizerState {
  const EqualizerState({
    required this.enabled,
    required this.presetName,
    required this.bands,
  });

  /// Default 5-band Android hardware equalizer configuration (60Hz–14kHz).
  factory EqualizerState.defaultFiveBand({
    bool enabled = false,
    String presetName = 'Flat',
    List<double> gains = const [0.0, 0.0, 0.0, 0.0, 0.0],
  }) {
    const frequencies = [60, 230, 910, 3600, 14000];
    const labels = ['60Hz', '230Hz', '910Hz', '3.6kHz', '14kHz'];
    return EqualizerState(
      enabled: enabled,
      presetName: presetName,
      bands: List<EqualizerBand>.unmodifiable(
        List<EqualizerBand>.generate(
          frequencies.length,
          (i) => EqualizerBand(
            index: i,
            centerFreqHz: frequencies[i],
            label: labels[i],
            minDecibels: -15.0,
            maxDecibels: 15.0,
            gainDecibels: i < gains.length ? gains[i] : 0.0,
          ),
        ),
      ),
    );
  }

  static const Map<String, List<double>> builtInPresets = {
    'Flat': [0.0, 0.0, 0.0, 0.0, 0.0],
    'Rock': [4.5, 2.0, -1.5, 3.0, 4.5],
    'Acoustic': [3.0, 1.5, 1.0, 3.0, 1.5],
    'Bass Boost': [6.0, 4.0, 0.0, 0.0, 0.0],
    'Jazz': [2.5, 1.0, -1.0, 2.0, 3.0],
    'Vocal': [-2.0, 1.0, 4.5, 3.5, -1.0],
    'Electronic': [5.0, 2.5, -1.0, 3.5, 5.0],
  };

  static const Map<String, String> presetDescriptors = {
    'Flat': '0 dB',
    'Rock': 'Punchy',
    'Acoustic': 'Warm',
    'Bass Boost': '+6 dB',
    'Jazz': 'Smooth',
    'Vocal': 'Mids',
    'Electronic': 'Bright',
  };

  final bool enabled;
  final String presetName;
  final List<EqualizerBand> bands;

  List<double> get bandGains =>
      List<double>.unmodifiable(bands.map((b) => b.gainDecibels));

  EqualizerState copyWith({
    bool? enabled,
    String? presetName,
    List<EqualizerBand>? bands,
  }) {
    return EqualizerState(
      enabled: enabled ?? this.enabled,
      presetName: presetName ?? this.presetName,
      bands: bands ?? this.bands,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EqualizerState &&
        other.enabled == enabled &&
        other.presetName == presetName &&
        listEquals(other.bands, bands);
  }

  @override
  int get hashCode => Object.hash(
        enabled,
        presetName,
        Object.hashAll(bands),
      );

  @override
  String toString() =>
      'EqualizerState(enabled: $enabled, presetName: $presetName, bands: ${bands.length})';
}
