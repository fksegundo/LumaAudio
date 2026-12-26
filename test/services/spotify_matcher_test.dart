import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/database/app_database.dart';
import 'package:luma_audio/data/models/spotify_track.dart';
import 'package:luma_audio/data/models/track.dart';
import 'package:luma_audio/data/repositories/library_repository.dart';
import 'package:luma_audio/data/sources/spotify_playlist_source.dart';
import 'package:luma_audio/data/sources/ytm_innertube_client.dart';
import 'package:luma_audio/services/import/spotify_import_service.dart';

class _FakeSpotifySource implements PlaylistImportSource {
  SpotifyPlaylistPayload payload;
  _FakeSpotifySource(this.payload);

  @override
  Future<SpotifyPlaylistPayload> fetchPublicPlaylist(String urlOrId) async =>
      payload;

  @override
  SpotifyPlaylistPayload parseCsvExport(String csvContent, String name) =>
      payload;
}

class _FakeMusicSearch implements MusicSearchClient {
  int searchCalls = 0;
  final Map<String, List<TrackModel>> responses;

  _FakeMusicSearch(this.responses);

  @override
  Future<List<TrackModel>> searchSongs(String query, {int limit = 15}) async {
    searchCalls++;
    for (final entry in responses.entries) {
      if (query.toLowerCase().contains(entry.key.toLowerCase())) {
        return entry.value;
      }
    }
    return const [];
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

  test('selects studio version over live, cover, and long music video', () async {
    final search = _FakeMusicSearch({
      'Blinding Lights': const [
        TrackModel(
          id: 'vid_live',
          title: 'Blinding Lights (Live)',
          artist: 'The Weeknd',
          durationMs: 240000,
        ),
        TrackModel(
          id: 'vid_cover',
          title: 'Blinding Lights (Cover)',
          artist: 'Random Singer',
          durationMs: 200000,
        ),
        TrackModel(
          id: 'vid_long_mv',
          title: 'Blinding Lights (Official Video)',
          artist: 'The Weeknd',
          durationMs: 265000,
        ),
        TrackModel(
          id: 'vid_official',
          title: 'Blinding Lights',
          artist: 'The Weeknd - Topic',
          durationMs: 200500,
        ),
      ],
    });

    final service = SpotifyImportService(
      spotifySource: _FakeSpotifySource(
        const SpotifyPlaylistPayload(
          externalId: 'spotify:playlist:test1',
          name: 'Hits',
          tracks: [],
        ),
      ),
      musicSearch: search,
      repository: repo,
    );

    final match = await service.matchTrack(
      const SpotifyTrackItem(
        title: 'Blinding Lights',
        artist: 'The Weeknd',
        durationMs: 200000,
        spotifyUri: 'spotify:track:1',
      ),
    );

    expect(match, isNotNull);
    expect(match!.track.id, 'vid_official');
    expect(match.score, greaterThan(0.95));
  });

  test('re-syncing same Spotify playlist is idempotent and does not duplicate',
      () async {
    final source = _FakeSpotifySource(
      const SpotifyPlaylistPayload(
        externalId: 'spotify:playlist:sync123',
        name: 'Road Trip',
        tracks: [
          SpotifyTrackItem(
            title: 'Song One',
            artist: 'Artist A',
            durationMs: 180000,
            spotifyUri: 'spotify:track:one',
          ),
        ],
      ),
    );
    final search = _FakeMusicSearch({
      'Song One': const [
        TrackModel(
          id: 'yt_1',
          title: 'Song One',
          artist: 'Artist A',
          durationMs: 180000,
        ),
      ],
      'Song Two': const [
        TrackModel(
          id: 'yt_2',
          title: 'Song Two',
          artist: 'Artist B',
          durationMs: 210000,
        ),
      ],
    });

    final service = SpotifyImportService(
      spotifySource: source,
      musicSearch: search,
      repository: repo,
    );

    // First import
    final firstDone = await service
        .importFromSpotifyUrl('spotify:playlist:sync123')
        .last;
    expect(firstDone.addedCount, 1);
    expect(firstDone.reusedCount, 0);
    expect(search.searchCalls, 1);

    // Second import with one existing + one new track
    source.payload = const SpotifyPlaylistPayload(
      externalId: 'spotify:playlist:sync123',
      name: 'Road Trip Updated',
      tracks: [
        SpotifyTrackItem(
          title: 'Song One',
          artist: 'Artist A',
          durationMs: 180000,
          spotifyUri: 'spotify:track:one',
        ),
        SpotifyTrackItem(
          title: 'Song Two',
          artist: 'Artist B',
          durationMs: 210000,
          spotifyUri: 'spotify:track:two',
        ),
      ],
    );

    final secondDone = await service
        .importFromSpotifyUrl('spotify:playlist:sync123')
        .last;
    expect(secondDone.addedCount, 1);
    expect(secondDone.reusedCount, 1);
    expect(secondDone.playlist!.id, firstDone.playlist!.id);
    expect(secondDone.playlist!.name, 'Road Trip Updated');
    // Only searched for Song Two, reused Song One without extra search call.
    expect(search.searchCalls, 2);

    final allPlaylists = await repo.watchPlaylists().first;
    expect(allPlaylists, hasLength(1));
    final tracks = await repo.getPlaylistTracks(firstDone.playlist!.id);
    expect(tracks.map((t) => t.id), ['yt_1', 'yt_2']);
  });
}
