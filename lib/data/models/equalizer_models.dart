import 'dart:convert';

class EqPreset {
  final String id;
  final String name;
  final List<double> gainsDb;

  const EqPreset({
    required this.id,
    required this.name,
    required this.gainsDb,
  });

  static const List<String> defaultBandLabels = [
    '60 Hz',
    '230 Hz',
    '910 Hz',
    '3.6 kHz',
    '14 kHz',
  ];

  static const List<EqPreset> builtIn = [
    EqPreset(id: 'flat', name: 'Flat', gainsDb: [0, 0, 0, 0, 0]),
    EqPreset(id: 'bass_boost', name: 'Bass Boost', gainsDb: [6, 4, 0, 1, 2]),
    EqPreset(id: 'rock', name: 'Rock', gainsDb: [4, 2, -1, 3, 5]),
    EqPreset(id: 'pop', name: 'Pop', gainsDb: [-1, 2, 4, 2, -1]),
    EqPreset(id: 'jazz', name: 'Jazz', gainsDb: [3, 1, -1, 2, 4]),
    EqPreset(id: 'classical', name: 'Classical', gainsDb: [4, 2, 0, 2, 3]),
    EqPreset(id: 'vocal', name: 'Vocal', gainsDb: [-2, 1, 5, 3, 0]),
    EqPreset(id: 'electronic', name: 'Electronic', gainsDb: [5, 3, 0, 2, 5]),
  ];

  static EqPreset? byId(String id) {
    for (final p in builtIn) {
      if (p.id == id) return p;
    }
    return null;
  }
}

class EqualizerState {
  static const double minGainDb = -12.0;
  static const double maxGainDb = 12.0;
  static const double maxLoudnessDb = 12.0;
  static const int maxCrossfadeSeconds = 12;

  final bool enabled;
  final String presetId;
  final List<double> bandGainsDb;
  final double loudnessGainDb;
  final int crossfadeSeconds;
  final bool hardwareSupported;

  const EqualizerState({
    this.enabled = false,
    this.presetId = 'flat',
    this.bandGainsDb = const [0, 0, 0, 0, 0],
    this.loudnessGainDb = 0.0,
    this.crossfadeSeconds = 0,
    this.hardwareSupported = false,
  });

  EqualizerState copyWith({
    bool? enabled,
    String? presetId,
    List<double>? bandGainsDb,
    double? loudnessGainDb,
    int? crossfadeSeconds,
    bool? hardwareSupported,
  }) {
    return EqualizerState(
      enabled: enabled ?? this.enabled,
      presetId: presetId ?? this.presetId,
      bandGainsDb: bandGainsDb ?? this.bandGainsDb,
      loudnessGainDb: loudnessGainDb ?? this.loudnessGainDb,
      crossfadeSeconds: crossfadeSeconds ?? this.crossfadeSeconds,
      hardwareSupported: hardwareSupported ?? this.hardwareSupported,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'presetId': presetId,
        'bandGainsDb': bandGainsDb,
        'loudnessGainDb': loudnessGainDb,
        'crossfadeSeconds': crossfadeSeconds,
      };

  String toJsonString() => jsonEncode(toJson());

  factory EqualizerState.fromJson(
    Map<String, dynamic> json, {
    bool hardwareSupported = false,
  }) {
    final rawBands = json['bandGainsDb'] as List?;
    final bands = rawBands != null && rawBands.length == 5
        ? rawBands
            .map((v) => ((v as num?)?.toDouble() ?? 0.0)
                .clamp(minGainDb, maxGainDb))
            .toList()
        : const <double>[0, 0, 0, 0, 0];

    return EqualizerState(
      enabled: (json['enabled'] as bool?) ?? false,
      presetId: (json['presetId'] as String?) ?? 'flat',
      bandGainsDb: bands,
      loudnessGainDb: ((json['loudnessGainDb'] as num?)?.toDouble() ?? 0.0)
          .clamp(0.0, maxLoudnessDb),
      crossfadeSeconds: ((json['crossfadeSeconds'] as num?)?.toInt() ?? 0)
          .clamp(0, maxCrossfadeSeconds),
      hardwareSupported: hardwareSupported,
    );
  }

  static EqualizerState tryParse(
    String? rawJson, {
    bool hardwareSupported = false,
  }) {
    if (rawJson == null || rawJson.isEmpty) {
      return EqualizerState(hardwareSupported: hardwareSupported);
    }
    try {
      final map = jsonDecode(rawJson);
      if (map is Map<String, dynamic>) {
        return EqualizerState.fromJson(
          map,
          hardwareSupported: hardwareSupported,
        );
      }
    } catch (_) {
      // Fallback to defaults on corrupt JSON.
    }
    return EqualizerState(hardwareSupported: hardwareSupported);
  }
}
