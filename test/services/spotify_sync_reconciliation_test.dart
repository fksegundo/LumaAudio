import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/database/app_database.dart';
import 'package:luma_audio/data/models/spotify_track.dart';
import 'package:luma_audio/data/models/track.dart';
import 'package:luma_audio/data/repositories/library_repository.dart';
import 'package:luma_audio/data/sources/spotify_playlist_source.dart';
import 'package:luma_audio/data/sources/ytm_innertube_client.dart';
import 'package:luma_audio/services/import/spotify_import_service.dart';

class _DynamicSpotifySource implements PlaylistImportSource {
  SpotifyPlaylistPayload nextPayload;
  _DynamicSpotifySource(this.nextPayload);

  @override
  Future<SpotifyPlaylistPayload> fetchPublicPlaylist(String urlOrId) async =>
      nextPayload;

  @override
  SpotifyPlaylistPayload parseCsvExport(String csvContent, String playlistName) =>
      nextPayload;
}

class _StubMusicSearch implements MusicSearchClient {
  @override
  Future<List<TrackModel>> searchSongs(String query, {int limit = 15}) async {
    final id = 'yt_${query.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}';
    return [
      TrackModel(
        id: id,
        title: query.split(' ').first,
        artist: 'Band',
        durationMs: 200000,
      ),
    ];
  }
}

void main() {
  test('sync mode reconciles removals and track reordering; copy mode creates independent playlist',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = LibraryRepository(db);

    const trackA = SpotifyTrackItem(title: 'Alpha', artist: 'Band', durationMs: 200000);
    const trackB = SpotifyTrackItem(title: 'Beta', artist: 'Band', durationMs: 200000);
    const trackC = SpotifyTrackItem(title: 'Gamma', artist: 'Band', durationMs: 200000);

    final source = _DynamicSpotifySource(
      const SpotifyPlaylistPayload(
        externalId: 'sp_pl_1',
        name: 'My Rock',
        tracks: [trackA, trackB],
      ),
    );
    final service = SpotifyImportService(
      spotifySource: source,
      musicSearch: _StubMusicSearch(),
      repository: repo,
    );

    final firstDone = await service
        .importFromSpotifyUrl('sp_pl_1', mode: PlaylistImportMode.sync)
        .last;
    expect(firstDone.addedCount, 2);
    final playlistId = firstDone.playlist!.id;

    // Upstream removes Alpha, puts Gamma first, then Beta.
    source.nextPayload = const SpotifyPlaylistPayload(
      externalId: 'sp_pl_1',
      name: 'My Rock',
      tracks: [trackC, trackB],
    );
    final secondDone = await service
        .importFromSpotifyUrl('sp_pl_1', mode: PlaylistImportMode.sync)
        .last;
    expect(secondDone.addedCount, 1);
    expect(secondDone.reusedCount, 1);
    expect(secondDone.removedCount, 1);

    final tracksAfterSync = await repo.getPlaylistTracks(playlistId);
    expect(tracksAfterSync.map((t) => t.title).toList(), ['Gamma', 'Beta']);

    // Copy mode creates a separate independent playlist without touching the synced one.
    final copyDone = await service
        .importFromSpotifyUrl('sp_pl_1', mode: PlaylistImportMode.copy)
        .last;
    expect(copyDone.playlist!.id, isNot(playlistId));
    expect((await repo.getPlaylistsSnapshot()).length, 2);

    await db.close();
  });

  test('detects YouTube and YouTube Music playlist URLs and raw IDs', () {
    expect(
      SpotifyImportService.extractYoutubePlaylistId(
        'https://www.youtube.com/playlist?list=PLrAXtmErZgOeiKm4sgNOknGvNjby9efdf',
      ),
      'PLrAXtmErZgOeiKm4sgNOknGvNjby9efdf',
    );
    expect(
      SpotifyImportService.extractYoutubePlaylistId(
        'https://music.youtube.com/playlist?list=OLAK5uy_k1234567890abcdef',
      ),
      'OLAK5uy_k1234567890abcdef',
    );
    expect(
      SpotifyImportService.isYoutubePlaylistInput(
        'PLrAXtmErZgOeiKm4sgNOknGvNjby9efdf',
      ),
      isTrue,
    );
    expect(
      SpotifyImportService.isYoutubePlaylistInput(
        'https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M',
      ),
      isFalse,
    );
  });
}
