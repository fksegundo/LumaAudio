import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../data/models/equalizer_models.dart';
import '../../l10n/generated/app_localizations.dart';

Future<void> showEqualizerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: LumaColors.surface,
    isScrollControlled: true,
    builder: (_) => const EqualizerSheet(),
  );
}

class EqualizerSheet extends ConsumerWidget {
  const EqualizerSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final eqState =
        ref.watch(equalizerStateProvider).value ?? const EqualizerState();
    final eq = ref.read(audioHandlerProvider).equalizer;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.equalizer_rounded, color: LumaColors.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.eqTitle,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(onPressed: eq.reset, child: Text(l10n.eqReset)),
                if (eqState.hardwareSupported)
                  Switch(
                    value: eqState.enabled,
                    activeThumbColor: LumaColors.accent,
                    onChanged: eq.setEnabled,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (eqState.hardwareSupported) ...[
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: EqPreset.builtIn.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final preset = EqPreset.builtIn[index];
                    final selected = eqState.presetId == preset.id;
                    return ChoiceChip(
                      label: Text(preset.name),
                      selected: selected,
                      onSelected: (_) => eq.applyPreset(preset.id),
                    );
                  },
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 170,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(eqState.bandGainsDb.length, (i) {
                    final gain = eqState.bandGainsDb[i];
                    return Expanded(
                      child: Column(
                        children: [
                          Text(
                            '${gain >= 0 ? '+' : ''}${gain.toStringAsFixed(0)}dB',
                            style: const TextStyle(
                              fontSize: 11,
                              color: LumaColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Expanded(
                            child: RotatedBox(
                              quarterTurns: 3,
                              child: Slider(
                                min: EqualizerState.minGainDb,
                                max: EqualizerState.maxGainDb,
                                value: gain,
                                activeColor: eqState.enabled
                                    ? LumaColors.accent
                                    : LumaColors.textMuted,
                                onChanged: (v) => eq.setBandGain(i, v),
                              ),
                            ),
                          ),
                          Text(
                            EqPreset.defaultBandLabels[i],
                            style: const TextStyle(
                              fontSize: 11,
                              color: LumaColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
              const Divider(height: 24),
              Row(
                children: [
                  const Icon(Icons.volume_up_rounded, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.eqLoudness,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    '+${eqState.loudnessGainDb.toStringAsFixed(1)} dB',
                    style: const TextStyle(
                      color: LumaColors.accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
              Slider(
                min: 0,
                max: EqualizerState.maxLoudnessDb,
                value: eqState.loudnessGainDb,
                activeColor: LumaColors.accent,
                onChanged: eq.setLoudnessGain,
              ),
            ],
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.graphic_eq_rounded, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.eqCrossfade,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  eqState.crossfadeSeconds == 0
                      ? l10n.eqOff
                      : '${eqState.crossfadeSeconds}s',
                  style: const TextStyle(
                    color: LumaColors.accent,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
            Slider(
              min: 0,
              max: EqualizerState.maxCrossfadeSeconds.toDouble(),
              divisions: EqualizerState.maxCrossfadeSeconds,
              value: eqState.crossfadeSeconds.toDouble(),
              activeColor: LumaColors.accent,
              onChanged: (v) => eq.setCrossfadeSeconds(v.round()),
            ),
          ],
        ),
      ),
    );
  }
}
