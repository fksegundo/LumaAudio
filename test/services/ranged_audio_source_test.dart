import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/data/sources/yt_stream_resolver.dart';
import 'package:luma_audio/services/audio/ranged_audio_source.dart';
import 'package:luma_audio/services/audio/stream_recovery.dart';

class FakeRangeAdapter implements HttpClientAdapter {
  FakeRangeAdapter(
    this.bytes, {
    this.failingStarts = const {},
    this.failingUrls = const {},
  });

  final List<int> bytes;
  final Set<int> failingStarts;
  final Set<String> failingUrls;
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
    if (failingStarts.contains(start) ||
        (failingUrls.contains(options.uri.toString()) && start > 0)) {
      return ResponseBody.fromBytes(const [], 403);
    }
    final sliceEnd = min(end + 1, bytes.length);
    return ResponseBody.fromBytes(bytes.sublist(start, sliceEnd), 206);
  }

  @override
  void close({bool force = false}) {}
}

ResolvedAudioStream testStream(
  int totalBytes, {
  String url = 'https://example.test/audio.webm',
  String mimeType = 'audio/webm',
}) {
  return ResolvedAudioStream(
    url: Uri.parse(url),
    mimeType: mimeType,
    fileExtension: 'webm',
    bitrate: 128000,
    totalBytes: totalBytes,
    expiresAt: DateTime.now().add(const Duration(hours: 1)),
  );
}

Dio testDio(FakeRangeAdapter adapter) =>
    Dio(BaseOptions(validateStatus: (s) => s != null && s < 400))
      ..httpClientAdapter = adapter;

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
  test('splices a refreshed stream when a later chunk gets 403', () async {
    final total = RangedAudioSource.chunkSize + 137;
    final bytes = List<int>.generate(total, (i) => i % 251);
    final adapter = FakeRangeAdapter(
      bytes,
      failingUrls: {'https://example.test/audio.webm'},
    );
    final dio = testDio(adapter);
    var refreshCalls = 0;
    var sawForbidden = false;
    final source = RangedAudioSource(
      testStream(total),
      dio: dio,
      refresh: (failed, error) async {
        refreshCalls++;
        sawForbidden = isForbiddenError(error);
        return testStream(total, url: 'https://example.test/fresh.webm');
      },
    );

    // ignore: experimental_member_use
    final response = await source.request();
    final collected = <int>[];
    await for (final chunk in response.stream) {
      collected.addAll(chunk);
    }

    expect(collected, bytes);
    expect(refreshCalls, 1);
    expect(sawForbidden, isTrue);
  });

  test(
    'fails instead of splicing when the refreshed stream length differs',
    () async {
      final total = RangedAudioSource.chunkSize * 2;
      final bytes = List<int>.generate(total, (i) => i % 251);
      final adapter = FakeRangeAdapter(
        bytes,
        failingUrls: {'https://example.test/audio.webm'},
      );
      final dio = testDio(adapter);
      final source = RangedAudioSource(
        testStream(total),
        dio: dio,
        refresh: (failed, error) async =>
            testStream(total + 1, url: 'https://example.test/fresh.webm'),
      );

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
