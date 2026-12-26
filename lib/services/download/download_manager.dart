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

  /// Parses an HTTP `Content-Range` header of the form `bytes start-end/total`.
  /// Returns `(start, end, total)` where `total` may be `null` if `*`.
  static ({int start, int end, int? total})? parseContentRange(String? header) {
    if (header == null || header.isEmpty) return null;
    final match = RegExp(r'^bytes\s+(\d+)-(\d+)/(\d+|\*)$', caseSensitive: false)
        .firstMatch(header.trim());
    if (match == null) return null;
    final start = int.tryParse(match.group(1)!);
    final end = int.tryParse(match.group(2)!);
    final totalRaw = match.group(3)!;
    final total = totalRaw == '*' ? null : int.tryParse(totalRaw);
    if (start == null || end == null || end < start) return null;
    return (start: start, end: end, total: total);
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
      final file = File(savePath);
      var existingBytes = await file.exists() ? await file.length() : 0;
      if (totalBytes > 0 && existingBytes > totalBytes) {
        await file.delete();
        existingBytes = 0;
      }

      // Primary for NewPipeExtractor streams: direct HTTP download (when starting fresh).
      if (preferDirect && existingBytes == 0) {
        try {
          await dio.download(
            url.toString(),
            savePath,
            cancelToken: cancelToken,
            options: Options(headers: headers),
            deleteOnError: false,
            onReceiveProgress: (rec, tot) {
              onProgress(rec, tot > 0 ? tot : totalBytes);
            },
          );
          if (totalBytes > 0) {
            final downloadedLen = await file.exists() ? await file.length() : 0;
            if (downloadedLen < totalBytes) {
              throw StateError(
                'Download direto incompleto: $downloadedLen/$totalBytes bytes.',
              );
            }
          }
          return;
        } catch (e) {
          if (cancelToken.isCancelled) rethrow;
          // Keep partial bytes if valid; otherwise start clean for ranged fallback.
          existingBytes = await file.exists() ? await file.length() : 0;
          if (totalBytes > 0 && existingBytes > totalBytes) {
            await file.delete();
            existingBytes = 0;
          }
        }
      }

      // Fallback & resume path: ranged 512 KB chunked download with Content-Range validation.
      var expectedTotal = totalBytes;
      var received = existingBytes;
      if (received > 0 && expectedTotal > 0 && received == expectedTotal) {
        onProgress(received, expectedTotal);
        return;
      }

      final sink = file.openWrite(
        mode: received > 0 ? FileMode.append : FileMode.write,
      );

      try {
        while (expectedTotal <= 0 || received < expectedTotal) {
          if (cancelToken.isCancelled) {
            throw DioException.requestCancelled(
              requestOptions: RequestOptions(path: url.toString()),
              reason: cancelToken.cancelError,
            );
          }

          final endInclusive = expectedTotal > 0
              ? ((received + chunkSize - 1) < expectedTotal
                  ? (received + chunkSize - 1)
                  : (expectedTotal - 1))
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

          final status = response.statusCode ?? 0;
          final bytes = response.data;
          if (bytes == null || bytes.isEmpty) {
            throw StateError(
              'Chunk vazio recebido no offset $received (HTTP $status).',
            );
          }

          final contentRangeHeader = response.headers.value('content-range');
          final parsedRange = parseContentRange(contentRangeHeader);

          if (status == 206) {
            if (parsedRange != null) {
              if (parsedRange.start != received) {
                throw StateError(
                  'Content-Range inválido: esperado início $received, recebido ${parsedRange.start}.',
                );
              }
              if (parsedRange.total != null && parsedRange.total! > 0) {
                expectedTotal = parsedRange.total!;
              }
            }
          } else if (status == 200) {
            if (received > 0) {
              throw StateError(
                'Servidor ignorou cabeçalho Range ao retomar download (HTTP 200).',
              );
            }
            final contentLen =
                int.tryParse(response.headers.value('content-length') ?? '');
            if (contentLen != null && contentLen > 0) {
              expectedTotal = contentLen;
            }
          } else {
            throw StateError('Resposta HTTP inesperada no download: $status');
          }

          sink.add(bytes);
          received += bytes.length;
          onProgress(received, expectedTotal);

          if (status == 200) {
            break;
          }

          if (expectedTotal <= 0) {
            final requestedLen = endInclusive - (received - bytes.length) + 1;
            if (bytes.length < requestedLen) {
              break;
            }
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (received <= 0) {
        throw StateError('Nenhum byte foi baixado.');
      }
      if (expectedTotal > 0 && received < expectedTotal) {
        throw StateError(
          'Download incompleto: $received/$expectedTotal bytes.',
        );
      }
    };
  }

  Future<void> downloadTrack(TrackModel track) async {
    if (TrackModel.isLocalId(track.id)) return;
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
    // Imported paths point to originals owned by the user.
    if (TrackModel.isLocalId(trackId)) return;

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
      if (await partFile.exists() && stream.totalBytes > 0) {
        final existingLen = await partFile.length();
        if (existingLen > stream.totalBytes) {
          await partFile.delete();
        }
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
      final actualBytes = await partFile.length();
      if (actualBytes <= 0) {
        throw StateError('Arquivo baixado está vazio.');
      }
      if (stream.totalBytes > 0 && actualBytes != stream.totalBytes) {
        throw StateError(
          'Integridade do download falhou: $actualBytes/${stream.totalBytes} bytes.',
        );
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
      // Keep partial .part file only on resumable network interruption (non-cancelled DioException).
      final keepPartialForResume = !cancelToken.isCancelled &&
          e is DioException &&
          e.type != DioExceptionType.cancel;
      if (!keepPartialForResume && partFile != null && await partFile.exists()) {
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
