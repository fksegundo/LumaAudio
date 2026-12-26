import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../l10n/generated/app_localizations.dart';

class SleepTimerSheet extends ConsumerWidget {
  const SleepTimerSheet({super.key});

  String _formatRemaining(Duration d) {
    final mins = d.inMinutes;
    final secs = d.inSeconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final remaining = ref.watch(sleepTimerRemainingProvider).value;
    final endOfTrack = ref.watch(sleepAtEndOfTrackProvider).value ?? false;
    final handler = ref.read(audioHandlerProvider);

    const presets = [15, 30, 45, 60];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bedtime_rounded, color: LumaColors.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.sleepTimerTitle,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (remaining != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: LumaColors.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      _formatRemaining(remaining),
                      style: const TextStyle(
                        color: LumaColors.accent,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            for (final mins in presets)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.sleepTimerMinutes(mins)),
                trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                onTap: () {
                  handler.startSleepTimer(Duration(minutes: mins));
                  Navigator.pop(context);
                },
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.sleepTimerEndOfTrack),
              trailing: endOfTrack
                  ? const Icon(Icons.check_rounded, color: LumaColors.accent)
                  : const Icon(Icons.chevron_right_rounded, size: 20),
              onTap: () {
                handler.setSleepAtEndOfTrack();
                Navigator.pop(context);
              },
            ),
            if (remaining != null || endOfTrack) ...[
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    handler.cancelSleepTimer();
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.timer_off_outlined),
                  label: Text(l10n.sleepTimerCancel),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
