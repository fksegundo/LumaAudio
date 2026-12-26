import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/database/app_database.dart';
import 'package:luma_audio/data/models/playlist_cover.dart';
import 'package:luma_audio/data/repositories/library_repository.dart';

void main() {
  playlistNameSanitizeTests();
  test('fromNameSeed is deterministic and picks expressive keyword icons', () {
    final w1 = PlaylistCoverSpec.fromNameSeed('Workout Energy');
    final w2 = PlaylistCoverSpec.fromNameSeed('Workout Energy');
    expect(w1.toStorageUri(), w2.toStorageUri());
    expect(w1.iconId, 'bolt');

    final night = PlaylistCoverSpec.fromNameSeed('Night Drive Synth');
    expect(night.iconId, 'moon');

    final ocean = PlaylistCoverSpec.fromNameSeed('Maré Azul');
    expect(ocean.iconId, 'waves');
  });

  test('parse & toStorageUri round-trip icon, mosaic, and image covers', () {
    const iconSpec = PlaylistCoverSpec(
      mode: PlaylistCoverMode.icon,
      iconId: 'flame',
      colorHex: 'DC2626',
      texture: PlaylistCoverTexture.waves,
    );
    final parsedIcon = PlaylistCoverSpec.parse(
      iconSpec.toStorageUri(),
      playlistName: 'Rock',
    );
    expect(parsedIcon.mode, PlaylistCoverMode.icon);
    expect(parsedIcon.iconId, 'flame');
    expect(parsedIcon.colorHex, 'DC2626');
    expect(parsedIcon.texture, PlaylistCoverTexture.waves);

    final parsedMosaic = PlaylistCoverSpec.parse(
      PlaylistCoverSpec.mosaicUri,
      playlistName: 'Any',
      hasTrackArtwork: true,
    );
    expect(parsedMosaic.mode, PlaylistCoverMode.mosaic);

    final parsedDefaultWithTracks = PlaylistCoverSpec.parse(
      null,
      playlistName: 'Any',
      hasTrackArtwork: true,
    );
    expect(parsedDefaultWithTracks.mode, PlaylistCoverMode.mosaic);
  });

  test('createLocalPlaylist auto-generates seeded cover and updatePlaylistCover persists changes',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = LibraryRepository(db);

    final pl = await repo.createLocalPlaylist(name: 'Workout Energy');
    expect(pl.coverUrl, isNotNull);
    expect(pl.coverUrl!, startsWith(PlaylistCoverSpec.iconSchemePrefix));
    expect(pl.coverUrl!, contains('icon=bolt'));

    await repo.updatePlaylistCover(pl.id, PlaylistCoverSpec.mosaicUri);
    final updated = await repo.getPlaylistById(pl.id);
    expect(updated!.coverUrl, PlaylistCoverSpec.mosaicUri);

    await db.close();
  });
}

void playlistNameSanitizeTests() {
  test('sanitizePlaylistName keeps emoji, drops lone surrogates and limits length', () {
    expect(sanitizePlaylistName('  Rock 🎸🔥  '), 'Rock 🎸🔥');
    expect(sanitizePlaylistName('a\u0000b\uD83Dc'), 'abc');
    expect(sanitizePlaylistName('🎸' * 100).runes.length, 60);
    expect(sanitizePlaylistName('   '), 'Playlist');
  });
}
