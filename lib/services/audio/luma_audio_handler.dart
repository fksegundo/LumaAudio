import 'dart:async';
import 'dart:io';
import 'dart:ui' show Locale, PlatformDispatcher;

import '../../l10n/generated/app_localizations.dart';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';

import '../../core/utils/artwork_url.dart';
import '../../core/utils/string_similarity.dart';
import '../../data/models/track.dart';
import '../../data/models/equalizer_models.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/sources/yt_stream_resolver.dart';
import '../../data/sources/ytm_innertube_client.dart';
import '../recommendation/local_recommendation_engine.dart';
import 'equalizer_controller.dart';
import 'crossfade.dart';
import 'ranged_audio_source.dart';

enum RepeatModeOption { off, all, one }

class LumaAudioHandler extends BaseAudioHandler with QueueHandler {
  late final BehaviorSubject<AudioPlayer> _foreground;
  AudioPlayer get _player => _foreground.value;
  AudioPlayer? _standby;
  int? _preparedIndex;
  int _mixGeneration = 0;
  bool _preparing = false;
  bool _overlap = false;
  bool _failedPreload = false;
  Timer? _mixTimer;
  StreamSubscription<EqualizerState>? _effectsSub;
  late final EqualizerController _equalizerController;
  final AudioStreamResolver _streamResolver;
  final LibraryRepository _repository;
  final MusicSearchClient? _musicSearch;
  final LocalRecommendationEngine? _recommendationEngine;
  double _baseVolume = 1.0;

  final BehaviorSubject<List<TrackModel>> _trackQueue =
      BehaviorSubject<List<TrackModel>>.seeded(const []);
  final BehaviorSubject<int> _currentIndex = BehaviorSubject<int>.seeded(-1);
  final BehaviorSubject<bool> _shuffleEnabled = BehaviorSubject<bool>.seeded(
    false,
  );
  final BehaviorSubject<RepeatModeOption> _repeatMode =
      BehaviorSubject<RepeatModeOption>.seeded(RepeatModeOption.off);
  final BehaviorSubject<String?> _lastError = BehaviorSubject<String?>.seeded(
    null,
  );
  final BehaviorSubject<bool> _isResolving = BehaviorSubject<bool>.seeded(
    false,
  );
  final BehaviorSubject<Duration?> _sleepTimerRemaining =
      BehaviorSubject<Duration?>.seeded(null);
  final BehaviorSubject<bool> _sleepAtEndOfTrack = BehaviorSubject<bool>.seeded(
    false,
  );
  final BehaviorSubject<bool> _radioMode = BehaviorSubject<bool>.seeded(false);

  Timer? _sleepTimer;
  DateTime? _sleepTargetTime;
  bool _preResolvingNext = false;
  bool _fetchingRadioTracks = false;
  int? _activeHistoryId;
  TrackModel? _activeHistoryTrack;
  int _playRequestId = 0;
  StreamSubscription<PlaybackEvent>? _eventSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<PlayerState>? _stateSub;

  LumaAudioHandler({
    required this._streamResolver,
    required this._repository,
    this._musicSearch,
    LocalRecommendationEngine? recommendationEngine,
  }) : _recommendationEngine =
           recommendationEngine ??
           (_musicSearch != null
               ? LocalRecommendationEngine(
                   repository: _repository,
                   musicSearch: _musicSearch,
                 )
               : null) {
    final androidEq = Platform.isAndroid ? AndroidEqualizer() : null;
    final androidLoudness = Platform.isAndroid
        ? AndroidLoudnessEnhancer()
        : null;
    final primary = (androidEq != null && androidLoudness != null)
        ? AudioPlayer(
            audioPipeline: AudioPipeline(
              androidAudioEffects: [androidEq, androidLoudness],
            ),
          )
        : AudioPlayer();
    _foreground = BehaviorSubject.seeded(primary);
    _equalizerController = EqualizerController(
      repository: _repository,
      androidEqualizer: androidEq,
      androidLoudness: androidLoudness,
    );
    _init();
  }

  EqualizerController get equalizer => _equalizerController;
  double get volume => _baseVolume;

  Future<void> setVolume(double volume) async {
    _baseVolume = volume.clamp(0.0, 1.0);
    if (_overlap) {
      _mix();
      return;
    }
    await _player.setVolume(_baseVolume);
  }

  Stream<List<TrackModel>> get trackQueueStream => _trackQueue.stream;
  Stream<int> get currentIndexStream => _currentIndex.stream;
  Stream<bool> get shuffleStream => _shuffleEnabled.stream;
  Stream<RepeatModeOption> get repeatModeStream => _repeatMode.stream;
  Stream<String?> get errorStream => _lastError.stream;
  Stream<bool> get isLoadingStream => _isResolving.stream;
  Stream<Duration> get positionStream =>
      _foreground.switchMap((p) => p.positionStream);
  Stream<Duration> get bufferedPositionStream =>
      _foreground.switchMap((p) => p.bufferedPositionStream);
  Stream<Duration?> get durationStream =>
      _foreground.switchMap((p) => p.durationStream);
  Stream<bool> get playingStream =>
      _foreground.switchMap((p) => p.playingStream);
  Stream<double> get speedStream => _foreground.switchMap((p) => p.speedStream);
  double get currentSpeed => _player.speed;
  Stream<Duration?> get sleepTimerRemainingStream =>
      _sleepTimerRemaining.stream;
  Stream<bool> get sleepAtEndOfTrackStream => _sleepAtEndOfTrack.stream;
  Stream<bool> get radioModeStream => _radioMode.stream;
  Duration? get sleepTimerRemaining => _sleepTimerRemaining.value;
  bool get isSleepAtEndOfTrack => _sleepAtEndOfTrack.value;
  bool get isRadioMode => _radioMode.value;

  TrackModel? get currentTrack {
    final index = _currentIndex.value;
    final list = _trackQueue.value;
    if (index < 0 || index >= list.length) return null;
    return list[index];
  }

  List<TrackModel> get currentQueue => _trackQueue.value;

  Future<void> _init() async {
    await _equalizerController.init();
    if (Platform.isAndroid || Platform.isIOS) {
      try {
        final session = await AudioSession.instance;
        await session.configure(const AudioSessionConfiguration.music());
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
      } catch (_) {
        // Safe fallback if audio_session is unavailable.
      }
    }

    _eventSub = _foreground
        .switchMap((p) => p.playbackEventStream)
        .listen(
          _broadcastState,
          onError: (Object e, StackTrace st) {
            _lastError.add(e.toString());
          },
        );

    _stateSub = _foreground.switchMap((p) => p.playerStateStream).listen((
      state,
    ) {
      if (state.processingState == ProcessingState.completed) {
        _handleTrackCompleted();
      }
    });

    _effectsSub = equalizer.stateStream.listen((state) {
      if (state.crossfadeSeconds == 0) _cancelMix();
    });
    _positionSub = positionStream.listen((pos) {
      final duration = _player.duration;
      if (!_player.playing ||
          duration == null ||
          duration <= pos ||
          _isResolving.value ||
          isSleepAtEndOfTrack) {
        return;
      }
      final remaining = duration - pos;
      if (remaining.inSeconds > 20) return;
      if (equalizer.currentState.crossfadeSeconds == 0) {
        if (!_preResolvingNext) _preResolveNextTrack();
        return;
      }
      if (!_preparing && _preparedIndex == null && !_failedPreload) {
        final next = _computeNextIndex(autoAdvance: true);
        if (next != null && next != _currentIndex.value) {
          unawaited(_prepareMix(next));
        }
      }
      if (_preparedIndex != null && !_overlap) _mix();
    });
  }

  AudioPlayer _newStandby() {
    if (!Platform.isAndroid) return AudioPlayer();
    final eq = AndroidEqualizer();
    final gain = AndroidLoudnessEnhancer();
    equalizer.secondaryEq = eq;
    equalizer.secondaryGain = gain;
    return AudioPlayer(
      audioPipeline: AudioPipeline(androidAudioEffects: [eq, gain]),
    );
  }

  Future<void> _prepareMix(int index) async {
    final generation = _mixGeneration;
    _preparing = true;
    try {
      final next = _trackQueue.value[index];
      final track = await _repository.getTrack(next.id) ?? next;
      if (generation != _mixGeneration) return;
      final player = _standby ??= _newStandby();
      final path = track.localFilePath;
      if (path != null && await File(path).exists()) {
        if (generation != _mixGeneration) return;
        await player.setAudioSource(AudioSource.file(path));
      } else {
        if (TrackModel.isLocalId(track.id)) throw StateError('Missing file');
        final stream = await _resolveWithAlternate(track);
        if (generation != _mixGeneration) return;
        if (stream == null) throw StateError('No stream');
        await _setStreamSource(stream, player);
      }
      if (generation != _mixGeneration) return;
      await player.setVolume(0);
      await player.setSpeed(currentSpeed);
      await equalizer.refresh();
      if (generation == _mixGeneration) _preparedIndex = index;
    } catch (_) {
      // Normal end-of-track playback can retry, at full volume.
      if (generation == _mixGeneration) _failedPreload = true;
    } finally {
      _preparing = false;
    }
  }

  void _mix() {
    final other = _standby;
    final duration = _player.duration;
    if (other == null ||
        duration == null ||
        _preparedIndex == null ||
        !_player.playing) {
      return;
    }
    final length = overlapMs(
      equalizer.currentState.crossfadeSeconds,
      duration,
      other.duration,
    );
    final left = (duration - _player.position).inMilliseconds;
    if (length <= 0 || left > length) return;
    if (!_overlap) {
      _overlap = true;
      final generation = _mixGeneration;
      unawaited(
        other.play().catchError((Object _) {
          if (generation == _mixGeneration) {
            _cancelMix();
            _failedPreload = true;
          }
        }),
      );
      _mixTimer = Timer.periodic(
        const Duration(milliseconds: 40),
        (_) => _mix(),
      );
    }
    final gains = crossfadeGains(1 - left / length);
    unawaited(_player.setVolume(_baseVolume * gains.outgoing));
    unawaited(other.setVolume(_baseVolume * gains.incoming));
  }

  void _cancelMix() {
    _mixGeneration++;
    _mixTimer?.cancel();
    if (_overlap) {
      unawaited(_player.setVolume(_baseVolume));
      unawaited(_standby!.stop());
    }
    _overlap = false;
    _preparedIndex = null;
    _failedPreload = false;
  }

  Future<void> _promote(int index) async {
    final request = ++_playRequestId;
    final old = _player;
    final next = _standby!;
    final track = _trackQueue.value[index];
    final flush = _flushActivePlayDuration();
    _mixTimer?.cancel();
    _mixGeneration++;
    _overlap = false;
    _preparedIndex = null;
    _preResolvingNext = false;
    _currentIndex.add(index);
    mediaItem.add(_toMediaItem(track));
    _standby = old;
    _foreground.add(next);
    unawaited(next.setVolume(_baseVolume));
    unawaited(old.stop());
    await flush;
    await _repository.upsertTrack(track);
    if (request != _playRequestId) return;
    final history = await _repository.recordPlay(track);
    if (request != _playRequestId) return;
    _activeHistoryId = history;
    _activeHistoryTrack = track;
    _maybeTopUpRadioQueue();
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

  /// Inserts [track] immediately after the currently playing track.
  Future<void> enqueueNext(TrackModel track) async {
    _cancelMix();
    final current = _trackQueue.value;
    if (current.isEmpty || _currentIndex.value < 0) {
      await playTrack(track);
      return;
    }
    final insertAt = (_currentIndex.value + 1).clamp(0, current.length);
    final updated = List<TrackModel>.from(current)..insert(insertAt, track);
    _trackQueue.add(updated);
    queue.add(updated.map(_toMediaItem).toList());
  }

  /// Reorders the queue following Flutter's ReorderableListView index semantics.
  void reorderQueue(int oldIndex, int newIndex) {
    _cancelMix();
    final list = List<TrackModel>.from(_trackQueue.value);
    if (oldIndex < 0 || oldIndex >= list.length) return;
    if (newIndex < 0 || newIndex > list.length) return;
    var targetIndex = newIndex;
    if (targetIndex > oldIndex) {
      targetIndex -= 1;
    }
    if (oldIndex == targetIndex) return;

    final moved = list.removeAt(oldIndex);
    list.insert(targetIndex, moved);

    var cur = _currentIndex.value;
    if (cur == oldIndex) {
      cur = targetIndex;
    } else if (oldIndex < cur && targetIndex >= cur) {
      cur -= 1;
    } else if (oldIndex > cur && targetIndex <= cur) {
      cur += 1;
    }

    _trackQueue.add(list);
    queue.add(list.map(_toMediaItem).toList());
    _currentIndex.add(cur);
  }

  Future<void> removeFromQueue(int index) async {
    _cancelMix();
    final list = List<TrackModel>.from(_trackQueue.value);
    if (index < 0 || index >= list.length) return;
    final cur = _currentIndex.value;
    list.removeAt(index);

    if (list.isEmpty) {
      _trackQueue.add(const []);
      queue.add(const []);
      _currentIndex.add(-1);
      await _player.stop();
      return;
    }

    _trackQueue.add(list);
    queue.add(list.map(_toMediaItem).toList());

    if (index < cur) {
      _currentIndex.add(cur - 1);
    } else if (index == cur) {
      final nextIndex = index.clamp(0, list.length - 1);
      await _playAtIndex(nextIndex);
    }
  }

  Future<void> clearQueue({bool keepCurrent = true}) async {
    _cancelMix();
    final active = currentTrack;
    if (keepCurrent && active != null) {
      _trackQueue.add([active]);
      queue.add([_toMediaItem(active)]);
      _currentIndex.add(0);
      return;
    }
    _trackQueue.add(const []);
    queue.add(const []);
    _currentIndex.add(-1);
    await _player.stop();
  }

  Future<void> setPlaybackSpeed(double speed) async {
    await _player.setSpeed(speed.clamp(0.5, 2.0));
    await _standby?.setSpeed(currentSpeed);
  }

  void startSleepTimer(Duration duration) {
    cancelSleepTimer();
    if (duration <= Duration.zero) return;
    _sleepTargetTime = DateTime.now().add(duration);
    _sleepTimerRemaining.add(duration);
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final target = _sleepTargetTime;
      if (target == null) {
        cancelSleepTimer();
        return;
      }
      final left = target.difference(DateTime.now());
      if (left <= Duration.zero) {
        cancelSleepTimer();
        unawaited(_pauseWithFadeOut());
      } else {
        _sleepTimerRemaining.add(left);
      }
    });
  }

  void setSleepAtEndOfTrack() {
    _cancelMix();
    cancelSleepTimer();
    _sleepAtEndOfTrack.add(true);
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepTargetTime = null;
    if (!_sleepTimerRemaining.isClosed) {
      _sleepTimerRemaining.add(null);
    }
    if (!_sleepAtEndOfTrack.isClosed) {
      _sleepAtEndOfTrack.add(false);
    }
  }

  Future<void> _pauseWithFadeOut() async {
    _cancelMix();
    final originalVolume = _player.volume;
    try {
      for (var step = 4; step >= 1; step--) {
        await _player.setVolume(originalVolume * (step / 5));
        await Future<void>.delayed(const Duration(milliseconds: 120));
      }
      await _player.pause();
    } finally {
      await _player.setVolume(originalVolume);
    }
  }

  void toggleRadioMode() {
    final next = !_radioMode.value;
    _radioMode.add(next);
    if (next) {
      _maybeTopUpRadioQueue();
    }
  }

  /// Starts Infinite Radio seeded by [seed], playing immediately and queuing
  /// related tracks ranked by local taste affinity.
  Future<void> startRadio(TrackModel seed) async {
    _radioMode.add(true);
    await playTrack(seed);
    await _topUpRadioQueue(seed);
  }

  void _maybeTopUpRadioQueue() {
    if (!_radioMode.value || _fetchingRadioTracks) return;
    final list = _trackQueue.value;
    final cur = _currentIndex.value;
    if (list.isEmpty || cur < 0) return;
    final remaining = list.length - 1 - cur;
    if (remaining <= 2) {
      unawaited(_topUpRadioQueue(list[cur]));
    }
  }

  Future<void> _topUpRadioQueue(TrackModel seed) async {
    final engine = _recommendationEngine;
    if (engine == null || _fetchingRadioTracks) return;
    _fetchingRadioTracks = true;
    try {
      final existingIds = _trackQueue.value.map((t) => t.id).toSet();
      final related = await engine.getRelatedTracksForRadio(
        seed,
        excludeIds: existingIds,
        limit: 6,
      );
      if (related.isEmpty || !_radioMode.value) return;
      final updated = List<TrackModel>.from(_trackQueue.value)..addAll(related);
      _trackQueue.add(updated);
      queue.add(updated.map(_toMediaItem).toList());
    } finally {
      _fetchingRadioTracks = false;
    }
  }

  Future<void> _flushActivePlayDuration() async {
    final historyId = _activeHistoryId;
    final playedTrack = _activeHistoryTrack;
    if (historyId == null) return;
    _activeHistoryId = null;
    _activeHistoryTrack = null;
    final posMs = _player.position.inMilliseconds;
    if (posMs > 5000) {
      await _repository.updatePlayDuration(historyId, posMs);
    }
    if (playedTrack != null) {
      final totalMs =
          _player.duration?.inMilliseconds ?? playedTrack.durationMs;
      if (totalMs > 0 && posMs >= (totalMs * 0.8).round()) {
        await _repository.recordAffinitySignal(
          trackId: playedTrack.id,
          artistName: playedTrack.artist,
          type: AffinitySignalType.complete80,
        );
      } else if (posMs > 1500 && posMs < 15000 && totalMs > 45000) {
        await _repository.recordAffinitySignal(
          trackId: playedTrack.id,
          artistName: playedTrack.artist,
          type: AffinitySignalType.earlySkip,
        );
      }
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

  Future<void> _setStreamSource(
    ResolvedAudioStream stream, [
    AudioPlayer? target,
  ]) async {
    final player = target ?? _player;
    if (stream.hasPoToken) {
      try {
        await player.setAudioSource(
          AudioSource.uri(stream.url, headers: stream.headers),
        );
        return;
      } catch (_) {
        // Fall through to ranged chunked source.
      }
    }
    await player.setAudioSource(RangedAudioSource(stream));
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

    _cancelMix();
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
          await equalizer.refresh();
          await _player.setVolume(_baseVolume);
          _activeHistoryId = await _repository.recordPlay(persisted);
          _activeHistoryTrack = persisted;
          _isResolving.add(false);
          _maybeTopUpRadioQueue();
          unawaited(
            _player.play().catchError((Object e) {
              if (requestId == _playRequestId) _lastError.add(e.toString());
            }),
          );
          return;
        }
      }

      if (TrackModel.isLocalId(persisted.id)) {
        throw FileSystemException(persisted.title);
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

      await equalizer.refresh();
      await _player.setVolume(_baseVolume);
      _activeHistoryId = await _repository.recordPlay(persisted);
      _activeHistoryTrack = persisted;
      _isResolving.add(false);
      _maybeTopUpRadioQueue();
      unawaited(
        _player.play().catchError((Object e) {
          if (requestId == _playRequestId) _lastError.add(e.toString());
        }),
      );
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
      _lastError.add(
        '${(await _labels()).playbackFailed} "${persisted.title}": $e',
      );
    }
  }

  void _preResolveNextTrack() {
    final nextIdx = _computeNextIndex(autoAdvance: true);
    if (nextIdx == null || nextIdx == _currentIndex.value) return;
    final nextTrack = _trackQueue.value[nextIdx];
    if (nextTrack.isDownloaded || TrackModel.isLocalId(nextTrack.id)) return;

    _preResolvingNext = true;
    unawaited(
      _streamResolver
          .resolve(nextTrack.id)
          .catchError(
            (_) => ResolvedAudioStream(
              url: Uri(),
              mimeType: '',
              fileExtension: '',
              bitrate: 0,
              totalBytes: 0,
              expiresAt: DateTime.fromMillisecondsSinceEpoch(0),
            ),
          ),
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
    if (_overlap && _preparedIndex != null && !isSleepAtEndOfTrack) {
      await _promote(_preparedIndex!);
      return;
    }
    if (_sleepAtEndOfTrack.value) {
      cancelSleepTimer();
      await seek(Duration.zero);
      await _player.pause();
      return;
    }
    final nextIdx = _computeNextIndex(autoAdvance: true);
    if (nextIdx != null) {
      await _playAtIndex(nextIdx);
    } else {
      await seek(Duration.zero);
      await _player.pause();
    }
  }

  void toggleShuffle() {
    _cancelMix();
    _shuffleEnabled.add(!_shuffleEnabled.value);
  }

  void cycleRepeatMode() {
    _cancelMix();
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
  Future<void> pause() async {
    _cancelMix();
    await _player.pause();
  }

  @override
  Future<void> seek(Duration position) async {
    _cancelMix();
    await _player.seek(position);
  }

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
      await seek(Duration.zero);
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

  Future<AppLocalizations> _labels() async {
    final override = await _repository.getSetting(
      LibraryRepository.appLocaleOverrideKey,
    );
    final language =
        override ?? PlatformDispatcher.instance.locale.languageCode;
    return lookupAppLocalizations(
      Locale(const ['en', 'pt', 'es'].contains(language) ? language : 'en'),
    );
  }

  /// Exposes browsable hierarchy for Android Auto / Bluetooth / car head-units.
  @override
  Future<List<MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    if (parentMediaId == AudioService.browsableRootId) {
      final labels = await _labels();
      return [
        MediaItem(
          id: 'luma:offline',
          title: labels.homeAvailableOffline,
          playable: false,
        ),
        MediaItem(
          id: 'luma:local_files',
          title: labels.localFiles,
          playable: false,
        ),
        MediaItem(
          id: 'luma:liked',
          title: labels.libraryFilterLiked,
          playable: false,
        ),
        MediaItem(id: 'luma:recent', title: labels.homeRecent, playable: false),
        MediaItem(
          id: 'luma:playlists',
          title: labels.libraryFilterPlaylists,
          playable: false,
        ),
      ];
    }

    if (parentMediaId == 'luma:offline') {
      final tracks = await _repository.watchDownloadedTracks().first;
      return tracks.map(_toMediaItem).toList();
    }
    if (parentMediaId == 'luma:local_files') {
      final tracks = await _repository.watchDownloadedTracks().first;
      return tracks
          .where((t) => t.id.startsWith('local:'))
          .map(_toMediaItem)
          .toList();
    }
    if (parentMediaId == 'luma:recent') {
      final tracks = await _repository.getRecentHistory(limit: 40);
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
    _cancelMix();
    await _flushActivePlayDuration();
    await _player.stop();
    await super.stop();
  }

  Future<void> dispose() async {
    _cancelMix();
    cancelSleepTimer();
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
    await _sleepTimerRemaining.close();
    await _sleepAtEndOfTrack.close();
    await _radioMode.close();
    await _equalizerController.dispose();
    await _effectsSub?.cancel();
    await _standby?.dispose();
    await _player.dispose();
    await _foreground.close();
  }
}
