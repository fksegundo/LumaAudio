import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/database/app_database.dart';
import 'package:luma_audio/data/models/album_artist.dart';
import 'package:luma_audio/data/models/track.dart';
import 'package:luma_audio/data/repositories/library_repository.dart';
import 'package:luma_audio/services/backup/library_backup_service.dart';

void main() {
  test('invalid backup rolls back tracks already inserted', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = LibraryRepository(db);
    await expectLater(LibraryBackupService(repo).importLibraryJson({
      'schemaVersion': 1,
      'tracks': [
        {'id': 'first', 'title': 'One', 'artist': 'Example'},
        {'id': 'invalid', 'title': 123},
      ],
    }), throwsA(isA<TypeError>()));
    expect(await repo.getTrack('first'), isNull);
  });

  test('exports and imports full library JSON idempotently', () async {
    final sourceDb = AppDatabase(NativeDatabase.memory());
    final sourceRepo = LibraryRepository(sourceDb);
    final sourceBackup = LibraryBackupService(sourceRepo);

    const track = TrackModel(
      id: 'yt_song_1',
      title: 'Animals',
      artist: 'Architects',
      album: 'For Those That Wish to Exist',
      durationMs: 244000,
    );
    await sourceRepo.toggleLike(track);
    final playlist = await sourceRepo.createLocalPlaylist(name: 'Metalcore');
    await sourceRepo.addTrackToPlaylist(playlist.id, track, position: 0);
    await sourceRepo.toggleFavoriteArtist(
      const ArtistModel(id: 'art_1', name: 'Architects'),
    );
    await sourceRepo.toggleFavoriteAlbum(
      const AlbumModel(
        id: 'alb_1',
        title: 'For Those That Wish to Exist',
        artist: 'Architects',
      ),
    );
    await sourceRepo.recordPlay(track, listenedMs: 220000);

    final exported = await sourceBackup.exportLibraryJsonString();
    await sourceDb.close();

    // Restore into a brand-new empty DB.
    final targetDb = AppDatabase(NativeDatabase.memory());
    final targetRepo = LibraryRepository(targetDb);
    final targetBackup = LibraryBackupService(targetRepo);

    final firstImport = await targetBackup.importLibraryJsonString(exported);
    expect(firstImport.tracksImported, 1);
    expect(firstImport.playlistsImported, 1);
    expect(firstImport.favoriteArtistsImported, 1);
    expect(firstImport.favoriteAlbumsImported, 1);
    expect(firstImport.historyEntriesImported, 1);

    final restoredTrack = await targetRepo.getTrack('yt_song_1');
    expect(restoredTrack, isNotNull);
    expect(restoredTrack!.isLiked, isTrue);

    final restoredPlaylists = await targetRepo.getPlaylistsSnapshot();
    expect(restoredPlaylists, hasLength(1));
    expect(restoredPlaylists.first.name, 'Metalcore');
    expect(restoredPlaylists.first.trackCount, 1);

    // Re-importing the exact same backup must not duplicate playlists or history.
    final secondImport = await targetBackup.importLibraryJsonString(exported);
    expect(secondImport.playlistsImported, 0);
    expect(secondImport.historyEntriesImported, 0);

    await targetDb.close();
  });
}
