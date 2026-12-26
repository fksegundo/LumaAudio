import 'dart:convert';

import '../../core/utils/string_similarity.dart';
import '../../data/models/ai_recommendations.dart';
import '../../data/models/playlist.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/sources/openrouter_client.dart';
import '../../data/sources/ytm_innertube_client.dart';

class AiRecommendationService {
  static const String _homeCacheKey = 'home_feed_v2';
  static const Duration _homeCacheTtl = Duration(hours: 6);
  static const Duration _playlistCacheTtl = Duration(hours: 12);
  static const int minimumPlaylistTracks = 30;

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
- Crie exatamente 3 mixes com 12 músicas reais e conhecidas cada; elas serão a semente curada de mixes finais com pelo menos 30 faixas.
- Crie exatamente 6 músicas reais em "discover".
- Não invente músicas; use músicas que existem no YouTube Music.
''';

    final json = await _openRouter.completeJson(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
    );

    final rawMixes = json['mixes'] as List? ?? const [];
    final resolvedMixes = await Future.wait(
      rawMixes.take(3).whereType<Map<String, dynamic>>().map((rawMix) async {
        final songs = rawMix['songs'] as List? ?? const [];
        final seedTracks = await _resolveSuggestedSongs(songs, limit: 12);
        final title = (rawMix['title'] as String? ?? 'Mix para você').trim();
        final mood = (rawMix['mood'] as String? ?? 'pop').trim();
        final resolved = await _expandToMinimumTracks(
          seedTracks,
          minimum: minimumPlaylistTracks,
          seedQueries: [title, mood],
        );
        if (resolved.length < minimumPlaylistTracks) return null;
        return AiMixModel(
          title: title,
          subtitle: (rawMix['subtitle'] as String? ?? '').trim(),
          mood: mood,
          tracks: resolved,
        );
      }),
    );
    final mixes = resolvedMixes.whereType<AiMixModel>().toList();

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
Regras: gere exatamente 15 músicas reais e conhecidas que combinem perfeitamente com o pedido; elas serão a semente curada de uma playlist final com pelo menos 30 faixas.
''';

    final json = await _openRouter.completeJson(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
    );

    final name = (json['name'] as String? ?? prompt).trim();
    final description = (json['description'] as String?)?.trim();
    final songs = json['songs'] as List? ?? const [];
    final seedTracks = await _resolveSuggestedSongs(songs, limit: 15);
    final resolvedTracks = await _expandToMinimumTracks(
      seedTracks,
      minimum: minimumPlaylistTracks,
      seedQueries: [prompt],
    );
    if (resolvedTracks.length < minimumPlaylistTracks) {
      throw StateError('Could not find 30 valid songs for this playlist.');
    }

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

  Future<List<TrackModel>> _expandToMinimumTracks(
    List<TrackModel> seedTracks, {
    required int minimum,
    List<String> seedQueries = const [],
  }) async {
    final results = <TrackModel>[];
    final seenIds = <String>{};
    final seenTitles = <String>{};

    void addTrack(TrackModel track) {
      if (results.length >= minimum) return;
      if (!seenIds.add(track.id)) return;
      final normTitle = normalizeTrackTitle(track.title);
      if (seenTitles.contains(normTitle)) {
        seenIds.remove(track.id);
        return;
      }
      seenTitles.add(normTitle);
      results.add(track);
    }

    for (final track in seedTracks) {
      addTrack(track);
    }
    if (results.length >= minimum) {
      return results.take(minimum).toList();
    }

    final artistCounts = <String, int>{};
    final artistNames = <String, String>{};
    for (final track in seedTracks) {
      final primary = extractPrimaryArtist(track.artist).trim();
      final display = primary.isNotEmpty ? primary : track.artist.trim();
      final key = normalizeArtistName(display);
      if (key.isEmpty) continue;
      artistCounts[key] = (artistCounts[key] ?? 0) + 1;
      artistNames.putIfAbsent(key, () => display);
    }
    final artistsByFrequency = artistCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final queries = <String>[
      for (final entry in artistsByFrequency) artistNames[entry.key] ?? entry.key,
      ...seedQueries,
    ];
    final seenQueries = <String>{};
    for (final query in queries) {
      if (results.length >= minimum) break;
      final normalizedQuery = query.trim().toLowerCase();
      if (normalizedQuery.isEmpty || !seenQueries.add(normalizedQuery)) {
        continue;
      }
      final List<TrackModel> found;
      try {
        found = await _musicSearch.searchSongs(query, limit: 20);
      } catch (_) {
        continue;
      }
      for (final candidate in found) {
        addTrack(candidate);
        if (results.length >= minimum) break;
      }
    }

    return results.take(minimum).toList();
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
    final pending = <Map<String, dynamic>>[];

    for (final entry in rawSongs) {
      if (entry is! Map<String, dynamic>) continue;
      final suggestion = AiSongSuggestion.fromJson(entry);
      if (suggestion.title.isEmpty) continue;
      final normTitle = normalizeTrackTitle(suggestion.title);
      if (seenTitles.contains(normTitle)) continue;
      seenTitles.add(normTitle);
      pending.add(entry);
    }

    Future<TrackModel?> resolveOne(Map<String, dynamic> entry) async {
      final suggestion = AiSongSuggestion.fromJson(entry);
      final query = '${suggestion.title} ${suggestion.artist}'.trim();
      final List<TrackModel> candidates;
      try {
        candidates = await _musicSearch.searchSongs(query, limit: 6);
      } catch (_) {
        return null;
      }
      if (candidates.isEmpty) return null;

      TrackModel? picked;
      var bestScore = -1.0;
      for (final c in candidates) {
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
      return picked;
    }

    const concurrency = 4;
    for (var i = 0;
        i < pending.length && results.length < limit;
        i += concurrency) {
      final end = i + concurrency > pending.length
          ? pending.length
          : i + concurrency;
      final chunk = await Future.wait(
        pending.sublist(i, end).map(resolveOne),
      );
      for (final picked in chunk) {
        if (results.length >= limit) break;
        if (picked == null || !seenIds.add(picked.id)) continue;
        seenTitles.add(normalizeTrackTitle(picked.title));
        results.add(picked);
      }
    }
    return results;
  }
}
