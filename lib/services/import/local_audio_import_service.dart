import 'dart:io';

import 'package:path/path.dart' as p;

import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';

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

/// Imports local audio files (.mp3, .flac, .m4a, .opus, .ogg, .wav) into the
/// LumaAudio SQLite library so they play natively offline alongside streamed tracks.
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

  LocalAudioImportService(this._repository);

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

  Future<LocalAudioImportResult> importFilePaths(List<String> paths) async {
    var imported = 0;
    var skipped = 0;
    final tracks = <TrackModel>[];

    for (final rawPath in paths) {
      if (!isSupportedAudioFile(rawPath)) {
        skipped++;
        continue;
      }
      final file = File(rawPath);
      if (!await file.exists()) {
        skipped++;
        continue;
      }

      final meta = parseFilenameMetadata(rawPath);
      final track = TrackModel(
        id: stableIdForPath(rawPath),
        title: meta.title,
        artist: meta.artist,
        album: p.basename(p.dirname(rawPath)),
        localFilePath: p.normalize(rawPath),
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

  Future<LocalAudioImportResult> scanDirectory(Directory directory) async {
    if (!await directory.exists()) {
      return const LocalAudioImportResult(
        importedCount: 0,
        skippedCount: 0,
        tracks: [],
      );
    }

    final filePaths = <String>[];
    await for (final entity in directory.list(recursive: true, followLinks: false)) {
      if (entity is File && isSupportedAudioFile(entity.path)) {
        filePaths.add(entity.path);
      }
    }
    return importFilePaths(filePaths);
  }
}
