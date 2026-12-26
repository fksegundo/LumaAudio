import '../../core/utils/string_similarity.dart';
import '../../data/models/ai_recommendations.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/sources/ytm_innertube_client.dart';

/// Complete the three daily slots using real, deduplicated tracks. Overlap
/// between mixes is permitted when the available catalog is small.
List<AiMixModel> completeHomeMixes(
  List<AiMixModel> preferred,
  Iterable<TrackModel> available, {
  int targetSize = 30,
}) {
  final pool = <String, TrackModel>{
    for (final track in available) track.id: track,
    for (final mix in preferred)
      for (final track in mix.tracks) track.id: track,
  }.values.toList();
  if (pool.isEmpty) return [];
  final mixes = <AiMixModel>[];
  final names = <String>{};
  List<TrackModel> fill(Iterable<TrackModel> seeds, int offset) {
    final ordered = [...seeds, ...pool.skip(offset), ...pool.take(offset)];
    final unique = <String, TrackModel>{};
    for (final track in ordered) {
      final key =
          '${normalizeArtistName(track.artist)}|${normalizeTrackTitle(track.title)}';
      unique.putIfAbsent(key, () => track);
      if (unique.length >= targetSize) break;
    }
    return unique.values.toList();
  }

  for (final mix in preferred) {
    if (mixes.length == 3) break;
    if (mix.tracks.isEmpty || !names.add(mix.title.toLowerCase())) continue;
    mixes.add(
      AiMixModel(
        title: mix.title,
        subtitle: mix.subtitle,
        mood: mix.mood,
        tracks: fill(mix.tracks, (mixes.length * 11) % pool.length),
      ),
    );
  }
  const fallback = [
    ('Daily Mix', 'Top tracks for you', 'pop'),
    ('Favorites Mix', 'More from your favorite artists', 'rock'),
    ('Discovery Mix', 'Explore your music collection', 'indie'),
  ];
  for (final (title, subtitle, mood) in fallback) {
    if (mixes.length == 3) break;
    if (!names.add(title.toLowerCase())) continue;
    final offset = (mixes.length * (pool.length ~/ 3 + 1)) % pool.length;
    mixes.add(
      AiMixModel(
        title: title,
        subtitle: subtitle,
        mood: mood,
        tracks: fill(const [], offset),
      ),
    );
  }
  return mixes;
}

enum DayTimeSlot { morning, afternoon, evening, night }

class LocalTasteProfile {
  final Map<String, double> artistScores;
  final Map<String, double> trackScores;
  final List<String> topArtists;

  const LocalTasteProfile({
    required this.artistScores,
    required this.trackScores,
    required this.topArtists,
  });
}

class LocalHomeRecommendations {
  final List<AiMixModel> mixes;
  final List<TrackModel> discoverTracks;
  final List<TrackModel> forgottenGems;
  final DayTimeSlot timeSlot;

  const LocalHomeRecommendations({
    required this.mixes,
    required this.discoverTracks,
    required this.forgottenGems,
    required this.timeSlot,
  });

  bool get isEmpty =>
      mixes.isEmpty && discoverTracks.isEmpty && forgottenGems.isEmpty;
}

/// 100% local, privacy-preserving recommendation engine powered by local
/// affinity signals, listening history, and related-track lookup without any LLM.
class LocalRecommendationEngine {
  final LibraryRepository _repository;
  final MusicSearchClient _musicSearch;

  LocalRecommendationEngine({
    required this._repository,
    required this._musicSearch,
  });

  static DayTimeSlot timeSlotFor(DateTime dt) {
    final h = dt.hour;
    if (h >= 5 && h < 12) return DayTimeSlot.morning;
    if (h >= 12 && h < 18) return DayTimeSlot.afternoon;
    if (h >= 18 && h < 23) return DayTimeSlot.evening;
    return DayTimeSlot.night;
  }

  static double _recencyFactor(DateTime createdAt, DateTime now) {
    final days = now.difference(createdAt).inDays;
    if (days <= 7) return 1.0;
    if (days <= 30) return 0.8;
    if (days <= 90) return 0.6;
    return 0.4;
  }

  /// Builds local artist and track affinity scores from AffinitySignals,
  /// liked tracks, favorite artists, and play history.
  Future<LocalTasteProfile> computeTasteProfile({DateTime? now}) async {
    final refTime = now ?? DateTime.now();
    final artistScores = <String, double>{};
    final trackScores = <String, double>{};
    final artistDisplayNames = <String, String>{};

    void addArtistScore(String rawArtist, double delta) {
      final display = rawArtist
          .split(RegExp(r',|;|&|\bfeat\.?\b|\bpart\.?\b', caseSensitive: false))
          .first
          .trim();
      final key = normalizeArtistName(
        display.isNotEmpty ? display : rawArtist.trim(),
      );
      if (key.isEmpty) return;
      artistDisplayNames.putIfAbsent(
        key,
        () => display.isNotEmpty ? display : rawArtist.trim(),
      );
      artistScores[key] = (artistScores[key] ?? 0.0) + delta;
    }

    final signals = await _repository.getAffinitySignals(limit: 1000);
    for (final s in signals) {
      final decay = _recencyFactor(s.createdAt, refTime);
      final weighted = s.weight * decay;
      trackScores[s.trackId] = (trackScores[s.trackId] ?? 0.0) + weighted;
      addArtistScore(s.artistName, weighted);
    }

    final liked = await _repository.getLikedTracksSnapshot(limit: 100);
    for (final t in liked) {
      trackScores[t.id] = (trackScores[t.id] ?? 0.0) + 4.0;
      addArtistScore(t.artist, 3.0);
    }

    final favArtists = await _repository.watchFavoriteArtists().first;
    for (final a in favArtists) {
      addArtistScore(a.name, 12.0);
    }

    final sortedArtistKeys =
        artistScores.entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    final topArtists = sortedArtistKeys
        .take(10)
        .map((e) => artistDisplayNames[e.key] ?? e.key)
        .toList();

    return LocalTasteProfile(
      artistScores: artistScores,
      trackScores: trackScores,
      topArtists: topArtists,
    );
  }

  /// Scores and orders candidate tracks using the user's local taste profile.
  List<TrackModel> rankCandidates(
    List<TrackModel> candidates,
    LocalTasteProfile profile, {
    Set<String> excludeIds = const {},
  }) {
    final seen = <String>{...excludeIds};
    final scored = <({TrackModel track, double score})>[];

    for (final track in candidates) {
      if (!seen.add(track.id)) continue;
      final trackScore = profile.trackScores[track.id] ?? 0.0;
      final artistKey = normalizeArtistName(
        extractPrimaryArtist(track.artist).trim().isNotEmpty
            ? extractPrimaryArtist(track.artist)
            : track.artist,
      );
      final artistScore = profile.artistScores[artistKey] ?? 0.0;
      final total = artistScore * 0.7 + trackScore;
      // Filter out strongly disliked tracks.
      if (trackScore <= -8.0) continue;
      scored.add((track: track, score: total));
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.map((e) => e.track).toList();
  }

  /// Generates 100% local personalized mixes for the Home screen.
  Future<LocalHomeRecommendations> buildHomeRecommendations({
    DateTime? now,
    bool fetchDiscoverOnline = true,
  }) async {
    final refTime = now ?? DateTime.now();
    final slot = timeSlotFor(refTime);
    final profile = await computeTasteProfile(now: refTime);
    final allTracks = await _repository.getAllTracksSnapshot(limit: 500);
    final history = await _repository.getPlayHistoryWithTracks(limit: 500);
    final rankedLibrary = rankCandidates(allTracks, profile);

    const minimumMixTracks = 30;
    final distinct = <AiMixModel>[];
    final usedIds = <String>{};
    final expandedPool = <TrackModel>[];

    Future<List<TrackModel>> expandToMinimum(
      List<TrackModel> seedTracks, {
      Set<String> fillerExcludeIds = const {},
      bool useLibraryBackfill = true,
    }) async {
      final results = <TrackModel>[];
      final seenIds = <String>{};
      final seenTitles = <String>{};

      bool addTrack(TrackModel track, {bool isSeed = false}) {
        if (results.length >= minimumMixTracks) return false;
        if (!isSeed && fillerExcludeIds.contains(track.id)) return false;
        final normTitle = normalizeTrackTitle(track.title);
        if (seenIds.contains(track.id) || seenTitles.contains(normTitle)) {
          return false;
        }
        if ((profile.trackScores[track.id] ?? 0.0) <= -8.0) return false;
        seenIds.add(track.id);
        seenTitles.add(normTitle);
        results.add(track);
        return true;
      }

      for (final track in seedTracks) {
        addTrack(track, isSeed: true);
      }

      if (results.length < minimumMixTracks && useLibraryBackfill) {
        for (final track in rankedLibrary) {
          addTrack(track);
          if (results.length >= minimumMixTracks) break;
        }
      }

      if (results.length < minimumMixTracks && fetchDiscoverOnline) {
        final queries = <String>[];
        final seenQueries = <String>{};

        void addArtistQuery(String rawArtist) {
          final primary = extractPrimaryArtist(rawArtist).trim();
          final display = primary.isNotEmpty ? primary : rawArtist.trim();
          final key = normalizeArtistName(display);
          if (key.isEmpty || !seenQueries.add(key)) return;
          queries.add(display);
        }

        for (final track in seedTracks) {
          addArtistQuery(track.artist);
        }
        for (final artist in profile.topArtists) {
          addArtistQuery(artist);
        }

        for (final query in queries.take(6)) {
          if (results.length >= minimumMixTracks) break;
          try {
            final found = await _musicSearch.searchSongs(query, limit: 20);
            for (final candidate in found) {
              addTrack(candidate);
              if (results.length >= minimumMixTracks) break;
            }
          } catch (_) {}
        }
      }

      return results.take(minimumMixTracks).toList();
    }

    Future<void> addMix({
      required String title,
      required String subtitle,
      required String mood,
      required List<TrackModel> seedTracks,
      bool useLibraryBackfill = true,
    }) async {
      if (seedTracks.isEmpty) return;
      final expanded = await expandToMinimum(
        seedTracks,
        fillerExcludeIds: usedIds,
        useLibraryBackfill: useLibraryBackfill,
      );
      expandedPool.addAll(expanded);
      if (expanded.isEmpty) return;
      final overlap = expanded.where((t) => usedIds.contains(t.id)).length;
      if (overlap / expanded.length >= 0.5) return;
      distinct.add(
        AiMixModel(
          title: title,
          subtitle: subtitle,
          mood: mood,
          tracks: expanded,
        ),
      );
      usedIds.addAll(expanded.map((t) => t.id));
    }

    // 1. Daily Mix: highest-affinity tracks from the user's library.
    if (rankedLibrary.isNotEmpty) {
      final topNames = profile.topArtists.take(3).join(', ');
      await addMix(
        title: 'Daily Mix',
        subtitle: topNames.isNotEmpty ? topNames : 'Top tracks for you',
        mood: 'pop',
        seedTracks: rankedLibrary.take(minimumMixTracks).toList(),
      );
    }

    // 2. Time-of-day Mix: tracks historically played in the current time bucket.
    final slotTracksMap = <String, TrackModel>{};
    final slotCounts = <String, int>{};
    for (final row in history) {
      if (timeSlotFor(row.entry.playedAt.toLocal()) == slot) {
        slotTracksMap[row.track.id] = row.track;
        slotCounts[row.track.id] = (slotCounts[row.track.id] ?? 0) + 1;
      }
    }
    if (slotTracksMap.isNotEmpty) {
      final slotTracks = slotTracksMap.values.toList()
        ..sort(
          (a, b) => (slotCounts[b.id] ?? 0).compareTo(slotCounts[a.id] ?? 0),
        );
      final slotTitle = switch (slot) {
        DayTimeSlot.morning => 'Morning Mix',
        DayTimeSlot.afternoon => 'Afternoon Mix',
        DayTimeSlot.evening => 'Evening Mix',
        DayTimeSlot.night => 'Late Night Mix',
      };
      final slotMood = switch (slot) {
        DayTimeSlot.morning => 'indie',
        DayTimeSlot.afternoon => 'treino',
        DayTimeSlot.evening => 'rock',
        DayTimeSlot.night => 'chill',
      };
      await addMix(
        title: slotTitle,
        subtitle: 'Based on your listening rhythm',
        mood: slotMood,
        seedTracks: slotTracks.take(minimumMixTracks).toList(),
      );
    }

    // 3. Forgotten Gems: high-affinity/liked tracks not played in the last 14 days.
    final recentCutoff = refTime.subtract(const Duration(days: 14));
    final recentlyPlayedIds = history
        .where((h) => h.entry.playedAt.isAfter(recentCutoff))
        .map((h) => h.track.id)
        .toSet();
    final forgotten = rankedLibrary
        .where(
          (t) =>
              !recentlyPlayedIds.contains(t.id) &&
              (t.isLiked || (profile.trackScores[t.id] ?? 0) >= 5.0),
        )
        .take(minimumMixTracks)
        .toList();

    if (forgotten.length >= 2) {
      await addMix(
        title: 'Forgotten Gems',
        subtitle: 'Favorites you haven\'t played lately',
        mood: 'foco',
        seedTracks: forgotten,
        useLibraryBackfill: false,
      );
    }

    // 4. Discover Weekly: related songs for top affinity artists not yet in library.
    final discover = <TrackModel>[];
    if (fetchDiscoverOnline && profile.topArtists.isNotEmpty) {
      final knownIds = allTracks.map((t) => t.id).toSet();
      final knownTitles = allTracks
          .map((t) => normalizeTrackTitle(t.title))
          .toSet();
      final rawCandidates = <TrackModel>[];

      for (final artist in profile.topArtists.take(3)) {
        try {
          final results = await _musicSearch.searchSongs(artist, limit: 6);
          for (final c in results) {
            if (knownIds.contains(c.id)) continue;
            if (knownTitles.contains(normalizeTrackTitle(c.title))) continue;
            rawCandidates.add(c);
          }
        } catch (_) {
          // Offline or transient network error; skip gracefully.
        }
      }
      discover.addAll(
        rankCandidates(rawCandidates, profile, excludeIds: knownIds).take(8),
      );
    }

    // Not enough listening data for library mixes: build a single mix from the
    // top artist(s) and similar songs.
    if (distinct.isEmpty &&
        fetchDiscoverOnline &&
        profile.topArtists.isNotEmpty) {
      final artists = profile.topArtists.take(2).toList();
      final found = <TrackModel>[];
      for (final artist in artists) {
        try {
          found.addAll(await _musicSearch.searchSongs(artist, limit: 20));
        } catch (_) {}
      }
      final seen = <String>{};
      final tracks = found
          .where((t) => seen.add(t.id))
          .take(minimumMixTracks)
          .toList();
      await addMix(
        title: 'Mix ${artists.first}',
        subtitle: artists.join(', '),
        mood: 'pop',
        seedTracks: tracks,
        useLibraryBackfill: false,
      );
    }

    return LocalHomeRecommendations(
      mixes: completeHomeMixes(distinct, [
        ...rankedLibrary,
        ...expandedPool,
        ...discover,
      ]),
      discoverTracks: discover,
      forgottenGems: forgotten,
      timeSlot: slot,
    );
  }

  /// Fetches related tracks for Infinite Radio starting from [seed],
  /// excluding recently played/queued IDs and ordering by local affinity.
  Future<List<TrackModel>> getRelatedTracksForRadio(
    TrackModel seed, {
    Set<String> excludeIds = const {},
    int limit = 8,
  }) async {
    final profile = await computeTasteProfile();
    final primaryArtist = extractPrimaryArtist(seed.artist).trim();
    final artistQuery = primaryArtist.isNotEmpty ? primaryArtist : seed.artist;

    final candidates = <TrackModel>[];
    final queries = <String>[
      '$artistQuery ${seed.title}',
      artistQuery,
      if (profile.topArtists.isNotEmpty &&
          normalizeArtistName(profile.topArtists.first) !=
              normalizeArtistName(artistQuery))
        profile.topArtists.first,
    ];

    for (final q in queries) {
      try {
        final found = await _musicSearch.searchSongs(q, limit: 8);
        candidates.addAll(found);
      } catch (_) {
        continue;
      }
    }

    final excluded = <String>{seed.id, ...excludeIds};
    final ranked = rankCandidates(candidates, profile, excludeIds: excluded);
    return ranked.take(limit).toList();
  }

  /// Suggests songs for a playlist: popular songs of the artists in it,
  /// interleaved across artists, skipping what the playlist already has.
  Future<List<TrackModel>> getPlaylistSuggestions(
    List<TrackModel> playlistTracks, {
    int limit = 15,
  }) async {
    if (playlistTracks.isEmpty) return const [];
    final counts = <String, int>{};
    final names = <String, String>{};
    for (final t in playlistTracks) {
      final primary = extractPrimaryArtist(t.artist).trim();
      final name = primary.isNotEmpty ? primary : t.artist.trim();
      final key = normalizeArtistName(name);
      if (key.isEmpty) continue;
      counts[key] = (counts[key] ?? 0) + 1;
      names.putIfAbsent(key, () => name);
    }
    final topKeys =
        (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
            .take(4)
            .map((e) => e.key)
            .toList();

    final existingIds = playlistTracks.map((t) => t.id).toSet();
    final existingTitles = playlistTracks
        .map((t) => normalizeTrackTitle(t.title))
        .toSet();
    final lists = <List<TrackModel>>[];
    for (final key in topKeys) {
      try {
        final found = await _musicSearch.searchSongs(names[key]!, limit: 12);
        final fresh = found.where((t) {
          if (existingIds.contains(t.id)) return false;
          return !existingTitles.contains(normalizeTrackTitle(t.title));
        }).toList();
        // Prefer the artist's own songs; only fall back to other results
        // (loosely related) when there are too few of them.
        final own = fresh
            .where(
              (t) => normalizeArtistName(extractPrimaryArtist(t.artist)) == key,
            )
            .toList();
        lists.add(
          own.length >= 5
              ? own
              : [...own, ...fresh.where((t) => !own.contains(t))],
        );
      } catch (_) {}
    }

    final out = <TrackModel>[];
    final seen = <String>{};
    for (var i = 0; out.length < limit; i++) {
      var any = false;
      for (final list in lists) {
        if (i < list.length) {
          any = true;
          if (seen.add(list[i].id)) out.add(list[i]);
        }
      }
      if (!any) break;
    }
    return out.take(limit).toList();
  }
}
