import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:dio/dio.dart';

import '../models/spotify_track.dart';

abstract class PlaylistImportSource {
  Future<SpotifyPlaylistPayload> fetchPublicPlaylist(String urlOrId);
  SpotifyPlaylistPayload parseCsvExport(String csvContent, String playlistName);
}

class SpotifyPlaylistSource implements PlaylistImportSource {
  final Dio _dio;

  SpotifyPlaylistSource({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'User-Agent':
                      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
                  'Accept-Language': 'pt-BR,pt;q=0.9,en-US;q=0.8,en;q=0.7',
                },
              ),
            );

  /// Extracts a 22-character Spotify playlist ID from URL, URI, or raw ID.
  static String? extractPlaylistId(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    final urlMatch = RegExp(r'playlist[/:]([a-zA-Z0-9]{15,30})').firstMatch(trimmed);
    if (urlMatch != null) {
      return urlMatch.group(1);
    }

    if (RegExp(r'^[a-zA-Z0-9]{22}$').hasMatch(trimmed)) {
      return trimmed;
    }
    return null;
  }

  @override
  Future<SpotifyPlaylistPayload> fetchPublicPlaylist(String urlOrId) async {
    final playlistId = extractPlaylistId(urlOrId);
    if (playlistId == null) {
      throw ArgumentError(
        'Link ou ID de playlist do Spotify inválido. Ex.: https://open.spotify.com/playlist/...',
      );
    }

    final embedUrl = 'https://open.spotify.com/embed/playlist/$playlistId';
    final response = await _dio.get<String>(
      embedUrl,
      options: Options(responseType: ResponseType.plain),
    );
    final html = response.data ?? '';
    if (html.isEmpty) {
      throw StateError('Resposta vazia ao carregar a playlist do Spotify.');
    }

    return parseEmbedHtml(html, playlistId);
  }

  /// Pure HTML parser exposed for unit testing with saved fixtures.
  static SpotifyPlaylistPayload parseEmbedHtml(
    String html,
    String playlistId,
  ) {
    final match = RegExp(
      r'<script[^>]*id="__NEXT_DATA__"[^>]*>(.*?)</script>',
      dotAll: true,
    ).firstMatch(html);

    if (match == null || match.group(1) == null) {
      throw StateError(
        'Não foi possível encontrar os dados da playlist pública. '
        'Verifique se ela é pública ou use a importação via CSV.',
      );
    }

    final decoded = jsonDecode(match.group(1)!) as Map<String, dynamic>;
    final entity = decoded['props']?['pageProps']?['state']?['data']?['entity']
        as Map<String, dynamic>?;

    if (entity == null) {
      throw StateError('Estrutura inesperada no embed do Spotify.');
    }

    final name = (entity['name'] as String?)?.trim();
    final description = (entity['description'] as String?)?.trim();
    final coverArt = entity['coverArt']?['sources'];
    String? coverUrl;
    if (coverArt is List && coverArt.isNotEmpty) {
      final first = coverArt.first;
      if (first is Map<String, dynamic>) {
        coverUrl = first['url'] as String?;
      }
    }

    final rawTrackList = entity['trackList'];
    if (rawTrackList is! List || rawTrackList.isEmpty) {
      final label = (name != null && name.isNotEmpty) ? '"$name"' : 'Esta playlist';
      throw StateError(
        '$label é personalizada ou privada e o Spotify não libera as faixas pelo link público '
        '(comum em "Top Songs / Wrapped"). Exporte um CSV pelo Exportify/TuneMyMusic e use a aba Arquivo CSV.',
      );
    }

    final tracks = <SpotifyTrackItem>[];
    for (final entry in rawTrackList) {
      if (entry is! Map<String, dynamic>) continue;
      final title = (entry['title'] as String?)?.trim() ?? '';
      if (title.isEmpty) continue;
      final subtitle = (entry['subtitle'] as String?)?.replaceAll('\u00A0', ' ').trim() ?? '';
      final duration = (entry['duration'] as num?)?.toInt() ?? 0;
      final uri = (entry['uri'] as String?)?.trim();

      tracks.add(
        SpotifyTrackItem(
          title: title,
          artist: subtitle.isEmpty ? 'Artista desconhecido' : subtitle,
          durationMs: duration,
          spotifyUri: uri,
        ),
      );
    }

    if (tracks.isEmpty) {
      throw StateError('Nenhuma faixa válida encontrada na playlist.');
    }

    return SpotifyPlaylistPayload(
      externalId: 'spotify:playlist:$playlistId',
      name: (name != null && name.isNotEmpty) ? name : 'Playlist Spotify',
      description: description,
      coverUrl: coverUrl,
      tracks: tracks,
    );
  }

  /// Parses Exportify, TuneMyMusic, or Soundiiz CSV exports into tracks.
  @override
  SpotifyPlaylistPayload parseCsvExport(
    String csvContent,
    String playlistName,
  ) {
    final cleaned = csvContent.replaceFirst('\uFEFF', '').trim();
    if (cleaned.isEmpty) {
      throw const FormatException('Arquivo CSV vazio.');
    }

    final rows = const CsvDecoder(skipEmptyLines: true).convert(cleaned);
    if (rows.length < 2) {
      throw const FormatException(
        'O CSV precisa conter cabeçalho e pelo menos uma música.',
      );
    }

    final headers = rows.first
        .map((cell) => cell.toString().trim().toLowerCase())
        .toList();

    final titleIdx = _findHeaderIndex(headers, [
      'track name',
      'title',
      'song',
      'name',
      'música',
      'titulo',
      'título',
    ]);
    final artistIdx = _findHeaderIndex(headers, [
      'artist name(s)',
      'artist name',
      'artists',
      'artist',
      'artista',
      'artistas',
    ]);
    final durationIdx = _findHeaderIndex(headers, [
      'duration (ms)',
      'track duration (ms)',
      'duration_ms',
      'duration',
      'duração',
    ]);
    final uriIdx = _findHeaderIndex(headers, [
      'track uri',
      'spotify uri',
      'uri',
      'isrc',
    ]);

    if (titleIdx < 0 || artistIdx < 0) {
      throw const FormatException(
        'Colunas obrigatórias não encontradas. Use um CSV do Exportify, TuneMyMusic ou Soundiiz.',
      );
    }

    final tracks = <SpotifyTrackItem>[];
    for (var i = 1; i < rows.length; i++) {
      final row = rows[i];
      if (row.length <= titleIdx || row.length <= artistIdx) continue;
      final title = row[titleIdx].toString().trim();
      final artist = row[artistIdx].toString().replaceAll(';', ', ').trim();
      if (title.isEmpty) continue;

      int durationMs = 0;
      if (durationIdx >= 0 && row.length > durationIdx) {
        final rawDur = row[durationIdx].toString().trim();
        durationMs = _parseCsvDurationMs(rawDur, headers[durationIdx]);
      }

      String? uri;
      if (uriIdx >= 0 && row.length > uriIdx) {
        final rawUri = row[uriIdx].toString().trim();
        if (rawUri.isNotEmpty) uri = rawUri;
      }

      tracks.add(
        SpotifyTrackItem(
          title: title,
          artist: artist.isEmpty ? 'Artista desconhecido' : artist,
          durationMs: durationMs,
          spotifyUri: uri,
        ),
      );
    }

    if (tracks.isEmpty) {
      throw const FormatException('Nenhuma faixa válida encontrada no CSV.');
    }

    final slug = playlistName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');

    return SpotifyPlaylistPayload(
      externalId: 'spotify:csv:${slug.isEmpty ? 'imported' : slug}',
      name: playlistName.trim().isEmpty ? 'Playlist Importada' : playlistName.trim(),
      tracks: tracks,
    );
  }

  static int _findHeaderIndex(List<String> headers, List<String> candidates) {
    for (final candidate in candidates) {
      final exact = headers.indexOf(candidate);
      if (exact >= 0) return exact;
    }
    for (final candidate in candidates) {
      final partial = headers.indexWhere((h) => h.contains(candidate));
      if (partial >= 0) return partial;
    }
    return -1;
  }

  static int _parseCsvDurationMs(String raw, String headerName) {
    if (raw.isEmpty) return 0;
    final asInt = int.tryParse(raw);
    if (asInt != null) {
      // If header explicitly indicates ms or value is clearly milliseconds
      if (headerName.contains('ms') || asInt > 10000) {
        return asInt;
      }
      return asInt * 1000;
    }
    if (RegExp(r'^\d{1,2}(:\d{2}){1,2}$').hasMatch(raw)) {
      final parts = raw.split(':').map(int.parse).toList();
      if (parts.length == 2) return (parts[0] * 60 + parts[1]) * 1000;
      if (parts.length == 3) return (parts[0] * 3600 + parts[1] * 60 + parts[2]) * 1000;
    }
    return 0;
  }
}
