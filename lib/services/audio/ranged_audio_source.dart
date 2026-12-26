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
  final Dio _dio;

  RangedAudioSource(this.audioStream, {Dio? dio, super.tag})
      : _dio = dio ??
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

  Stream<List<int>> _fetchChunks(
    int start,
    int endExclusive,
    bool hasKnownLength,
  ) async* {
    var cursor = start;
    while (hasKnownLength ? cursor < endExclusive : true) {
      final chunkEndInclusive = hasKnownLength
          ? min(cursor + chunkSize - 1, endExclusive - 1)
          : cursor + chunkSize - 1;

      final response = await _dio.get<List<int>>(
        audioStream.url.toString(),
        options: Options(
          responseType: ResponseType.bytes,
          headers: {
            ...audioStream.headers,
            'Range': 'bytes=$cursor-$chunkEndInclusive',
          },
        ),
      );

      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) break;
      yield bytes;
      cursor += bytes.length;

      if (!hasKnownLength && response.statusCode != 206) {
        break;
      }
      if (bytes.length < (chunkEndInclusive - (cursor - bytes.length) + 1)) {
        // Reached EOF early.
        break;
      }
    }
  }
}
