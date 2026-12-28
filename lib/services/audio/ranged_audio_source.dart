import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:just_audio/just_audio.dart';

import '../../data/sources/yt_stream_resolver.dart';

/// Streams audio from YouTube's CDN in bounded HTTP Range chunks (512 KB).
///
/// YouTube rejects unchunked GET/HEAD requests with HTTP 403, while ranged
/// requests (`Range: bytes=start-end`) return HTTP 206 at full speed.
// ignore: experimental_member_use
class RangedAudioSource extends StreamAudioSource {
  static const int chunkSize = 512 * 1024;

  final ResolvedAudioStream audioStream;
  final Future<ResolvedAudioStream?> Function(
    ResolvedAudioStream failed,
    Object error,
  )?
  refresh;
  final Dio _dio;

  ResolvedAudioStream _current;

  RangedAudioSource(this.audioStream, {Dio? dio, this.refresh, super.tag})
    : _current = audioStream,
      _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
              validateStatus: (status) => status != null && status < 400,
            ),
          );

  @override
  // ignore: experimental_member_use
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final total = audioStream.totalBytes;
    final rangeStart = start ?? 0;
    final rangeEndExclusive = total > 0
        ? (end != null ? min(end, total) : total)
        : (end ?? rangeStart + chunkSize);

    final contentLength = max(0, rangeEndExclusive - rangeStart);
    final baseMime = audioStream.mimeType.split(';').first.trim();
    final contentType = baseMime.isEmpty ? 'audio/mp4' : baseMime;

    // ignore: experimental_member_use
    return StreamAudioResponse(
      rangeRequestsSupported: total > 0,
      sourceLength: total > 0 ? total : null,
      contentLength: total > 0 ? contentLength : null,
      offset: rangeStart,
      contentType: contentType,
      stream: _fetchChunks(rangeStart, rangeEndExclusive, total > 0),
    );
  }

  static String _baseMime(ResolvedAudioStream stream) =>
      stream.mimeType.split(';').first.trim().toLowerCase();

  Stream<List<int>> _fetchChunks(
    int start,
    int endExclusive,
    bool hasKnownLength,
  ) async* {
    var cursor = start;
    var refreshes = 0;
    while (hasKnownLength ? cursor < endExclusive : true) {
      final chunkEndInclusive = hasKnownLength
          ? min(cursor + chunkSize - 1, endExclusive - 1)
          : cursor + chunkSize - 1;

      Response<List<int>>? response;
      Object? lastError;
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          final res = await _dio.get<List<int>>(
            _current.url.toString(),
            options: Options(
              responseType: ResponseType.bytes,
              headers: {
                ..._current.headers,
                'Range': 'bytes=$cursor-$chunkEndInclusive',
              },
            ),
          );
          if (res.data != null && res.data!.isNotEmpty) {
            response = res;
            break;
          }
        } catch (e) {
          lastError = e;
        }
        if (attempt < 2) {
          await Future<void>.delayed(
            Duration(milliseconds: 300 * (attempt + 1)),
          );
        }
      }

      if (response == null) {
        final refresher = refresh;
        if (refresher != null && refreshes < 2) {
          refreshes++;
          ResolvedAudioStream? fresh;
          try {
            fresh = await refresher(
              _current,
              lastError ??
                  StateError(
                    'Resposta vazia do CDN de áudio em bytes=$cursor-$chunkEndInclusive',
                  ),
            );
          } catch (_) {
            fresh = null;
          }
          if (fresh != null &&
              hasKnownLength &&
              fresh.totalBytes == _current.totalBytes &&
              _baseMime(fresh) == _baseMime(_current)) {
            _current = fresh;
            continue;
          }
        }
        throw lastError ??
            StateError(
              'Resposta vazia do CDN de áudio em bytes=$cursor-$chunkEndInclusive',
            );
      }

      final bytes = response.data!;
      if (response.statusCode == 200) {
        if (bytes.length <= cursor) {
          throw StateError('Resposta sem suporte a Range em bytes=$cursor');
        }
        final end = min(endExclusive, bytes.length);
        if (end > cursor) {
          yield bytes.sublist(cursor, end);
          cursor = end;
        }
        break;
      }
      if (response.statusCode != 206) {
        throw StateError('CDN de áudio respondeu HTTP ${response.statusCode}');
      }

      yield bytes;
      cursor += bytes.length;
    }
  }
}
