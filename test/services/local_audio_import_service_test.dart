import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/database/app_database.dart';
import 'package:luma_audio/data/models/track.dart';
import 'package:luma_audio/data/repositories/library_repository.dart';
import 'package:luma_audio/services/import/local_audio_import_service.dart';
import 'package:path/path.dart' as p;

void main() {
  test('parseFilenameMetadata extracts artist and title cleanly', () {
    final m1 = LocalAudioImportService.parseFilenameMetadata(
      '/music/01 - Architects - Animals.flac',
    );
    expect(m1.artist, 'Architects');
    expect(m1.title, 'Animals');

    final m2 = LocalAudioImportService.parseFilenameMetadata(
      '/music/Instrumental Demo.mp3',
    );
    expect(m2.artist, 'Local Audio');
    expect(m2.title, 'Instrumental Demo');
  });

  test('scanDirectory imports supported local audio files and ignores non-audio',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('luma_local_audio_');
    final db = AppDatabase(NativeDatabase.memory());
    final repo = LibraryRepository(db);
    final importer = LocalAudioImportService(repo);

    try {
      final flac = File(p.join(tempDir.path, '02 - BMTH - Throne.flac'));
      final mp3 = File(p.join(tempDir.path, 'LoFi Beats.mp3'));
      final txt = File(p.join(tempDir.path, 'readme.txt'));
      await flac.writeAsBytes([1, 2, 3, 4]);
      await mp3.writeAsBytes([5, 6, 7, 8]);
      await txt.writeAsString('ignore me');

      final result = await importer.scanDirectory(tempDir);
      expect(result.importedCount, 2);
      expect(result.tracks.every((t) => t.id.startsWith('local:')), isTrue);
      expect(
        result.tracks.every((t) => t.downloadStatus == DownloadStatus.completed),
        isTrue,
      );

      final downloaded = await repo.watchDownloadedTracks().first;
      expect(downloaded, hasLength(2));
    } finally {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });
}
