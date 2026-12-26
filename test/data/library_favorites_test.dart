import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/database/app_database.dart';
import 'package:luma_audio/data/models/album_artist.dart';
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

  test('toggles favorite artists and albums', () async {
    const artist = ArtistModel(id: 'UC123', name: 'The Weeknd');
    await repo.toggleFavoriteArtist(artist);
    expect(await repo.watchIsArtistFavorite('UC123').first, isTrue);
    expect(await repo.watchFavoriteArtists().first, hasLength(1));

    await repo.toggleFavoriteArtist(artist);
    expect(await repo.watchIsArtistFavorite('UC123').first, isFalse);

    const album = AlbumModel(
      id: 'MPREb_1',
      title: 'After Hours',
      artist: 'The Weeknd',
      year: '2020',
    );
    await repo.toggleFavoriteAlbum(album);
    expect(await repo.watchIsAlbumFavorite('MPREb_1').first, isTrue);
    expect(await repo.watchFavoriteAlbums().first, hasLength(1));
  });

  test('saves album as playlist and persists onboarding flag', () async {
    const detail = AlbumDetailData(
      album: AlbumModel(
        id: 'MPREb_2',
        title: 'Currents',
        artist: 'Tame Impala',
        year: '2015',
      ),
      tracks: [
        TrackModel(id: 't1', title: 'Let It Happen', artist: 'Tame Impala'),
        TrackModel(id: 't2', title: 'The Less I Know', artist: 'Tame Impala'),
      ],
    );

    final playlist = await repo.saveAlbumAsPlaylist(detail);
    expect(playlist.name, 'Currents');
    expect(playlist.trackCount, 2);

    expect(await repo.getOnboardingCompleted(), isFalse);
    await repo.setOnboardingCompleted(true);
    expect(await repo.getOnboardingCompleted(), isTrue);
  });
}
