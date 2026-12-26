import 'package:just_audio/just_audio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/database/app_database.dart';
import 'package:luma_audio/data/models/equalizer_models.dart';
import 'package:luma_audio/data/repositories/library_repository.dart';
import 'package:luma_audio/services/audio/equalizer_controller.dart';

void main() {
  test(
    'settings work before the first native audio session and use dB',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final gain = AndroidLoudnessEnhancer();
      final controller = EqualizerController(
        repository: LibraryRepository(db),
        androidEqualizer: AndroidEqualizer(),
        androidLoudness: gain,
      );
      addTearDown(controller.dispose);
      await controller.init().timeout(const Duration(seconds: 2));
      await controller.applyPreset('bass_boost');
      await controller.setLoudnessGain(3.5);
      expect(gain.targetGain, 3.5);
      expect(gain.enabled, isTrue);
      await controller.reset();
      expect(gain.enabled, isFalse);
    },
  );

  test('EqualizerState serializes, clamps gains, and restores from JSON', () {
    final state = EqualizerState.fromJson({
      'enabled': true,
      'presetId': 'rock',
      'bandGainsDb': [20.0, -20.0, 0.0, 3.5, 5.0],
      'loudnessGainDb': 18.0,
      'crossfadeSeconds': 25,
    });

    expect(state.enabled, isTrue);
    expect(state.presetId, 'rock');
    expect(state.bandGainsDb, [12.0, -12.0, 0.0, 3.5, 5.0]);
    expect(state.loudnessGainDb, EqualizerState.maxLoudnessDb);
    expect(state.crossfadeSeconds, EqualizerState.maxCrossfadeSeconds);

    final roundTrip = EqualizerState.tryParse(state.toJsonString());
    expect(roundTrip.presetId, 'rock');
    expect(roundTrip.bandGainsDb, state.bandGainsDb);
  });

  test(
    'EqualizerController persists presets, custom band gains, and crossfade',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = LibraryRepository(db);
      final eq = EqualizerController(repository: repo);

      await eq.init();
      expect(eq.currentState.enabled, isFalse);

      await eq.applyPreset('bass_boost');
      expect(eq.currentState.enabled, isTrue);
      expect(eq.currentState.presetId, 'bass_boost');
      expect(eq.currentState.bandGainsDb.first, 6.0);

      await eq.setBandGain(2, 4.5);
      expect(eq.currentState.presetId, 'custom');
      expect(eq.currentState.bandGainsDb[2], 4.5);

      await eq.setCrossfadeSeconds(5);
      expect(eq.currentState.crossfadeSeconds, 5);

      // A fresh controller reading the same DB must reload persisted state.
      final eqReloaded = EqualizerController(repository: repo);
      await eqReloaded.init();
      expect(eqReloaded.currentState.enabled, isTrue);
      expect(eqReloaded.currentState.presetId, 'custom');
      expect(eqReloaded.currentState.bandGainsDb[2], 4.5);
      expect(eqReloaded.currentState.crossfadeSeconds, 5);

      await eq.dispose();
      await eqReloaded.dispose();
      await db.close();
    },
  );
}
