import 'dart:convert';

import 'package:dio/dio.dart';

import '../../core/utils/string_similarity.dart';
import '../models/track.dart';
import '../repositories/library_repository.dart';

class LyricLine {
  final Duration timestamp;
  final String text;

  const LyricLine({required this.timestamp, required this.text});

  Map<String, dynamic> toJson() => {
        't': timestamp.inMilliseconds,
        'x': text,
      };

  factory LyricLine.fromJson(Map<String, dynamic> json) => LyricLine(
        timestamp: Duration(milliseconds: (json['t'] as num?)?.toInt() ?? 0),
        text: json['x'] as String? ?? '',
      );
}

class LyricsData {
  final List<LyricLine> syncedLines;
  final String? plainLyrics;

  const LyricsData({
    this.syncedLines = const [],
    this.plainLyrics,
  });

  bool get isSynced => syncedLines.isNotEmpty;
  bool get hasAnyLyrics =>
      syncedLines.isNotEmpty || (plainLyrics != null && plainLyrics!.trim().isNotEmpty);

  int activeLineIndexAt(Duration position) {
    if (syncedLines.isEmpty) return -1;
    var active = 0;
    for (var i = 0; i < syncedLines.length; i++) {
      if (position >= syncedLines[i].timestamp) {
        active = i;
      } else {
        break;
      }
    }
    return active;
  }

  Map<String, dynamic> toJson() => {
        'syncedLines': syncedLines.map((l) => l.toJson()).toList(),
        'plainLyrics': plainLyrics,
      };

  factory LyricsData.fromJson(Map<String, dynamic> json) {
    final raw = json['syncedLines'] as List? ?? const [];
    return LyricsData(
      syncedLines: raw
          .whereType<Map<String, dynamic>>()
          .map(LyricLine.fromJson)
          .toList(),
      plainLyrics: json['plainLyrics'] as String?,
    );
  }
}

class LyricsClient {
  static const String _getUrl = 'https://lrclib.net/api/get';
  static const String _searchUrl = 'https://lrclib.net/api/search';
  static const Duration _cacheTtl = Duration(days: 30);

  final Dio _dio;
  final LibraryRepository _repository;

  LyricsClient({Dio? dio, required this._repository})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 12),
                validateStatus: (_) => true,
                headers: const {
                  'User-Agent': 'LumaAudio/1.0 (https://lumaaudio.app)',
                },
              ),
            );

  /// Pure LRC parser supporting `[mm:ss.xx]`, `[mm:ss.xxx]`, and multi-tag lines.
  static List<LyricLine> parseLrc(String lrc) {
    final lines = <LyricLine>[];
    final tagRegex = RegExp(r'\[(\d{1,2}):(\d{2})(?:[\.:](\d{1,3}))?\]');

    for (final rawLine in lrc.split(RegExp(r'\r?\n'))) {
      final matches = tagRegex.allMatches(rawLine).toList();
      if (matches.isEmpty) continue;

      final text = rawLine.replaceAll(tagRegex, '').trim();
      if (text.isEmpty) continue;

      for (final m in matches) {
        final min = int.tryParse(m.group(1) ?? '') ?? 0;
        final sec = int.tryParse(m.group(2) ?? '') ?? 0;
        final fracRaw = m.group(3) ?? '0';
        final ms = switch (fracRaw.length) {
          1 => (int.tryParse(fracRaw) ?? 0) * 100,
          2 => (int.tryParse(fracRaw) ?? 0) * 10,
          _ => int.tryParse(fracRaw.substring(0, 3)) ?? 0,
        };
        lines.add(
          LyricLine(
            timestamp: Duration(minutes: min, seconds: sec, milliseconds: ms),
            text: text,
          ),
        );
      }
    }

    lines.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return lines;
  }

  Future<LyricsData?> fetchLyrics(TrackModel track) async {
    final cacheKey = 'lyrics:${track.id}';
    final cached = await _repository.getAiCache(cacheKey, maxAge: _cacheTtl);
    if (cached != null) {
      try {
        return LyricsData.fromJson(jsonDecode(cached) as Map<String, dynamic>);
      } catch (_) {}
    }

    final cleanTitle = normalizeTrackTitle(track.title);
    final primaryArtist = extractPrimaryArtist(track.artist);
    final durationSec = track.durationMs > 0 ? (track.durationMs / 1000).round() : null;

    LyricsData? found;

    // 1. Exact lookup via /api/get
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        _getUrl,
        queryParameters: {
          'track_name': cleanTitle.isEmpty ? track.title : cleanTitle,
          'artist_name': primaryArtist.isEmpty ? track.artist : primaryArtist,
          if (durationSec != null && durationSec > 0) 'duration': durationSec,
        },
      );
      if (res.statusCode == 200 && res.data != null) {
        found = _fromLrclibEntry(res.data!);
      }
    } catch (_) {}

    // 2. Fallback search via /api/search
    if (found == null || !found.hasAnyLyrics) {
      try {
        final res = await _dio.get<List<dynamic>>(
          _searchUrl,
          queryParameters: {
            'track_name': cleanTitle.isEmpty ? track.title : cleanTitle,
            'artist_name': primaryArtist.isEmpty ? track.artist : primaryArtist,
          },
        );
        if (res.statusCode == 200 && res.data != null && res.data!.isNotEmpty) {
          Map<String, dynamic>? best;
          var bestDiff = 999999.0;
          for (final entry in res.data!.whereType<Map<String, dynamic>>()) {
            final hasSynced =
                (entry['syncedLyrics'] as String?)?.trim().isNotEmpty ?? false;
            final hasPlain =
                (entry['plainLyrics'] as String?)?.trim().isNotEmpty ?? false;
            if (!hasSynced && !hasPlain) continue;

            final entryDur = (entry['duration'] as num?)?.toDouble() ?? 0.0;
            final diff = (durationSec != null && entryDur > 0)
                ? (entryDur - durationSec).abs()
                : 0.0;
            // Strongly prefer synced lyrics.
            final score = diff + (hasSynced ? 0.0 : 50.0);
            if (score < bestDiff) {
              bestDiff = score;
              best = entry;
            }
          }
          if (best != null) {
            found = _fromLrclibEntry(best);
          }
        }
      } catch (_) {}
    }

    if (found != null && found.hasAnyLyrics) {
      await _repository.setAiCache(cacheKey, jsonEncode(found.toJson()));
    }
    return found;
  }

  static LyricsData? _fromLrclibEntry(Map<String, dynamic> entry) {
    final syncedRaw = (entry['syncedLyrics'] as String?)?.trim() ?? '';
    final plainRaw = (entry['plainLyrics'] as String?)?.trim();
    final synced = syncedRaw.isNotEmpty ? parseLrc(syncedRaw) : const <LyricLine>[];
    if (synced.isEmpty && (plainRaw == null || plainRaw.isEmpty)) {
      return null;
    }
    return LyricsData(
      syncedLines: synced,
      plainLyrics: plainRaw,
    );
  }
}
