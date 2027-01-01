import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import 'audio_tag_reader.dart';

typedef LocalAudioDirectoryProvider = Future<Directory> Function();

class LocalAudioImportResult {
  final int importedCount;
  final int skippedCount;
  final List<TrackModel> tracks;

  const LocalAudioImportResult({
    required this.importedCount,
    required this.skippedCount,
    required this.tracks,
  });
}

/// Imports local audio files (.mp3, .flac, .m4a, .opus, .ogg, .wav, .aac) into
/// the LumaAudio SQLite library so they play natively offline alongside
/// streamed tracks.
class LocalAudioImportService {
  static const Set<String> supportedExtensions = {
    'mp3',
    'flac',
    'm4a',
    'opus',
    'ogg',
    'wav',
    'aac',
  };

  final LibraryRepository _repository;
  final LocalAudioDirectoryProvider _storageDirProvider;

  LocalAudioImportService(
    this._repository, {
    LocalAudioDirectoryProvider? storageDirProvider,
  }) : _storageDirProvider = storageDirProvider ?? _defaultLocalAudioDir;

  static Future<Directory> _defaultLocalAudioDir() async {
    final appDoc = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(appDoc.path, 'local_audio'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static bool isSupportedAudioFile(String filePath) {
    final ext = p.extension(filePath).toLowerCase().replaceFirst('.', '');
    return supportedExtensions.contains(ext);
  }

  /// Generates a stable, deterministic `local:` track ID from a file path.
  static String stableIdForPath(String filePath) {
    final normalized = p.normalize(filePath);
    var hash = 0x811c9dc5;
    for (final unit in normalized.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return 'local:${hash.toRadixString(16).padLeft(8, '0')}';
  }

  /// Generates a deterministic content-based `local:` track ID so re-importing
  /// the same file (even from a different temporary picker path) deduplicates.
  static Future<String> contentIdForFile(File file) async {
    var h1 = 0x811c9dc5;
    var h2 = 0x9e3779b9;
    var totalBytes = 0;

    await for (final chunk in file.openRead()) {
      totalBytes += chunk.length;
      for (final byte in chunk) {
        h1 ^= byte;
        h1 = (h1 * 0x01000193) & 0xFFFFFFFF;
        h2 = ((h2 << 5) + h2 + byte) & 0xFFFFFFFF;
      }
    }

    final p1 = h1.toRadixString(16).padLeft(8, '0');
    final p2 = h2.toRadixString(16).padLeft(8, '0');
    final lenHex = totalBytes.toRadixString(16);
    return 'local:$p1$p2$lenHex';
  }

  /// Extracts a clean `(artist, title)` pair from common filenames such as
  /// `01 - Architects - Animals.flac` or `Artist - Track Name.mp3`.
  static ({String artist, String title}) parseFilenameMetadata(
    String filePath,
  ) {
    final base = p.basenameWithoutExtension(filePath).trim();
    // Strip leading track numbers like "01 - " or "01. ".
    final cleaned = base.replaceFirst(RegExp(r'^\d{1,3}\s*[-._]\s*'), '').trim();
    final parts = cleaned.split(RegExp(r'\s+[-–—]\s+'));
    if (parts.length >= 2) {
      final artist = parts.first.trim();
      final title = parts.sublist(1).join(' - ').trim();
      if (artist.isNotEmpty && title.isNotEmpty) {
        return (artist: artist, title: title);
      }
    }
    return (
      artist: 'Local Audio',
      title: cleaned.isNotEmpty ? cleaned : base,
    );
  }

  /// Imports audio files into the library.
  ///
  /// When [copyToAppStorage] is `true` (default, required on Android where
  /// `file_picker` returns temporary cache paths), each file is copied into
  /// the app's persistent `local_audio/` directory before storing its path.
  Future<LocalAudioImportResult> importFilePaths(
    List<String> paths, {
    bool copyToAppStorage = true,
  }) async {
    var imported = 0;
    var skipped = 0;
    final tracks = <TrackModel>[];
    Directory? storageDir;

    for (final rawPath in paths) {
      if (!isSupportedAudioFile(rawPath)) {
        skipped++;
        continue;
      }
      final sourceFile = File(rawPath);
      if (!await sourceFile.exists()) {
        skipped++;
        continue;
      }

      final trackId = await contentIdForFile(sourceFile);
      final existing = await _repository.getTrack(trackId);
      final existingPath = existing?.localFilePath;
      if (existing != null &&
          existingPath != null &&
          existingPath.isNotEmpty &&
          await File(existingPath).exists()) {
        // Already imported and its file is intact — avoid duplicates.
        skipped++;
        continue;
      }

      var finalPath = p.normalize(rawPath);
      if (copyToAppStorage) {
        storageDir ??= await _storageDirProvider();
        if (!await storageDir.exists()) {
          await storageDir.create(recursive: true);
        }
        final ext = p.extension(rawPath).toLowerCase();
        final fileKey = trackId.replaceFirst('local:', '');
        final destPath = p.join(storageDir.path, '$fileKey$ext');
        if (p.normalize(rawPath) != p.normalize(destPath)) {
          await sourceFile.copy(destPath);
        }
        finalPath = destPath;
      }

      final tags = await AudioTagReader.readFromFile(File(finalPath));
      final filenameMeta = parseFilenameMetadata(rawPath);
      final parentDir = p.basename(p.dirname(rawPath));
      final fallbackAlbum = _isTemporaryFolderName(parentDir)
          ? null
          : parentDir;

      final track = TrackModel(
        id: trackId,
        title: (tags.title != null && tags.title!.isNotEmpty)
            ? tags.title!
            : filenameMeta.title,
        artist: (tags.artist != null && tags.artist!.isNotEmpty)
            ? tags.artist!
            : filenameMeta.artist,
        album: (tags.album != null && tags.album!.isNotEmpty)
            ? tags.album
            : fallbackAlbum,
        localFilePath: finalPath,
        downloadStatus: DownloadStatus.completed,
      );

      await _repository.upsertTrack(track);
      await _repository.updateDownloadState(
        track.id,
        status: DownloadStatus.completed,
        localFilePath: track.localFilePath,
      );
      tracks.add(track);
      imported++;
    }

    return LocalAudioImportResult(
      importedCount: imported,
      skippedCount: skipped,
      tracks: tracks,
    );
  }

  /// Permanently removes an imported local audio track from the library and
  /// deletes its copied file if it lives inside the app's `local_audio/` dir.
  Future<void> removeLocalTrack(String trackId) async {
    if (!TrackModel.isLocalId(trackId)) return;
    final persisted = await _repository.getTrack(trackId);
    final localPath = persisted?.localFilePath;

    if (localPath != null && localPath.isNotEmpty) {
      try {
        final storageDir = await _storageDirProvider();
        final normalizedStorage = p.normalize(storageDir.path);
        final normalizedLocal = p.normalize(localPath);
        if (p.isWithin(normalizedStorage, normalizedLocal)) {
          final file = File(normalizedLocal);
          if (await file.exists()) {
            await file.delete();
          }
        }
      } catch (_) {
        // Proceed with removing the database entry even if file cleanup fails.
      }
    }

    await _repository.deleteTrack(trackId);
  }

  Future<LocalAudioImportResult> scanDirectory(
    Directory directory, {
    bool copyToAppStorage = false,
  }) async {
    if (!await directory.exists()) {
      return const LocalAudioImportResult(
        importedCount: 0,
        skippedCount: 0,
        tracks: [],
      );
    }

    final filePaths = <String>[];
    await for (final entity in directory.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is File && isSupportedAudioFile(entity.path)) {
        filePaths.add(entity.path);
      }
    }
    return importFilePaths(filePaths, copyToAppStorage: copyToAppStorage);
  }

  static bool _isTemporaryFolderName(String name) {
    final lower = name.toLowerCase();
    return lower.isEmpty ||
        lower == 'file_picker' ||
        lower == 'cache' ||
        lower == 'tmp' ||
        lower == 'temp' ||
        RegExp(r'^\d{10,}$').hasMatch(lower);
  }
}
