import 'dart:io';

import 'package:flutter/services.dart';

class PoTokenStreamResult {
  final Uri url;
  final String mimeType;
  final int bitrate;
  final int totalBytes;
  final String userAgent;
  final String cookie;
  final bool hasPoToken;

  const PoTokenStreamResult({
    required this.url,
    required this.mimeType,
    this.bitrate = 0,
    required this.totalBytes,
    required this.userAgent,
    required this.cookie,
    required this.hasPoToken,
  });

  Map<String, String> toHeaders() {
    return {
      if (userAgent.isNotEmpty) 'User-Agent': userAgent,
      if (cookie.isNotEmpty) 'Cookie': cookie,
      'Origin': 'https://m.youtube.com',
      'Referer': 'https://m.youtube.com/',
    };
  }
}

class PoTokenBridge {
  static const MethodChannel _channel =
      MethodChannel('com.lumaaudio.luma_audio/potoken');

  Future<PoTokenStreamResult?> extractAudioStream(String videoId) async {
    if (!Platform.isAndroid && !Platform.isIOS) return null;
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'extractAudioStream',
        {'videoId': videoId},
      );
      if (raw == null) return null;
      final urlStr = raw['url'] as String?;
      if (urlStr == null || urlStr.isEmpty) return null;

      return PoTokenStreamResult(
        url: Uri.parse(urlStr),
        mimeType: (raw['mimeType'] as String?) ?? 'audio/mp4',
        bitrate: (raw['bitrate'] as num?)?.toInt() ?? 0,
        totalBytes: (raw['totalBytes'] as num?)?.toInt() ?? 0,
        userAgent: (raw['userAgent'] as String?) ?? '',
        cookie: (raw['cookie'] as String?) ?? '',
        hasPoToken: (raw['hasPoToken'] as bool?) ?? false,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }
}
