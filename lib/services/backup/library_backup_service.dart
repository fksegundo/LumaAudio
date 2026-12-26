import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../data/models/playlist.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';

class BackupImportResult {
  final int tracksImported;
  final int playlistsImported;
  final int favoriteArtistsImported;
  final int favoriteAlbumsImported;
  final int historyEntriesImported;

  const BackupImportResult({
    this.tracksImported = 0,
    this.playlistsImported = 0,
    this.favoriteArtistsImported = 0,
    this.favoriteAlbumsImported = 0,
    this.historyEntriesImported = 0,
  });
}

class LibraryBackupService {
  static const int currentSchemaVersion = 1;

  final LibraryRepository _repository;

  LibraryBackupService(this._repository);

  Future<Map<String, dynamic>> exportLibraryJson() async {
    final db = _repository.db;
    final tracks = await db.select(db.tracks).get();
    final playlists = await db.select(db.playlists).get();
    final playlistLinks = await db.select(db.playlistTracks).get();
    final favArtists = await db.select(db.favoriteArtists).get();
    final favAlbums = await db.select(db.favoriteAlbums).get();
    final history = await (db.select(db.playHistory)
          ..orderBy([(h) => OrderingTerm.desc(h.playedAt)])
          ..limit(2000))
        .get();

    return {
      'schemaVersion': currentSchemaVersion,
      'app': 'LumaAudio',
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'tracks': tracks
          .map(
            (t) => {
              'id': t.id,
              'title': t.title,
              'artist': t.artist,
              'album': t.album,
              'durationMs': t.durationMs,
              'thumbnailUrl': t.thumbnailUrl,
              'isLiked': t.isLiked,
            },
          )
          .toList(),
      'playlists': playlists
          .map(
            (p) => {
              'id': p.id,
              'name': p.name,
              'description': p.description,
              'coverUrl': p.coverUrl,
              'sourceType': p.sourceType,
              'externalSourceId': p.externalSourceId,
              'keepOffline': p.keepOffline,
            },
          )
          .toList(),
      'playlistTracks': playlistLinks
          .map(
            (pt) => {
              'playlistId': pt.playlistId,
              'trackId': pt.trackId,
              'position': pt.position,
              'spotifyTrackKey': pt.spotifyTrackKey,
              'matchScore': pt.matchScore,
            },
          )
          .toList(),
      'favoriteArtists': favArtists
          .map(
            (a) => {
              'id': a.id,
              'name': a.name,
              'subtitle': a.subtitle,
              'thumbnailUrl': a.thumbnailUrl,
            },
          )
          .toList(),
      'favoriteAlbums': favAlbums
          .map(
            (a) => {
              'id': a.id,
              'title': a.title,
              'artist': a.artist,
              'year': a.year,
              'thumbnailUrl': a.thumbnailUrl,
            },
          )
          .toList(),
      'playHistory': history
          .map(
            (h) => {
              'trackId': h.trackId,
              'playedAt': h.playedAt.toUtc().toIso8601String(),
              'listenedMs': h.listenedMs,
            },
          )
          .toList(),
    };
  }

  Future<String> exportLibraryJsonString() async {
    final data = await exportLibraryJson();
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  Future<BackupImportResult> importLibraryJsonString(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid LumaAudio backup JSON root.');
    }
    return importLibraryJson(decoded);
  }

  Future<BackupImportResult> importLibraryJson(
    Map<String, dynamic> payload,
  ) async {
    final version = (payload['schemaVersion'] as num?)?.toInt() ?? 0;
    if (version <= 0 || version > currentSchemaVersion) {
      throw FormatException('Unsupported backup schemaVersion: $version');
    }

    final db = _repository.db;
    return db.transaction(() => _restore(payload));
  }

  Future<BackupImportResult> _restore(Map<String, dynamic> payload) async {
    final db = _repository.db;
    var tracksImported = 0;
    var playlistsImported = 0;
    var favArtistsImported = 0;
    var favAlbumsImported = 0;
    var historyImported = 0;

    final rawTracks = payload['tracks'] as List? ?? const [];
    for (final entry in rawTracks.whereType<Map<String, dynamic>>()) {
      final id = entry['id'] as String?;
      final title = entry['title'] as String?;
      final artist = entry['artist'] as String?;
      if (id == null || id.isEmpty || title == null || artist == null) continue;

      final existing = await _repository.getTrack(id);
      final isLiked = (entry['isLiked'] as bool?) ?? false;
      final track = TrackModel(
        id: id,
        title: title,
        artist: artist,
        album: entry['album'] as String?,
        durationMs: (entry['durationMs'] as num?)?.toInt() ?? 0,
        thumbnailUrl: entry['thumbnailUrl'] as String?,
        isLiked: existing?.isLiked == true || isLiked,
      );
      await _repository.upsertTrack(track);
      if (isLiked && existing?.isLiked != true) {
        await (db.update(db.tracks)..where((t) => t.id.equals(id))).write(
          const TracksCompanion(isLiked: Value(true)),
        );
      }
      tracksImported++;
    }

    final rawPlaylists = payload['playlists'] as List? ?? const [];
    for (final entry in rawPlaylists.whereType<Map<String, dynamic>>()) {
      final id = entry['id'] as String?;
      final name = entry['name'] as String?;
      if (id == null || id.isEmpty || name == null || name.isEmpty) continue;

      final existing = await _repository.getPlaylistById(id);
      if (existing == null) {
        final sourceType = PlaylistSourceType.fromString(
          entry['sourceType'] as String? ?? 'local',
        );
        await db.into(db.playlists).insertOnConflictUpdate(
              PlaylistsCompanion.insert(
                id: id,
                name: name,
                description: Value(entry['description'] as String?),
                coverUrl: Value(entry['coverUrl'] as String?),
                sourceType: Value(sourceType.name),
                externalSourceId: Value(entry['externalSourceId'] as String?),
                keepOffline: Value((entry['keepOffline'] as bool?) ?? false),
              ),
            );
        playlistsImported++;
      }
    }

    final rawLinks = payload['playlistTracks'] as List? ?? const [];
    for (final entry in rawLinks.whereType<Map<String, dynamic>>()) {
      final playlistId = entry['playlistId'] as String?;
      final trackId = entry['trackId'] as String?;
      if (playlistId == null || trackId == null) continue;
      final hasTrack = await _repository.getTrack(trackId) != null;
      final hasPlaylist = await _repository.getPlaylistById(playlistId) != null;
      if (!hasTrack || !hasPlaylist) continue;

      await db.into(db.playlistTracks).insertOnConflictUpdate(
            PlaylistTracksCompanion.insert(
              playlistId: playlistId,
              trackId: trackId,
              position: Value((entry['position'] as num?)?.toInt() ?? 0),
              spotifyTrackKey: Value(entry['spotifyTrackKey'] as String?),
              matchScore: Value((entry['matchScore'] as num?)?.toDouble()),
            ),
          );
    }

    final rawArtists = payload['favoriteArtists'] as List? ?? const [];
    for (final entry in rawArtists.whereType<Map<String, dynamic>>()) {
      final id = entry['id'] as String?;
      final name = entry['name'] as String?;
      if (id == null || id.isEmpty || name == null || name.isEmpty) continue;
      await db.into(db.favoriteArtists).insertOnConflictUpdate(
            FavoriteArtistsCompanion.insert(
              id: id,
              name: name,
              subtitle: Value(entry['subtitle'] as String?),
              thumbnailUrl: Value(entry['thumbnailUrl'] as String?),
            ),
          );
      favArtistsImported++;
    }

    final rawAlbums = payload['favoriteAlbums'] as List? ?? const [];
    for (final entry in rawAlbums.whereType<Map<String, dynamic>>()) {
      final id = entry['id'] as String?;
      final title = entry['title'] as String?;
      final artist = entry['artist'] as String?;
      if (id == null || id.isEmpty || title == null || artist == null) continue;
      await db.into(db.favoriteAlbums).insertOnConflictUpdate(
            FavoriteAlbumsCompanion.insert(
              id: id,
              title: title,
              artist: artist,
              year: Value(entry['year'] as String?),
              thumbnailUrl: Value(entry['thumbnailUrl'] as String?),
            ),
          );
      favAlbumsImported++;
    }

    final existingHistory = await db.select(db.playHistory).get();
    final existingHistoryKeys = existingHistory
        .map((h) => '${h.trackId}|${h.playedAt.toUtc().millisecondsSinceEpoch}')
        .toSet();

    final rawHistory = payload['playHistory'] as List? ?? const [];
    for (final entry in rawHistory.whereType<Map<String, dynamic>>()) {
      final trackId = entry['trackId'] as String?;
      final playedAtRaw = entry['playedAt'] as String?;
      if (trackId == null || playedAtRaw == null) continue;
      final playedAt = DateTime.tryParse(playedAtRaw)?.toUtc();
      if (playedAt == null) continue;
      if (await _repository.getTrack(trackId) == null) continue;

      final key = '$trackId|${playedAt.millisecondsSinceEpoch}';
      if (!existingHistoryKeys.add(key)) continue;

      await db.into(db.playHistory).insert(
            PlayHistoryCompanion.insert(
              trackId: trackId,
              playedAt: Value(playedAt),
              listenedMs: Value((entry['listenedMs'] as num?)?.toInt() ?? 0),
            ),
          );
      historyImported++;
    }

    return BackupImportResult(
      tracksImported: tracksImported,
      playlistsImported: playlistsImported,
      favoriteArtistsImported: favArtistsImported,
      favoriteAlbumsImported: favAlbumsImported,
      historyEntriesImported: historyImported,
    );
  }
}
