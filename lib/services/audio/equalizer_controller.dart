import 'dart:async';

import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';

import '../../data/models/equalizer_models.dart';
import '../../data/repositories/library_repository.dart';

class EqualizerController {
  static const String settingsKey = 'eq_config_json';

  final LibraryRepository _repository;
  final AndroidEqualizer? _androidEqualizer;
  final AndroidLoudnessEnhancer? _androidLoudness;

  // just_audio only supplies parameters after the first source activates.
  // Never block startup or a settings change waiting for an audio session.
  final _parameters = <AndroidEqualizer, AndroidEqualizerParameters>{};
  AndroidEqualizer? _secondaryEq;
  set secondaryEq(AndroidEqualizer eq) {
    _secondaryEq = eq;
    _watchParameters(eq);
  }

  void _watchParameters(AndroidEqualizer eq) {
    unawaited(
      eq.parameters
          .then((parameters) async {
            if (_state.isClosed) return;
            _parameters[eq] = parameters;
            await refresh();
          })
          .catchError((Object _) {
            // Device audio HAL / just_audio failed to attach AndroidEqualizer.
            markHardwareUnsupported();
          }),
    );
  }

  void markHardwareUnsupported() {
    if (_state.isClosed || !_state.value.hardwareSupported) return;
    _state.add(
      _state.value.copyWith(enabled: false, hardwareSupported: false),
    );
  }

  AndroidLoudnessEnhancer? secondaryGain;

  final BehaviorSubject<EqualizerState> _state;

  EqualizerController({
    required this._repository,
    AndroidEqualizer? androidEqualizer,
    AndroidLoudnessEnhancer? androidLoudness,
  }) : _androidEqualizer = androidEqualizer,
       _androidLoudness = androidLoudness,
       _state = BehaviorSubject<EqualizerState>.seeded(
         EqualizerState(hardwareSupported: androidEqualizer != null),
       );

  Stream<EqualizerState> get stateStream => _state.stream;
  EqualizerState get currentState => _state.value;

  Future<void> init() async {
    if (_androidEqualizer != null) _watchParameters(_androidEqualizer);
    final saved = await _repository.getSetting(settingsKey);
    final loaded = EqualizerState.tryParse(
      saved,
      hardwareSupported: _androidEqualizer != null,
    );
    _state.add(loaded);
    await _applyToHardware(loaded);
  }

  Future<void> setEnabled(bool enabled) async {
    final next = _state.value.copyWith(enabled: enabled);
    await _updateAndPersist(next);
  }

  Future<void> applyPreset(String presetId) async {
    final preset = EqPreset.byId(presetId);
    if (preset == null) return;
    final next = _state.value.copyWith(
      enabled: true,
      presetId: preset.id,
      bandGainsDb: List<double>.from(preset.gainsDb),
    );
    await _updateAndPersist(next);
  }

  Future<void> setBandGain(int index, double gainDb) async {
    final bands = List<double>.from(_state.value.bandGainsDb);
    if (index < 0 || index >= bands.length) return;
    bands[index] = gainDb.clamp(
      EqualizerState.minGainDb,
      EqualizerState.maxGainDb,
    );
    final next = _state.value.copyWith(
      enabled: true,
      presetId: 'custom',
      bandGainsDb: bands,
    );
    await _updateAndPersist(next);
  }

  Future<void> setLoudnessGain(double gainDb) async {
    final clamped = gainDb.clamp(0.0, EqualizerState.maxLoudnessDb);
    final next = _state.value.copyWith(loudnessGainDb: clamped);
    await _updateAndPersist(next);
  }

  Future<void> setCrossfadeSeconds(int seconds) async {
    final clamped = seconds.clamp(0, EqualizerState.maxCrossfadeSeconds);
    final next = _state.value.copyWith(crossfadeSeconds: clamped);
    await _updateAndPersist(next);
  }

  Future<void> reset() async {
    final next = EqualizerState(
      enabled: false,
      presetId: 'flat',
      bandGainsDb: const [0, 0, 0, 0, 0],
      loudnessGainDb: 0.0,
      crossfadeSeconds: 0,
      hardwareSupported: _state.value.hardwareSupported,
    );
    await _updateAndPersist(next);
  }

  Future<void> _updateAndPersist(EqualizerState next) async {
    _state.add(next);
    await _repository.setSetting(settingsKey, next.toJsonString());
    await _applyToHardware(next);
  }

  Future<void> _applyToHardware(EqualizerState state) async {
    await Future.wait([
      _apply(state, _androidEqualizer, _androidLoudness),
      _apply(state, _secondaryEq, secondaryGain),
    ]);
  }

  Future<void> refresh() => _applyToHardware(currentState);

  Future<void> _apply(
    EqualizerState state,
    AndroidEqualizer? eq,
    AndroidLoudnessEnhancer? loudness,
  ) async {
    if (!state.hardwareSupported) return;
    if (eq != null) {
      try {
        await eq.setEnabled(state.enabled);
        final params = _parameters[eq];
        final bands = params?.bands ?? const <AndroidEqualizerBand>[];
        for (var i = 0; i < bands.length && i < state.bandGainsDb.length; i++) {
          final target = state.bandGainsDb[i].clamp(
            params!.minDecibels,
            params.maxDecibels,
          );
          await bands[i].setGain(target);
        }
      } catch (_) {
        // Hardware audio session may not be attached yet; safe to ignore.
      }
    }

    if (loudness != null) {
      try {
        final active = state.loudnessGainDb > 0.05;
        await loudness.setEnabled(active);
        if (active) {
          await loudness.setTargetGain(state.loudnessGainDb);
        }
      } catch (_) {
        // Ignore when audio session is inactive.
      }
    }
  }

  Future<void> dispose() async {
    await _state.close();
  }
}
