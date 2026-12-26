import '../../core/utils/string_similarity.dart';
import '../../data/models/playlist.dart';
import '../../data/models/spotify_track.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/sources/spotify_playlist_source.dart';
import '../../data/sources/ytm_innertube_client.dart';
import '../download/download_manager.dart';

class ImportProgress {
  final int completed;
  final int total;
  final String currentTrackTitle;
  final int addedCount;
  final int reusedCount;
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

  Stream<ImportProgress> importFromSpotifyUrl(String urlOrId) async* {
    final payload = await _spotifySource.fetchPublicPlaylist(urlOrId);
    yield* _importPayload(payload);
  }

  Stream<ImportProgress> importFromCsv({
    required String csvContent,
    required String playlistName,
  }) async* {
    final payload = _spotifySource.parseCsvExport(csvContent, playlistName);
    yield* _importPayload(payload);
  }

  Stream<ImportProgress> _importPayload(SpotifyPlaylistPayload payload) async* {
    final total = payload.tracks.length;
    final playlist = await _repository.upsertSpotifyPlaylist(
      externalSourceId: payload.externalId,
      name: payload.name,
      description: payload.description,
      coverUrl: payload.coverUrl,
    );

    // Build cache of already-matched tracks for idempotent re-sync.
    final existingTracks = await _repository.getPlaylistTracks(playlist.id);
    final existingBySpotifyKey = <String, TrackModel>{
      for (final track in existingTracks)
        if (track.spotifyTrackKey != null && track.spotifyTrackKey!.isNotEmpty)
          track.spotifyTrackKey!: track,
    };

    var addedCount = 0;
    var reusedCount = 0;
    var lowConfidenceCount = 0;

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
        reusedCount++;
        continue;
      }

      final match = await matchTrack(item);
      if (match != null) {
        await _repository.addTrackToPlaylist(
          playlist.id,
          match.track,
          position: existingTracks.length + addedCount,
          spotifyTrackKey: item.stableKey,
          matchScore: match.score,
        );
        addedCount++;
        if (match.score < lowConfidenceThreshold) {
          lowConfidenceCount++;
        }
      }
    }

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
