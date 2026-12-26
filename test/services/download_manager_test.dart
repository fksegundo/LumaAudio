import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/database/app_database.dart';
import 'package:luma_audio/data/models/track.dart';
import 'package:luma_audio/data/repositories/library_repository.dart';
import 'package:luma_audio/data/sources/yt_stream_resolver.dart';
import 'package:luma_audio/services/download/download_manager.dart';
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
        await File(savePath).writeAsBytes([1, 2, 3, 4]);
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
}
