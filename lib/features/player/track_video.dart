import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../l10n/generated/app_localizations.dart';

/// Silent companion. The audio handler remains the sole playback clock.
class TrackVideo extends StatefulWidget {
  final String id;
  final Duration position;
  final bool playing;
  final double speed;
  final VoidCallback close;
  const TrackVideo({
    super.key,
    required this.id,
    required this.position,
    required this.playing,
    required this.speed,
    required this.close,
  });

  @override
  State<TrackVideo> createState() => _TrackVideoState();
}

class _TrackVideoState extends State<TrackVideo> with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  final _client = YoutubeExplode();
  bool _failed = false;
  bool _visible = true;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final manifest = await _client.videos.streamsClient
          .getManifest(widget.id)
          .timeout(const Duration(seconds: 18));
      if (!mounted) return;
      final streams =
          manifest.videoOnly
              .where(
                (s) =>
                    s.container.name == 'mp4' &&
                    s.videoResolution.height <= 720,
              )
              .toList()
            ..sort(
              (a, b) => (a.videoResolution.height - 480).abs().compareTo(
                (b.videoResolution.height - 480).abs(),
              ),
            );
      final controller = VideoPlayerController.networkUrl(
        streams.first.url,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      _controller = controller;
      await controller.initialize().timeout(const Duration(seconds: 16));
      if (!mounted) return;
      await controller.setVolume(0);
      if (!mounted) return;
      controller.addListener(_checkError);
      setState(() {});
      await _sync();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      _client.close();
    }
  }

  void _checkError() {
    if (mounted && !_failed && _controller!.value.hasError) {
      setState(() => _failed = true);
    }
  }

  @override
  void didUpdateWidget(TrackVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    unawaited(_sync());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed;
    unawaited(_sync());
  }

  Future<void> _sync() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || _syncing || _failed) return;
    _syncing = true;
    try {
      if (widget.speed != c.value.playbackSpeed) {
        await c.setPlaybackSpeed(widget.speed);
      }
      if (!mounted) return;
      if ((widget.position - c.value.position).abs().inMilliseconds > 750) {
        await c.seekTo(widget.position);
      }
      if (!mounted) return;
      final play =
          _visible && widget.playing && widget.position < c.value.duration;
      if (play != c.value.isPlaying) await (play ? c.play() : c.pause());
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      _syncing = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _client.close();
    _controller?.removeListener(_checkError);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    if (_failed) {
      return Center(
        child: TextButton.icon(
          onPressed: widget.close,
          icon: const Icon(Icons.music_note),
          label: Text(AppLocalizations.of(context).videoUnavailable),
        ),
      );
    }
    if (c == null || !c.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return Center(
      child: AspectRatio(
        aspectRatio: c.value.aspectRatio,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: VideoPlayer(c),
        ),
      ),
    );
  }
}
