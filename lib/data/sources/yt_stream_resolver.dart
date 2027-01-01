import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../core/utils/locale_helper.dart';
import 'po_token_bridge.dart';
import 'yt_manifest_client.dart';

class ResolvedAudioStream {
  final Uri url;
  final String mimeType;
  final String fileExtension;
  final int bitrate;
  final int totalBytes;
  final DateTime expiresAt;
  final Map<String, String> headers;
  final bool hasPoToken;
  final String source;

  const ResolvedAudioStream({
    required this.url,
    required this.mimeType,
    required this.fileExtension,
    required this.bitrate,
    required this.totalBytes,
    required this.expiresAt,
    this.headers = const {},
    this.hasPoToken = false,
    this.source = '',
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

abstract class AudioStreamResolver {
  Future<ResolvedAudioStream> resolve(
    String videoId, {
    bool forceRefresh = false,
  });
  void invalidate(String videoId);
  void markGated(String videoId, ResolvedAudioStream stream);
  void dispose();
}

class YtStreamResolver implements AudioStreamResolver {
  static const Duration _cacheTtl = Duration(hours: 2);
  static const String _playerUrl =
      'https://www.youtube.com/youtubei/v1/player?prettyPrint=false';
  static const String _androidClientVersion = '20.10.38';
  static const String _androidUserAgent =
      'com.google.android.youtube/$_androidClientVersion (Linux; U; Android 11) gzip';
  static const int _coldStartGateBytes = 1024 * 1024;

  final Dio _dio;
  final YoutubeExplode _yt;
  final PoTokenBridge _poTokenBridge;
  final bool _ownsClient;
  final Map<String, ResolvedAudioStream> _cache = {};
  final Map<String, DateTime> _gatedUntil = {};

  static const Duration _gateCooldown = Duration(minutes: 30);

  YtStreamResolver({Dio? dio, YoutubeExplode? yt, PoTokenBridge? poTokenBridge})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 12),
              receiveTimeout: const Duration(seconds: 15),
              validateStatus: (status) => status != null && status < 500,
            ),
          ),
      _yt = yt ?? YoutubeExplode(),
      _poTokenBridge = poTokenBridge ?? PoTokenBridge(),
      _ownsClient = yt == null;

  @override
  Future<ResolvedAudioStream> resolve(
    String videoId, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cached = _cache[videoId];
      if (cached != null && !cached.isExpired) {
        return cached;
      }
    }

    Object? lastError;

    // Strategy 1: Native NewPipeExtractor (unlocks full-track streaming &
    // offline downloads past YouTube's 1 MB unauthenticated gate).
    if (!_isGated('newpipe')) {
      try {
        final webStream = await _poTokenBridge.extractAudioStream(videoId);
        if (webStream != null) {
          final ext = _extensionForMime(webStream.mimeType);
          final bitrate = webStream.bitrate > 0 ? webStream.bitrate : 160000;
          // ignore: avoid_print
          print(
            '[LumaPoToken] Resolved $videoId via native extractor: mime=${webStream.mimeType} br=${bitrate ~/ 1000}kbps total=${webStream.totalBytes} hasPot=${webStream.hasPoToken}',
          );
          final resolved = ResolvedAudioStream(
            url: webStream.url,
            mimeType: webStream.mimeType,
            fileExtension: ext,
            bitrate: bitrate,
            totalBytes: webStream.totalBytes,
            expiresAt: DateTime.now().add(_cacheTtl),
            headers: webStream.toHeaders(),
            hasPoToken: webStream.hasPoToken,
            source: 'newpipe',
          );
          final validated = await _validateStream(resolved);
          if (validated != null) {
            _cache[videoId] = validated;
            return validated;
          }
        }
      } catch (e) {
        lastError = e;
      }
    }

    // Strategy 2: VISIONOS through youtube_explode. Unlike the mobile clients,
    // these URLs currently keep serving ranges past YouTube's ±1 MB cold-start
    // allowance without requiring a proof-of-origin token.
    if (!_isGated('visionos')) {
      try {
        final visionos = await _validateStream(
          await _resolveViaYoutubeExplode(videoId, [
            preferredYoutubeManifestClient,
          ], 'visionos'),
        );
        if (visionos != null) {
          // ignore: avoid_print
          print(
            '[LumaStream] Resolved $videoId via VISIONOS: total=${visionos.totalBytes}',
          );
          _cache[videoId] = visionos;
          return visionos;
        }
      } catch (e) {
        lastError = e;
      }
    }

    // Strategy 3: Direct InnerTube ANDROID player endpoint (fast fallback).
    if (!_isGated('innertube_android')) {
      try {
        final direct = await _validateStream(
          await _resolveViaInnerTubeAndroid(videoId),
        );
        if (direct != null) {
          // ignore: avoid_print
          print(
            '[LumaStream] Fallback InnerTube ANDROID for $videoId: total=${direct.totalBytes}',
          );
          _cache[videoId] = direct;
          return direct;
        }
      } catch (e) {
        lastError = e;
      }
    }

    // Strategy 4: youtube_explode_dart client rotation.
    final clientsToTry = <(List<YoutubeApiClient>, String)>[
      ([YoutubeApiClient.ios], 'ios'),
      ([YoutubeApiClient.androidVr], 'android_vr'),
      ([YoutubeApiClient.tv], 'tv'),
    ];

    for (final (clients, source) in clientsToTry) {
      if (_isGated(source)) continue;
      try {
        final resolved = await _validateStream(
          await _resolveViaYoutubeExplode(videoId, clients, source),
        );
        if (resolved == null) continue;
        _cache[videoId] = resolved;
        return resolved;
      } catch (e) {
        lastError = e;
      }
    }

    if (_gatedUntil.isNotEmpty) {
      _gatedUntil.clear();
      return resolve(videoId, forceRefresh: true);
    }
    throw StateError(
      'Não foi possível resolver o áudio para $videoId: ${lastError ?? 'sem streams disponíveis'}',
    );
  }

  bool _isGated(String source) {
    final until = _gatedUntil[source];
    if (until == null) return false;
    if (DateTime.now().isAfter(until)) {
      _gatedUntil.remove(source);
      return false;
    }
    return true;
  }

  @override
  void markGated(String videoId, ResolvedAudioStream stream) {
    if (stream.source.isNotEmpty) {
      _gatedUntil[stream.source] = DateTime.now().add(_gateCooldown);
      _cache.removeWhere((_, s) => s.source == stream.source);
    }
    _cache.remove(videoId);
  }

  Future<ResolvedAudioStream?> _resolveViaYoutubeExplode(
    String videoId,
    List<YoutubeApiClient> clients,
    String source,
  ) async {
    final manifest = await _yt.videos.streamsClient.getManifest(
      videoId,
      ytClients: clients,
    );
    final audioStreams = manifest.audioOnly.toList();
    if (audioStreams.isEmpty) return null;

    audioStreams.sort(
      (a, b) => b.bitrate.bitsPerSecond.compareTo(a.bitrate.bitsPerSecond),
    );
    final mp4Streams = audioStreams
        .where(
          (s) =>
              s.codec.mimeType.toLowerCase().contains('audio/mp4') ||
              s.container.name.toLowerCase() == 'mp4',
        )
        .toList();

    final selected = Platform.isIOS && mp4Streams.isNotEmpty
        ? mp4Streams.first
        : audioStreams.first;

    final ext = _extensionForMime(
      selected.codec.mimeType,
      containerName: selected.container.name,
    );

    return ResolvedAudioStream(
      url: selected.url,
      mimeType: selected.codec.mimeType,
      fileExtension: ext,
      bitrate: selected.bitrate.bitsPerSecond,
      totalBytes: selected.size.totalBytes,
      expiresAt: DateTime.now().add(_cacheTtl),
      source: source,
    );
  }

  Future<ResolvedAudioStream?> _validateStream(
    ResolvedAudioStream? stream,
  ) async {
    if (stream == null) return null;
    if (await _passesColdStartProbe(stream)) return stream;
    throw StateError('stream limitado pelo bloqueio de cold-start do YouTube');
  }

  Future<bool> _passesColdStartProbe(ResolvedAudioStream stream) async {
    if (stream.hasPoToken) return true;
    if (stream.totalBytes > 0 && stream.totalBytes <= _coldStartGateBytes) {
      return true;
    }

    final start = stream.totalBytes > 0
        ? min(_coldStartGateBytes, stream.totalBytes - 1)
        : _coldStartGateBytes;
    final end = stream.totalBytes > 0
        ? min(start + 1023, stream.totalBytes - 1)
        : start + 1023;
    try {
      final response = await _dio.get<List<int>>(
        stream.url.toString(),
        options: Options(
          responseType: ResponseType.bytes,
          headers: {...stream.headers, 'Range': 'bytes=$start-$end'},
        ),
      );
      if (response.statusCode == 416) return true;
      return response.statusCode == 206 &&
          response.data != null &&
          response.data!.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<ResolvedAudioStream?> _resolveViaInnerTubeAndroid(
    String videoId,
  ) async {
    final locale = resolveYouTubeLocale();
    final response = await _dio.post<Map<String, dynamic>>(
      _playerUrl,
      data: {
        'videoId': videoId,
        'context': {
          'client': {
            'clientName': 'ANDROID',
            'clientVersion': _androidClientVersion,
            'androidSdkVersion': 30,
            'osName': 'Android',
            'osVersion': '11',
            'hl': locale.hl,
            'gl': locale.gl,
          },
        },
      },
      options: Options(
        headers: const {
          'User-Agent': _androidUserAgent,
          'X-Youtube-Client-Name': '3',
          'X-Youtube-Client-Version': _androidClientVersion,
          'Content-Type': 'application/json',
        },
      ),
    );

    if (response.statusCode != 200 || response.data == null) {
      return null;
    }

    final data = response.data!;
    final status = data['playabilityStatus']?['status'] as String?;
    if (status != 'OK') {
      final reason = data['playabilityStatus']?['reason'] as String?;
      throw StateError('Faixa indisponível ($status): ${reason ?? ''}');
    }

    final adaptive = data['streamingData']?['adaptiveFormats'];
    if (adaptive is! List || adaptive.isEmpty) return null;

    final audioFormats = adaptive.whereType<Map<String, dynamic>>().where((f) {
      final mime = (f['mimeType'] as String? ?? '').toLowerCase();
      final url = f['url'] as String?;
      return mime.startsWith('audio/') && url != null && url.isNotEmpty;
    }).toList();

    if (audioFormats.isEmpty) return null;

    int effectiveBitrate(Map<String, dynamic> f) {
      final avg = (f['averageBitrate'] as num?)?.toInt() ?? 0;
      if (avg > 0) return avg;
      return (f['bitrate'] as num?)?.toInt() ?? 0;
    }

    int formatRank(Map<String, dynamic> f) {
      final mime = (f['mimeType'] as String? ?? '').toLowerCase();
      if (mime.contains('opus') || mime.contains('webm')) return 2;
      if (mime.contains('mp4')) return 1;
      return 0;
    }

    audioFormats.sort((a, b) {
      final cmp = effectiveBitrate(b).compareTo(effectiveBitrate(a));
      if (cmp != 0) return cmp;
      return formatRank(b).compareTo(formatRank(a));
    });

    final mp4Formats = audioFormats
        .where(
          (f) => (f['mimeType'] as String? ?? '').toLowerCase().contains(
            'audio/mp4',
          ),
        )
        .toList();

    final chosen = Platform.isIOS && mp4Formats.isNotEmpty
        ? mp4Formats.first
        : audioFormats.first;

    final url = Uri.parse(chosen['url'] as String);
    final mime = chosen['mimeType'] as String? ?? 'audio/mp4';
    final ext = _extensionForMime(mime);
    final bitrate = effectiveBitrate(chosen);
    final contentLength =
        int.tryParse(chosen['contentLength']?.toString() ?? '') ?? 0;

    return ResolvedAudioStream(
      url: url,
      mimeType: mime,
      fileExtension: ext,
      bitrate: bitrate,
      totalBytes: contentLength,
      expiresAt: DateTime.now().add(_cacheTtl),
      headers: const {'User-Agent': _androidUserAgent},
      source: 'innertube_android',
    );
  }

  String _extensionForMime(String mimeType, {String containerName = ''}) {
    final mime = mimeType.toLowerCase();
    final container = containerName.toLowerCase();
    if (mime.contains('mp4') || container == 'mp4') return 'm4a';
    if (mime.contains('ogg') || container == 'ogg') return 'ogg';
    return 'webm';
  }

  @override
  void invalidate(String videoId) {
    _cache.remove(videoId);
  }

  @override
  void dispose() {
    _cache.clear();
    if (_ownsClient) {
      _yt.close();
    }
  }
}
