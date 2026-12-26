import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/database/app_database.dart';
import 'package:luma_audio/data/models/listening_stats.dart';
import 'package:luma_audio/data/models/track.dart';
import 'package:luma_audio/data/repositories/library_repository.dart';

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

  test('formatListeningDuration formats minutes and hours nicely', () {
    expect(formatListeningDuration(0), '0 min');
    expect(formatListeningDuration(30000), '< 1 min');
    expect(formatListeningDuration(24 * 60 * 1000), '24 min');
    expect(formatListeningDuration(60 * 60 * 1000), '1h');
    expect(formatListeningDuration(102 * 60 * 1000), '1h 42min');
  });

  test('watchMonthlyStats filters by month, aggregates artists/tracks, and uses listenedMs fallback',
      () async {
    const t1 = TrackModel(
      id: 'trk_1',
      title: 'Doomed',
      artist: 'Bring Me The Horizon',
      durationMs: 240000,
    );
    const t2 = TrackModel(
      id: 'trk_2',
      title: 'Once',
      artist: 'Liam Gallagher',
      durationMs: 210000,
    );
    const t3 = TrackModel(
      id: 'trk_3',
      title: 'Sleepwalking',
      artist: 'Bring Me The Horizon',
      durationMs: 230000,
    );

    await repo.upsertTrack(t1);
    await repo.upsertTrack(t2);
    await repo.upsertTrack(t3);

    // December plays: t1 x2 (one with listenedMs=120000, one fallback to 240000), t3 x1 (fallback 230000)
    await db.into(db.playHistory).insert(
          PlayHistoryCompanion.insert(
            trackId: t1.id,
            playedAt: Value(DateTime(2026, 12, 10, 21, 0)),
            listenedMs: const Value(120000),
          ),
        );
    await db.into(db.playHistory).insert(
          PlayHistoryCompanion.insert(
            trackId: t1.id,
            playedAt: Value(DateTime(2026, 12, 12, 9, 30)),
            listenedMs: const Value(0),
          ),
        );
    await db.into(db.playHistory).insert(
          PlayHistoryCompanion.insert(
            trackId: t3.id,
            playedAt: Value(DateTime(2026, 12, 12, 22, 15)),
            listenedMs: const Value(0),
          ),
        );
    // November play: t2 x1
    await db.into(db.playHistory).insert(
          PlayHistoryCompanion.insert(
            trackId: t2.id,
            playedAt: Value(DateTime(2026, 11, 20, 15, 0)),
            listenedMs: const Value(180000),
          ),
        );

    final decStats = await repo.watchMonthlyStats(DateTime(2026, 12)).first;
    expect(decStats.totalPlays, 3);
    expect(decStats.totalListenedMs, 120000 + 240000 + 230000);
    expect(decStats.uniqueTracks, 2);
    expect(decStats.uniqueArtists, 1);
    expect(decStats.topArtists.first.artist, 'Bring Me The Horizon');
    expect(decStats.topArtists.first.playCount, 3);
    expect(decStats.topTracks.first.track.id, 'trk_1');
    expect(decStats.topTracks.first.playCount, 2);
    expect(
      decStats.timeOfDayBreakdown.firstWhere((e) => e.label == 'Noite').playCount,
      2,
    );
    expect(
      decStats.timeOfDayBreakdown.firstWhere((e) => e.label == 'Manhã').playCount,
      1,
    );

    final novStats = await repo.watchMonthlyStats(DateTime(2026, 11)).first;
    expect(novStats.totalPlays, 1);
    expect(novStats.topTracks.first.track.id, 'trk_2');

    final allStats = await repo.watchMonthlyStats(null).first;
    expect(allStats.totalPlays, 4);
    expect(allStats.uniqueArtists, 2);
  });
}
