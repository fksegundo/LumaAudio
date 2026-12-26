import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/providers/app_providers.dart';
import 'package:luma_audio/data/models/ai_recommendations.dart';
import 'package:luma_audio/data/models/playlist.dart';
import 'package:luma_audio/data/models/track.dart';
import 'package:luma_audio/features/home/home_screen.dart';
import 'package:luma_audio/l10n/generated/app_localizations.dart';
import 'package:luma_audio/services/recommendation/local_recommendation_engine.dart';

void main() {
  testWidgets(
    'desktop home keeps three mixes, horizontal playlist/artist strips, wraps long artist names, and highlights active playlist',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 950);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final tracks = List.generate(
        30,
        (i) => TrackModel(
          id: 'track-$i',
          title: 'Track $i',
          artist: i == 0
              ? 'Samurai Pizza Cats'
              : i == 1
              ? 'Lynyrd Skynyrd'
              : 'Artist $i',
        ),
      );
      final playlists = List.generate(
        20,
        (i) => PlaylistModel(
          id: 'playlist-$i',
          name: 'Playlist $i',
          createdAt: DateTime(2026),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            playlistsProvider.overrideWith((_) => Stream.value(playlists)),
            activePlaylistIdProvider.overrideWith(
              (_) => Stream.value('playlist-1'),
            ),
            isPlayingProvider.overrideWith((_) => Stream.value(true)),
            playlistMosaicCoversProvider.overrideWith((_) => Stream.value({})),
            recentTracksProvider.overrideWith(
              (_) => Stream.value(tracks.take(2).toList()),
            ),
            downloadedTracksProvider.overrideWith((_) => Stream.value([])),
            favoriteArtistsProvider.overrideWith((_) => Stream.value([])),
            homeCatalogTracksProvider.overrideWith((_) => Stream.value(tracks)),
            aiConfiguredProvider.overrideWithValue(false),
            aiHomeFeedProvider.overrideWith(
              (_) async => AiHomeFeed(
                headline: '',
                mixes: [],
                discoverTracks: [],
                modelUsed: 'disabled',
                generatedAt: _date,
              ),
            ),
            localHomeRecommendationsProvider.overrideWith(
              (_) async => LocalHomeRecommendations(
                mixes: [
                  AiMixModel(
                    title: 'Daily Mix',
                    subtitle: '',
                    mood: 'pop',
                    tracks: tracks,
                  ),
                ],
                discoverTracks: [],
                forgottenGems: [],
                timeSlot: DayTimeSlot.morning,
              ),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Daily Mix'), findsOneWidget);
      expect(find.text('Favorites Mix'), findsOneWidget);
      expect(find.text('Discovery Mix'), findsOneWidget);

      final horizontalLists = tester
          .widgetList<ListView>(find.byType(ListView))
          .where((l) => l.scrollDirection == Axis.horizontal)
          .toList();
      expect(horizontalLists, hasLength(2));
      expect(
        horizontalLists.first.childrenDelegate.estimatedChildCount,
        39, // 20 playlists + 19 separators
      );
      expect(
        horizontalLists.last.childrenDelegate.estimatedChildCount,
        59, // 30 artists + 29 separators
      );

      expect(tester.widget<Text>(find.text('Samurai Pizza Cats')).maxLines, 3);
      expect(tester.widget<Text>(find.text('Lynyrd Skynyrd')).maxLines, 3);
      expect(find.byIcon(Icons.graphic_eq_rounded), findsOneWidget);
    },
  );
}

final _date = DateTime(2026);
