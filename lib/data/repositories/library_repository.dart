import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:drift/drift.dart';
import 'package:rxdart/rxdart.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../models/album_artist.dart';
import '../models/listening_stats.dart';
import '../models/playlist.dart';
import '../models/playlist_cover.dart';
import '../models/track.dart';

enum AffinitySignalType {
  like(10),
  addToPlaylist(8),
  replay(5),
  complete80(3),
  earlySkip(-5),
  unlike(-8);

  final int defaultWeight;
  const AffinitySignalType(this.defaultWeight);
}

class LibraryRepository {
  static const String searchIncludeVideosKey = 'search_include_videos';
  static const String wifiOnlyDownloadsKey = 'wifi_only_downloads';
  static const String onboardingCompletedKey = 'onboarding_completed';
  static const String aiRecommendationsEnabledKey =
      'ai_recommendations_enabled';
  static const String openRouterApiKeySettingKey = 'openrouter_api_key';
  static const String appLocaleOverrideKey = 'app_locale_override';
  static const String autoUpdateCheckEnabledKey = 'auto_update_check_enabled';

  final AppDatabase _db;
  final Uuid _uuid = const Uuid();

  LibraryRepository(this._db);

  AppDatabase get db => _db;

  TrackModel _mapTrack(
    Track row, {
    String? spotifyTrackKey,
    double? matchScore,
  }) {
    return TrackModel(
      id: row.id,
      title: row.title,
      artist: row.artist,
      album: row.album,
      durationMs: row.durationMs,
      thumbnailUrl: row.thumbnailUrl,
      localFilePath: row.localFilePath,
      downloadStatus: DownloadStatus.fromString(row.downloadStatus),
      isLiked: row.isLiked,
      spotifyTrackKey: spotifyTrackKey,
      matchScore: matchScore,
    );
  }

  Future<TrackModel?> getTrack(String trackId) async {
    final row = await (_db.select(
      _db.tracks,
    )..where((t) => t.id.equals(trackId))).getSingleOrNull();
    return row == null ? null : _mapTrack(row);
  }

  Stream<TrackModel?> watchTrack(String trackId) {
    return (_db.select(_db.tracks)..where((t) => t.id.equals(trackId)))
        .watchSingleOrNull()
        .map((row) => row == null ? null : _mapTrack(row));
  }

  Future<void> upsertTrack(TrackModel track) async {
    final existing = await getTrack(track.id);
    if (existing == null) {
      await _db
          .into(_db.tracks)
          .insert(
            TracksCompanion.insert(
              id: track.id,
              title: track.title,
              artist: track.artist,
              album: Value(track.album),
              durationMs: Value(track.durationMs),
              thumbnailUrl: Value(track.thumbnailUrl),
              localFilePath: Value(track.localFilePath),
              downloadStatus: Value(track.downloadStatus.name),
              isLiked: Value(track.isLiked),
            ),
          );
    } else {
      await (_db.update(_db.tracks)..where((t) => t.id.equals(track.id))).write(
        TracksCompanion(
          title: Value(track.title),
          artist: Value(track.artist),
          album: Value(track.album ?? existing.album),
          durationMs: Value(
            track.durationMs > 0 ? track.durationMs : existing.durationMs,
          ),
          thumbnailUrl: Value(track.thumbnailUrl ?? existing.thumbnailUrl),
        ),
      );
    }
  }

  Future<void> toggleLike(TrackModel track) async {
    await upsertTrack(track);
    final current = await getTrack(track.id);
    final nextValue = !(current?.isLiked ?? false);
    await (_db.update(_db.tracks)..where((t) => t.id.equals(track.id))).write(
      TracksCompanion(isLiked: Value(nextValue)),
    );
    await recordAffinitySignal(
      trackId: track.id,
      artistName: track.artist,
      type: nextValue ? AffinitySignalType.like : AffinitySignalType.unlike,
    );
  }

  Future<void> deleteTrack(String trackId) async {
    await _db.transaction(() async {
      await (_db.delete(_db.playlistTracks)
            ..where((pt) => pt.trackId.equals(trackId)))
          .go();
      await (_db.delete(_db.playHistory)
            ..where((ph) => ph.trackId.equals(trackId)))
          .go();
      await (_db.delete(_db.tracks)..where((t) => t.id.equals(trackId))).go();
    });
  }

  Future<void> recordAffinitySignal({
    required String trackId,
    required String artistName,
    required AffinitySignalType type,
    int? weightOverride,
  }) async {
    await _db
        .into(_db.affinitySignals)
        .insert(
          AffinitySignalsCompanion.insert(
            trackId: trackId,
            artistName: artistName,
            signalType: type.name,
            weight: weightOverride ?? type.defaultWeight,
          ),
        );
  }

  Future<List<AffinitySignal>> getAffinitySignals({int limit = 500}) {
    return (_db.select(_db.affinitySignals)
          ..orderBy([(s) => OrderingTerm.desc(s.createdAt)])
          ..limit(limit))
        .get();
  }

  Future<List<TrackModel>> getAllTracksSnapshot({int limit = 500}) async {
    final rows =
        await (_db.select(_db.tracks)
              ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
              ..limit(limit))
            .get();
    return rows.map(_mapTrack).toList();
  }

  Future<List<({PlayHistoryData entry, TrackModel track})>>
  getPlayHistoryWithTracks({int? year, int limit = 2000}) async {
    final query =
        _db.select(_db.playHistory).join([
            innerJoin(
              _db.tracks,
              _db.tracks.id.equalsExp(_db.playHistory.trackId),
            ),
          ])
          ..orderBy([OrderingTerm.desc(_db.playHistory.playedAt)])
          ..limit(limit);

    if (year != null) {
      final start = DateTime(year, 1, 1);
      final end = DateTime(year + 1, 1, 1);
      query.where(
        _db.playHistory.playedAt.isBiggerOrEqualValue(start) &
            _db.playHistory.playedAt.isSmallerThanValue(end),
      );
    }

    final rows = await query.get();
    return rows.map((row) {
      return (
        entry: row.readTable(_db.playHistory),
        track: _mapTrack(row.readTable(_db.tracks)),
      );
    }).toList();
  }

  Future<List<int>> getAvailableStatsYears() async {
    final rows = await (_db.select(
      _db.playHistory,
    )..orderBy([(h) => OrderingTerm.desc(h.playedAt)])).get();
    final years = <int>{};
    for (final row in rows) {
      years.add(row.playedAt.toLocal().year);
    }
    return years.toList()..sort((a, b) => b.compareTo(a));
  }

  Future<void> updateDownloadState(
    String trackId, {
    required DownloadStatus status,
    String? localFilePath,
    bool clearLocalFilePath = false,
  }) async {
    await (_db.update(_db.tracks)..where((t) => t.id.equals(trackId))).write(
      TracksCompanion(
        downloadStatus: Value(status.name),
        localFilePath: clearLocalFilePath
            ? const Value(null)
            : (localFilePath != null
                  ? Value(localFilePath)
                  : const Value.absent()),
      ),
    );
  }

  Stream<List<TrackModel>> watchLikedTracks() {
    return (_db.select(_db.tracks)
          ..where((t) => t.isLiked.equals(true))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch()
        .map((rows) => rows.map(_mapTrack).toList());
  }

  Stream<List<TrackModel>> watchDownloadedTracks() {
    return (_db.select(_db.tracks)
          ..where((t) => t.downloadStatus.equals(DownloadStatus.completed.name))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch()
        .map((rows) => rows.map(_mapTrack).toList());
  }

  Stream<List<TrackModel>> watchRecentTracks({int limit = 12}) {
    return (_db.select(_db.tracks)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
          ..limit(limit))
        .watch()
        .map((rows) => rows.map(_mapTrack).toList());
  }

  Stream<List<PlaylistModel>> watchPlaylists() {
    final playlistsStream = (_db.select(
      _db.playlists,
    )..orderBy([(p) => OrderingTerm.desc(p.createdAt)])).watch();
    final linksStream = _db.select(_db.playlistTracks).watch();

    return Rx.combineLatest2<
      List<Playlist>,
      List<PlaylistTrack>,
      List<PlaylistModel>
    >(playlistsStream, linksStream, (rows, links) {
      final counts = <String, int>{};
      for (final link in links) {
        counts[link.playlistId] = (counts[link.playlistId] ?? 0) + 1;
      }
      return rows
          .map(
            (row) => PlaylistModel(
              id: row.id,
              name: row.name,
              description: row.description,
              coverUrl: row.coverUrl,
              sourceType: PlaylistSourceType.fromString(row.sourceType),
              externalSourceId: row.externalSourceId,
              keepOffline: row.keepOffline,
              lastSyncedAt: row.lastSyncedAt,
              createdAt: row.createdAt,
              trackCount: counts[row.id] ?? 0,
            ),
          )
          .toList();
    });
  }

  Future<PlaylistModel?> getPlaylistById(String playlistId) async {
    final row = await (_db.select(
      _db.playlists,
    )..where((p) => p.id.equals(playlistId))).getSingleOrNull();
    if (row == null) return null;
    final countExp = _db.playlistTracks.trackId.count();
    final countRow =
        await (_db.selectOnly(_db.playlistTracks)
              ..addColumns([countExp])
              ..where(_db.playlistTracks.playlistId.equals(row.id)))
            .getSingle();
    return PlaylistModel(
      id: row.id,
      name: row.name,
      description: row.description,
      coverUrl: row.coverUrl,
      sourceType: PlaylistSourceType.fromString(row.sourceType),
      externalSourceId: row.externalSourceId,
      keepOffline: row.keepOffline,
      lastSyncedAt: row.lastSyncedAt,
      createdAt: row.createdAt,
      trackCount: countRow.read(countExp) ?? 0,
    );
  }

  Stream<PlaylistModel?> watchPlaylistById(String playlistId) {
    return (_db.select(_db.playlists)..where((p) => p.id.equals(playlistId)))
        .watchSingleOrNull()
        .asyncMap((row) async {
          if (row == null) return null;
          final countExp = _db.playlistTracks.trackId.count();
          final countRow =
              await (_db.selectOnly(_db.playlistTracks)
                    ..addColumns([countExp])
                    ..where(_db.playlistTracks.playlistId.equals(row.id)))
                  .getSingle();
          return PlaylistModel(
            id: row.id,
            name: row.name,
            description: row.description,
            coverUrl: row.coverUrl,
            sourceType: PlaylistSourceType.fromString(row.sourceType),
            externalSourceId: row.externalSourceId,
            keepOffline: row.keepOffline,
            lastSyncedAt: row.lastSyncedAt,
            createdAt: row.createdAt,
            trackCount: countRow.read(countExp) ?? 0,
          );
        });
  }

  Future<PlaylistModel?> getPlaylistByExternalSourceId(
    String externalId,
  ) async {
    final row = await (_db.select(
      _db.playlists,
    )..where((p) => p.externalSourceId.equals(externalId))).getSingleOrNull();
    if (row == null) return null;
    return getPlaylistById(row.id);
  }

  Future<PlaylistModel> createLocalPlaylist({
    required String name,
    String? description,
    String? coverUrl,
  }) async {
    final id = _uuid.v4();
    final trimmedName = sanitizePlaylistName(name);
    final effectiveCover = (coverUrl != null && coverUrl.trim().isNotEmpty)
        ? coverUrl.trim()
        : PlaylistCoverSpec.fromNameSeed(trimmedName).toStorageUri();
    await _db
        .into(_db.playlists)
        .insert(
          PlaylistsCompanion.insert(
            id: id,
            name: trimmedName,
            description: Value(description),
            coverUrl: Value(effectiveCover),
            sourceType: Value(PlaylistSourceType.local.name),
          ),
        );
    return (await getPlaylistById(id))!;
  }

  Future<void> updatePlaylistCover(String playlistId, String? coverUrl) async {
    await (_db.update(_db.playlists)..where((p) => p.id.equals(playlistId)))
        .write(PlaylistsCompanion(coverUrl: Value(coverUrl)));
  }

  /// Watches up to 4 distinct track artwork URLs per playlist for 2x2 mosaics.
  Stream<Map<String, List<String>>> watchAllPlaylistMosaicCovers() {
    final query = _db.select(_db.playlistTracks).join([
      innerJoin(
        _db.tracks,
        _db.tracks.id.equalsExp(_db.playlistTracks.trackId),
      ),
    ])..orderBy([OrderingTerm.asc(_db.playlistTracks.position)]);

    return query.watch().map((rows) {
      final result = <String, List<String>>{};
      for (final row in rows) {
        final link = row.readTable(_db.playlistTracks);
        final track = row.readTable(_db.tracks);
        final thumb = track.thumbnailUrl?.trim();
        if (thumb == null || thumb.isEmpty) continue;
        final list = result.putIfAbsent(link.playlistId, () => <String>[]);
        if (list.length < 4 && !list.contains(thumb)) {
          list.add(thumb);
        }
      }
      return result;
    });
  }

  Future<PlaylistModel> upsertSpotifyPlaylist({
    required String externalSourceId,
    required String name,
    String? description,
    String? coverUrl,
  }) async {
    final existing = await getPlaylistByExternalSourceId(externalSourceId);
    final now = DateTime.now();
    if (existing != null) {
      await (_db.update(
        _db.playlists,
      )..where((p) => p.id.equals(existing.id))).write(
        PlaylistsCompanion(
          name: Value(name),
          description: Value(description ?? existing.description),
          coverUrl: Value(coverUrl ?? existing.coverUrl),
          lastSyncedAt: Value(now),
        ),
      );
      return (await getPlaylistById(existing.id))!;
    }

    final id = _uuid.v4();
    await _db
        .into(_db.playlists)
        .insert(
          PlaylistsCompanion.insert(
            id: id,
            name: name,
            description: Value(description),
            coverUrl: Value(coverUrl),
            sourceType: Value(PlaylistSourceType.spotify.name),
            externalSourceId: Value(externalSourceId),
            lastSyncedAt: Value(now),
          ),
        );
    return (await getPlaylistById(id))!;
  }

  Future<void> setPlaylistKeepOffline(
    String playlistId,
    bool keepOffline,
  ) async {
    await (_db.update(_db.playlists)..where((p) => p.id.equals(playlistId)))
        .write(PlaylistsCompanion(keepOffline: Value(keepOffline)));
  }

  Future<void> deletePlaylist(String playlistId) async {
    await (_db.delete(
      _db.playlists,
    )..where((p) => p.id.equals(playlistId))).go();
  }

  Stream<List<TrackModel>> watchPlaylistTracks(String playlistId) {
    final query =
        _db.select(_db.playlistTracks).join([
            innerJoin(
              _db.tracks,
              _db.tracks.id.equalsExp(_db.playlistTracks.trackId),
            ),
          ])
          ..where(_db.playlistTracks.playlistId.equals(playlistId))
          ..orderBy([OrderingTerm.asc(_db.playlistTracks.position)]);

    return query.watch().map((rows) {
      return rows.map((row) {
        final track = row.readTable(_db.tracks);
        final link = row.readTable(_db.playlistTracks);
        return _mapTrack(
          track,
          spotifyTrackKey: link.spotifyTrackKey,
          matchScore: link.matchScore,
        );
      }).toList();
    });
  }

  Future<List<TrackModel>> getPlaylistTracks(String playlistId) async {
    final query =
        _db.select(_db.playlistTracks).join([
            innerJoin(
              _db.tracks,
              _db.tracks.id.equalsExp(_db.playlistTracks.trackId),
            ),
          ])
          ..where(_db.playlistTracks.playlistId.equals(playlistId))
          ..orderBy([OrderingTerm.asc(_db.playlistTracks.position)]);

    final rows = await query.get();
    return rows.map((row) {
      final track = row.readTable(_db.tracks);
      final link = row.readTable(_db.playlistTracks);
      return _mapTrack(
        track,
        spotifyTrackKey: link.spotifyTrackKey,
        matchScore: link.matchScore,
      );
    }).toList();
  }

  Future<void> addTrackToPlaylist(
    String playlistId,
    TrackModel track, {
    int? position,
    String? spotifyTrackKey,
    double? matchScore,
  }) async {
    await upsertTrack(track);
    final pos = position ?? (await getPlaylistTracks(playlistId)).length;
    await _db
        .into(_db.playlistTracks)
        .insertOnConflictUpdate(
          PlaylistTracksCompanion.insert(
            playlistId: playlistId,
            trackId: track.id,
            position: Value(pos),
            spotifyTrackKey: Value(spotifyTrackKey),
            matchScore: Value(matchScore),
          ),
        );
    await recordAffinitySignal(
      trackId: track.id,
      artistName: track.artist,
      type: AffinitySignalType.addToPlaylist,
    );
  }

  Future<void> replaceTrackInPlaylist({
    required String playlistId,
    required String oldTrackId,
    required TrackModel newTrack,
    double? matchScore,
  }) async {
    final existingLink =
        await (_db.select(_db.playlistTracks)..where(
              (pt) =>
                  pt.playlistId.equals(playlistId) &
                  pt.trackId.equals(oldTrackId),
            ))
            .getSingleOrNull();
    if (existingLink == null) return;

    await upsertTrack(newTrack);
    await _db.transaction(() async {
      await (_db.delete(_db.playlistTracks)..where(
            (pt) =>
                pt.playlistId.equals(playlistId) &
                pt.trackId.equals(oldTrackId),
          ))
          .go();
      await _db
          .into(_db.playlistTracks)
          .insertOnConflictUpdate(
            PlaylistTracksCompanion.insert(
              playlistId: playlistId,
              trackId: newTrack.id,
              position: Value(existingLink.position),
              spotifyTrackKey: Value(existingLink.spotifyTrackKey),
              matchScore: Value(matchScore ?? 1.0),
            ),
          );
    });
  }

  Future<void> removeTrackFromPlaylist(
    String playlistId,
    String trackId,
  ) async {
    await (_db.delete(_db.playlistTracks)..where(
          (pt) => pt.playlistId.equals(playlistId) & pt.trackId.equals(trackId),
        ))
        .go();
  }

  /// Atomically reconciles a playlist's tracks to match [orderedEntries] exactly
  /// (handling additions, removals, and track reordering in a single transaction).
  Future<void> reconcilePlaylistTracks(
    String playlistId,
    List<({TrackModel track, String? spotifyTrackKey, double? matchScore})>
    orderedEntries,
  ) async {
    for (final entry in orderedEntries) {
      await upsertTrack(entry.track);
    }
    await _db.transaction(() async {
      await (_db.delete(
        _db.playlistTracks,
      )..where((pt) => pt.playlistId.equals(playlistId))).go();

      final seenIds = <String>{};
      var pos = 0;
      for (final entry in orderedEntries) {
        if (!seenIds.add(entry.track.id)) continue;
        await _db
            .into(_db.playlistTracks)
            .insertOnConflictUpdate(
              PlaylistTracksCompanion.insert(
                playlistId: playlistId,
                trackId: entry.track.id,
                position: Value(pos++),
                spotifyTrackKey: Value(entry.spotifyTrackKey),
                matchScore: Value(entry.matchScore),
              ),
            );
      }
    });
  }

  Future<String?> getSetting(String key) async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Stream<String?> watchSetting(String key) {
    return (_db.select(_db.appSettings)..where((s) => s.key.equals(key)))
        .watchSingleOrNull()
        .map((row) => row?.value);
  }

  Future<void> setSetting(String key, String value) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value),
        );
  }

  Future<void> deleteSetting(String key) async {
    await (_db.delete(_db.appSettings)..where((s) => s.key.equals(key))).go();
  }

  Stream<bool> watchSearchIncludeVideos() =>
      watchSetting(searchIncludeVideosKey).map((value) => value == 'true');

  Future<void> setSearchIncludeVideos(bool value) =>
      setSetting(searchIncludeVideosKey, value ? 'true' : 'false');

  Future<bool> getAiRecommendationsEnabled() async {
    final value = await getSetting(aiRecommendationsEnabledKey);
    return value == 'true';
  }

  Stream<bool> watchAiRecommendationsEnabled() {
    return watchSetting(aiRecommendationsEnabledKey)
        .map((value) => value == 'true');
  }

  Future<void> setAiRecommendationsEnabled(bool value) async {
    await setSetting(aiRecommendationsEnabledKey, value ? 'true' : 'false');
  }

  Future<bool> getAutoUpdateCheckEnabled() async {
    final value = await getSetting(autoUpdateCheckEnabledKey);
    return value == 'true';
  }

  Stream<bool> watchAutoUpdateCheckEnabled() {
    return watchSetting(autoUpdateCheckEnabledKey)
        .map((value) => value == 'true');
  }

  Future<void> setAutoUpdateCheckEnabled(bool value) async {
    await setSetting(autoUpdateCheckEnabledKey, value ? 'true' : 'false');
  }

  static const _secrets = FlutterSecureStorage();

  Future<String?> getOpenRouterApiKey() async {
    final legacy = await getSetting(openRouterApiKeySettingKey);
    final stored = await _secrets.read(key: openRouterApiKeySettingKey);
    if (legacy == null) return stored;
    // Remove the old value only after the secure store accepted the key.
    await setOpenRouterApiKey(stored ?? legacy);
    return stored ?? legacy;
  }

  Future<void> setOpenRouterApiKey(String? key) async {
    final value = key?.trim() ?? '';
    await _secrets.write(
      key: openRouterApiKeySettingKey,
      value: value.isEmpty ? null : value,
    );
    await deleteSetting(openRouterApiKeySettingKey);
  }

  Stream<String?> watchAppLocaleOverride() =>
      watchSetting(appLocaleOverrideKey);

  Future<void> setAppLocaleOverride(String? languageCode) async {
    final code = languageCode?.trim().toLowerCase() ?? '';
    if (code.isEmpty || code == 'system') {
      await deleteSetting(appLocaleOverrideKey);
    } else {
      await setSetting(appLocaleOverrideKey, code);
    }
  }

  Future<bool> getWifiOnlyDownloads() async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((s) => s.key.equals(wifiOnlyDownloadsKey))).getSingleOrNull();
    if (row == null) return true;
    return row.value == 'true';
  }

  Stream<bool> watchWifiOnlyDownloads() {
    return (_db.select(_db.appSettings)
          ..where((s) => s.key.equals(wifiOnlyDownloadsKey)))
        .watchSingleOrNull()
        .map((row) => row == null ? true : row.value == 'true');
  }

  Future<void> setWifiOnlyDownloads(bool value) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: wifiOnlyDownloadsKey,
            value: value ? 'true' : 'false',
          ),
        );
  }

  Future<int> recordPlay(TrackModel track, {int listenedMs = 0}) async {
    await upsertTrack(track);
    return _db
        .into(_db.playHistory)
        .insert(
          PlayHistoryCompanion.insert(
            trackId: track.id,
            listenedMs: Value(listenedMs),
          ),
        );
  }

  Future<void> updatePlayDuration(int historyId, int listenedMs) async {
    if (listenedMs <= 0) return;
    await (_db.update(_db.playHistory)..where((h) => h.id.equals(historyId)))
        .write(PlayHistoryCompanion(listenedMs: Value(listenedMs)));
  }

  Future<List<DateTime>> getAvailableStatsMonths() async {
    final rows = await _db.select(_db.playHistory).get();
    final now = DateTime.now();
    final monthsSet = <DateTime>{DateTime(now.year, now.month)};
    for (final row in rows) {
      monthsSet.add(DateTime(row.playedAt.year, row.playedAt.month));
    }
    final list = monthsSet.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  Stream<MonthlyListeningStats> watchMonthlyStats(DateTime? month) {
    if (month == null) {
      return _watchStatsRange(start: null, end: null, periodLabel: null);
    }
    return _watchStatsRange(
      start: DateTime(month.year, month.month, 1),
      end: DateTime(month.year, month.month + 1, 1),
      periodLabel: month,
    );
  }

  Stream<MonthlyListeningStats> watchAnnualStats(int year) {
    return _watchStatsRange(
      start: DateTime(year, 1, 1),
      end: DateTime(year + 1, 1, 1),
      periodLabel: DateTime(year, 1, 1),
    );
  }

  Stream<MonthlyListeningStats> _watchStatsRange({
    required DateTime? start,
    required DateTime? end,
    required DateTime? periodLabel,
  }) {
    final query = _db.select(_db.playHistory).join([
      innerJoin(_db.tracks, _db.tracks.id.equalsExp(_db.playHistory.trackId)),
    ]);

    if (start != null && end != null) {
      query.where(
        _db.playHistory.playedAt.isBiggerOrEqualValue(start) &
            _db.playHistory.playedAt.isSmallerThanValue(end),
      );
    }

    final month = periodLabel;

    return query.watch().map((rows) {
      var totalMs = 0;
      final trackCounts = <String, int>{};
      final trackMs = <String, int>{};
      final trackModels = <String, TrackModel>{};

      final artistCounts = <String, int>{};
      final artistMs = <String, int>{};
      final artistThumbs = <String, String?>{};

      final playsByDay = <int, int>{};
      var morning = 0;
      var afternoon = 0;
      var evening = 0;
      var night = 0;

      for (final row in rows) {
        final history = row.readTable(_db.playHistory);
        final trackRow = row.readTable(_db.tracks);
        final track = _mapTrack(trackRow);

        final effectiveMs = history.listenedMs > 0
            ? history.listenedMs
            : track.durationMs;
        totalMs += effectiveMs;

        trackCounts[track.id] = (trackCounts[track.id] ?? 0) + 1;
        trackMs[track.id] = (trackMs[track.id] ?? 0) + effectiveMs;
        trackModels[track.id] = track;

        final primaryArtist = track.artist
            .split(
              RegExp(r',|;|&|\bfeat\.?\b|\bpart\.?\b', caseSensitive: false),
            )
            .first
            .trim();
        final artistKey = primaryArtist.isEmpty ? track.artist : primaryArtist;

        artistCounts[artistKey] = (artistCounts[artistKey] ?? 0) + 1;
        artistMs[artistKey] = (artistMs[artistKey] ?? 0) + effectiveMs;
        artistThumbs[artistKey] ??= track.thumbnailUrl;

        final localTime = history.playedAt.toLocal();
        playsByDay[localTime.day] = (playsByDay[localTime.day] ?? 0) + 1;
        final hour = localTime.hour;
        if (hour >= 6 && hour < 12) {
          morning++;
        } else if (hour >= 12 && hour < 18) {
          afternoon++;
        } else if (hour >= 18) {
          evening++;
        } else {
          night++;
        }
      }

      final topTracks =
          trackModels.entries
              .map(
                (e) => TopTrackStat(
                  track: e.value,
                  playCount: trackCounts[e.key] ?? 0,
                  totalMs: trackMs[e.key] ?? 0,
                ),
              )
              .toList()
            ..sort((a, b) {
              final cmp = b.playCount.compareTo(a.playCount);
              return cmp != 0 ? cmp : b.totalMs.compareTo(a.totalMs);
            });

      final topArtists =
          artistCounts.entries
              .map(
                (e) => TopArtistStat(
                  artist: e.key,
                  thumbnailUrl: artistThumbs[e.key],
                  playCount: e.value,
                  totalMs: artistMs[e.key] ?? 0,
                ),
              )
              .toList()
            ..sort((a, b) {
              final cmp = b.playCount.compareTo(a.playCount);
              return cmp != 0 ? cmp : b.totalMs.compareTo(a.totalMs);
            });

      return MonthlyListeningStats(
        month: month,
        totalPlays: rows.length,
        totalListenedMs: totalMs,
        uniqueTracks: trackModels.length,
        uniqueArtists: artistCounts.length,
        topTracks: topTracks.take(10).toList(),
        topArtists: topArtists.take(5).toList(),
        playsByDay: playsByDay,
        timeOfDayBreakdown: [
          TimeOfDayStat(label: 'Manhã', playCount: morning),
          TimeOfDayStat(label: 'Tarde', playCount: afternoon),
          TimeOfDayStat(label: 'Noite', playCount: evening),
          TimeOfDayStat(label: 'Madrugada', playCount: night),
        ],
      );
    });
  }

  Future<List<TrackModel>> getRecentHistory({int limit = 25}) async {
    final query =
        _db.select(_db.playHistory).join([
            innerJoin(
              _db.tracks,
              _db.tracks.id.equalsExp(_db.playHistory.trackId),
            ),
          ])
          ..orderBy([OrderingTerm.desc(_db.playHistory.playedAt)])
          ..limit(limit);

    final rows = await query.get();
    final seen = <String>{};
    final tracks = <TrackModel>[];
    for (final row in rows) {
      final track = row.readTable(_db.tracks);
      if (seen.add(track.id)) {
        tracks.add(_mapTrack(track));
      }
    }
    return tracks;
  }

  Future<List<TrackModel>> getLikedTracksSnapshot({int limit = 30}) async {
    final rows =
        await (_db.select(_db.tracks)
              ..where((t) => t.isLiked.equals(true))
              ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
              ..limit(limit))
            .get();
    return rows.map(_mapTrack).toList();
  }

  Future<List<PlaylistModel>> getPlaylistsSnapshot() async {
    return watchPlaylists().first;
  }

  Future<String?> getAiCache(
    String key, {
    Duration maxAge = const Duration(hours: 6),
  }) async {
    final row = await (_db.select(
      _db.aiCache,
    )..where((c) => c.cacheKey.equals(key))).getSingleOrNull();
    if (row == null) return null;
    if (DateTime.now().difference(row.updatedAt) > maxAge) {
      return null;
    }
    return row.payloadJson;
  }

  Future<void> setAiCache(String key, String payloadJson) async {
    await _db
        .into(_db.aiCache)
        .insertOnConflictUpdate(
          AiCacheCompanion.insert(
            cacheKey: key,
            payloadJson: payloadJson,
            updatedAt: Value(DateTime.now()),
          ),
        );
  }

  Future<bool> getOnboardingCompleted() async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((s) => s.key.equals(onboardingCompletedKey))).getSingleOrNull();
    return row?.value == 'true';
  }

  Future<void> setOnboardingCompleted(bool value) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: onboardingCompletedKey,
            value: value ? 'true' : 'false',
          ),
        );
  }

  Stream<List<ArtistModel>> watchFavoriteArtists() {
    return (_db.select(
      _db.favoriteArtists,
    )..orderBy([(a) => OrderingTerm.desc(a.createdAt)])).watch().map(
      (rows) => rows
          .map(
            (r) => ArtistModel(
              id: r.id,
              name: r.name,
              subtitle: r.subtitle,
              thumbnailUrl: r.thumbnailUrl,
            ),
          )
          .toList(),
    );
  }

  Stream<bool> watchIsArtistFavorite(String artistId) {
    return (_db.select(_db.favoriteArtists)
          ..where((a) => a.id.equals(artistId)))
        .watchSingleOrNull()
        .map((row) => row != null);
  }

  Future<void> toggleFavoriteArtist(ArtistModel artist) async {
    final existing = await (_db.select(
      _db.favoriteArtists,
    )..where((a) => a.id.equals(artist.id))).getSingleOrNull();
    if (existing != null) {
      await (_db.delete(
        _db.favoriteArtists,
      )..where((a) => a.id.equals(artist.id))).go();
    } else {
      await _db
          .into(_db.favoriteArtists)
          .insertOnConflictUpdate(
            FavoriteArtistsCompanion.insert(
              id: artist.id,
              name: artist.name,
              subtitle: Value(artist.subtitle),
              thumbnailUrl: Value(artist.thumbnailUrl),
            ),
          );
    }
  }

  Stream<List<AlbumModel>> watchFavoriteAlbums() {
    return (_db.select(
      _db.favoriteAlbums,
    )..orderBy([(a) => OrderingTerm.desc(a.createdAt)])).watch().map(
      (rows) => rows
          .map(
            (r) => AlbumModel(
              id: r.id,
              title: r.title,
              artist: r.artist,
              year: r.year,
              thumbnailUrl: r.thumbnailUrl,
            ),
          )
          .toList(),
    );
  }

  Stream<bool> watchIsAlbumFavorite(String albumId) {
    return (_db.select(_db.favoriteAlbums)..where((a) => a.id.equals(albumId)))
        .watchSingleOrNull()
        .map((row) => row != null);
  }

  Future<void> toggleFavoriteAlbum(AlbumModel album) async {
    final existing = await (_db.select(
      _db.favoriteAlbums,
    )..where((a) => a.id.equals(album.id))).getSingleOrNull();
    if (existing != null) {
      await (_db.delete(
        _db.favoriteAlbums,
      )..where((a) => a.id.equals(album.id))).go();
    } else {
      await _db
          .into(_db.favoriteAlbums)
          .insertOnConflictUpdate(
            FavoriteAlbumsCompanion.insert(
              id: album.id,
              title: album.title,
              artist: album.artist,
              year: Value(album.year),
              thumbnailUrl: Value(album.thumbnailUrl),
            ),
          );
    }
  }

  Future<PlaylistModel> saveAlbumAsPlaylist(AlbumDetailData data) async {
    final playlist = await createLocalPlaylist(
      name: data.album.title,
      description:
          'Álbum • ${data.album.artist}${data.album.year != null ? ' (${data.album.year})' : ''}',
      coverUrl: data.album.thumbnailUrl,
    );
    await addAlbumToPlaylist(playlist.id, data.tracks);
    return (await getPlaylistById(playlist.id)) ?? playlist;
  }

  Future<void> addAlbumToPlaylist(
    String playlistId,
    List<TrackModel> tracks,
  ) async {
    final currentLen = (await getPlaylistTracks(playlistId)).length;
    for (var i = 0; i < tracks.length; i++) {
      await addTrackToPlaylist(playlistId, tracks[i], position: currentLen + i);
    }
  }
}

/// Cleans a user-provided playlist name: drops control characters and lone
/// UTF-16 surrogates (which crash text rendering), collapses whitespace and
/// limits the length by characters (so emoji are never cut in half).
String sanitizePlaylistName(String input, {int maxLength = 60}) {
  final buffer = StringBuffer();
  final units = input.codeUnits;
  for (var i = 0; i < units.length; i++) {
    final u = units[i];
    if (u >= 0xD800 && u <= 0xDBFF) {
      if (i + 1 < units.length &&
          units[i + 1] >= 0xDC00 &&
          units[i + 1] <= 0xDFFF) {
        buffer.writeCharCode(
          0x10000 + ((u - 0xD800) << 10) + (units[i + 1] - 0xDC00),
        );
        i++;
      }
      continue; // lone high surrogate
    }
    if (u >= 0xDC00 && u <= 0xDFFF) continue; // lone low surrogate
    if (u < 0x20 || (u >= 0x7F && u < 0xA0) || u == 0x200B || u == 0xFEFF) {
      if (u == 0x09 || u == 0x0A || u == 0x0D) buffer.write(' ');
      continue;
    }
    buffer.writeCharCode(u);
  }
  var out = buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  final runes = out.runes.toList();
  if (runes.length > maxLength) {
    out = String.fromCharCodes(runes.take(maxLength)).trim();
  }
  return out.isEmpty ? 'Playlist' : out;
}
