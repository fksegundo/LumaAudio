import 'package:dio/dio.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../core/utils/artwork_url.dart';
import '../../core/utils/string_similarity.dart';
import '../models/album_artist.dart';
import '../models/track.dart';

abstract class MusicSearchClient {
  Future<List<TrackModel>> searchSongs(String query, {int limit = 15});
}

class YtmInnerTubeClient implements MusicSearchClient {
  static const String _searchUrl =
      'https://music.youtube.com/youtubei/v1/search?prettyPrint=false';
  static const String _browseUrl =
      'https://music.youtube.com/youtubei/v1/browse?prettyPrint=false';
  static const String _songsFilterParams = 'EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D';
  static const String _albumsFilterParams = 'EgWKAQIYAWoKEAkQBRAKEAMQBA%3D%3D';
  static const String _artistsFilterParams = 'EgWKAQIgAWoKEAkQBRAKEAMQBA%3D%3D';

  final Dio _dio;
  final YoutubeExplode? _fallbackYt;

  YtmInnerTubeClient({Dio? dio, this._fallbackYt})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 12),
              receiveTimeout: const Duration(seconds: 15),
              headers: const {
                'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
                'Content-Type': 'application/json',
                'Origin': 'https://music.youtube.com',
                'Referer': 'https://music.youtube.com/',
              },
            ),
          );

  @override
  Future<List<TrackModel>> searchSongs(String query, {int limit = 15}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    final songs = await _searchCatalogSongs(trimmed, limit: limit);
    return songs.isNotEmpty ? songs : _fallbackSearch(trimmed, limit: limit);
  }

  /// Interactive search shows catalog songs by default. An explicit video URL
  /// or enabled video preference can return individual recordings.
  Future<List<TrackModel>> searchRecordings(
    String query, {
    int limit = 20,
    bool includeVideos = false,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || limit <= 0) return [];
    final uri = Uri.tryParse(trimmed);
    if (uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        (uri.host == 'youtu.be' ||
            uri.host == 'youtube.com' ||
            uri.host.endsWith('.youtube.com'))) {
      final id = VideoId.parseVideoId(trimmed);
      if (id != null) return _lookupVideo(id);
    }
    if (!includeVideos) return _searchCatalogSongs(trimmed, limit: limit);
    final results = await Future.wait([
      _searchCatalogSongs(trimmed, limit: limit),
      _fallbackSearch(trimmed, limit: limit),
    ]);
    return mergeRecordings(results[0], results[1], limit: limit);
  }

  static List<TrackModel> mergeRecordings(
    List<TrackModel> songs,
    List<TrackModel> videos, {
    required int limit,
  }) {
    final seen = <String>{};
    final merged = <TrackModel>[];
    // Keep song matches prominent and reserve space for live and alternate uploads.
    for (var i = 0; i < songs.length || i < videos.length; i++) {
      for (final item in [
        if (i < songs.length) songs[i],
        if (i < videos.length) videos[i],
      ]) {
        if (merged.length >= limit) return merged;
        if (seen.add(item.id)) merged.add(item);
      }
    }
    return merged;
  }

  Future<List<TrackModel>> _searchCatalogSongs(
    String trimmed, {
    required int limit,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _searchUrl,
        data: {
          'context': {
            'client': {
              'clientName': 'WEB_REMIX',
              'clientVersion': '1.20241101.01.00',
              'hl': 'pt',
              'gl': 'BR',
            },
          },
          'query': trimmed,
          'params': _songsFilterParams,
        },
      );

      final data = response.data;
      if (data != null) {
        final parsed = parseSearchResponse(data, limit: limit);
        if (parsed.isNotEmpty) {
          return parsed;
        }
      }
    } catch (_) {
      // Fall through to youtube_explode_dart search.
    }

    return [];
  }

  Future<List<AlbumModel>> searchAlbums(String query, {int limit = 15}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _searchUrl,
        data: {
          'context': {
            'client': {
              'clientName': 'WEB_REMIX',
              'clientVersion': '1.20241101.01.00',
              'hl': 'pt',
              'gl': 'BR',
            },
          },
          'query': trimmed,
          'params': _albumsFilterParams,
        },
      );
      final data = response.data;
      if (data == null) return [];
      final items = <Map<String, dynamic>>[];
      _collectResponsiveItems(data, items);

      final albums = <AlbumModel>[];
      final seen = <String>{};
      for (final item in items) {
        if (albums.length >= limit) break;
        final browseId = _extractBrowseId(item);
        if (browseId == null || !seen.add(browseId)) continue;
        final cols = item['flexColumns'];
        if (cols is! List || cols.isEmpty) continue;
        final title = _joinRuns(_extractRunsFromFlexColumn(cols[0])).trim();
        if (title.isEmpty) continue;

        String artist = 'Artista desconhecido';
        String? year;
        if (cols.length > 1) {
          final parts = _splitMetaRuns(_extractRunsFromFlexColumn(cols[1]));
          for (final p in parts) {
            final lower = p.toLowerCase();
            if (lower == 'album' ||
                lower == 'álbum' ||
                lower == 'single' ||
                lower == 'ep') {
              continue;
            }
            if (RegExp(r'^\d{4}$').hasMatch(p)) {
              year ??= p;
            } else if (artist == 'Artista desconhecido') {
              artist = p;
            }
          }
        }
        albums.add(
          AlbumModel(
            id: browseId,
            title: title,
            artist: artist,
            year: year,
            thumbnailUrl: _extractBestThumbnail(item['thumbnail']),
          ),
        );
      }
      return albums;
    } catch (_) {
      return [];
    }
  }

  Future<List<ArtistModel>> searchArtists(
    String query, {
    int limit = 15,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _searchUrl,
        data: {
          'context': {
            'client': {
              'clientName': 'WEB_REMIX',
              'clientVersion': '1.20241101.01.00',
              'hl': 'pt',
              'gl': 'BR',
            },
          },
          'query': trimmed,
          'params': _artistsFilterParams,
        },
      );
      final data = response.data;
      if (data == null) return [];
      final items = <Map<String, dynamic>>[];
      _collectResponsiveItems(data, items);

      final artists = <ArtistModel>[];
      final seen = <String>{};
      for (final item in items) {
        if (artists.length >= limit) break;
        final browseId = _extractBrowseId(item);
        if (browseId == null || !seen.add(browseId)) continue;
        final cols = item['flexColumns'];
        if (cols is! List || cols.isEmpty) continue;
        final name = _joinRuns(_extractRunsFromFlexColumn(cols[0])).trim();
        if (name.isEmpty) continue;
        String? subtitle;
        if (cols.length > 1) {
          subtitle = _joinRuns(_extractRunsFromFlexColumn(cols[1])).trim();
        }
        artists.add(
          ArtistModel(
            id: browseId,
            name: name,
            subtitle: subtitle,
            thumbnailUrl: _extractBestThumbnail(item['thumbnail']),
          ),
        );
      }
      return artists;
    } catch (_) {
      return [];
    }
  }

  Future<AlbumDetailData?> getAlbumDetail(String browseId) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _browseUrl,
        data: {
          'context': {
            'client': {
              'clientName': 'WEB_REMIX',
              'clientVersion': '1.20241101.01.00',
              'hl': 'pt',
              'gl': 'BR',
            },
          },
          'browseId': browseId,
        },
      );
      final data = response.data;
      if (data == null) return null;

      final header =
          _findFirstMap(data, 'musicResponsiveHeaderRenderer') ??
          _findFirstMap(data, 'musicDetailHeaderRenderer');
      final title = _joinRuns((header?['title']?['runs'] as List?) ?? const [])
          .trim();
      final strapParts = _splitMetaRuns(
        (header?['straplineTextOne']?['runs'] as List?) ??
            (header?['subtitle']?['runs'] as List?) ??
            const [],
      );
      final subParts = _splitMetaRuns(
        (header?['subtitle']?['runs'] as List?) ?? const [],
      );
      String artist = strapParts.isNotEmpty
          ? strapParts.first
          : (subParts.length > 1 ? subParts[1] : 'Artista desconhecido');
      if (artist.toLowerCase() == 'álbum' || artist.toLowerCase() == 'album') {
        artist = subParts.length > 1 ? subParts[1] : 'Artista desconhecido';
      }
      String? year;
      for (final p in subParts) {
        if (RegExp(r'^\d{4}$').hasMatch(p)) {
          year = p;
          break;
        }
      }
      final thumbUrl = _extractBestThumbnail(header?['thumbnail']);

      final items = <Map<String, dynamic>>[];
      _collectResponsiveItems(data, items);
      final tracks = <TrackModel>[];
      final seen = <String>{};
      for (final item in items) {
        final raw = _parseResponsiveItem(item);
        if (raw != null && seen.add(raw.id)) {
          tracks.add(
            raw.copyWith(
              artist: raw.artist == 'Artista desconhecido'
                  ? artist
                  : raw.artist,
              album: title.isNotEmpty ? title : raw.album,
              thumbnailUrl: raw.thumbnailUrl ?? thumbUrl,
            ),
          );
        }
      }

      return AlbumDetailData(
        album: AlbumModel(
          id: browseId,
          title: title.isNotEmpty ? title : 'Álbum',
          artist: artist,
          year: year,
          thumbnailUrl: thumbUrl,
        ),
        tracks: tracks,
      );
    } catch (_) {
      return null;
    }
  }

  Future<ArtistDetailData?> getArtistDetail(String browseId) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _browseUrl,
        data: {
          'context': {
            'client': {
              'clientName': 'WEB_REMIX',
              'clientVersion': '1.20241101.01.00',
              'hl': 'pt',
              'gl': 'BR',
            },
          },
          'browseId': browseId,
        },
      );
      final data = response.data;
      if (data == null) return null;

      final header =
          _findFirstMap(data, 'musicImmersiveHeaderRenderer') ??
          _findFirstMap(data, 'musicVisualHeaderRenderer');
      final name = _joinRuns((header?['title']?['runs'] as List?) ?? const [])
          .trim();
      final sub = _joinRuns(
        (header?['monthlyListenerCount']?['runs'] as List?) ??
            (header?['subscriptionButton']?['subscribeButtonRenderer']?['subscriberCountText']?['runs']
                as List?) ??
            const [],
      ).trim();
      final thumbUrl = _extractBestThumbnail(header?['thumbnail']);

      final items = <Map<String, dynamic>>[];
      _collectResponsiveItems(data, items);
      final topSongs = <TrackModel>[];
      final seenSongs = <String>{};
      for (final item in items) {
        if (topSongs.length >= 10) break;
        final track = _parseResponsiveItem(item);
        if (track != null && seenSongs.add(track.id)) {
          topSongs.add(track);
        }
      }

      if (topSongs.length < 10) {
        final shelf = _findFirstMap(data, 'musicShelfRenderer');
        final moreBrowseId =
            shelf?['bottomEndpoint']?['browseEndpoint']?['browseId'] as String?;
        if (moreBrowseId != null && moreBrowseId.isNotEmpty) {
          try {
            final moreResponse = await _dio.post<Map<String, dynamic>>(
              _browseUrl,
              data: {
                'context': {
                  'client': {
                    'clientName': 'WEB_REMIX',
                    'clientVersion': '1.20241101.01.00',
                    'hl': 'pt',
                    'gl': 'BR',
                  },
                },
                'browseId': moreBrowseId,
              },
            );
            final moreData = moreResponse.data;
            if (moreData != null) {
              final moreItems = <Map<String, dynamic>>[];
              _collectResponsiveItems(moreData, moreItems);
              for (final item in moreItems) {
                if (topSongs.length >= 10) break;
                final track = _parseResponsiveItem(item);
                if (track != null && seenSongs.add(track.id)) {
                  topSongs.add(track);
                }
              }
            }
          } catch (_) {
            // Keep existing topSongs if expanding shelf fails.
          }
        }
      }

      if (topSongs.length < 10 && name.isNotEmpty) {
        final normalizedArtist = normalizeArtistName(name);
        final searched = await searchSongs(name, limit: 15);
        for (final track in searched) {
          if (topSongs.length >= 10) break;
          final candidateArtist = normalizeArtistName(track.artist);
          final candidatePrimary = normalizeArtistName(
            extractPrimaryArtist(track.artist),
          );
          final matches =
              candidateArtist.contains(normalizedArtist) ||
              normalizedArtist.contains(candidatePrimary);
          if (matches && seenSongs.add(track.id)) {
            topSongs.add(track);
          }
        }
      }

      final twoRowItems = <Map<String, dynamic>>[];
      _collectTwoRowItems(data, twoRowItems);
      final albums = <AlbumModel>[];
      final seenAlbums = <String>{};
      for (final card in twoRowItems) {
        if (albums.length >= 20) break;
        final nav = card['navigationEndpoint']?['browseEndpoint'];
        final id = nav?['browseId'] as String?;
        if (id == null || !id.startsWith('MPREb_') || !seenAlbums.add(id)) {
          continue;
        }
        final albumTitle = _joinRuns(
          (card['title']?['runs'] as List?) ?? const [],
        ).trim();
        final subtitleParts = _splitMetaRuns(
          (card['subtitle']?['runs'] as List?) ?? const [],
        );
        String? year;
        for (final p in subtitleParts) {
          if (RegExp(r'^\d{4}$').hasMatch(p)) year = p;
        }
        albums.add(
          AlbumModel(
            id: id,
            title: albumTitle.isNotEmpty ? albumTitle : 'Álbum',
            artist: name.isNotEmpty ? name : 'Artista',
            year: year,
            thumbnailUrl: _extractBestThumbnail(card['thumbnailRenderer']),
          ),
        );
      }

      return ArtistDetailData(
        artist: ArtistModel(
          id: browseId,
          name: name.isNotEmpty ? name : 'Artista',
          subtitle: sub.isNotEmpty ? sub : null,
          thumbnailUrl: thumbUrl,
        ),
        topSongs: topSongs,
        albums: albums,
      );
    } catch (_) {
      return null;
    }
  }

  Future<ArtistDetailData?> getArtistDetailByName(String artistName) async {
    final extracted = extractPrimaryArtist(artistName).trim();
    final primary = extracted.isNotEmpty ? extracted : artistName.trim();
    if (primary.isEmpty) return null;

    final artists = await searchArtists(primary, limit: 5);
    if (artists.isEmpty) return null;

    final targetNorm = normalizeArtistName(primary);
    final chosen = artists.firstWhere(
      (a) => normalizeArtistName(a.name) == targetNorm,
      orElse: () => artists.first,
    );
    return getArtistDetail(chosen.id);
  }

  static String? _extractBrowseId(Map<String, dynamic> renderer) {
    final nav = renderer['navigationEndpoint']?['browseEndpoint'];
    if (nav is Map<String, dynamic>) {
      return nav['browseId'] as String?;
    }
    return null;
  }

  static Map<String, dynamic>? _findFirstMap(dynamic node, String key) {
    if (node is Map<String, dynamic>) {
      if (node[key] is Map<String, dynamic>) {
        return node[key] as Map<String, dynamic>;
      }
      for (final value in node.values) {
        final found = _findFirstMap(value, key);
        if (found != null) return found;
      }
    } else if (node is List) {
      for (final item in node) {
        final found = _findFirstMap(item, key);
        if (found != null) return found;
      }
    }
    return null;
  }

  static void _collectTwoRowItems(
    dynamic node,
    List<Map<String, dynamic>> out,
  ) {
    if (node is Map<String, dynamic>) {
      final renderer = node['musicTwoRowItemRenderer'];
      if (renderer is Map<String, dynamic>) {
        out.add(renderer);
        return;
      }
      for (final value in node.values) {
        _collectTwoRowItems(value, out);
      }
    } else if (node is List) {
      for (final entry in node) {
        _collectTwoRowItems(entry, out);
      }
    }
  }

  /// Exposed for unit testing InnerTube parsing with fixtures.
  static List<TrackModel> parseSearchResponse(
    Map<String, dynamic> json, {
    int limit = 15,
  }) {
    final results = <TrackModel>[];
    final items = <Map<String, dynamic>>[];
    _collectResponsiveItems(json, items);

    final seen = <String>{};
    for (final item in items) {
      if (results.length >= limit) break;
      final track = _parseResponsiveItem(item);
      if (track != null && seen.add(track.id)) {
        results.add(track);
      }
    }
    return results;
  }

  static void _collectResponsiveItems(
    dynamic node,
    List<Map<String, dynamic>> out,
  ) {
    if (node is Map<String, dynamic>) {
      final renderer = node['musicResponsiveListItemRenderer'];
      if (renderer is Map<String, dynamic>) {
        out.add(renderer);
        return;
      }
      for (final value in node.values) {
        _collectResponsiveItems(value, out);
      }
    } else if (node is List) {
      for (final entry in node) {
        _collectResponsiveItems(entry, out);
      }
    }
  }

  static TrackModel? _parseResponsiveItem(Map<String, dynamic> renderer) {
    final playlistItemData = renderer['playlistItemData'];
    String? videoId;
    if (playlistItemData is Map<String, dynamic>) {
      videoId = playlistItemData['videoId'] as String?;
    }
    videoId ??= _extractVideoIdFromOverlay(renderer['overlay']);
    if (videoId == null || videoId.isEmpty) return null;

    final flexColumns = renderer['flexColumns'];
    if (flexColumns is! List || flexColumns.isEmpty) return null;

    final titleRuns = _extractRunsFromFlexColumn(flexColumns[0]);
    final title = _joinRuns(titleRuns).trim();
    if (title.isEmpty) return null;

    String artist = 'Artista desconhecido';
    String? album;
    int durationMs = 0;

    if (flexColumns.length > 1) {
      final metaRuns = _extractRunsFromFlexColumn(flexColumns[1]);
      final metaParts = _splitMetaRuns(metaRuns);

      for (final part in metaParts) {
        final lower = part.toLowerCase();
        if (lower == 'song' ||
            lower == 'música' ||
            lower == 'video' ||
            lower == 'vídeo' ||
            lower == 'single' ||
            lower == 'ep') {
          continue;
        }
        final parsedDur = _parseDurationMs(part);
        if (parsedDur > 0 && durationMs == 0) {
          durationMs = parsedDur;
          continue;
        }
        if (part.contains('visualizaç') ||
            part.contains('plays') ||
            part.contains('reproduç') ||
            part.contains('views')) {
          continue;
        }
        if (artist == 'Artista desconhecido') {
          artist = part;
        } else {
          album ??= part;
        }
      }
    }

    final thumbUrl = _extractBestThumbnail(renderer['thumbnail']);

    return TrackModel(
      id: videoId,
      title: title,
      artist: artist,
      album: album,
      durationMs: durationMs,
      thumbnailUrl: thumbUrl,
    );
  }

  static String? _extractVideoIdFromOverlay(dynamic overlay) {
    if (overlay is! Map<String, dynamic>) return null;
    try {
      final playEndpoint =
          overlay['musicItemThumbnailOverlayRenderer']['content']['musicPlayButtonRenderer']['playNavigationEndpoint']['watchEndpoint'];
      if (playEndpoint is Map<String, dynamic>) {
        return playEndpoint['videoId'] as String?;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static List<dynamic> _extractRunsFromFlexColumn(dynamic column) {
    if (column is! Map<String, dynamic>) return const [];
    final colRenderer = column['musicResponsiveListItemFlexColumnRenderer'];
    if (colRenderer is! Map<String, dynamic>) return const [];
    final text = colRenderer['text'];
    if (text is! Map<String, dynamic>) return const [];
    final runs = text['runs'];
    return runs is List ? runs : const [];
  }

  static String _joinRuns(List<dynamic> runs) {
    final buffer = StringBuffer();
    for (final run in runs) {
      if (run is Map<String, dynamic> && run['text'] is String) {
        buffer.write(run['text'] as String);
      }
    }
    return buffer.toString();
  }

  static List<String> _splitMetaRuns(List<dynamic> runs) {
    final parts = <String>[];
    final current = StringBuffer();
    for (final run in runs) {
      if (run is! Map<String, dynamic>) continue;
      final t = (run['text'] as String?) ?? '';
      if (t.trim() == '•' || t.trim() == '·') {
        final value = current.toString().trim();
        if (value.isNotEmpty) parts.add(value);
        current.clear();
      } else {
        current.write(t);
      }
    }
    final last = current.toString().trim();
    if (last.isNotEmpty) parts.add(last);
    return parts;
  }

  static int _parseDurationMs(String text) {
    final trimmed = text.trim();
    if (!RegExp(r'^\d{1,2}(:\d{2}){1,2}$').hasMatch(trimmed)) return 0;
    final segments = trimmed.split(':').map(int.parse).toList();
    if (segments.length == 2) {
      return (segments[0] * 60 + segments[1]) * 1000;
    }
    if (segments.length == 3) {
      return (segments[0] * 3600 + segments[1] * 60 + segments[2]) * 1000;
    }
    return 0;
  }

  static String? _extractBestThumbnail(dynamic thumbnail) {
    if (thumbnail is! Map<String, dynamic>) return null;
    try {
      final list =
          thumbnail['musicThumbnailRenderer']['thumbnail']['thumbnails']
              as List<dynamic>;
      if (list.isEmpty) return null;
      Map<String, dynamic>? best;
      var bestWidth = -1;
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          final w = (item['width'] as num?)?.toInt() ?? 0;
          if (w >= bestWidth) {
            bestWidth = w;
            best = item;
          }
        }
      }
      final url = best?['url'] as String?;
      if (url == null || url.isEmpty) return null;
      return upgradeArtworkUrl(url, targetSize: 1080);
    } catch (_) {
      return null;
    }
  }

  Future<List<TrackModel>> _lookupVideo(String id) async {
    final ownsClient = _fallbackYt == null;
    final yt = _fallbackYt ?? YoutubeExplode();
    try {
      final video = await yt.videos
          .get(id)
          .timeout(const Duration(seconds: 12));
      return [_videoTrack(video)];
    } catch (_) {
      return [];
    } finally {
      if (ownsClient) yt.close();
    }
  }

  static TrackModel _videoTrack(Video video) => TrackModel(
    id: video.id.value,
    title: video.title,
    artist: video.author,
    durationMs: video.duration?.inMilliseconds ?? 0,
    thumbnailUrl: video.thumbnails.highResUrl,
  );

  Future<List<TrackModel>> _fallbackSearch(
    String query, {
    required int limit,
  }) async {
    final ownsClient = _fallbackYt == null;
    final yt = _fallbackYt ?? YoutubeExplode();
    try {
      final videos = await yt.search
          .search(query)
          .timeout(const Duration(seconds: 12));
      return videos.take(limit).map(_videoTrack).toList();
    } catch (_) {
      return [];
    } finally {
      if (ownsClient) {
        yt.close();
      }
    }
  }
}
