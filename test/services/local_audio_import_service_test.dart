import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/database/app_database.dart';
import 'package:luma_audio/data/models/track.dart';
import 'package:luma_audio/data/repositories/library_repository.dart';
import 'package:luma_audio/services/import/audio_tag_reader.dart';
import 'package:luma_audio/services/import/local_audio_import_service.dart';
import 'package:path/path.dart' as p;

Uint8List _buildId3v23Mp3({
  required String title,
  required String artist,
  required String album,
}) {
  Uint8List textFrame(String id, String value) {
    final valueBytes = utf8.encode(value);
    // 1 byte encoding (3 = UTF-8) + text bytes
    final payloadLen = 1 + valueBytes.length;
    final out = BytesBuilder();
    out.add(ascii.encode(id));
    out.add([
      (payloadLen >> 24) & 0xFF,
      (payloadLen >> 16) & 0xFF,
      (payloadLen >> 8) & 0xFF,
      payloadLen & 0xFF,
    ]);
    out.add([0, 0]); // flags
    out.add([3]); // UTF-8
    out.add(valueBytes);
    return out.toBytes();
  }

  final frames = BytesBuilder()
    ..add(textFrame('TIT2', title))
    ..add(textFrame('TPE1', artist))
    ..add(textFrame('TALB', album));
  final frameBytes = frames.toBytes();
  final size = frameBytes.length;

  final file = BytesBuilder();
  file.add(ascii.encode('ID3'));
  file.add([3, 0, 0]); // v2.3.0, flags=0
  // Synchsafe 28-bit size
  file.add([
    (size >> 21) & 0x7F,
    (size >> 14) & 0x7F,
    (size >> 7) & 0x7F,
    size & 0x7F,
  ]);
  file.add(frameBytes);
  file.add([0xFF, 0xFB, 0x90, 0x64]); // dummy MP3 frame sync
  return file.toBytes();
}

Uint8List _buildFlacWithVorbisComments(List<String> comments) {
  Uint8List le32(int v) => Uint8List.fromList([
    v & 0xFF,
    (v >> 8) & 0xFF,
    (v >> 16) & 0xFF,
    (v >> 24) & 0xFF,
  ]);

  final vc = BytesBuilder();
  final vendor = utf8.encode('LumaTest');
  vc.add(le32(vendor.length));
  vc.add(vendor);
  vc.add(le32(comments.length));
  for (final c in comments) {
    final b = utf8.encode(c);
    vc.add(le32(b.length));
    vc.add(b);
  }
  final vcBytes = vc.toBytes();
  final len = vcBytes.length;

  final file = BytesBuilder();
  file.add(ascii.encode('fLaC'));
  file.add([0x80 | 4]); // last metadata block + VORBIS_COMMENT (4)
  file.add([(len >> 16) & 0xFF, (len >> 8) & 0xFF, len & 0xFF]);
  file.add(vcBytes);
  return file.toBytes();
}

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

  test('AudioTagReader reads ID3v2 and FLAC Vorbis comments', () async {
    final tempDir = await Directory.systemTemp.createTemp('luma_tags_');
    try {
      final mp3 = File(p.join(tempDir.path, 'a1.mp3'));
      await mp3.writeAsBytes(
        _buildId3v23Mp3(
          title: 'One',
          artist: 'Daft Punk',
          album: 'Discovery',
        ),
      );
      final mp3Tags = await AudioTagReader.readFromFile(mp3);
      expect(mp3Tags.title, 'One');
      expect(mp3Tags.artist, 'Daft Punk');
      expect(mp3Tags.album, 'Discovery');

      final flac = File(p.join(tempDir.path, 'track.flac'));
      await flac.writeAsBytes(
        _buildFlacWithVorbisComments([
          'TITLE=Digital Love',
          'ARTIST=Daft Punk',
          'ALBUM=Discovery',
        ]),
      );
      final flacTags = await AudioTagReader.readFromFile(flac);
      expect(flacTags.title, 'Digital Love');
      expect(flacTags.artist, 'Daft Punk');
      expect(flacTags.album, 'Discovery');
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });

  test(
    'importFilePaths copies into persistent storage, reads tags, deduplicates, and removes cleanly',
    () async {
      final cacheDir = await Directory.systemTemp.createTemp('luma_cache_');
      final storageDir = await Directory.systemTemp.createTemp('luma_store_');
      final db = AppDatabase(NativeDatabase.memory());
      final repo = LibraryRepository(db);
      final importer = LocalAudioImportService(
        repo,
        storageDirProvider: () async => storageDir,
      );

      try {
        final pickerCopy1 = File(p.join(cacheDir.path, 'a1.mp3'));
        final bytes = _buildId3v23Mp3(
          title: 'One',
          artist: 'Daft Punk',
          album: 'Discovery',
        );
        await pickerCopy1.writeAsBytes(bytes);

        final first = await importer.importFilePaths([pickerCopy1.path]);
        expect(first.importedCount, 1);
        expect(first.skippedCount, 0);
        final track = first.tracks.single;
        expect(track.title, 'One');
        expect(track.artist, 'Daft Punk');
        expect(track.album, 'Discovery');
        expect(p.isWithin(storageDir.path, track.localFilePath!), isTrue);

        // Simulate Android clearing cache/file_picker/
        await pickerCopy1.delete();
        expect(await File(track.localFilePath!).exists(), isTrue);

        // Re-importing the exact same content from another cache path deduplicates
        final pickerCopy2 = File(p.join(cacheDir.path, 'copy_a1.mp3'));
        await pickerCopy2.writeAsBytes(bytes);
        final second = await importer.importFilePaths([pickerCopy2.path]);
        expect(second.importedCount, 0);
        expect(second.skippedCount, 1);
        expect(await repo.watchDownloadedTracks().first, hasLength(1));

        // Removing the local track deletes both the DB entry and copied file
        await importer.removeLocalTrack(track.id);
        expect(await repo.watchDownloadedTracks().first, isEmpty);
        expect(await File(track.localFilePath!).exists(), isFalse);
      } finally {
        await db.close();
        if (await cacheDir.exists()) await cacheDir.delete(recursive: true);
        if (await storageDir.exists()) await storageDir.delete(recursive: true);
      }
    },
  );

  test(
    'scanDirectory imports supported local audio files and ignores non-audio',
    () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'luma_local_audio_',
      );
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
          result.tracks.every(
            (t) => t.downloadStatus == DownloadStatus.completed,
          ),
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
    },
  );
}
