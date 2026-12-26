import 'dart:convert';

import '../../core/utils/string_similarity.dart';
import '../../data/models/ai_recommendations.dart';
import '../../data/models/playlist.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/sources/openrouter_client.dart';
import '../../data/sources/ytm_innertube_client.dart';

class AiRecommendationService {
  static const String _homeCacheKey = 'home_feed';
  static const Duration _homeCacheTtl = Duration(hours: 6);
  static const Duration _playlistCacheTtl = Duration(hours: 12);

  final OpenRouterClient _openRouter;
  final MusicSearchClient _musicSearch;
  final LibraryRepository _repository;

  AiRecommendationService({
    required this._openRouter,
    required this._musicSearch,
    required this._repository,
  });

  Future<String> _buildTasteProfile() async {
    final history = await _repository.getRecentHistory(limit: 18);
    final liked = await _repository.getLikedTracksSnapshot(limit: 18);
    final playlists = await _repository.getPlaylistsSnapshot();

    final buffer = StringBuffer();
    if (history.isNotEmpty) {
      buffer.writeln('Histórico recente:');
      for (final t in history.take(12)) {
        buffer.writeln('- ${t.title} — ${t.artist}');
      }
    }
    if (liked.isNotEmpty) {
      buffer.writeln('Músicas curtidas:');
      for (final t in liked.take(12)) {
        buffer.writeln('- ${t.title} — ${t.artist}');
      }
    }
    if (playlists.isNotEmpty) {
      buffer.writeln('Playlists do usuário:');
      for (final p in playlists.take(8)) {
        final sampleTracks = await _repository.getPlaylistTracks(p.id);
        final preview = sampleTracks
            .take(5)
            .map((t) => '${t.title} (${t.artist})')
            .join(', ');
        buffer.writeln('- ${p.name}: $preview');
      }
    }

    if (buffer.isEmpty) {
      return 'Novo usuário sem histórico ainda. Sugira um mix eclético de pop atual, indie, eletrônica leve e música brasileira popular.';
    }
    return buffer.toString();
  }

  Future<AiHomeFeed> getPersonalizedHome({bool forceRefresh = false}) async {
    if (!await _repository.getAiRecommendationsEnabled()) {
      return AiHomeFeed(
        headline: '',
        mixes: const [],
        discoverTracks: const [],
        modelUsed: 'disabled',
        generatedAt: DateTime.now(),
      );
    }

    if (!forceRefresh) {
      final cached = await _repository.getAiCache(
        _homeCacheKey,
        maxAge: _homeCacheTtl,
      );
      if (cached != null) {
        try {
          return AiHomeFeed.fromJson(
            jsonDecode(cached) as Map<String, dynamic>,
          );
        } catch (_) {
          // Regenerate if cache is corrupt.
        }
      }
    }

    final taste = await _buildTasteProfile();
    const systemPrompt =
        'Você é o curador musical de um app estilo Spotify chamado LumaAudio. '
        'Responda EXCLUSIVAMENTE em JSON válido, sem texto extra e sem markdown.';

    final userPrompt = '''
Analise o perfil musical do usuário abaixo e gere recomendações personalizadas para a tela inicial em português do Brasil.

$taste

Retorne EXATAMENTE este formato JSON:
{
  "headline": "frase curta personalizada",
  "mixes": [
    {
      "title": "nome curto do mix",
      "subtitle": "descrição de 4-6 palavras",
      "mood": "pop|rock|chill|treino|foco|br|indie",
      "songs": [
        {"title": "nome exato da música", "artist": "nome do artista"}
      ]
    }
  ],
  "discover": [
    {"title": "nome exato da música", "artist": "nome do artista"}
  ]
}
Regras:
- Crie exatamente 3 mixes com 4 músicas reais e conhecidas cada.
- Crie exatamente 6 músicas reais em "discover".
- Não invente músicas; use músicas que existem no YouTube Music.
''';

    final json = await _openRouter.completeJson(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
    );

    final rawMixes = json['mixes'] as List? ?? const [];
    final mixes = <AiMixModel>[];
    for (final rawMix in rawMixes.take(3)) {
      if (rawMix is! Map<String, dynamic>) continue;
      final songs = rawMix['songs'] as List? ?? const [];
      final resolved = await _resolveSuggestedSongs(songs, limit: 4);
      if (resolved.isNotEmpty) {
        mixes.add(
          AiMixModel(
            title: (rawMix['title'] as String? ?? 'Mix para você').trim(),
            subtitle: (rawMix['subtitle'] as String? ?? '').trim(),
            mood: (rawMix['mood'] as String? ?? 'pop').trim(),
            tracks: resolved,
          ),
        );
      }
    }

    final rawDiscover = json['discover'] as List? ?? const [];
    final discoverTracks = await _resolveSuggestedSongs(rawDiscover, limit: 6);

    final feed = AiHomeFeed(
      headline: (json['headline'] as String? ?? 'Feito para você').trim(),
      mixes: mixes,
      discoverTracks: discoverTracks,
      modelUsed: _openRouter.lastUsedModel ?? 'openrouter/free',
      generatedAt: DateTime.now(),
    );

    if (feed.mixes.isNotEmpty || feed.discoverTracks.isNotEmpty) {
      await _repository.setAiCache(_homeCacheKey, jsonEncode(feed.toJson()));
    }
    return feed;
  }

  Future<PlaylistModel> createCustomAiPlaylist({
    required String prompt,
  }) async {
    if (!await _repository.getAiRecommendationsEnabled()) {
      throw StateError(
        'AI recommendations are disabled. Enable opt-in AI in Settings first.',
      );
    }

    final taste = await _buildTasteProfile();
    const systemPrompt =
        'Você é um DJ e curador musical do LumaAudio. '
        'Responda EXCLUSIVAMENTE em JSON válido, sem texto extra e sem markdown.';

    final userPrompt = '''
O usuário pediu uma playlist personalizada com o tema: "$prompt"

Contexto de gosto do usuário:
$taste

Retorne EXATAMENTE este JSON:
{
  "name": "Nome criativo e curto da playlist",
  "description": "Descrição de até 12 palavras",
  "songs": [
    {"title": "nome exato da música", "artist": "nome do artista"}
  ]
}
Regras: gere exatamente 10 músicas reais e conhecidas que combinem perfeitamente com o pedido.
''';

    final json = await _openRouter.completeJson(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
    );

    final name = (json['name'] as String? ?? prompt).trim();
    final description = (json['description'] as String?)?.trim();
    final songs = json['songs'] as List? ?? const [];
    final resolvedTracks = await _resolveSuggestedSongs(songs, limit: 10);

    final playlist = await _repository.createLocalPlaylist(
      name: name.isEmpty ? 'Mix IA' : name,
      description: description ?? 'Criada com IA • ${prompt.trim()}',
      coverUrl: resolvedTracks.isNotEmpty
          ? resolvedTracks.first.thumbnailUrl
          : null,
    );

    for (var i = 0; i < resolvedTracks.length; i++) {
      await _repository.addTrackToPlaylist(
        playlist.id,
        resolvedTracks[i],
        position: i,
      );
    }

    return (await _repository.getPlaylistById(playlist.id)) ?? playlist;
  }

  Future<List<TrackModel>> getPlaylistSuggestions(
    String playlistId, {
    bool forceRefresh = false,
  }) async {
    if (!await _repository.getAiRecommendationsEnabled()) {
      return const [];
    }

    final cacheKey = 'playlist_rec:$playlistId';
    final playlist = await _repository.getPlaylistById(playlistId);
    if (playlist == null) return const [];

    final existingTracks = await _repository.getPlaylistTracks(playlistId);
    final existingIds = existingTracks.map((t) => t.id).toSet();
    final existingNormTitles =
        existingTracks.map((t) => normalizeTrackTitle(t.title)).toSet();

    if (!forceRefresh) {
      final cached = await _repository.getAiCache(
        cacheKey,
        maxAge: _playlistCacheTtl,
      );
      if (cached != null) {
        try {
          final decoded = decodeTrackList(jsonDecode(cached) as List<dynamic>);
          return decoded
              .where((t) =>
                  !existingIds.contains(t.id) &&
                  !existingNormTitles.contains(normalizeTrackTitle(t.title)))
              .toList();
        } catch (_) {
          // Regenerate if cache is corrupt.
        }
      }
    }

    final trackLines = existingTracks
        .take(25)
        .map((t) => '- ${t.title} — ${t.artist}')
        .join('\n');

    const systemPrompt =
        'Você é o motor de recomendação de playlists do LumaAudio. '
        'Responda EXCLUSIVAMENTE em JSON válido, sem texto extra e sem markdown.';

    final userPrompt = '''
Playlist: "${playlist.name}"
Faixas atuais:
${trackLines.isEmpty ? '(vazia ainda)' : trackLines}

Sugira 6 músicas reais que combinem com a vibe desta playlist e que NÃO estejam na lista acima.
Retorne EXATAMENTE este JSON:
{
  "songs": [
    {"title": "nome exato da música", "artist": "nome do artista"}
  ]
}
''';

    final json = await _openRouter.completeJson(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
    );

    final rawSongs = json['songs'] as List? ?? const [];
    final resolved = await _resolveSuggestedSongs(
      rawSongs,
      limit: 6,
      excludeIds: existingIds,
      excludeNormTitles: existingNormTitles,
    );

    if (resolved.isNotEmpty) {
      await _repository.setAiCache(
        cacheKey,
        jsonEncode(encodeTrackList(resolved)),
      );
    }
    return resolved;
  }

  Future<List<TrackModel>> _resolveSuggestedSongs(
    List<dynamic> rawSongs, {
    required int limit,
    Set<String> excludeIds = const {},
    Set<String> excludeNormTitles = const {},
  }) async {
    final results = <TrackModel>[];
    final seenIds = <String>{...excludeIds};
    final seenTitles = <String>{...excludeNormTitles};

    for (final entry in rawSongs) {
      if (results.length >= limit) break;
      if (entry is! Map<String, dynamic>) continue;
      final suggestion = AiSongSuggestion.fromJson(entry);
      if (suggestion.title.isEmpty) continue;

      final normTitle = normalizeTrackTitle(suggestion.title);
      if (seenTitles.contains(normTitle)) continue;

      final query = '${suggestion.title} ${suggestion.artist}'.trim();
      final candidates = await _musicSearch.searchSongs(query, limit: 6);
      if (candidates.isEmpty) continue;

      TrackModel? picked;
      var bestScore = -1.0;
      for (final c in candidates) {
        if (seenIds.contains(c.id)) continue;
        final score = computeMatchScore(
          sourceTitle: suggestion.title,
          sourceArtist: suggestion.artist,
          sourceDurationMs: 0,
          candidateTitle: c.title,
          candidateArtist: c.artist,
          candidateDurationMs: c.durationMs,
        );
        if (score > bestScore) {
          bestScore = score;
          picked = c;
        }
      }
      if (picked != null) {
        seenIds.add(picked.id);
        seenTitles.add(normTitle);
        seenTitles.add(normalizeTrackTitle(picked.title));
        results.add(picked);
      }
    }
    return results;
  }
}
