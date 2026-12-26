import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/data/sources/yt_stream_resolver.dart';
import 'package:luma_audio/services/audio/ranged_audio_source.dart';

class FakeRangeAdapter implements HttpClientAdapter {
  FakeRangeAdapter(this.bytes, {this.failingStarts = const {}});

  final List<int> bytes;
  final Set<int> failingStarts;
  final List<String> requestedRanges = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final range = options.headers['Range'] as String;
    requestedRanges.add(range);
    final match = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(range)!;
    final start = int.parse(match.group(1)!);
    final end = int.parse(match.group(2)!);
    if (failingStarts.contains(start)) {
      return ResponseBody.fromBytes(const [], 403);
    }
    final sliceEnd = min(end + 1, bytes.length);
    return ResponseBody.fromBytes(bytes.sublist(start, sliceEnd), 206);
  }

  @override
  void close({bool force = false}) {}
}

ResolvedAudioStream testStream(int totalBytes) {
  return ResolvedAudioStream(
    url: Uri.parse('https://example.test/audio.webm'),
    mimeType: 'audio/webm',
    fileExtension: 'webm',
    bitrate: 128000,
    totalBytes: totalBytes,
    expiresAt: DateTime.now().add(const Duration(hours: 1)),
  );
}

void main() {
  test('streams all range chunks through EOF', () async {
    final total = RangedAudioSource.chunkSize + 137;
    final bytes = List<int>.generate(total, (i) => i % 251);
    final adapter = FakeRangeAdapter(bytes);
    final dio = Dio(BaseOptions(validateStatus: (s) => s != null && s < 400))
      ..httpClientAdapter = adapter;
    final source = RangedAudioSource(testStream(total), dio: dio);

    // ignore: experimental_member_use
    final response = await source.request();
    final collected = <int>[];
    await for (final chunk in response.stream) {
      collected.addAll(chunk);
    }

    expect(collected, bytes);
    expect(adapter.requestedRanges, [
      'bytes=0-${RangedAudioSource.chunkSize - 1}',
      'bytes=${RangedAudioSource.chunkSize}-${total - 1}',
    ]);
  });

  test(
    'fails instead of silently truncating when a later chunk is rejected',
    () async {
      final total = RangedAudioSource.chunkSize * 2;
      final bytes = List<int>.generate(total, (i) => i % 251);
      final adapter = FakeRangeAdapter(
        bytes,
        failingStarts: {RangedAudioSource.chunkSize},
      );
      final dio = Dio(BaseOptions(validateStatus: (s) => s != null && s < 400))
        ..httpClientAdapter = adapter;
      final source = RangedAudioSource(testStream(total), dio: dio);

      // ignore: experimental_member_use
      final response = await source.request();
      final collected = <int>[];
      await expectLater(() async {
        await for (final chunk in response.stream) {
          collected.addAll(chunk);
        }
      }(), throwsA(anything));
      expect(collected.length, RangedAudioSource.chunkSize);
    },
  );
}
