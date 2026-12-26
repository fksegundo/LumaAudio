import 'dart:async';

import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../core/utils/string_similarity.dart';
import 'yt_manifest_client.dart';

/// A playable video source, optionally paired with a dedicated audio stream
/// decoded by the same single-clock player (e.g. libmpv on desktop).
class VideoStreamCandidate {
  final Uri videoUrl;
  final Uri? audioUrl;
  final int height;
  final int bitrate;
  final String container;
  final String videoCodec;

  const VideoStreamCandidate({
    required this.videoUrl,
    this.audioUrl,
    this.height = 0,
    this.bitrate = 0,
    this.container = '',
    this.videoCodec = '',
  });

  bool get isMuxed => audioUrl == null;

  @override
  bool operator ==(Object other) =>
      other is VideoStreamCandidate &&
      other.videoUrl == videoUrl &&
      other.audioUrl == audioUrl;

  @override
  int get hashCode => Object.hash(videoUrl, audioUrl);
}

/// Lightweight metadata for ranking official music video search results.
class OfficialVideoMatchCandidate {
  final String id;
  final String title;
  final String author;

  const OfficialVideoMatchCandidate({
    required this.id,
    required this.title,
    required this.author,
  });
}

/// Supplies available video streams for the selected catalog recording.
class VideoStreamResolver {
  final YoutubeExplode _youtube = YoutubeExplode();
  bool _disposed = false;

  Stream<VideoStreamCandidate> candidates(
    String id, {
    String? title,
    String? artist,
    required bool allowWebm,
    required bool allowExternalAudio,
    bool allowHlsExternalAudio = false,
    int? maxPreferredHeight,
  }) async* {
    final seen = <VideoStreamCandidate>{};
    final targetIds = <String>[];

    final hasMeta =
        title != null &&
        title.trim().isNotEmpty &&
        artist != null &&
        artist.trim().isNotEmpty;

    var checkedArtTrack = false;
    var officialId = '';
    if (hasMeta) {
      try {
        final info = await _youtube.videos
            .get(id)
            .timeout(const Duration(seconds: 8));
        if (_disposed) return;
        checkedArtTrack = true;
        if (isArtTrack(author: info.author, description: info.description)) {
          officialId =
              await _findOfficialVideoId(
                originalId: id,
                title: title,
                artist: artist,
              ) ??
              '';
          if (officialId.isNotEmpty) targetIds.add(officialId);
        }
      } catch (_) {
        // Proceed with the original id first and fall back to search if needed.
      }
    }
    targetIds.add(id);

    var yieldedAny = false;
    for (final targetId in targetIds) {
      await for (final candidate in _candidatesForId(
        targetId,
        allowWebm: allowWebm,
        allowExternalAudio: allowExternalAudio,
        allowHlsExternalAudio: allowHlsExternalAudio,
        maxPreferredHeight: maxPreferredHeight,
      )) {
        if (_disposed) return;
        if (seen.add(candidate)) {
          yieldedAny = true;
          yield candidate;
        }
      }
    }

    // If the track itself had no playable video stream and we haven't tried
    // searching for an official music video yet, try now as a fallback.
    if (!yieldedAny && hasMeta && officialId.isEmpty && !checkedArtTrack) {
      final fallbackId = await _findOfficialVideoId(
        originalId: id,
        title: title,
        artist: artist,
      );
      if (fallbackId != null && fallbackId != id && !_disposed) {
        await for (final candidate in _candidatesForId(
          fallbackId,
          allowWebm: allowWebm,
          allowExternalAudio: allowExternalAudio,
          allowHlsExternalAudio: allowHlsExternalAudio,
          maxPreferredHeight: maxPreferredHeight,
        )) {
          if (_disposed) return;
          if (seen.add(candidate)) yield candidate;
        }
      }
    }
  }

  Stream<VideoStreamCandidate> _candidatesForId(
    String id, {
    required bool allowWebm,
    required bool allowExternalAudio,
    required bool allowHlsExternalAudio,
    int? maxPreferredHeight,
  }) async* {
    final clients = [
      preferredYoutubeManifestClient,
      YoutubeApiClient.ios,
      YoutubeApiClient.androidVr,
      YoutubeApiClient.androidSdkless,
    ];
    final manifests = await Future.wait(
      clients.map((client) async {
        try {
          return await _youtube.videos.streamsClient
              .getManifest(id, ytClients: [client])
              .timeout(const Duration(seconds: 12));
        } catch (_) {
          return null;
        }
      }),
    );
    if (_disposed) return;

    final allCandidates = <VideoStreamCandidate>[];
    for (final manifest in manifests.whereType<StreamManifest>()) {
      allCandidates.addAll(
        buildCandidates(
          videoStreams: manifest.video,
          audioStreams: manifest.audio,
          allowWebm: allowWebm,
          allowExternalAudio: allowExternalAudio,
          allowHlsExternalAudio: allowHlsExternalAudio,
        ),
      );
    }
    final ranked = rankCandidates(
      allCandidates,
      maxPreferredHeight: maxPreferredHeight,
    );
    for (final candidate in selectCandidates(ranked)) {
      if (_disposed) return;
      yield candidate;
    }
  }

  Future<String?> _findOfficialVideoId({
    required String originalId,
    required String title,
    required String artist,
  }) async {
    try {
      final cleanArtist = extractPrimaryArtist(artist).trim();
      final cleanTitle = normalizeTrackTitle(title).trim();
      final query =
          '${cleanArtist.isNotEmpty ? cleanArtist : artist.trim()} '
          '${cleanTitle.isNotEmpty ? cleanTitle : title.trim()} official video';
      final results = await _youtube.search
          .search(query)
          .timeout(const Duration(seconds: 10));
      if (_disposed) return null;
      return pickOfficialVideoId(
        originalId: originalId,
        title: title,
        artist: artist,
        results: results
            .take(10)
            .map(
              (v) => OfficialVideoMatchCandidate(
                id: v.id.value,
                title: v.title,
                author: v.author,
              ),
            ),
      );
    } catch (_) {
      return null;
    }
  }

  /// Detects YouTube Music "Art Tracks" (static album cover uploads) so
  /// video mode can look up the official music video instead.
  static bool isArtTrack({
    required String author,
    required String description,
  }) {
    final lowerAuthor = author.trim().toLowerCase();
    final lowerDesc = description.trim().toLowerCase();
    return lowerAuthor.endsWith(' - topic') ||
        lowerDesc.startsWith('provided to youtube by ') ||
        lowerDesc.contains('auto-generated by youtube.');
  }

  /// Picks the best official music video from YouTube search results.
  static String? pickOfficialVideoId({
    required String originalId,
    required String title,
    required String artist,
    required Iterable<OfficialVideoMatchCandidate> results,
  }) {
    final normTitle = normalizeTrackTitle(title);
    final normArtist = normalizeArtistName(extractPrimaryArtist(artist));
    final titleTokens = _tokens(normTitle);
    final artistTokens = _tokens(normArtist);
    if (titleTokens.isEmpty) return null;

    final rawTitleLower = title.toLowerCase();
    final wantsLive = rawTitleLower.contains('live') || rawTitleLower.contains('ao vivo');
    final wantsAcoustic =
        rawTitleLower.contains('acoustic') || rawTitleLower.contains('acústico');
    final wantsRemix = rawTitleLower.contains('remix');

    const excludedWords = [
      'lyrics',
      'lyric video',
      'letra',
      'official audio',
      '(audio)',
      '[audio]',
      'hq (audio)',
      'karaoke',
      'instrumental',
      'reaction',
      'tutorial',
      'guitar lesson',
      'piano cover',
      'drum cover',
      'cover by',
      '8d audio',
      'slowed',
      'sped up',
    ];

    String? bestId;
    var bestScore = 0;

    for (final item in results) {
      if (item.id.isEmpty || item.id == originalId) continue;
      final itemAuthorLower = item.author.trim().toLowerCase();
      if (itemAuthorLower.endsWith(' - topic')) continue;

      final itemTitleLower = item.title.toLowerCase();
      if (excludedWords.any(
        (w) => itemTitleLower.contains(w) && !rawTitleLower.contains(w),
      )) {
        continue;
      }

      final candTitleTokens = _tokens(normalizeTrackTitle(item.title));
      final matchedTitle = titleTokens.where(candTitleTokens.contains).length;
      if (matchedTitle / titleTokens.length < 0.6) continue;

      final combinedTokens = {
        ...candTitleTokens,
        ..._tokens(normalizeArtistName(item.author)),
      };
      final matchedArtist = artistTokens.isEmpty
          ? 1.0
          : artistTokens.where(combinedTokens.contains).length /
                artistTokens.length;
      if (matchedArtist < 0.5) continue;

      var score = 10;
      if (itemTitleLower.contains('official music video') ||
          itemTitleLower.contains('official video') ||
          itemTitleLower.contains('videoclipe oficial') ||
          itemTitleLower.contains('clipe oficial')) {
        score += 50;
      } else if (itemTitleLower.contains('music video') ||
          itemTitleLower.contains('official mv') ||
          itemTitleLower.contains('official hd video')) {
        score += 35;
      } else if (itemTitleLower.contains('original video')) {
        score += 15;
      }

      final normAuthor = normalizeArtistName(item.author);
      if (normArtist.isNotEmpty &&
          (normAuthor.contains(normArtist) ||
              normArtist.contains(normAuthor) ||
              itemAuthorLower.endsWith('vevo'))) {
        score += 25;
      }

      if (!wantsLive &&
          (itemTitleLower.contains('live') ||
              itemTitleLower.contains('ao vivo'))) {
        score -= 25;
      }
      if (!wantsAcoustic &&
          (itemTitleLower.contains('acoustic') ||
              itemTitleLower.contains('acústico'))) {
        score -= 20;
      }
      if (!wantsRemix && itemTitleLower.contains('remix')) {
        score -= 25;
      }

      if (score > bestScore) {
        bestScore = score;
        bestId = item.id;
      }
    }

    return bestId;
  }

  static Set<String> _tokens(String text) => text
      .split(RegExp(r'\s+'))
      .where((t) => t.length > 1)
      .toSet();

  /// Builds playable candidates from a single manifest.
  /// Muxed streams carry their own audio; when [allowExternalAudio] is true,
  /// high-resolution video-only streams are paired with the best audio stream
  /// from the same manifest so the video decoder plays both on one clock.
  /// When [allowHlsExternalAudio] is true, HLS video playlists (`m3u8`) are
  /// paired with the best HLS audio playlist so ExoPlayer / AVPlayer can play
  /// them together via a master HLS playlist on a single clock.
  static List<VideoStreamCandidate> buildCandidates({
    required Iterable<VideoStreamInfo> videoStreams,
    required Iterable<AudioStreamInfo> audioStreams,
    required bool allowWebm,
    required bool allowExternalAudio,
    bool allowHlsExternalAudio = false,
  }) {
    final bestDirectAudio = _bestAudio(
      audioStreams.where((s) {
        final c = s.container.name.toLowerCase();
        return c == 'mp4' || (allowWebm && c == 'webm');
      }),
    );
    final bestHlsAudio = _bestAudio(
      audioStreams.where((s) => s.container.name.toLowerCase() == 'm3u8'),
    );

    final out = <VideoStreamCandidate>[];
    for (final stream in videoStreams) {
      final container = stream.container.name.toLowerCase();
      final supported =
          container == 'mp4' ||
          container == 'm3u8' ||
          (allowWebm && container == 'webm');
      if (!supported) continue;

      if (stream is AudioStreamInfo) {
        out.add(
          VideoStreamCandidate(
            videoUrl: stream.url,
            height: stream.videoResolution.height,
            bitrate: stream.bitrate.bitsPerSecond,
            container: container,
            videoCodec: stream.videoCodec,
          ),
        );
      } else if (allowExternalAudio) {
        final audio = container == 'm3u8'
            ? (bestHlsAudio ?? bestDirectAudio)
            : (bestDirectAudio ?? bestHlsAudio);
        if (audio == null) continue;
        out.add(
          VideoStreamCandidate(
            videoUrl: stream.url,
            audioUrl: audio.url,
            height: stream.videoResolution.height,
            bitrate: stream.bitrate.bitsPerSecond,
            container: container,
            videoCodec: stream.videoCodec,
          ),
        );
      } else if (allowHlsExternalAudio &&
          container == 'm3u8' &&
          bestHlsAudio != null) {
        out.add(
          VideoStreamCandidate(
            videoUrl: stream.url,
            audioUrl: bestHlsAudio.url,
            height: stream.videoResolution.height,
            bitrate: stream.bitrate.bitsPerSecond,
            container: container,
            videoCodec: stream.videoCodec,
          ),
        );
      }
    }
    return out;
  }

  /// Generates a standard HLS master playlist combining a video playlist and
  /// an audio playlist so ExoPlayer/AVPlayer decode both on a single clock.
  static String buildHlsMasterPlaylist(VideoStreamCandidate candidate) {
    final bandwidth = candidate.bitrate > 0 ? candidate.bitrate : 2000000;
    final resAttr = candidate.height > 0
        ? ',RESOLUTION=${(candidate.height * 16) ~/ 9}x${candidate.height}'
        : '';
    return '#EXTM3U\n'
        '#EXT-X-VERSION:3\n'
        '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="audio",NAME="Default",DEFAULT=YES,AUTOSELECT=YES,URI="${candidate.audioUrl}"\n'
        '#EXT-X-STREAM-INF:BANDWIDTH=$bandwidth$resAttr,AUDIO="audio"\n'
        '${candidate.videoUrl}\n';
  }

  static AudioStreamInfo? _bestAudio(Iterable<AudioStreamInfo> streams) {
    AudioStreamInfo? best;
    for (final s in streams) {
      if (best == null || s.bitrate.bitsPerSecond > best.bitrate.bitsPerSecond) {
        best = s;
      }
    }
    return best;
  }

  /// Prefer the highest available resolution; when [maxPreferredHeight] is set
  /// (e.g. 1080 on mobile), prefer the highest resolution within that cap first.
  /// At the same resolution prefer direct (non-HLS) containers, muxed streams,
  /// and higher bitrate.
  static List<VideoStreamCandidate> rankCandidates(
    Iterable<VideoStreamCandidate> candidates, {
    int? maxPreferredHeight,
  }) {
    final list = candidates.toList();
    list.sort((a, b) {
      if (maxPreferredHeight != null) {
        final aInCap = a.height <= maxPreferredHeight ? 1 : 0;
        final bInCap = b.height <= maxPreferredHeight ? 1 : 0;
        if (aInCap != bInCap) return bInCap.compareTo(aInCap);
      }
      final height = b.height.compareTo(a.height);
      if (height != 0) return height;
      final aDirect = a.container != 'm3u8' ? 1 : 0;
      final bDirect = b.container != 'm3u8' ? 1 : 0;
      if (aDirect != bDirect) return bDirect.compareTo(aDirect);
      final aMuxed = a.isMuxed ? 1 : 0;
      final bMuxed = b.isMuxed ? 1 : 0;
      if (aMuxed != bMuxed) return bMuxed.compareTo(aMuxed);
      return b.bitrate.compareTo(a.bitrate);
    });
    return list;
  }

  /// Keep the best available quality and fall back across resolutions/formats.
  static List<VideoStreamCandidate> selectCandidates(
    List<VideoStreamCandidate> ranked,
  ) {
    final selected = <VideoStreamCandidate>[];
    final formats = <String>{};
    for (final candidate in ranked) {
      final codec = candidate.videoCodec.split('.').first;
      if (formats.add(
        '${candidate.container}:$codec:${candidate.height}:${candidate.isMuxed}',
      )) {
        selected.add(candidate);
      }
    }
    // Other providers may still offer a working URL of the same quality.
    selected.addAll(ranked.where((c) => !selected.contains(c)));
    return selected;
  }

  void dispose() {
    _disposed = true;
    _youtube.close();
  }
}
