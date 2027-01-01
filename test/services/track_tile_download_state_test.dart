import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/providers/app_providers.dart';
import 'package:luma_audio/data/models/download_task.dart';
import 'package:luma_audio/data/models/track.dart';
import 'package:luma_audio/features/shared/track_tile.dart';
import 'package:luma_audio/l10n/generated/app_localizations.dart';

void main() {
  testWidgets(
    'TrackTile shows retry icon instead of endless spinner on failed download',
    (tester) async {
      const track = TrackModel(
        id: 'vid123',
        title: 'Test Track',
        artist: 'Test Artist',
        downloadStatus: DownloadStatus.failed,
      );

      final failedTask = DownloadTask(
        trackId: track.id,
        title: track.title,
        progress: 0.0,
        status: DownloadStatus.failed,
        errorMessage: 'Network error',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentTrackProvider.overrideWithValue(null),
            downloadTasksProvider.overrideWith(
              (ref) => Stream.value({track.id: failedTask}),
            ),
            downloadProgressProvider.overrideWith(
              (ref) => Stream.value(const <String, double>{}),
            ),
            trackByIdProvider(track.id).overrideWith(
              (ref) => Stream.value(track),
            ),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: TrackTile(
                track: track,
                onTap: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    },
  );
}
