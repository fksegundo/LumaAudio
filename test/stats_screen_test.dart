import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/providers/app_providers.dart';
import 'package:luma_audio/data/models/listening_stats.dart';
import 'package:luma_audio/features/stats/stats_screen.dart';
import 'package:luma_audio/l10n/generated/app_localizations.dart';

void main() {
  testWidgets('annual view uses the selected year even without plays', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime.now();
    const empty = MonthlyListeningStats(
      month: null,
      totalPlays: 0,
      totalListenedMs: 0,
      uniqueTracks: 0,
      uniqueArtists: 0,
      topTracks: [],
      topArtists: [],
      playsByDay: {},
      timeOfDayBreakdown: [],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          monthlyStatsProvider(DateTime(now.year, now.month))
              .overrideWith((_) => Stream.value(empty)),
          annualStatsProvider(now.year)
              .overrideWith((_) => Stream.value(empty)),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: StatsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wrapped'));
    await tester.pumpAndSettle();
    expect(find.text('No plays in ${now.year}'), findsOneWidget);
  });
}
