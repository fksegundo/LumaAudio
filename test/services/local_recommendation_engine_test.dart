import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/database/app_database.dart';
import 'package:luma_audio/data/models/track.dart';
import 'package:luma_audio/data/repositories/library_repository.dart';
import 'package:luma_audio/data/sources/ytm_innertube_client.dart';
import 'package:luma_audio/services/recommendation/local_recommendation_engine.dart';

class _StubRelatedSearch implements MusicSearchClient {
  @override
  Future<List<TrackModel>> searchSongs(String query, {int limit = 15}) async {
    final lower = query.toLowerCase();
    final isBmth = lower.contains('bring me');
    final artist = isBmth ? 'Bring Me The Horizon' : 'Architects';
    final first = isBmth
        ? const TrackModel(
            id: 'rel_2',
            title: 'Throne',
            artist: 'Bring Me The Horizon',
            durationMs: 191000,
          )
        : const TrackModel(
            id: 'rel_1',
            title: 'Doomsday',
            artist: 'Architects',
            durationMs: 248000,
          );
    final tracks = <TrackModel>[
      first,
      const TrackModel(
        id: 'rel_disliked',
        title: 'Skipped Track',
        artist: 'Other Artist',
        durationMs: 200000,
      ),
    ];
    final slug = isBmth ? 'bmth' : 'architects';
    for (var i = tracks.length; i < limit; i++) {
      tracks.add(
        TrackModel(
          id: '${slug}_related_$i',
          title: '${isBmth ? 'BMTH' : 'Architects'} Song $i',
          artist: artist,
          durationMs: 200000,
        ),
      );
    }
    return tracks;
  }
}

void main() {
  test('three mixes stay populated when the available library is small', () {
    const first = TrackModel(id: 'one', title: 'One', artist: 'Artist');
    const second = TrackModel(id: 'two', title: 'Two', artist: 'Artist');
    final mixes = completeHomeMixes([], [first, second]);
    expect(mixes, hasLength(3));
    for (final mix in mixes) {
      expect(mix.tracks.map((track) => track.id).toSet(), {'one', 'two'});
    }
  });

  test('computes affinity profile, filters disliked tracks, and builds local mixes', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = LibraryRepository(db);
    final engine = LocalRecommendationEngine(
      repository: repo,
      musicSearch: _StubRelatedSearch(),
    );

    const archTrack = TrackModel(
      id: 't_arch',
      title: 'Animals',
      artist: 'Architects',
      durationMs: 244000,
    );
    const bmthTrack = TrackModel(
      id: 't_bmth',
      title: 'Can You Feel My Heart',
      artist: 'Bring Me The Horizon',
      durationMs: 227000,
    );

    await repo.toggleLike(archTrack); // +10
    await repo.recordAffinitySignal(
      trackId: archTrack.id,
      artistName: archTrack.artist,
      type: AffinitySignalType.complete80, // +3
    );
    await repo.recordAffinitySignal(
      trackId: bmthTrack.id,
      artistName: bmthTrack.artist,
      type: AffinitySignalType.replay, // +5
    );
    // Strongly disliked track (-10 total) should be filtered from ranking.
    await repo.recordAffinitySignal(
      trackId: 'rel_disliked',
      artistName: 'Other Artist',
      type: AffinitySignalType.earlySkip, // -5
    );
    await repo.recordAffinitySignal(
      trackId: 'rel_disliked',
      artistName: 'Other Artist',
      type: AffinitySignalType.earlySkip, // -5
    );

    final profile = await engine.computeTasteProfile();
    expect(profile.topArtists.first, 'Architects');

    final radio = await engine.getRelatedTracksForRadio(archTrack);
    expect(radio.map((t) => t.id), isNot(contains('t_arch')));
    expect(radio.map((t) => t.id), isNot(contains('rel_disliked')));
    expect(radio.first.artist, 'Architects');

    final home = await engine.buildHomeRecommendations();
    expect(home.mixes, hasLength(3));
    for (final mix in home.mixes) {
      expect(mix.tracks.length, greaterThanOrEqualTo(30));
    }
    expect(home.discoverTracks, isNotEmpty);

    await db.close();
  });

  test('watchAnnualStats aggregates plays for the requested year', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = LibraryRepository(db);
    const track = TrackModel(
      id: 'y_1',
      title: 'Annual Song',
      artist: 'Architects',
      durationMs: 200000,
    );
    await repo.recordPlay(track, listenedMs: 180000);

    final stats = await repo.watchAnnualStats(DateTime.now().year).first;
    expect(stats.totalPlays, 1);
    expect(stats.totalListenedMs, 180000);
    expect(stats.topArtists.first.artist, 'Architects');

    await db.close();
  });
}
