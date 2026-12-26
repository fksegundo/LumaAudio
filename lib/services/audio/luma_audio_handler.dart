import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';

import '../../core/utils/artwork_url.dart';
import '../../core/utils/string_similarity.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/sources/yt_stream_resolver.dart';
import '../../data/sources/ytm_innertube_client.dart';
import 'ranged_audio_source.dart';

enum RepeatModeOption { off, all, one }

class LumaAudioHandler extends BaseAudioHandler with QueueHandler {
  final AudioPlayer _player = AudioPlayer();
  final AudioStreamResolver _streamResolver;
  final LibraryRepository _repository;
  final MusicSearchClient? _musicSearch;

  final BehaviorSubject<List<TrackModel>> _trackQueue =
      BehaviorSubject<List<TrackModel>>.seeded(const []);
  final BehaviorSubject<int> _currentIndex = BehaviorSubject<int>.seeded(-1);
  final BehaviorSubject<bool> _shuffleEnabled =
      BehaviorSubject<bool>.seeded(false);
  final BehaviorSubject<RepeatModeOption> _repeatMode =
      BehaviorSubject<RepeatModeOption>.seeded(RepeatModeOption.off);
  final BehaviorSubject<String?> _lastError =
      BehaviorSubject<String?>.seeded(null);
  final BehaviorSubject<bool> _isResolving = BehaviorSubject<bool>.seeded(false);

  bool _preResolvingNext = false;
  int? _activeHistoryId;
  int _playRequestId = 0;
  StreamSubscription<PlaybackEvent>? _eventSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<PlayerState>? _stateSub;

  LumaAudioHandler({
    required this._streamResolver,
    required this._repository,
    this._musicSearch,
  }) {
    _init();
  }

  Stream<List<TrackModel>> get trackQueueStream => _trackQueue.stream;
  Stream<int> get currentIndexStream => _currentIndex.stream;
  Stream<bool> get shuffleStream => _shuffleEnabled.stream;
  Stream<RepeatModeOption> get repeatModeStream => _repeatMode.stream;
  Stream<String?> get errorStream => _lastError.stream;
  Stream<bool> get isLoadingStream => _isResolving.stream;
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration> get bufferedPositionStream => _player.bufferedPositionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<bool> get playingStream => _player.playingStream;

  TrackModel? get currentTrack {
    final index = _currentIndex.value;
    final list = _trackQueue.value;
    if (index < 0 || index >= list.length) return null;
    return list[index];
  }

  List<TrackModel> get currentQueue => _trackQueue.value;

  Future<void> _init() async {
    final session = await AudioSession.instance;
    await session.configure(
      const AudioSessionConfiguration.music(),
    );
    await session.setActive(true);
    session.becomingNoisyEventStream.listen((_) => pause());
    session.interruptionEventStream.listen((event) {
      if (event.begin) {
        pause();
      } else if (event.type == AudioInterruptionType.pause ||
          event.type == AudioInterruptionType.duck) {
        play();
      }
    });

    _eventSub = _player.playbackEventStream.listen(
      _broadcastState,
      onError: (Object e, StackTrace st) {
        _lastError.add(e.toString());
      },
    );

    _stateSub = _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _handleTrackCompleted();
      }
    });

    // Pre-resolve the next track URL during the last 20 seconds for smoother transitions.
    _positionSub = _player.positionStream.listen((pos) {
      final duration = _player.duration;
      if (duration == null || duration == Duration.zero) return;
      final remaining = duration - pos;
      if (remaining.inSeconds <= 20 && !_preResolvingNext) {
        _preResolveNextTrack();
      }
    });
  }

  void _broadcastState(PlaybackEvent event) {
    final playing = _player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.play,
          MediaAction.pause,
          MediaAction.playPause,
          MediaAction.stop,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: const {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[_player.processingState]!,
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: _currentIndex.value >= 0 ? _currentIndex.value : null,
      ),
    );
  }

  MediaItem _toMediaItem(TrackModel track) {
    final upgradedArt = upgradeArtworkUrl(track.thumbnailUrl, targetSize: 1080);
    return MediaItem(
      id: track.id,
      title: track.title,
      artist: track.artist,
      album: track.album ?? 'LumaAudio',
      duration: track.durationMs > 0
          ? Duration(milliseconds: track.durationMs)
          : null,
      artUri: upgradedArt != null && upgradedArt.isNotEmpty
          ? Uri.tryParse(upgradedArt)
          : null,
    );
  }

  Future<void> playTracks(List<TrackModel> tracks, {int startIndex = 0}) async {
    if (tracks.isEmpty) return;
    final safeIndex = startIndex.clamp(0, tracks.length - 1);
    final prevQueue = List<TrackModel>.from(_trackQueue.value);
    final prevIndex = _currentIndex.value;
    final prevMediaItem = mediaItem.value;
    await _playAtIndex(
      safeIndex,
      candidateQueue: List<TrackModel>.from(tracks),
      prevQueue: prevQueue,
      prevIndex: prevIndex,
      prevMediaItem: prevMediaItem,
    );
  }

  Future<void> playTrack(TrackModel track) async {
    await playTracks([track], startIndex: 0);
  }

  Future<void> enqueueTrack(TrackModel track) async {
    final updated = List<TrackModel>.from(_trackQueue.value)..add(track);
    _trackQueue.add(updated);
    queue.add(updated.map(_toMediaItem).toList());
    if (_currentIndex.value < 0) {
      await _playAtIndex(0);
    }
  }

  Future<void> _flushActivePlayDuration() async {
    final historyId = _activeHistoryId;
    if (historyId == null) return;
    _activeHistoryId = null;
    final posMs = _player.position.inMilliseconds;
    if (posMs > 5000) {
      await _repository.updatePlayDuration(historyId, posMs);
    }
  }

  Future<ResolvedAudioStream?> _resolveWithAlternate(TrackModel track) async {
    try {
      return await _streamResolver.resolve(track.id);
    } catch (_) {
      // One retry with fresh stream URL in case a cached URL expired / 403'd.
      try {
        _streamResolver.invalidate(track.id);
        return await _streamResolver.resolve(track.id, forceRefresh: true);
      } catch (_) {
        // Fallback: search YouTube Music for an alternate playable upload.
        final search = _musicSearch;
        if (search == null) return null;
        final candidates = await search.searchSongs(
          '${track.title} ${track.artist}',
          limit: 5,
        );
        for (final candidate in candidates) {
          if (candidate.id == track.id) continue;
          final score = computeMatchScore(
            sourceTitle: track.title,
            sourceArtist: track.artist,
            sourceDurationMs: track.durationMs,
            candidateTitle: candidate.title,
            candidateArtist: candidate.artist,
            candidateDurationMs: candidate.durationMs,
          );
          if (score < 0.72) continue;
          try {
            return await _streamResolver.resolve(
              candidate.id,
              forceRefresh: true,
            );
          } catch (_) {
            continue;
          }
        }
        return null;
      }
    }
  }

  Future<void> _setStreamSource(ResolvedAudioStream stream) async {
    if (stream.hasPoToken) {
      try {
        await _player.setAudioSource(
          AudioSource.uri(stream.url, headers: stream.headers),
        );
        return;
      } catch (_) {
        // Fall through to ranged chunked source.
      }
    }
    await _player.setAudioSource(RangedAudioSource(stream));
  }

  void _rollbackPlaybackState({
    required List<TrackModel> prevQueue,
    required int prevIndex,
    required MediaItem? prevMediaItem,
  }) {
    _trackQueue.add(prevQueue);
    queue.add(prevQueue.map(_toMediaItem).toList());
    _currentIndex.add(prevIndex);
    if (prevMediaItem != null) {
      mediaItem.add(prevMediaItem);
    }
  }

  Future<void> _playAtIndex(
    int index, {
    List<TrackModel>? candidateQueue,
    List<TrackModel>? prevQueue,
    int? prevIndex,
    MediaItem? prevMediaItem,
  }) async {
    final targetQueue = candidateQueue ?? _trackQueue.value;
    if (index < 0 || index >= targetQueue.length) return;

    final snapshotQueue = prevQueue ?? List<TrackModel>.from(_trackQueue.value);
    final snapshotIndex = prevIndex ?? _currentIndex.value;
    final snapshotMediaItem = prevMediaItem ?? mediaItem.value;
    final requestId = ++_playRequestId;

    _lastError.add(null);
    _isResolving.add(true);
    _preResolvingNext = false;

    final track = targetQueue[index];
    await _repository.upsertTrack(track);
    final persisted = await _repository.getTrack(track.id) ?? track;
    if (requestId != _playRequestId) return;

    try {
      // Offline-first: play local file immediately when available.
      final localPath = persisted.localFilePath;
      if (localPath != null && localPath.isNotEmpty) {
        final localFile = File(localPath);
        if (await localFile.exists()) {
          if (requestId != _playRequestId) return;
          await _flushActivePlayDuration();
          _trackQueue.add(targetQueue);
          queue.add(targetQueue.map(_toMediaItem).toList());
          _currentIndex.add(index);
          mediaItem.add(_toMediaItem(persisted));
          await _player.setAudioSource(AudioSource.file(localPath));
          _activeHistoryId = await _repository.recordPlay(persisted);
          _isResolving.add(false);
          await _player.play();
          return;
        }
      }

      final stream = await _resolveWithAlternate(persisted);
      if (requestId != _playRequestId) return;

      if (stream == null) {
        _isResolving.add(false);
        if (_player.playing && snapshotIndex >= 0) {
          _rollbackPlaybackState(
            prevQueue: snapshotQueue,
            prevIndex: snapshotIndex,
            prevMediaItem: snapshotMediaItem,
          );
        }
        _lastError.add(
          'Faixa "${persisted.title}" indisponível para reprodução.',
        );
        return;
      }

      await _flushActivePlayDuration();
      _trackQueue.add(targetQueue);
      queue.add(targetQueue.map(_toMediaItem).toList());
      _currentIndex.add(index);
      mediaItem.add(_toMediaItem(persisted));

      await _setStreamSource(stream);
      if (requestId != _playRequestId) return;

      _activeHistoryId = await _repository.recordPlay(persisted);
      _isResolving.add(false);
      await _player.play();
    } catch (e) {
      if (requestId != _playRequestId) return;
      _isResolving.add(false);
      if (_player.playing && snapshotIndex >= 0) {
        _rollbackPlaybackState(
          prevQueue: snapshotQueue,
          prevIndex: snapshotIndex,
          prevMediaItem: snapshotMediaItem,
        );
      }
      _lastError.add('Erro ao reproduzir "${persisted.title}": $e');
    }
  }

  void _preResolveNextTrack() {
    final nextIdx = _computeNextIndex(autoAdvance: true);
    if (nextIdx == null || nextIdx == _currentIndex.value) return;
    final nextTrack = _trackQueue.value[nextIdx];
    if (nextTrack.isDownloaded) return;

    _preResolvingNext = true;
    unawaited(
      _streamResolver.resolve(nextTrack.id).catchError((_) => ResolvedAudioStream(
            url: Uri(),
            mimeType: '',
            fileExtension: '',
            bitrate: 0,
            totalBytes: 0,
            expiresAt: DateTime.fromMillisecondsSinceEpoch(0),
          )),
    );
  }

  int? _computeNextIndex({required bool autoAdvance}) {
    final list = _trackQueue.value;
    if (list.isEmpty) return null;
    final current = _currentIndex.value;

    if (autoAdvance && _repeatMode.value == RepeatModeOption.one) {
      return current >= 0 ? current : 0;
    }

    if (_shuffleEnabled.value && list.length > 1) {
      return (current + 1 + (DateTime.now().millisecond % (list.length - 1))) %
          list.length;
    }

    if (current + 1 < list.length) {
      return current + 1;
    }

    if (_repeatMode.value == RepeatModeOption.all || !autoAdvance) {
      return 0;
    }

    return null;
  }

  Future<void> _handleTrackCompleted() async {
    final nextIdx = _computeNextIndex(autoAdvance: true);
    if (nextIdx != null) {
      await _playAtIndex(nextIdx);
    } else {
      await _player.seek(Duration.zero);
      await _player.pause();
    }
  }

  void toggleShuffle() {
    _shuffleEnabled.add(!_shuffleEnabled.value);
  }

  void cycleRepeatMode() {
    final next = switch (_repeatMode.value) {
      RepeatModeOption.off => RepeatModeOption.all,
      RepeatModeOption.all => RepeatModeOption.one,
      RepeatModeOption.one => RepeatModeOption.off,
    };
    _repeatMode.add(next);
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() async {
    final nextIdx = _computeNextIndex(autoAdvance: false);
    if (nextIdx != null) {
      await _playAtIndex(nextIdx);
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_player.position.inSeconds > 3) {
      await _player.seek(Duration.zero);
      return;
    }
    final list = _trackQueue.value;
    if (list.isEmpty) return;
    final prevIdx = _currentIndex.value > 0
        ? _currentIndex.value - 1
        : list.length - 1;
    await _playAtIndex(prevIdx);
  }

  @override
  Future<void> skipToQueueItem(int index) => _playAtIndex(index);

  /// Exposes browsable hierarchy for Android Auto / Bluetooth / car head-units.
  @override
  Future<List<MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    if (parentMediaId == AudioService.browsableRootId) {
      return const [
        MediaItem(
          id: 'luma:offline',
          title: 'Disponíveis Offline',
          playable: false,
        ),
        MediaItem(
          id: 'luma:liked',
          title: 'Músicas Curtidas',
          playable: false,
        ),
        MediaItem(
          id: 'luma:playlists',
          title: 'Playlists',
          playable: false,
        ),
      ];
    }

    if (parentMediaId == 'luma:offline') {
      final tracks = await _repository.watchDownloadedTracks().first;
      return tracks.map(_toMediaItem).toList();
    }
    if (parentMediaId == 'luma:liked') {
      final tracks = await _repository.getLikedTracksSnapshot(limit: 50);
      return tracks.map(_toMediaItem).toList();
    }
    if (parentMediaId == 'luma:playlists') {
      final playlists = await _repository.getPlaylistsSnapshot();
      return playlists
          .map(
            (p) => MediaItem(
              id: 'luma:playlist:${p.id}',
              title: p.name,
              artist: '${p.trackCount} músicas',
              playable: false,
              artUri: p.coverUrl != null ? Uri.tryParse(p.coverUrl!) : null,
            ),
          )
          .toList();
    }
    if (parentMediaId.startsWith('luma:playlist:')) {
      final playlistId = parentMediaId.replaceFirst('luma:playlist:', '');
      final tracks = await _repository.getPlaylistTracks(playlistId);
      return tracks.map(_toMediaItem).toList();
    }
    return const [];
  }

  @override
  Future<void> playFromMediaId(
    String mediaId, [
    Map<String, dynamic>? extras,
  ]) async {
    final track = await _repository.getTrack(mediaId);
    if (track != null) {
      await playTrack(track);
    }
  }

  @override
  Future<void> stop() async {
    await _flushActivePlayDuration();
    await _player.stop();
    await super.stop();
  }

  Future<void> dispose() async {
    await _flushActivePlayDuration();
    await _eventSub?.cancel();
    await _positionSub?.cancel();
    await _stateSub?.cancel();
    await _trackQueue.close();
    await _currentIndex.close();
    await _shuffleEnabled.close();
    await _repeatMode.close();
    await _lastError.close();
    await _isResolving.close();
    await _player.dispose();
  }
}
