import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/providers/app_providers.dart';
import 'package:luma_audio/data/models/track.dart';
import 'package:luma_audio/data/sources/lyrics_client.dart';
import 'package:luma_audio/features/player/full_player_screen.dart';
import 'package:luma_audio/features/player/lyrics_view.dart';
import 'package:luma_audio/features/shell/desktop_player_bar.dart';
import 'package:luma_audio/l10n/generated/app_localizations.dart';
import 'package:luma_audio/services/audio/luma_audio_handler.dart';

class _Handler implements LumaAudioHandler {
  @override
  double get volume => 1.0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'desktop player keeps transport and close controls in each panel',
    (tester) async {
      const track = TrackModel(
        id: 'fixture',
        title: 'Example (Live)',
        artist: 'Artist',
      );
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(840, 600);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            audioHandlerProvider.overrideWithValue(_Handler()),
            currentTrackProvider.overrideWithValue(track),
            trackByIdProvider(track.id)
                .overrideWith((_) => Stream.value(track)),
            currentQueueProvider.overrideWith((_) => Stream.value([track])),
            currentIndexProvider.overrideWith((_) => Stream.value(0)),
            isPlayingProvider.overrideWith((_) => Stream.value(false)),
            isLoadingAudioProvider.overrideWith((_) => Stream.value(false)),
            alternatePlaybackProvider.overrideWith((_) => Stream.value(false)),
            positionProvider.overrideWith((_) => Stream.value(Duration.zero)),
            durationProvider.overrideWith(
              (_) => Stream.value(const Duration(minutes: 3)),
            ),
            shuffleProvider.overrideWith((_) => Stream.value(false)),
            repeatModeProvider.overrideWith(
              (_) => Stream.value(RepeatModeOption.off),
            ),
            playbackSpeedProvider.overrideWith((_) => Stream.value(1.0)),
            sleepTimerRemainingProvider.overrideWith((_) => Stream.value(null)),
            sleepAtEndOfTrackProvider.overrideWith((_) => Stream.value(false)),
            radioModeProvider.overrideWith((_) => Stream.value(false)),
            equalizerStateProvider.overrideWith((_) => const Stream.empty()),
            downloadTasksProvider.overrideWith((_) => Stream.value({})),
            downloadProgressProvider.overrideWith((_) => Stream.value({})),
            trackLyricsProvider(track).overrideWith(
              (_) async => const LyricsData(
                timingUncertain: true,
                syncedLines: [
                  LyricLine(timestamp: Duration.zero, text: 'Example line'),
                ],
              ),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: FullPlayerScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DesktopPlayerBar), findsOneWidget);
      expect(find.byTooltip('Close'), findsWidgets);
      await tester.tap(find.text('Lyrics'));
      await tester.pumpAndSettle();
      expect(find.byType(LyricsView), findsOneWidget);
      expect(
        find.text('The lyrics may be out of sync with this recording.'),
        findsOneWidget,
      );
      expect(find.byType(DesktopPlayerBar), findsOneWidget);
      expect(find.byTooltip('Close'), findsWidgets);
      await tester.tap(find.text('Queue'));
      await tester.pumpAndSettle();
      expect(find.byType(LyricsView), findsNothing);
      expect(find.byType(ReorderableListView), findsOneWidget);
      expect(find.byType(DesktopPlayerBar), findsOneWidget);
    },
  );
}
