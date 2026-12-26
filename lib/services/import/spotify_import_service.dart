import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../core/utils/string_similarity.dart';
import '../../data/models/playlist.dart';
import '../../data/models/spotify_track.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/sources/spotify_playlist_source.dart';
import '../../data/sources/ytm_innertube_client.dart';
import '../download/download_manager.dart';

enum PlaylistImportMode {
  /// Links to the source playlist and reconciles additions, removals, and order.
  sync,

  /// Creates an independent local copy that will not overwrite future edits.
  copy,
}

class ImportProgress {
  final int completed;
  final int total;
  final String currentTrackTitle;
  final int addedCount;
  final int reusedCount;
  final int removedCount;
  final int lowConfidenceCount;
  final bool isDone;
  final PlaylistModel? playlist;
  final String? error;

  const ImportProgress({
    required this.completed,
    required this.total,
    this.currentTrackTitle = '',
    this.addedCount = 0,
    this.reusedCount = 0,
    this.removedCount = 0,
    this.lowConfidenceCount = 0,
    this.isDone = false,
    this.playlist,
    this.error,
  });

  double get fraction => total <= 0 ? 0.0 : (completed / total).clamp(0.0, 1.0);
}

class MatchResult {
  final TrackModel track;
  final double score;

  const MatchResult({required this.track, required this.score});
}

class SpotifyImportService {
  static const double lowConfidenceThreshold = 0.70;

  final PlaylistImportSource _spotifySource;
  final MusicSearchClient _musicSearch;
  final LibraryRepository _repository;
  final DownloadManager? _downloadManager;

  SpotifyImportService({
    required this._spotifySource,
    required this._musicSearch,
    required this._repository,
    this._downloadManager,
  });

  static String? extractYoutubePlaylistId(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri != null &&
        (uri.host.contains('youtube.com') || uri.host.contains('youtu.be'))) {
      final listParam = uri.queryParameters['list'];
      if (listParam != null && listParam.trim().isNotEmpty) {
        return listParam.trim();
      }
    }
    if (RegExp(r'^(PL|OLAK5uy_|RDCLAK5uy_)[A-Za-z0-9_-]{8,}$')
        .hasMatch(trimmed)) {
      return trimmed;
    }
    return null;
  }

  static bool isYoutubePlaylistInput(String input) =>
      extractYoutubePlaylistId(input) != null;

  /// Auto-detects whether [urlOrId] is a YouTube/YouTube Music playlist or a
  /// Spotify playlist and imports it accordingly.
  Stream<ImportProgress> importFromUrl(
    String urlOrId, {
    PlaylistImportMode mode = PlaylistImportMode.sync,
  }) async* {
    if (isYoutubePlaylistInput(urlOrId)) {
      yield* importFromYoutubeUrl(urlOrId, mode: mode);
    } else {
      yield* importFromSpotifyUrl(urlOrId, mode: mode);
    }
  }

  /// Imports a public YouTube or YouTube Music playlist directly by video IDs.
  Stream<ImportProgress> importFromYoutubeUrl(
    String urlOrId, {
    PlaylistImportMode mode = PlaylistImportMode.sync,
    YoutubeExplode? ytClient,
  }) async* {
    final playlistId = extractYoutubePlaylistId(urlOrId);
    if (playlistId == null) {
      throw ArgumentError('Link ou ID de playlist do YouTube inválido.');
    }

    final ownsClient = ytClient == null;
    final yt = ytClient ?? YoutubeExplode();
    try {
      final ytPlaylist = await yt.playlists.get(playlistId);
      final videos = await yt.playlists.getVideos(playlistId).toList();
      final total = videos.length;

      final playlist = mode == PlaylistImportMode.sync
          ? await _repository.upsertSpotifyPlaylist(
              externalSourceId: 'youtube:playlist:$playlistId',
              name: ytPlaylist.title.trim().isNotEmpty
                  ? ytPlaylist.title.trim()
                  : 'YouTube Playlist',
              description: ytPlaylist.description.trim().isNotEmpty
                  ? ytPlaylist.description.trim()
                  : null,
              coverUrl: videos.isNotEmpty
                  ? videos.first.thumbnails.highResUrl
                  : null,
            )
          : await _repository.createLocalPlaylist(
              name: ytPlaylist.title.trim().isNotEmpty
                  ? ytPlaylist.title.trim()
                  : 'YouTube Playlist',
              description: ytPlaylist.description.trim().isNotEmpty
                  ? ytPlaylist.description.trim()
                  : null,
              coverUrl: videos.isNotEmpty
                  ? videos.first.thumbnails.highResUrl
                  : null,
            );

      final existingTracks = mode == PlaylistImportMode.sync
          ? await _repository.getPlaylistTracks(playlist.id)
          : const <TrackModel>[];
      final existingIds = existingTracks.map((t) => t.id).toSet();

      var addedCount = 0;
      var reusedCount = 0;
      final orderedEntries =
          <({TrackModel track, String? spotifyTrackKey, double? matchScore})>[];

      for (var i = 0; i < total; i++) {
        final v = videos[i];
        yield ImportProgress(
          completed: i,
          total: total,
          currentTrackTitle: '${v.title} — ${v.author}',
          addedCount: addedCount,
          reusedCount: reusedCount,
          playlist: playlist,
        );

        final track = TrackModel(
          id: v.id.value,
          title: v.title,
          artist: v.author,
          durationMs: v.duration?.inMilliseconds ?? 0,
          thumbnailUrl: v.thumbnails.highResUrl,
        );
        if (existingIds.contains(track.id)) {
          reusedCount++;
        } else {
          addedCount++;
        }
        orderedEntries.add((
          track: track,
          spotifyTrackKey: 'yt:${track.id}',
          matchScore: 1.0,
        ));
      }

      final newIds = orderedEntries.map((e) => e.track.id).toSet();
      final removedCount = mode == PlaylistImportMode.sync
          ? existingTracks.where((t) => !newIds.contains(t.id)).length
          : 0;

      await _repository.reconcilePlaylistTracks(playlist.id, orderedEntries);

      if (playlist.keepOffline && _downloadManager != null && addedCount > 0) {
        await _downloadManager.downloadPlaylist(
          playlist.id,
          setKeepOffline: true,
        );
      }

      final refreshed =
          await _repository.getPlaylistById(playlist.id) ?? playlist;
      yield ImportProgress(
        completed: total,
        total: total,
        addedCount: addedCount,
        reusedCount: reusedCount,
        removedCount: removedCount,
        isDone: true,
        playlist: refreshed,
      );
    } finally {
      if (ownsClient) {
        yt.close();
      }
    }
  }

  Stream<ImportProgress> importFromSpotifyUrl(
    String urlOrId, {
    PlaylistImportMode mode = PlaylistImportMode.sync,
  }) async* {
    final payload = await _spotifySource.fetchPublicPlaylist(urlOrId);
    yield* _importPayload(payload, mode: mode);
  }

  Stream<ImportProgress> importFromCsv({
    required String csvContent,
    required String playlistName,
    PlaylistImportMode mode = PlaylistImportMode.copy,
  }) async* {
    final payload = _spotifySource.parseCsvExport(csvContent, playlistName);
    yield* _importPayload(payload, mode: mode);
  }

  Stream<ImportProgress> _importPayload(
    SpotifyPlaylistPayload payload, {
    required PlaylistImportMode mode,
  }) async* {
    final total = payload.tracks.length;
    final playlist = mode == PlaylistImportMode.sync
        ? await _repository.upsertSpotifyPlaylist(
            externalSourceId: payload.externalId,
            name: payload.name,
            description: payload.description,
            coverUrl: payload.coverUrl,
          )
        : await _repository.createLocalPlaylist(
            name: payload.name,
            description: payload.description,
            coverUrl: payload.coverUrl,
          );

    // Build cache of already-matched tracks for idempotent ordered reconciliation.
    final existingTracks = mode == PlaylistImportMode.sync
        ? await _repository.getPlaylistTracks(playlist.id)
        : const <TrackModel>[];
    final existingBySpotifyKey = <String, TrackModel>{
      for (final track in existingTracks)
        if (track.spotifyTrackKey != null && track.spotifyTrackKey!.isNotEmpty)
          track.spotifyTrackKey!: track,
    };

    var addedCount = 0;
    var reusedCount = 0;
    var lowConfidenceCount = 0;
    final orderedEntries =
        <({TrackModel track, String? spotifyTrackKey, double? matchScore})>[];

    for (var i = 0; i < total; i++) {
      final item = payload.tracks[i];
      yield ImportProgress(
        completed: i,
        total: total,
        currentTrackTitle: '${item.title} — ${item.artist}',
        addedCount: addedCount,
        reusedCount: reusedCount,
        lowConfidenceCount: lowConfidenceCount,
        playlist: playlist,
      );

      final existingMatch = existingBySpotifyKey[item.stableKey];
      if (existingMatch != null) {
        orderedEntries.add((
          track: existingMatch,
          spotifyTrackKey: item.stableKey,
          matchScore: existingMatch.matchScore,
        ));
        reusedCount++;
        continue;
      }

      final match = await matchTrack(item);
      if (match != null) {
        orderedEntries.add((
          track: match.track,
          spotifyTrackKey: item.stableKey,
          matchScore: match.score,
        ));
        addedCount++;
        if (match.score < lowConfidenceThreshold) {
          lowConfidenceCount++;
        }
      }
    }

    final newIds = orderedEntries.map((e) => e.track.id).toSet();
    final removedCount = mode == PlaylistImportMode.sync
        ? existingTracks.where((t) => !newIds.contains(t.id)).length
        : 0;

    await _repository.reconcilePlaylistTracks(playlist.id, orderedEntries);

    if (playlist.keepOffline && _downloadManager != null && addedCount > 0) {
      await _downloadManager.downloadPlaylist(
        playlist.id,
        setKeepOffline: true,
      );
    }

    final refreshedPlaylist =
        await _repository.getPlaylistById(playlist.id) ?? playlist;

    yield ImportProgress(
      completed: total,
      total: total,
      currentTrackTitle: '',
      addedCount: addedCount,
      reusedCount: reusedCount,
      removedCount: removedCount,
      lowConfidenceCount: lowConfidenceCount,
      isDone: true,
      playlist: refreshedPlaylist,
    );
  }

  /// Selects the best YouTube Music match for a Spotify track using
  /// weighted title (45%), artist (35%), duration (20%) scoring and
  /// unwanted variant penalties.
  Future<MatchResult?> matchTrack(SpotifyTrackItem item) async {
    final query = '${item.title} ${item.artist.split(',').first.trim()}';
    final candidates = await _musicSearch.searchSongs(query, limit: 8);
    if (candidates.isEmpty) return null;

    MatchResult? best;
    for (final candidate in candidates) {
      final score = computeMatchScore(
        sourceTitle: item.title,
        sourceArtist: item.artist,
        sourceDurationMs: item.durationMs,
        candidateTitle: candidate.title,
        candidateArtist: candidate.artist,
        candidateDurationMs: candidate.durationMs,
      );

      if (best == null || score > best.score) {
        best = MatchResult(track: candidate, score: score);
      }
    }

    return best;
  }
}
