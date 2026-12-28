import 'dart:async';

import 'package:just_audio/just_audio.dart';
import 'package:media_kit/media_kit.dart' as mk;
import 'package:rxdart/rxdart.dart';
import 'package:video_player/video_player.dart';

/// Exposes the video decoder's own audio, position and transport to the
/// existing playback handler while the video is visible.
class VideoPlaybackAdapter implements AudioPlayer {
  final mk.Player? _desktop;
  final VideoPlayerController? _native;
  final _updates = BehaviorSubject<int>.seeded(0);
  final _subscriptions = <StreamSubscription<dynamic>>[];

  VideoPlaybackAdapter.desktop(mk.Player player)
    : _desktop = player,
      _native = null {
    for (final stream in [
      player.stream.position,
      player.stream.duration,
      player.stream.playing,
      player.stream.completed,
      player.stream.buffering,
      player.stream.buffer,
      player.stream.rate,
      player.stream.volume,
    ]) {
      _subscriptions.add(stream.listen((_) => _publish()));
    }
  }

  VideoPlaybackAdapter.native(VideoPlayerController controller)
    : _desktop = null,
      _native = controller {
    controller.addListener(_publish);
  }

  void _publish() {
    if (!_updates.isClosed) _updates.add(_updates.value + 1);
  }

  Stream<T> _values<T>(T Function() read) =>
      _updates.map((_) => read()).distinct();

  @override
  bool get playing => _desktop?.state.playing ?? _native!.value.isPlaying;

  @override
  Duration get position => _desktop?.state.position ?? _native!.value.position;

  @override
  Duration? get duration => _desktop?.state.duration ?? _native!.value.duration;

  @override
  Duration get bufferedPosition =>
      _desktop?.state.buffer ??
      (_native!.value.buffered.isEmpty
          ? position
          : _native.value.buffered.last.end);

  @override
  double get volume =>
      _desktop != null ? _desktop.state.volume / 100 : _native!.value.volume;

  @override
  double get speed => _desktop?.state.rate ?? _native!.value.playbackSpeed;

  @override
  ProcessingState get processingState {
    if (_desktop?.state.completed ?? _native!.value.isCompleted) {
      return ProcessingState.completed;
    }
    if (_desktop?.state.buffering ?? _native!.value.isBuffering) {
      return ProcessingState.buffering;
    }
    return ProcessingState.ready;
  }

  @override
  Stream<Duration> get positionStream => _values(() => position);

  @override
  Stream<Duration?> get durationStream => _values(() => duration);

  @override
  Stream<Duration> get bufferedPositionStream =>
      _values(() => bufferedPosition);

  @override
  Stream<bool> get playingStream => _values(() => playing);

  @override
  Stream<double> get speedStream => _values(() => speed);

  @override
  Stream<PlayerState> get playerStateStream =>
      _values(() => PlayerState(playing, processingState));

  @override
  Stream<PlayerException> get errorStream =>
      const Stream<PlayerException>.empty();

  @override
  Stream<PlaybackEvent> get playbackEventStream => _updates.map(
    (_) => PlaybackEvent(
      processingState: processingState,
      updatePosition: position,
      bufferedPosition: bufferedPosition,
      duration: duration,
    ),
  );

  @override
  Future<void> play() => _desktop?.play() ?? _native!.play();

  @override
  Future<void> pause() => _desktop?.pause() ?? _native!.pause();

  @override
  Future<void> seek(Duration? position, {int? index}) {
    final target = position ?? Duration.zero;
    return _desktop?.seek(target) ?? _native!.seekTo(target);
  }

  @override
  Future<void> setSpeed(double speed) =>
      _desktop?.setRate(speed) ?? _native!.setPlaybackSpeed(speed);

  @override
  Future<void> setVolume(double volume) =>
      _desktop?.setVolume(volume * 100) ?? _native!.setVolume(volume);

  @override
  Future<void> stop() async {
    await pause();
    await seek(Duration.zero);
  }

  @override
  Future<void> dispose() async {
    _native?.removeListener(_publish);
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _updates.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
