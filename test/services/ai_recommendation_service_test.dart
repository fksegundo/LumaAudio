import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/database/app_database.dart';
import 'package:luma_audio/data/models/track.dart';
import 'package:luma_audio/data/repositories/library_repository.dart';
import 'package:luma_audio/data/sources/openrouter_client.dart';
import 'package:luma_audio/data/sources/ytm_innertube_client.dart';
import 'package:luma_audio/services/ai/ai_recommendation_service.dart';

class _FakeOpenRouter extends OpenRouterClient {
  int calls = 0;
  Map<String, dynamic> nextResponse;

  _FakeOpenRouter(this.nextResponse);

  @override
  String? get lastUsedModel => 'google/gemma-4-26b-a4b-it:free';

  @override
  Future<Map<String, dynamic>> completeJson({
    required String systemPrompt,
    required String userPrompt,
    double temperature = 0.7,
  }) async {
    calls++;
    return nextResponse;
  }
}

class _FakeSearch implements MusicSearchClient {
  @override
  Future<List<TrackModel>> searchSongs(String query, {int limit = 15}) async {
    final slug = query.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    final baseTitle = query.split(' ').take(2).join(' ');
    return List.generate(
      limit,
      (index) => TrackModel(
        id: 'yt_${slug}_$index',
        title: index == 0 ? baseTitle : '$baseTitle ${index + 1}',
        artist: 'Artist',
        durationMs: 200000,
      ),
    );
  }
}

void main() {
  late AppDatabase db;
  late LibraryRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = LibraryRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('AI features do not call OpenRouter when opt-in consent is disabled',
      () async {
    final ai = _FakeOpenRouter({'headline': 'Should not be called'});
    final service = AiRecommendationService(
      openRouter: ai,
      musicSearch: _FakeSearch(),
      repository: repo,
    );

    final feed = await service.getPersonalizedHome();
    expect(feed.mixes, isEmpty);
    expect(feed.discoverTracks, isEmpty);
    expect(feed.modelUsed, 'disabled');
    expect(ai.calls, 0);

    final playlist = await repo.createLocalPlaylist(name: 'Private Mix');
    final suggestions = await service.getPlaylistSuggestions(playlist.id);
    expect(suggestions, isEmpty);
    expect(ai.calls, 0);

    await expectLater(
      service.createCustomAiPlaylist(prompt: 'Workout'),
      throwsA(isA<StateError>()),
    );
    expect(ai.calls, 0);
  });

  test('getPersonalizedHome generates and caches mixes and discover tracks',
      () async {
    await repo.setAiRecommendationsEnabled(true);
    final ai = _FakeOpenRouter({
      'headline': 'Baseado no seu som',
      'mixes': [
        {
          'title': 'Noite Synth',
          'subtitle': 'Vibração retrô neon',
          'mood': 'chill',
          'songs': [
            {'title': 'Blinding Lights', 'artist': 'The Weeknd'},
            {'title': 'Midnight City', 'artist': 'M83'},
          ],
        },
      ],
      'discover': [
        {'title': 'Starboy', 'artist': 'The Weeknd'},
      ],
    });
    final service = AiRecommendationService(
      openRouter: ai,
      musicSearch: _FakeSearch(),
      repository: repo,
    );

    final first = await service.getPersonalizedHome();
    expect(first.headline, 'Baseado no seu som');
    expect(first.mixes, hasLength(1));
    expect(first.mixes.first.tracks, hasLength(30));
    expect(first.discoverTracks, hasLength(1));
    expect(ai.calls, 1);

    // Second call uses Drift AiCache without hitting OpenRouter again.
    final cached = await service.getPersonalizedHome();
    expect(cached.headline, 'Baseado no seu som');
    expect(ai.calls, 1);
  });

  test('createCustomAiPlaylist resolves tracks and persists playlist',
      () async {
    await repo.setAiRecommendationsEnabled(true);
    final ai = _FakeOpenRouter({
      'name': 'Foco Total',
      'description': 'Sons suaves para programar',
      'songs': [
        {'title': 'Sunset Lover', 'artist': 'Petit Biscuit'},
        {'title': 'Intro', 'artist': 'The xx'},
      ],
    });
    final service = AiRecommendationService(
      openRouter: ai,
      musicSearch: _FakeSearch(),
      repository: repo,
    );

    final playlist = await service.createCustomAiPlaylist(prompt: 'Foco');
    expect(playlist.name, 'Foco Total');
    expect(playlist.trackCount, 30);
  });

  test('getPlaylistSuggestions excludes tracks already in playlist', () async {
    await repo.setAiRecommendationsEnabled(true);
    final playlist = await repo.createLocalPlaylist(name: 'My Mix');
    await repo.addTrackToPlaylist(
      playlist.id,
      const TrackModel(
        id: 'yt_existing_song_artist',
        title: 'Existing Song',
        artist: 'Artist',
      ),
    );

    final ai = _FakeOpenRouter({
      'songs': [
        {'title': 'Existing Song', 'artist': 'Artist'},
        {'title': 'Fresh Track', 'artist': 'Artist B'},
      ],
    });
    final service = AiRecommendationService(
      openRouter: ai,
      musicSearch: _FakeSearch(),
      repository: repo,
    );

    final suggestions = await service.getPlaylistSuggestions(playlist.id);
    expect(suggestions, hasLength(1));
    expect(suggestions.first.title, 'Fresh Track');
  });
}
