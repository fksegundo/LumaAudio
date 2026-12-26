import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart' as mk;
import 'package:media_kit_video/media_kit_video.dart' as mkv;
import 'package:video_player/video_player.dart';

import '../../data/sources/video_stream_resolver.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../services/audio/luma_audio_handler.dart';
import '../../services/audio/video_playback_adapter.dart';

/// Audio and picture share the video decoder and playback clock.
class TrackVideo extends StatefulWidget {
  final String id;
  final String? title;
  final String? artist;
  final LumaAudioHandler handler;
  final VoidCallback close;
  final Stream<VideoStreamCandidate> Function(String)? sourceLoader;

  const TrackVideo({
    super.key,
    required this.id,
    this.title,
    this.artist,
    required this.handler,
    required this.close,
    this.sourceLoader,
  });

  @override
  State<TrackVideo> createState() => _TrackVideoState();
}

class _TrackVideoState extends State<TrackVideo> {
  VideoPlayerController? _controller;
  HttpServer? _hlsServer;
  VideoStreamResolver? _resolver;
  mk.Player? _desktopPlayer;
  mkv.VideoController? _desktopController;
  bool _ready = false;
  bool _failed = false;
  VideoPlaybackAdapter? _playback;
  bool get _desktop => Platform.isLinux || Platform.isWindows;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final resolver = widget.sourceLoader == null ? VideoStreamResolver() : null;
    _resolver = resolver;
    try {
      final candidates =
          widget.sourceLoader?.call(widget.id) ??
          resolver!.candidates(
            widget.id,
            title: widget.title,
            artist: widget.artist,
            allowWebm: _desktop,
            allowExternalAudio: _desktop,
            allowHlsExternalAudio: !_desktop,
            maxPreferredHeight: _desktop ? null : 1080,
          );
      await for (final candidate in candidates) {
        if (!mounted) return;
        try {
          if (_desktop) {
            await _openDesktop(candidate);
          } else {
            await _openNative(candidate);
          }
          if (!mounted) return;
          final playback = _desktop
              ? VideoPlaybackAdapter.desktop(_desktopPlayer!)
              : VideoPlaybackAdapter.native(_controller!);
          _playback = playback;
          final attached = await widget.handler.useVideoPlayback(
            widget.id,
            playback,
          );
          if (!mounted) {
            await widget.handler.endVideoPlayback(playback);
            return;
          }
          if (!attached) throw StateError('Track changed during video loading');
          setState(() => _ready = true);
          debugPrint('[LumaVideo] Unified playback ready for ${widget.id}');
          return;
        } catch (error) {
          // A manifest can contain several formats. An unavailable first
          // choice must not prevent the next candidate from being tested.
          debugPrint('[LumaVideo] Candidate failed: ${error.runtimeType}');
          await _releasePlayer();
        }
      }
    } catch (error) {
      debugPrint('[LumaVideo] Resolution failed: ${error.runtimeType}');
    } finally {
      if (identical(_resolver, resolver)) {
        resolver?.dispose();
        _resolver = null;
      }
    }
    if (mounted) setState(() => _failed = true);
  }

  Future<void> _openDesktop(VideoStreamCandidate candidate) async {
    final player = mk.Player(
      configuration: const mk.PlayerConfiguration(muted: true),
    );
    _desktopPlayer = player;
    final controller = mkv.VideoController(
      player,
      configuration: mkv.VideoControllerConfiguration(
        // Software output avoids driver-specific texture failures on Linux.
        enableHardwareAcceleration: !Platform.isLinux,
        hwdec: Platform.isLinux ? 'no' : 'auto',
      ),
    );
    _desktopController = controller;
    if (mounted) setState(() {});
    // media_kit_video creates its native texture in a post-frame callback.
    // Explicitly schedule a frame even if the audio is currently paused.
    WidgetsBinding.instance.ensureVisualUpdate();
    await controller.platform.future.timeout(const Duration(seconds: 8));
    if (!mounted) return;

    final platform = player.platform;
    if (platform is mk.NativePlayer) {
      await platform.setProperty('cache-on-disk', 'no');
    }
    final rejected = Completer<bool>();
    final rendered = Completer<bool>();
    void checkTexture() {
      final rect = controller.rect.value;
      // The native plugin initially reports a 1x1 placeholder texture,
      // even when opening an invalid file.
      if (rect != null &&
          rect.width > 1 &&
          rect.height > 1 &&
          !rendered.isCompleted) {
        rendered.complete(true);
      }
    }

    controller.rect.addListener(checkTexture);
    final errors = player.stream.error.listen((message) {
      if (!message.contains('Failed to create file cache') &&
          !rejected.isCompleted) {
        rejected.complete(false);
      }
    });
    try {
      final frameReady = Future.any<bool>([rendered.future, rejected.future]);
      // Start decoding while muted so the native renderer can produce a real
      // frame even if the main audio is paused.
      await player
          .open(mk.Media(candidate.videoUrl.toString()), play: true)
          .timeout(const Duration(seconds: 10));
      if (!mounted) return;
      await player.setVolume(0);
      if (candidate.audioUrl != null) {
        await player
            .setAudioTrack(mk.AudioTrack.uri(candidate.audioUrl.toString()))
            .timeout(const Duration(seconds: 8));
      } else {
        await player.setAudioTrack(mk.AudioTrack.auto());
      }
      checkTexture();
      if (!await frameReady.timeout(const Duration(seconds: 12))) {
        throw StateError('Video decoder did not render a frame');
      }
      if (candidate.audioUrl == null &&
          !player.state.tracks.audio.any(
            (track) => track.id != 'no' && track.id != 'auto',
          )) {
        throw StateError('Video stream has no audio track');
      }
      final rect = controller.rect.value!;
      debugPrint(
        '[LumaVideo] Texture dimensions: ${rect.width.toInt()}x${rect.height.toInt()} (externalAudio=${candidate.audioUrl != null})',
      );
    } finally {
      controller.rect.removeListener(checkTexture);
      await errors.cancel();
    }
  }

  Future<void> _openNative(VideoStreamCandidate candidate) async {
    var playUrl = candidate.videoUrl;
    VideoFormat? formatHint;
    if (candidate.audioUrl != null && candidate.container == 'm3u8') {
      final manifest = VideoStreamResolver.buildHlsMasterPlaylist(candidate);
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      _hlsServer = server;
      unawaited(
        server.forEach((request) {
          request.response.headers.contentType = ContentType(
            'application',
            'vnd.apple.mpegurl',
          );
          request.response.write(manifest);
          unawaited(request.response.close());
        }),
      );
      playUrl = Uri.parse('http://127.0.0.1:${server.port}/master.m3u8');
      formatHint = VideoFormat.hls;
    } else if (candidate.container == 'm3u8') {
      formatHint = VideoFormat.hls;
    }
    final controller = VideoPlayerController.networkUrl(
      playUrl,
      formatHint: formatHint,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _controller = controller;
    await controller.initialize().timeout(const Duration(seconds: 15));
    if (!mounted) return;
    await controller.setVolume(0);
    controller.addListener(_checkError);
  }

  void _checkError() {
    if (mounted && _ready && (_controller?.value.hasError ?? false)) {
      setState(() => _failed = true);
    }
  }

  void _retry() {
    setState(() {
      _ready = false;
      _failed = false;
    });
    unawaited(() async {
      await _releasePlayer();
      if (mounted) await _load();
    }());
  }

  Future<void> _releasePlayer({bool rebuild = true}) async {
    final playback = _playback;
    _playback = null;
    final controller = _controller;
    final hlsServer = _hlsServer;
    final player = _desktopPlayer;
    _controller = null;
    _hlsServer = null;
    _desktopPlayer = null;
    _desktopController = null;
    if (rebuild && mounted && !_ready) setState(() {});
    if (playback != null) {
      await widget.handler.endVideoPlayback(playback);
      await playback.dispose();
    }
    controller?.removeListener(_checkError);
    await controller?.dispose();
    await hlsServer?.close(force: true);
    await player?.dispose();
  }

  @override
  void dispose() {
    _resolver?.dispose();
    _resolver = null;
    unawaited(_releasePlayer(rebuild: false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_failed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton.icon(
              onPressed: widget.close,
              icon: const Icon(Icons.music_note),
              label: Text(l10n.videoUnavailable),
            ),
            TextButton.icon(
              onPressed: _retry,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(l10n.retry),
            ),
          ],
        ),
      );
    }
    if (_desktop && _desktopController != null) {
      final controller = _desktopController!;
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            mkv.Video(
              key: ObjectKey(controller),
              controller: controller,
              controls: mkv.NoVideoControls,
              pauseUponEnteringBackgroundMode: false,
            ),
            if (!_ready)
              const ColoredBox(
                color: Colors.black,
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      );
    }
    if (!_ready) return const Center(child: CircularProgressIndicator());
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return Center(
      child: AspectRatio(
        aspectRatio: controller.value.aspectRatio,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: VideoPlayer(controller),
        ),
      ),
    );
  }
}
