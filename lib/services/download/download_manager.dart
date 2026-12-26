import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../data/models/download_task.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/sources/yt_stream_resolver.dart';

typedef DirectoryProvider = Future<Directory> Function();
typedef ConnectivityChecker = Future<bool> Function();
typedef StreamDownloader = Future<void> Function({
  required Uri url,
  required String savePath,
  required void Function(int received, int total) onProgress,
  required CancelToken cancelToken,
  Map<String, String> headers,
  int totalBytes,
  bool preferDirect,
});

class DownloadManager {
  static const int maxConcurrentDownloads = 2;

  final LibraryRepository _repository;
  final AudioStreamResolver _streamResolver;
  final DirectoryProvider _offlineDirProvider;
  final ConnectivityChecker _isOnWifi;
  final StreamDownloader _downloader;

  final Queue<TrackModel> _queue = Queue<TrackModel>();
  final Set<String> _queuedOrActiveIds = <String>{};
  final Map<String, double> _progressMap = <String, double>{};
  final Map<String, DownloadTask> _tasksMap = <String, DownloadTask>{};
  final Map<String, CancelToken> _activeTokens = <String, CancelToken>{};
  final StreamController<Map<String, double>> _progressController =
      StreamController<Map<String, double>>.broadcast();
  final StreamController<Map<String, DownloadTask>> _tasksController =
      StreamController<Map<String, DownloadTask>>.broadcast();

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  int _activeCount = 0;
  bool _waitingForWifi = false;

  DownloadManager({
    required this._repository,
    required this._streamResolver,
    Dio? dio,
    DirectoryProvider? offlineDirProvider,
    ConnectivityChecker? isOnWifi,
    StreamDownloader? downloader,
    Connectivity? connectivity,
  })  : _offlineDirProvider = offlineDirProvider ?? _defaultOfflineDir,
        _isOnWifi = isOnWifi ??
            (() async {
              final results =
                  await (connectivity ?? Connectivity()).checkConnectivity();
              return results.contains(ConnectivityResult.wifi) ||
                  results.contains(ConnectivityResult.ethernet);
            }),
        _downloader = downloader ??
            _defaultDownloader(
              dio ??
                  Dio(
                    BaseOptions(
                      connectTimeout: const Duration(seconds: 20),
                      receiveTimeout: const Duration(minutes: 5),
                    ),
                  ),
            ) {
    if (isOnWifi == null) {
      _connectivitySub = (connectivity ?? Connectivity())
          .onConnectivityChanged
          .listen((results) {
        final hasWifi = results.contains(ConnectivityResult.wifi) ||
            results.contains(ConnectivityResult.ethernet);
        if (hasWifi && _waitingForWifi) {
          _waitingForWifi = false;
          _pumpQueue();
        }
      });
    }
  }

  Stream<Map<String, double>> get progressStream => _progressController.stream;
  Stream<Map<String, DownloadTask>> get tasksStream => _tasksController.stream;
  Map<String, double> get currentProgress => Map.unmodifiable(_progressMap);
  Map<String, DownloadTask> get currentTasks => Map.unmodifiable(_tasksMap);
  bool get isWaitingForWifi => _waitingForWifi;

  static Future<Directory> _defaultOfflineDir() async {
    final appDoc = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(appDoc.path, 'offline_tracks'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static StreamDownloader _defaultDownloader(Dio dio) {
    const chunkSize = 512 * 1024;
    return ({
      required Uri url,
      required String savePath,
      required void Function(int received, int total) onProgress,
      required CancelToken cancelToken,
      Map<String, String> headers = const {},
      int totalBytes = 0,
      bool preferDirect = false,
    }) async {
      // Primary for NewPipeExtractor streams: direct HTTP download.
      if (preferDirect) {
        try {
          await dio.download(
            url.toString(),
            savePath,
            cancelToken: cancelToken,
            options: Options(headers: headers),
            deleteOnError: true,
            onReceiveProgress: (rec, tot) {
              onProgress(rec, tot > 0 ? tot : totalBytes);
            },
          );
          return;
        } catch (e) {
          if (cancelToken.isCancelled) rethrow;
          // Fall through to ranged chunked download below.
          final f = File(savePath);
          if (await f.exists()) {
            await f.delete();
          }
        }
      }

      // Fallback: ranged 512 KB chunked download.
      final file = File(savePath);
      final sink = file.openWrite();
      var received = 0;

      try {
        while (totalBytes <= 0 || received < totalBytes) {
          if (cancelToken.isCancelled) {
            throw DioException.requestCancelled(
              requestOptions: RequestOptions(path: url.toString()),
              reason: cancelToken.cancelError,
            );
          }

          final endInclusive = totalBytes > 0
              ? ((received + chunkSize - 1) < totalBytes
                  ? (received + chunkSize - 1)
                  : (totalBytes - 1))
              : (received + chunkSize - 1);

          final response = await dio.get<List<int>>(
            url.toString(),
            cancelToken: cancelToken,
            options: Options(
              responseType: ResponseType.bytes,
              headers: {
                ...headers,
                'Range': 'bytes=$received-$endInclusive',
              },
            ),
          );

          final bytes = response.data;
          if (bytes == null || bytes.isEmpty) break;
          sink.add(bytes);
          received += bytes.length;
          onProgress(received, totalBytes);

          final requestedLen = endInclusive - (received - bytes.length) + 1;
          if (bytes.length < requestedLen) break;
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
    };
  }

  Future<void> downloadTrack(TrackModel track) async {
    await _repository.upsertTrack(track);
    final persisted = await _repository.getTrack(track.id) ?? track;

    if (persisted.isDownloaded && persisted.localFilePath != null) {
      if (await File(persisted.localFilePath!).exists()) {
        return;
      }
    }

    if (!_queuedOrActiveIds.add(persisted.id)) {
      return;
    }

    _queue.add(persisted);
    _progressMap[persisted.id] = 0.0;
    _tasksMap[persisted.id] = DownloadTask(
      trackId: persisted.id,
      title: persisted.title,
      progress: 0.0,
      status: DownloadStatus.queued,
    );
    _emitProgress();

    await _repository.updateDownloadState(
      persisted.id,
      status: DownloadStatus.queued,
    );

    await _pumpQueue();
  }

  Future<void> downloadPlaylist(
    String playlistId, {
    bool setKeepOffline = true,
  }) async {
    if (setKeepOffline) {
      await _repository.setPlaylistKeepOffline(playlistId, true);
    }
    final tracks = await _repository.getPlaylistTracks(playlistId);
    for (final track in tracks) {
      if (!track.isDownloaded) {
        await downloadTrack(track);
      }
    }
  }

  Future<void> removeDownload(String trackId) async {
    _activeTokens[trackId]?.cancel('Removed by user');
    _activeTokens.remove(trackId);
    _queue.removeWhere((t) => t.id == trackId);
    _queuedOrActiveIds.remove(trackId);
    _progressMap.remove(trackId);
    _tasksMap.remove(trackId);
    _emitProgress();

    final persisted = await _repository.getTrack(trackId);
    final localPath = persisted?.localFilePath;
    if (localPath != null && localPath.isNotEmpty) {
      final file = File(localPath);
      if (await file.exists()) {
        await file.delete();
      }
    }

    final dir = await _offlineDirProvider();
    for (final ext in const ['m4a', 'webm', 'ogg', 'part']) {
      final candidate = File(p.join(dir.path, '$trackId.$ext'));
      if (await candidate.exists()) {
        await candidate.delete();
      }
    }

    await _repository.updateDownloadState(
      trackId,
      status: DownloadStatus.none,
      clearLocalFilePath: true,
    );
  }

  Future<void> resumeQueueIfAllowed() async {
    _waitingForWifi = false;
    await _pumpQueue();
  }

  Future<void> _pumpQueue() async {
    if (_queue.isEmpty) return;
    final wifiOnly = await _repository.getWifiOnlyDownloads();
    if (wifiOnly) {
      final onWifi = await _isOnWifi();
      if (!onWifi) {
        _waitingForWifi = true;
        return;
      }
    }
    _waitingForWifi = false;

    while (_activeCount < maxConcurrentDownloads && _queue.isNotEmpty) {
      final track = _queue.removeFirst();
      _activeCount++;
      unawaited(_executeDownload(track));
    }
  }

  Future<void> _executeDownload(TrackModel track) async {
    final cancelToken = CancelToken();
    _activeTokens[track.id] = cancelToken;

    File? partFile;
    try {
      _tasksMap[track.id] = DownloadTask(
        trackId: track.id,
        title: track.title,
        progress: 0.0,
        status: DownloadStatus.downloading,
      );
      _emitProgress();

      await _repository.updateDownloadState(
        track.id,
        status: DownloadStatus.downloading,
      );

      final stream = await _streamResolver.resolve(track.id);
      final dir = await _offlineDirProvider();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      final ext = stream.fileExtension.isEmpty ? 'm4a' : stream.fileExtension;
      final finalPath = p.join(dir.path, '${track.id}.$ext');
      final partPath = p.join(dir.path, '${track.id}.part');
      partFile = File(partPath);
      if (await partFile.exists()) {
        await partFile.delete();
      }

      await _downloader(
        url: stream.url,
        savePath: partPath,
        cancelToken: cancelToken,
        headers: stream.headers,
        totalBytes: stream.totalBytes,
        preferDirect: stream.hasPoToken,
        onProgress: (received, total) {
          final denominator = total > 0 ? total : stream.totalBytes;
          final fraction = denominator > 0
              ? (received / denominator).clamp(0.0, 1.0)
              : 0.0;
          _progressMap[track.id] = fraction;
          _tasksMap[track.id] = DownloadTask(
            trackId: track.id,
            title: track.title,
            progress: fraction,
            receivedBytes: received,
            totalBytes: denominator,
            status: DownloadStatus.downloading,
          );
          _emitProgress();
        },
      );

      if (!await partFile.exists()) {
        throw StateError('Arquivo temporário não foi criado.');
      }

      final finalFile = File(finalPath);
      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await partFile.rename(finalPath);

      _progressMap[track.id] = 1.0;
      _tasksMap.remove(track.id);
      _emitProgress();

      await _repository.updateDownloadState(
        track.id,
        status: DownloadStatus.completed,
        localFilePath: finalPath,
      );
    } catch (e) {
      // ignore: avoid_print
      print('[LumaDownload] FAILED ${track.id}: $e');
      if (partFile != null && await partFile.exists()) {
        await partFile.delete();
      }
      _progressMap.remove(track.id);
      if (cancelToken.isCancelled) {
        _tasksMap.remove(track.id);
      } else {
        _tasksMap[track.id] = DownloadTask(
          trackId: track.id,
          title: track.title,
          progress: 0.0,
          status: DownloadStatus.failed,
          errorMessage: e.toString(),
        );
      }
      _emitProgress();
      await _repository.updateDownloadState(
        track.id,
        status: cancelToken.isCancelled
            ? DownloadStatus.none
            : DownloadStatus.failed,
      );
    } finally {
      _activeTokens.remove(track.id);
      _queuedOrActiveIds.remove(track.id);
      _activeCount--;
      if (_activeCount < maxConcurrentDownloads && _queue.isNotEmpty) {
        unawaited(_pumpQueue());
      }
    }
  }

  void _emitProgress() {
    if (!_progressController.isClosed) {
      _progressController.add(Map.unmodifiable(_progressMap));
    }
    if (!_tasksController.isClosed) {
      _tasksController.add(Map.unmodifiable(_tasksMap));
    }
  }

  Future<void> dispose() async {
    await _connectivitySub?.cancel();
    for (final token in _activeTokens.values) {
      token.cancel('Disposed');
    }
    _activeTokens.clear();
    await _progressController.close();
    await _tasksController.close();
  }
}
