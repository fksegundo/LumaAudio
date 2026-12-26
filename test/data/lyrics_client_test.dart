import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:luma_audio/core/database/app_database.dart';
import 'package:luma_audio/data/models/track.dart';
import 'package:luma_audio/data/repositories/library_repository.dart';
import 'package:luma_audio/data/sources/ytm_innertube_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/data/sources/lyrics_client.dart';

void main() {
  test('parseLrc parses mm:ss.xx, mm:ss.xxx, and multi-timestamp lines', () {
    const lrc = '''
[00:12.50]First line
[00:20.125]Second line
[00:30.00][01:05.00]Chorus
[ti:Ignored metadata]
''';
    final lines = LyricsClient.parseLrc(lrc);
    expect(lines, hasLength(4));
    expect(lines[0].text, 'First line');
    expect(lines[0].timestamp, const Duration(seconds: 12, milliseconds: 500));
    expect(lines[1].timestamp, const Duration(seconds: 20, milliseconds: 125));
    expect(lines[2].text, 'Chorus');
    expect(lines[2].timestamp, const Duration(seconds: 30));
    expect(lines[3].text, 'Chorus');
    expect(lines[3].timestamp, const Duration(minutes: 1, seconds: 5));
  });

  test('activeLineIndexAt tracks current karaoke line accurately', () {
    final data = LyricsData(
      syncedLines: LyricsClient.parseLrc('''
[00:05.00]Line A
[00:10.00]Line B
[00:20.00]Line C
'''),
    );
    expect(data.activeLineIndexAt(const Duration(seconds: 2)), 0);
    expect(data.activeLineIndexAt(const Duration(seconds: 5)), 0);
    expect(data.activeLineIndexAt(const Duration(seconds: 12)), 1);
    expect(data.activeLineIndexAt(const Duration(seconds: 25)), 2);
  });

  test('search keeps different uploads and removes only duplicate IDs', () {
    const studio = TrackModel(id: 'studio', title: 'Example', artist: 'Artist');
    const live = TrackModel(
      id: 'live',
      title: 'Example (Live)',
      artist: 'Artist',
    );
    final recordings = YtmInnerTubeClient.mergeRecordings(
      [studio],
      [studio, live],
      limit: 20,
    );
    expect(recordings.map((track) => track.id), ['studio', 'live']);
  });

  test('alternate recording prefers its own video captions', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = LibraryRepository(db);
    const track = TrackModel(
      id: 'live-fixture',
      title: 'Example (Live)',
      artist: 'Artist',
      durationMs: 200000,
    );
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (_, handler) {
          fail('LRCLIB must not be used when matching captions exist');
        },
      ),
    );
    final client = LyricsClient(
      repository: repo,
      dio: dio,
      videoCaptions: (id) async {
        expect(id, track.id);
        return const LyricsData(
          syncedLines: [
            LyricLine(timestamp: Duration(seconds: 5), text: 'Example line'),
          ],
          fromVideoCaptions: true,
        );
      },
    );
    final lyrics = await client.fetchLyrics(track);
    expect(lyrics?.fromVideoCaptions, isTrue);
    expect(lyrics?.timingUncertain, isFalse);
    expect((await client.fetchLyrics(track))?.fromVideoCaptions, isTrue);
  });

  test(
    'catalog fallback warns when the recording or duration differs',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'duration': 180,
                  'syncedLyrics': '[00:05.00]Example line',
                },
              ),
            );
          },
        ),
      );
      final client = LyricsClient(
        repository: LibraryRepository(db),
        dio: dio,
        videoCaptions: (_) async => null,
      );
      final lyrics = await client.fetchLyrics(
        const TrackModel(
          id: 'replacement',
          title: 'Example (Live)',
          artist: 'Artist',
          durationMs: 240000,
        ),
      );
      expect(lyrics?.timingUncertain, isTrue);
      expect(lyrics?.fromVideoCaptions, isFalse);
    },
  );
}
