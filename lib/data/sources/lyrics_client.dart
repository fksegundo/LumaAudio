import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../core/utils/string_similarity.dart';
import '../models/track.dart';
import '../repositories/library_repository.dart';

class LyricLine {
  final Duration timestamp;
  final String text;

  const LyricLine({required this.timestamp, required this.text});

  Map<String, dynamic> toJson() => {'t': timestamp.inMilliseconds, 'x': text};

  factory LyricLine.fromJson(Map<String, dynamic> json) => LyricLine(
    timestamp: Duration(milliseconds: (json['t'] as num?)?.toInt() ?? 0),
    text: json['x'] as String? ?? '',
  );
}

class LyricsData {
  final List<LyricLine> syncedLines;
  final String? plainLyrics;
  final bool timingUncertain;
  final bool fromVideoCaptions;

  const LyricsData({
    this.syncedLines = const [],
    this.plainLyrics,
    this.timingUncertain = false,
    this.fromVideoCaptions = false,
  });

  bool get isSynced => syncedLines.isNotEmpty;
  bool get hasAnyLyrics =>
      syncedLines.isNotEmpty ||
      (plainLyrics != null && plainLyrics!.trim().isNotEmpty);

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
    'timingUncertain': timingUncertain,
    'fromVideoCaptions': fromVideoCaptions,
  };

  factory LyricsData.fromJson(Map<String, dynamic> json) {
    final raw = json['syncedLines'] as List? ?? const [];
    return LyricsData(
      syncedLines: raw
          .whereType<Map<String, dynamic>>()
          .map(LyricLine.fromJson)
          .toList(),
      plainLyrics: json['plainLyrics'] as String?,
      timingUncertain: json['timingUncertain'] as bool? ?? true,
      fromVideoCaptions: json['fromVideoCaptions'] as bool? ?? false,
    );
  }
}

class LyricsClient {
  static const String _getUrl = 'https://lrclib.net/api/get';
  static const String _searchUrl = 'https://lrclib.net/api/search';
  static const Duration _cacheTtl = Duration(days: 30);

  final Dio _dio;
  final LibraryRepository _repository;
  final Future<LyricsData?> Function(String) _videoCaptions;

  LyricsClient({
    Dio? dio,
    required this._repository,
    Future<LyricsData?> Function(String)? videoCaptions,
  }) : _videoCaptions = videoCaptions ?? _fetchVideoCaptions,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 12),
               validateStatus: (_) => true,
               headers: const {
                 'User-Agent':
                     'LumaAudio (https://github.com/fksegundo/LumaAudio)',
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
    final alternate = isAlternateRecording(track);
    final cacheKey = 'lyrics:${track.id}';
    final cached = await _repository.getAiCache(cacheKey, maxAge: _cacheTtl);
    LyricsData? previous;
    if (cached != null) {
      try {
        final json = jsonDecode(cached) as Map<String, dynamic>;
        previous = LyricsData.fromJson(json);
        // Recheck legacy entries for alternate recordings, preserving the old
        // result as an offline fallback.
        if (!alternate || json.containsKey('timingUncertain')) return previous;
      } catch (_) {}
    }

    final cleanTitle = normalizeTrackTitle(track.title);
    final primaryArtist = extractPrimaryArtist(track.artist);
    final durationSec = track.durationMs > 0
        ? (track.durationMs / 1000).round()
        : null;
    LyricsData? found;

    if (alternate && !TrackModel.isLocalId(track.id)) {
      try {
        found = await _videoCaptions(track.id);
        if (found != null && found.hasAnyLyrics) {
          await _repository.setAiCache(cacheKey, jsonEncode(found.toJson()));
          return found;
        }
      } catch (_) {
        // A missing caption track is normal; continue to the lyrics catalog.
      }
    }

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
        found = _fromLrclibEntry(res.data!, track);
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
                : 20.0;
            final title = normalizeTrackTitle(
              entry['trackName'] as String? ?? '',
            );
            final artist = normalizeArtistName(
              entry['artistName'] as String? ?? '',
            );
            final score =
                diff +
                (hasSynced ? 0.0 : 10.0) +
                (title == cleanTitle ? 0 : 10) +
                (artist == primaryArtist ? 0 : 10);
            if (score < bestDiff) {
              bestDiff = score;
              best = entry;
            }
          }
          if (best != null) {
            found = _fromLrclibEntry(best, track);
          }
        }
      } catch (_) {}
    }

    // Some uploads have an unmarked alternative arrangement. A duration
    // mismatch or missing synced lyrics is another reason to check captions.
    if (!alternate &&
        !TrackModel.isLocalId(track.id) &&
        (found == null || !found.isSynced || found.timingUncertain)) {
      try {
        final captions = await _videoCaptions(track.id);
        if (captions != null && captions.hasAnyLyrics) found = captions;
      } catch (_) {}
    }

    if (found != null && found.hasAnyLyrics) {
      await _repository.setAiCache(cacheKey, jsonEncode(found.toJson()));
    }
    return found ?? previous;
  }

  static bool isAlternateRecording(TrackModel track) =>
      hasUnwantedVariant('${track.title} ${track.album ?? ''}', '') ||
      RegExp(
        r'\b(en vivo|unplugged|concert|festival)\b',
        caseSensitive: false,
      ).hasMatch(stripDiacritics('${track.title} ${track.album ?? ''}'));

  static Future<LyricsData?> _fetchVideoCaptions(String videoId) async {
    final youtube = YoutubeExplode();
    try {
      final manifest = await youtube.videos.closedCaptions
          .getManifest(videoId, formats: [ClosedCaptionFormat.srv3])
          .timeout(const Duration(seconds: 8));
      // Prefer an authored track. Automatic captions can include errors.
      final authored = manifest.tracks.where((t) => !t.isAutoGenerated);
      final candidate = authored.firstOrNull ?? manifest.tracks.firstOrNull;
      if (candidate == null) return null;
      final captions = await youtube.videos.closedCaptions
          .get(candidate)
          .timeout(const Duration(seconds: 8));
      final lines = [
        for (final caption in captions.captions)
          if (caption.text.trim().isNotEmpty)
            LyricLine(timestamp: caption.offset, text: caption.text.trim()),
      ]..sort((a, b) => a.timestamp.compareTo(b.timestamp));
      if (lines.isEmpty) return null;
      return LyricsData(
        syncedLines: lines,
        timingUncertain: candidate.isAutoGenerated,
        fromVideoCaptions: true,
      );
    } finally {
      youtube.close();
    }
  }

  static LyricsData? _fromLrclibEntry(
    Map<String, dynamic> entry,
    TrackModel track,
  ) {
    final syncedRaw = (entry['syncedLyrics'] as String?)?.trim() ?? '';
    final plainRaw = (entry['plainLyrics'] as String?)?.trim();
    final synced = syncedRaw.isNotEmpty
        ? parseLrc(syncedRaw)
        : const <LyricLine>[];
    if (synced.isEmpty && (plainRaw == null || plainRaw.isEmpty)) {
      return null;
    }
    final duration = (entry['duration'] as num?)?.toDouble();
    final durationMatches =
        duration != null &&
        duration > 0 &&
        track.durationMs > 0 &&
        (duration * 1000 - track.durationMs).abs() <= 2000;
    return LyricsData(
      syncedLines: synced,
      plainLyrics: plainRaw,
      timingUncertain: isAlternateRecording(track) || !durationMatches,
    );
  }
}
