import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/database/app_database.dart';
import 'package:luma_audio/data/models/track.dart';
import 'package:luma_audio/data/repositories/library_repository.dart';
import 'package:luma_audio/data/sources/yt_stream_resolver.dart';
import 'package:luma_audio/services/download/download_manager.dart';
import 'package:luma_audio/services/import/local_audio_import_service.dart';
import 'package:path/path.dart' as p;

class _FakeStreamResolver implements AudioStreamResolver {
  @override
  Future<ResolvedAudioStream> resolve(
    String videoId, {
    bool forceRefresh = false,
  }) async {
    return ResolvedAudioStream(
      url: Uri.parse('https://example.com/$videoId.m4a'),
      mimeType: 'audio/mp4',
      fileExtension: 'm4a',
      bitrate: 128000,
      totalBytes: 100,
      expiresAt: DateTime.now().add(const Duration(hours: 2)),
    );
  }

  @override
  void invalidate(String videoId) {}

  @override
  void markGated(String videoId, ResolvedAudioStream stream) {}

  @override
  void dispose() {}
}

void main() {
  late AppDatabase db;
  late LibraryRepository repo;
  late Directory tempDir;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = LibraryRepository(db);
    tempDir = await Directory.systemTemp.createTemp('luma_audio_dl_test_');
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('removing a download preserves imported files and paths', () async {
    final file = File(p.join(tempDir.path, 'original.flac'));
    await file.writeAsBytes([1, 2, 3]);
    final localStorageDir = Directory(p.join(tempDir.path, 'local_audio'));
    final result = await LocalAudioImportService(
      repo,
      storageDirProvider: () async => localStorageDir,
    ).importFilePaths([file.path]);
    final track = result.tracks.single;
    final manager = DownloadManager(
      repository: repo,
      streamResolver: _FakeStreamResolver(),
      offlineDirProvider: () async => tempDir,
      isOnWifi: () async => true,
    );
    addTearDown(manager.dispose);

    await manager.removeDownload(track.id);

    expect(await file.readAsBytes(), [1, 2, 3]);
    expect(await File(track.localFilePath!).readAsBytes(), [1, 2, 3]);
    expect((await repo.getTrack(track.id))?.localFilePath, track.localFilePath);
  });

  test('downloads atomically via .part -> .m4a and updates DB', () async {
    final manager = DownloadManager(
      repository: repo,
      streamResolver: _FakeStreamResolver(),
      offlineDirProvider: () async => tempDir,
      isOnWifi: () async => true,
      downloader: ({
        required url,
        required savePath,
        required onProgress,
        required cancelToken,
        headers = const {},
        totalBytes = 0,
        preferDirect = false,
      }) async {
        expect(savePath.endsWith('.part'), isTrue);
        onProgress(50, 100);
        await File(savePath).writeAsBytes(List.filled(100, 42));
        onProgress(100, 100);
      },
    );

    const track = TrackModel(
      id: 'abc123',
      title: 'Offline Song',
      artist: 'Test Artist',
      durationMs: 120000,
    );

    await manager.downloadTrack(track);
    await Future<void>.delayed(const Duration(milliseconds: 100));

    final saved = await repo.getTrack('abc123');
    expect(saved, isNotNull);
    expect(saved!.downloadStatus, DownloadStatus.completed);
    expect(saved.localFilePath, p.join(tempDir.path, 'abc123.m4a'));
    expect(await File(saved.localFilePath!).exists(), isTrue);
    expect(await File(p.join(tempDir.path, 'abc123.part')).exists(), isFalse);

    await manager.removeDownload('abc123');
    final afterRemove = await repo.getTrack('abc123');
    expect(afterRemove!.downloadStatus, DownloadStatus.none);
    expect(afterRemove.localFilePath, isNull);
    expect(await File(saved.localFilePath!).exists(), isFalse);

    await manager.dispose();
  });

  test('cleans up .part file and marks failed on error', () async {
    final manager = DownloadManager(
      repository: repo,
      streamResolver: _FakeStreamResolver(),
      offlineDirProvider: () async => tempDir,
      isOnWifi: () async => true,
      downloader: ({
        required url,
        required savePath,
        required onProgress,
        required cancelToken,
        headers = const {},
        totalBytes = 0,
        preferDirect = false,
      }) async {
        await File(savePath).writeAsBytes([1, 2, 3]);
        throw Exception('network dropped');
      },
    );

    const track = TrackModel(
      id: 'fail_track',
      title: 'Broken',
      artist: 'Artist',
    );
    await manager.downloadTrack(track);
    await Future<void>.delayed(const Duration(milliseconds: 100));

    final saved = await repo.getTrack('fail_track');
    expect(saved!.downloadStatus, DownloadStatus.failed);
    expect(
      await File(p.join(tempDir.path, 'fail_track.part')).exists(),
      isFalse,
    );

    await manager.dispose();
  });

  test('gates downloads when wifiOnlyDownloads is enabled and on cellular',
      () async {
    var onWifi = false;
    await repo.setWifiOnlyDownloads(true);

    final manager = DownloadManager(
      repository: repo,
      streamResolver: _FakeStreamResolver(),
      offlineDirProvider: () async => tempDir,
      isOnWifi: () async => onWifi,
      downloader: ({
        required url,
        required savePath,
        required onProgress,
        required cancelToken,
        headers = const {},
        totalBytes = 0,
        preferDirect = false,
      }) async {
        await File(savePath).writeAsBytes(List.filled(100, 7));
      },
    );

    const track = TrackModel(
      id: 'wifi_track',
      title: 'WiFi Only',
      artist: 'Artist',
    );
    await manager.downloadTrack(track);
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(manager.isWaitingForWifi, isTrue);
    var saved = await repo.getTrack('wifi_track');
    expect(saved!.downloadStatus, DownloadStatus.queued);

    // Switch to Wi-Fi and resume queue.
    onWifi = true;
    await manager.resumeQueueIfAllowed();
    await Future<void>.delayed(const Duration(milliseconds: 100));

    saved = await repo.getTrack('wifi_track');
    expect(saved!.downloadStatus, DownloadStatus.completed);
    expect(manager.isWaitingForWifi, isFalse);

    await manager.dispose();
  });

  test('rejects truncated .part file when actual size != expected totalBytes',
      () async {
    final manager = DownloadManager(
      repository: repo,
      streamResolver: _FakeStreamResolver(),
      offlineDirProvider: () async => tempDir,
      isOnWifi: () async => true,
      downloader: ({
        required url,
        required savePath,
        required onProgress,
        required cancelToken,
        headers = const {},
        totalBytes = 0,
        preferDirect = false,
      }) async {
        // Only writes 40 of 100 expected bytes.
        await File(savePath).writeAsBytes(List.filled(40, 1));
      },
    );

    const track = TrackModel(
      id: 'truncated_track',
      title: 'Truncated',
      artist: 'Artist',
    );
    await manager.downloadTrack(track);
    await Future<void>.delayed(const Duration(milliseconds: 100));

    final saved = await repo.getTrack('truncated_track');
    expect(saved!.downloadStatus, DownloadStatus.failed);
    expect(saved.localFilePath, isNull);
    expect(
      await File(p.join(tempDir.path, 'truncated_track.m4a')).exists(),
      isFalse,
    );

    await manager.dispose();
  });

  test('preserves .part on DioException and resumes on retry', () async {
    var attempts = 0;
    final manager = DownloadManager(
      repository: repo,
      streamResolver: _FakeStreamResolver(),
      offlineDirProvider: () async => tempDir,
      isOnWifi: () async => true,
      downloader: ({
        required url,
        required savePath,
        required onProgress,
        required cancelToken,
        headers = const {},
        totalBytes = 0,
        preferDirect = false,
      }) async {
        attempts++;
        final file = File(savePath);
        if (attempts == 1) {
          await file.writeAsBytes(List.filled(50, 9));
          throw DioException.connectionTimeout(
            timeout: const Duration(seconds: 5),
            requestOptions: RequestOptions(path: url.toString()),
          );
        }
        // Second attempt must see the preserved 50-byte .part file and append the rest.
        expect(await file.exists(), isTrue);
        expect(await file.length(), 50);
        await file.writeAsBytes(List.filled(50, 8), mode: FileMode.append);
      },
    );

    const track = TrackModel(
      id: 'resume_track',
      title: 'Resumable',
      artist: 'Artist',
    );
    await manager.downloadTrack(track);
    await Future<void>.delayed(const Duration(milliseconds: 100));

    var saved = await repo.getTrack('resume_track');
    expect(saved!.downloadStatus, DownloadStatus.failed);
    expect(
      await File(p.join(tempDir.path, 'resume_track.part')).length(),
      50,
    );

    // Retry should resume from the 50-byte .part file and finish cleanly.
    await manager.downloadTrack(track);
    await Future<void>.delayed(const Duration(milliseconds: 100));

    saved = await repo.getTrack('resume_track');
    expect(saved!.downloadStatus, DownloadStatus.completed);
    expect(await File(saved.localFilePath!).length(), 100);

    await manager.dispose();
  });

  test('parseContentRange extracts start, end, and total accurately', () {
    final full = DownloadManager.parseContentRange('bytes 0-524287/3145728');
    expect(full, isNotNull);
    expect(full!.start, 0);
    expect(full.end, 524287);
    expect(full.total, 3145728);

    final unknownTotal = DownloadManager.parseContentRange('bytes 512-1023/*');
    expect(unknownTotal, isNotNull);
    expect(unknownTotal!.start, 512);
    expect(unknownTotal.end, 1023);
    expect(unknownTotal.total, isNull);

    expect(DownloadManager.parseContentRange('invalid'), isNull);
    expect(DownloadManager.parseContentRange('bytes 100-50/200'), isNull);
  });
}
