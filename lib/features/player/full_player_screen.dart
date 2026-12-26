import 'dart:math';

import 'track_video.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:palette_generator/palette_generator.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../core/utils/artwork_url.dart';
import '../../core/utils/desktop_window_channel.dart';
import '../../data/models/track.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../services/audio/luma_audio_handler.dart';
import '../shared/track_tile.dart';
import '../shell/desktop_player_bar.dart';
import 'equalizer_sheet.dart';
import 'lyrics_view.dart';
import 'sleep_timer_sheet.dart';

class FullPlayerScreen extends ConsumerStatefulWidget {
  final bool initialShowLyrics;
  final bool initialShowVideo;

  const FullPlayerScreen({
    super.key,
    this.initialShowLyrics = false,
    this.initialShowVideo = false,
  });

  @override
  ConsumerState<FullPlayerScreen> createState() => _FullPlayerScreenState();
}

class _FullPlayerScreenState extends ConsumerState<FullPlayerScreen> {
  Color _dominantColor = LumaColors.surfaceElevated;
  String? _lastPaletteUrl;
  late bool _showLyrics = widget.initialShowLyrics;
  String? _videoId;
  bool _initialVideo = true;
  bool _showQueue = false;

  double? _seekMs;

  Future<void> _updatePalette(String? url) async {
    if (url == _lastPaletteUrl) return;
    _lastPaletteUrl = url;
    if (url == null || url.isEmpty) {
      if (mounted) {
        setState(() => _dominantColor = LumaColors.surfaceElevated);
      }
      return;
    }

    try {
      final paletteUrl = upgradeArtworkUrl(url, targetSize: 320) ?? url;
      final generator = await PaletteGenerator.fromImageProvider(
        CachedNetworkImageProvider(paletteUrl),
        maximumColorCount: 16,
      );
      final color =
          generator.mutedColor?.color ??
          generator.dominantColor?.color ??
          LumaColors.surfaceElevated;
      if (mounted && _lastPaletteUrl == url) {
        setState(() => _dominantColor = color);
      }
    } catch (_) {
      if (mounted && _lastPaletteUrl == url) {
        setState(() => _dominantColor = LumaColors.surfaceElevated);
      }
    }
  }

  String _formatDuration(Duration d) {
    final totalSec = d.inSeconds;
    final mins = totalSec ~/ 60;
    final secs = totalSec % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  String _offlineFormatLabel(AppLocalizations l10n, String? localFilePath) {
    if (localFilePath == null || localFilePath.isEmpty) {
      return l10n.playerOffline;
    }
    final dotIndex = localFilePath.lastIndexOf('.');
    if (dotIndex < 0 || dotIndex == localFilePath.length - 1) {
      return l10n.playerOffline;
    }
    final ext = localFilePath.substring(dotIndex + 1).toUpperCase();
    return '${l10n.playerOffline} • $ext';
  }

  void _openSleepTimerSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: LumaColors.surface,
      builder: (_) => const SleepTimerSheet(),
    );
  }

  void _cycleSpeed(double currentSpeed) {
    const speeds = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0];
    final next = speeds.firstWhere(
      (s) => s > currentSpeed + 0.05,
      orElse: () => speeds.first,
    );
    ref.read(audioHandlerProvider).setPlaybackSpeed(next);
  }

  Future<void> _saveQueueAsPlaylist(
    BuildContext context,
    List<dynamic> queueTracks, {
    bool closeSheet = true,
  }) async {
    if (queueTracks.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final repo = ref.read(libraryRepositoryProvider);
    final now = DateTime.now();
    final name =
        '${l10n.playerQueueTitle} ${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}';
    final playlist = await repo.createLocalPlaylist(
      name: name,
      coverUrl: queueTracks.first.thumbnailUrl as String?,
    );
    for (var i = 0; i < queueTracks.length; i++) {
      await repo.addTrackToPlaylist(playlist.id, queueTracks[i], position: i);
    }
    if (context.mounted) {
      if (closeSheet) Navigator.pop(context);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.homePlaylistSaved(name))));
    }
  }

  void _openQueueSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: LumaColors.surface,
      isScrollControlled: true,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final queue = ref.watch(currentQueueProvider).value ?? const [];
          final currentIndex = ref.watch(currentIndexProvider).value ?? -1;
          final handler = ref.read(audioHandlerProvider);
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.72,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.playerQueueTitle,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (queue.isNotEmpty) ...[
                          IconButton(
                            tooltip: l10n.queueSaveAsPlaylist,
                            icon: const Icon(Icons.playlist_add_rounded),
                            onPressed: () =>
                                _saveQueueAsPlaylist(context, queue),
                          ),
                          IconButton(
                            tooltip: l10n.queueClear,
                            icon: const Icon(Icons.clear_all_rounded),
                            onPressed: () =>
                                handler.clearQueue(keepCurrent: true),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Flexible(
                    child: ReorderableListView.builder(
                      shrinkWrap: true,
                      buildDefaultDragHandles: false,
                      itemCount: queue.length,
                      onReorder: handler.reorderQueue,
                      itemBuilder: (context, i) {
                        final item = queue[i];
                        final active = i == currentIndex;
                        return Dismissible(
                          key: ValueKey('queue_${item.id}_$i'),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            color: Colors.redAccent.withValues(alpha: 0.2),
                            child: const Icon(
                              Icons.delete_outline_rounded,
                              color: Colors.redAccent,
                            ),
                          ),
                          onDismissed: (_) => handler.removeFromQueue(i),
                          child: ListTile(
                            leading: TrackArtwork(
                              url: item.thumbnailUrl,
                              size: 42,
                              radius: 6,
                            ),
                            title: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: active
                                    ? LumaColors.accent
                                    : LumaColors.textPrimary,
                                fontWeight: active
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              item.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: LumaColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            trailing: ReorderableDragStartListener(
                              index: i,
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(
                                  Icons.drag_handle_rounded,
                                  color: LumaColors.textMuted,
                                ),
                              ),
                            ),
                            onTap: () {
                              handler.skipToQueueItem(i);
                              Navigator.pop(context);
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _windowControls(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (_) => DesktopWindowChannel.startDrag(),
      onDoubleTap: DesktopWindowChannel.toggleMaximize,
      child: Container(
        height: 36,
        color: LumaColors.background,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            const Spacer(),
            IconButton(
              visualDensity: VisualDensity.compact,
              iconSize: 17,
              tooltip: l10n.windowMinimize,
              icon: const Icon(Icons.remove_rounded),
              onPressed: DesktopWindowChannel.minimize,
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              iconSize: 15,
              tooltip: l10n.windowMaximize,
              icon: const Icon(Icons.crop_square_rounded),
              onPressed: DesktopWindowChannel.toggleMaximize,
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              tooltip: l10n.commonClose,
              icon: const Icon(Icons.close_rounded),
              onPressed: DesktopWindowChannel.close,
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }

  Widget _desktopPlayer(BuildContext context, TrackModel track, double speed) {
    final l10n = AppLocalizations.of(context);
    final watching = _videoId != null;
    final showPanel = _showLyrics || _showQueue;
    void close() => Navigator.of(context).pop();
    final handler = ref.read(audioHandlerProvider);
    final queue = ref.watch(currentQueueProvider).value ?? const [];
    final currentIndex = ref.watch(currentIndexProvider).value ?? -1;

    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): close},
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: LumaColors.background,
          body: SafeArea(
            child: Column(
              children: [
                if (DesktopWindowChannel.isSupported) _windowControls(context),
                Container(
                  height: 60,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: const BoxDecoration(
                    color: LumaColors.surface,
                    border: Border(
                      bottom: BorderSide(color: LumaColors.divider),
                    ),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: l10n.commonClose,
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 28,
                        ),
                        onPressed: close,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l10n.playerNowPlaying,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (!TrackModel.isLocalId(track.id) &&
                          MediaQuery.sizeOf(context).width < 1000)
                        IconButton(
                          tooltip: watching ? l10n.audioOnly : l10n.watchVideo,
                          icon: Icon(
                            watching
                                ? Icons.music_note_rounded
                                : Icons.ondemand_video_rounded,
                          ),
                          onPressed: () => setState(
                            () => _videoId = watching ? null : track.id,
                          ),
                        )
                      else if (!TrackModel.isLocalId(track.id))
                        TextButton.icon(
                          onPressed: () => setState(
                            () => _videoId = watching ? null : track.id,
                          ),
                          icon: Icon(
                            watching
                                ? Icons.music_note_rounded
                                : Icons.ondemand_video_rounded,
                          ),
                          label: Text(
                            watching ? l10n.audioOnly : l10n.watchVideo,
                          ),
                        ),
                      const SizedBox(width: 8),
                      SegmentedButton<String>(
                        showSelectedIcon: false,
                        emptySelectionAllowed: true,
                        segments: [
                          ButtonSegment(
                            value: 'lyrics',
                            icon: const Icon(Icons.lyrics_outlined),
                            label: Text(l10n.lyricsPanel),
                          ),
                          ButtonSegment(
                            value: 'queue',
                            icon: const Icon(Icons.queue_music_rounded),
                            label: Text(l10n.queuePanel),
                          ),
                        ],
                        selected: {
                          if (_showLyrics) 'lyrics',
                          if (_showQueue) 'queue',
                        },
                        onSelectionChanged: (value) => setState(() {
                          _showLyrics = value.contains('lyrics');
                          _showQueue = value.contains('queue');
                        }),
                      ),
                      PopupMenuButton<String>(
                        tooltip: MaterialLocalizations.of(context)
                            .moreButtonTooltip,
                        onSelected: (value) {
                          switch (value) {
                            case 'speed':
                              _cycleSpeed(speed);
                            case 'sleep':
                              _openSleepTimerSheet(context);
                            case 'radio':
                              handler.toggleRadioMode();
                            case 'eq':
                              showEqualizerSheet(context);
                            case 'download':
                              final dm = ref.read(downloadManagerProvider);
                              final persisted =
                                  ref.read(trackByIdProvider(track.id)).value ??
                                  track;
                              if (persisted.isDownloaded) {
                                dm.removeDownload(track.id);
                              } else {
                                dm.downloadTrack(track);
                              }
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'speed',
                            child: Text('${speed}x'),
                          ),
                          PopupMenuItem(
                            value: 'sleep',
                            child: Text(l10n.sleepTimerTitle),
                          ),
                          PopupMenuItem(
                            value: 'radio',
                            child: Text(l10n.radioShort),
                          ),
                          PopupMenuItem(value: 'eq', child: Text(l10n.eqTitle)),
                          if (!TrackModel.isLocalId(track.id))
                            PopupMenuItem(
                              value: 'download',
                              child: Text(
                                (ref.read(trackByIdProvider(track.id)).value ??
                                            track)
                                        .isDownloaded
                                    ? l10n.downloadRemove
                                    : l10n.downloadSave,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(28),
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              radius: 0.95,
                              colors: [
                                Color.lerp(
                                  _dominantColor,
                                  LumaColors.background,
                                  0.68,
                                )!,
                                LumaColors.background,
                              ],
                            ),
                          ),
                          child: Column(
                            children: [
                              Expanded(
                                child: watching
                                    ? TrackVideo(
                                        key: ValueKey(
                                          'desktop_video_${track.id}',
                                        ),
                                        id: track.id,
                                        title: track.title,
                                        artist: track.artist,
                                        handler: handler,
                                        close: () =>
                                            setState(() => _videoId = null),
                                      )
                                    : Center(
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 480,
                                            maxHeight: 480,
                                          ),
                                          child: AspectRatio(
                                            aspectRatio: 1,
                                            child: TrackArtwork(
                                              url: track.thumbnailUrl,
                                              size: double.infinity,
                                              radius: 18,
                                            ),
                                          ),
                                        ),
                                      ),
                              ),
                              const SizedBox(height: 20),
                              Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              InkWell(
                                onTap: () {
                                  final router = GoRouter.of(context);
                                  final name = track.artist.trim();
                                  close();
                                  if (name.isNotEmpty) {
                                    router.push(
                                      '/library/artist/resolve?name=${Uri.encodeComponent(name)}',
                                    );
                                  }
                                },
                                child: Text(
                                  track.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    color: LumaColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (showPanel)
                        SizedBox(
                          width: (MediaQuery.sizeOf(context).width * .34).clamp(
                            290.0,
                            480.0,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(0, 20, 20, 20),
                            child: _showLyrics
                                ? LyricsView(
                                    key: ValueKey('desktop_lyrics_${track.id}'),
                                    track: track,
                                  )
                                : Column(
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              l10n.playerQueueTitle,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: l10n.queueSaveAsPlaylist,
                                            icon: const Icon(
                                              Icons.playlist_add_rounded,
                                            ),
                                            onPressed: queue.isEmpty
                                                ? null
                                                : () => _saveQueueAsPlaylist(
                                                    context,
                                                    queue,
                                                    closeSheet: false,
                                                  ),
                                          ),
                                          IconButton(
                                            tooltip: l10n.queueClear,
                                            icon: const Icon(
                                              Icons.clear_all_rounded,
                                            ),
                                            onPressed: queue.isEmpty
                                                ? null
                                                : () => handler.clearQueue(
                                                    keepCurrent: true,
                                                  ),
                                          ),
                                        ],
                                      ),
                                      Expanded(
                                        child: ReorderableListView.builder(
                                          buildDefaultDragHandles: false,
                                          itemCount: queue.length,
                                          onReorder: handler.reorderQueue,
                                          itemBuilder: (context, i) {
                                            final item = queue[i];
                                            final active = i == currentIndex;
                                            return ListTile(
                                              key: ValueKey(
                                                'desktop_queue_${item.id}_$i',
                                              ),
                                              leading:
                                                  ReorderableDragStartListener(
                                                    index: i,
                                                    child: TrackArtwork(
                                                      url: item.thumbnailUrl,
                                                      size: 42,
                                                      radius: 6,
                                                    ),
                                                  ),
                                              title: Text(
                                                item.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: active
                                                      ? LumaColors.accent
                                                      : null,
                                                ),
                                              ),
                                              subtitle: Text(
                                                item.artist,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              trailing: IconButton(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                tooltip: l10n.queueRemove,
                                                icon: const Icon(
                                                  Icons.close_rounded,
                                                  size: 18,
                                                ),
                                                onPressed: () =>
                                                    handler.removeFromQueue(i),
                                              ),
                                              onTap: () =>
                                                  handler.skipToQueueItem(i),
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                    ],
                  ),
                ),
                DesktopPlayerBar(onClose: close),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final track = ref.watch(currentTrackProvider);
    if (track == null) {
      return Scaffold(
        appBar: AppBar(
          actions: [
            if (DesktopWindowChannel.isSupported)
              SizedBox(width: 180, child: _windowControls(context)),
          ],
          leading: IconButton(
            tooltip: l10n.commonClose,
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: Center(child: Text(l10n.playerNowPlaying)),
      );
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updatePalette(track.thumbnailUrl);
    });

    if (_initialVideo) {
      _initialVideo = false;
      if (widget.initialShowVideo && !TrackModel.isLocalId(track.id)) {
        _videoId = track.id;
      }
    }
    if (_videoId != null && _videoId != track.id) {
      _videoId =
          MediaQuery.sizeOf(context).width >= 840 &&
              !TrackModel.isLocalId(track.id)
          ? track.id
          : null;
    }
    final watching = _videoId != null;
    final persisted = ref.watch(trackByIdProvider(track.id)).value ?? track;
    final isPlaying = ref.watch(isPlayingProvider).value ?? false;
    final isLoading = ref.watch(isLoadingAudioProvider).value ?? false;
    final shuffle = ref.watch(shuffleProvider).value ?? false;
    final repeatMode =
        ref.watch(repeatModeProvider).value ?? RepeatModeOption.off;
    final position = ref.watch(positionProvider).value ?? Duration.zero;
    final duration =
        ref.watch(durationProvider).value ??
        Duration(milliseconds: track.durationMs);
    final tasksMap = ref.watch(downloadTasksProvider).value ?? const {};
    final task = tasksMap[track.id];
    final progressMap = ref.watch(downloadProgressProvider).value ?? const {};
    final downloadProgress = task?.progress ?? progressMap[track.id];
    final speed = ref.watch(playbackSpeedProvider).value ?? 1.0;
    final sleepRemaining = ref.watch(sleepTimerRemainingProvider).value;
    final sleepEndOfTrack = ref.watch(sleepAtEndOfTrackProvider).value ?? false;
    final sleepActive = sleepRemaining != null || sleepEndOfTrack;
    final radioActive = ref.watch(radioModeProvider).value ?? false;
    final eqEnabled = ref.watch(equalizerStateProvider).value?.enabled ?? false;

    final maxMs = duration.inMilliseconds > 0
        ? duration.inMilliseconds.toDouble()
        : 1.0;
    final currentMs = (_seekMs ?? position.inMilliseconds.toDouble())
        .clamp(0, maxMs.toInt())
        .toDouble();
    final screenWidth = MediaQuery.sizeOf(context).width;
    if (screenWidth >= 840) {
      return _desktopPlayer(context, track, speed);
    }
    final maxContentWidth = screenWidth >= 840 ? 720.0 : screenWidth;
    final horizontalPadding = max(24.0, (screenWidth - maxContentWidth) / 2);

    final topGradientColor =
        Color.lerp(_dominantColor, LumaColors.background, 0.25) ??
        LumaColors.surfaceElevated;

    return Scaffold(
      backgroundColor: LumaColors.background,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              topGradientColor,
              LumaColors.background,
              LumaColors.background,
            ],
            stops: const [0.0, 0.58, 1.0],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Column(
              children: [
                if (DesktopWindowChannel.isSupported) _windowControls(context),
                const SizedBox(height: 6),
                Row(
                  children: [
                    SizedBox(
                      width: 88,
                      child: Row(
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: l10n.commonClose,
                            icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 28,
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          if (!TrackModel.isLocalId(track.id))
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                watching
                                    ? Icons.music_note_rounded
                                    : Icons.ondemand_video_rounded,
                                color: watching ? LumaColors.accent : null,
                              ),
                              tooltip: watching
                                  ? l10n.audioOnly
                                  : l10n.watchVideo,
                              onPressed: () => setState(() {
                                _showLyrics = false;
                                _videoId = watching ? null : track.id;
                              }),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            l10n.playerNowPlaying,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.2,
                              color: LumaColors.textSecondary,
                            ),
                          ),
                          Text(
                            persisted.isDownloaded
                                ? _offlineFormatLabel(
                                    l10n,
                                    persisted.localFilePath,
                                  )
                                : l10n.playerStreamingHd,
                            style: TextStyle(
                              fontSize: 12,
                              color: persisted.isDownloaded
                                  ? LumaColors.accent
                                  : LumaColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 88,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                            icon: Icon(
                              _showLyrics
                                  ? Icons.lyrics_rounded
                                  : Icons.lyrics_outlined,
                              color: _showLyrics
                                  ? LumaColors.accent
                                  : LumaColors.textPrimary,
                            ),
                            tooltip: l10n.tooltipSyncedLyrics,
                            onPressed: () => setState(() {
                              _videoId = null;
                              _showQueue = false;
                              _showLyrics = !_showLyrics;
                            }),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                            icon: const Icon(Icons.queue_music_rounded),
                            onPressed: () => _openQueueSheet(context),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Expanded(
                  flex: 12,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    child: watching
                        ? TrackVideo(
                            key: ValueKey('video_${track.id}'),
                            id: track.id,
                            title: track.title,
                            artist: track.artist,
                            handler: ref.read(audioHandlerProvider),
                            close: () => setState(() => _videoId = null),
                          )
                        : _showLyrics
                        ? LyricsView(
                            key: ValueKey('lyrics_${track.id}'),
                            track: track,
                          )
                        : Center(
                            key: ValueKey('art_${track.id}'),
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.48,
                                      ),
                                      blurRadius: 28,
                                      offset: const Offset(0, 14),
                                    ),
                                  ],
                                ),
                                child: TrackArtwork(
                                  url: track.thumbnailUrl,
                                  size: double.infinity,
                                  radius: 14,
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: LumaColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () {
                              final router = GoRouter.of(context);
                              final name = track.artist.trim();
                              Navigator.of(context).pop();
                              if (name.isNotEmpty) {
                                router.push(
                                  '/library/artist/resolve?name=${Uri.encodeComponent(name)}',
                                );
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      track.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        color: LumaColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: LumaColors.textSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (downloadProgress != null &&
                        downloadProgress < 1.0 &&
                        !persisted.isDownloaded)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                value: downloadProgress > 0
                                    ? downloadProgress
                                    : null,
                                strokeWidth: 2.5,
                                color: LumaColors.accent,
                              ),
                            ),
                            if (task != null && task.totalBytes > 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  '${task.percent}%',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: LumaColors.accent,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      )
                    else if (!TrackModel.isLocalId(track.id))
                      IconButton(
                        icon: Icon(
                          persisted.isDownloaded
                              ? Icons.offline_pin_rounded
                              : Icons.download_for_offline_outlined,
                          color: persisted.isDownloaded
                              ? LumaColors.accent
                              : LumaColors.textSecondary,
                          size: 28,
                        ),
                        onPressed: () {
                          final dm = ref.read(downloadManagerProvider);
                          if (persisted.isDownloaded) {
                            dm.removeDownload(track.id);
                          } else {
                            dm.downloadTrack(track);
                          }
                        },
                      ),
                    IconButton(
                      icon: Icon(
                        persisted.isLiked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: persisted.isLiked
                            ? LumaColors.accent
                            : LumaColors.textPrimary,
                        size: 28,
                      ),
                      onPressed: () =>
                          ref.read(libraryRepositoryProvider).toggleLike(track),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Slider(
                  min: 0,
                  max: maxMs,
                  value: currentMs,
                  onChangeStart: (_) => setState(() => _seekMs = currentMs),
                  onChanged: (value) => setState(() => _seekMs = value),
                  onChangeEnd: (value) {
                    final target = Duration(milliseconds: value.toInt());
                    setState(() => _seekMs = null);
                    ref.read(audioHandlerProvider).seek(target);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatDuration(
                          Duration(milliseconds: currentMs.round()),
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          color: LumaColors.textSecondary,
                        ),
                      ),
                      Text(
                        _formatDuration(duration),
                        style: const TextStyle(
                          fontSize: 12,
                          color: LumaColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.shuffle_rounded,
                        color: shuffle
                            ? LumaColors.accent
                            : LumaColors.textSecondary,
                      ),
                      onPressed: () =>
                          ref.read(audioHandlerProvider).toggleShuffle(),
                    ),
                    IconButton(
                      icon: const Icon(Icons.skip_previous_rounded, size: 38),
                      onPressed: () =>
                          ref.read(audioHandlerProvider).skipToPrevious(),
                    ),
                    Container(
                      width: 68,
                      height: 68,
                      decoration: const BoxDecoration(
                        color: LumaColors.textPrimary,
                        shape: BoxShape.circle,
                      ),
                      child: isLoading
                          ? const Center(
                              child: SizedBox(
                                width: 28,
                                height: 28,
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                  color: Colors.black,
                                ),
                              ),
                            )
                          : IconButton(
                              icon: Icon(
                                isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.black,
                                size: 38,
                              ),
                              onPressed: () {
                                final handler = ref.read(audioHandlerProvider);
                                if (isPlaying) {
                                  handler.pause();
                                } else {
                                  handler.play();
                                }
                              },
                            ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.skip_next_rounded, size: 38),
                      onPressed: () =>
                          ref.read(audioHandlerProvider).skipToNext(),
                    ),
                    IconButton(
                      icon: Icon(
                        repeatMode == RepeatModeOption.one
                            ? Icons.repeat_one_rounded
                            : Icons.repeat_rounded,
                        color: repeatMode != RepeatModeOption.off
                            ? LumaColors.accent
                            : LumaColors.textSecondary,
                      ),
                      onPressed: () =>
                          ref.read(audioHandlerProvider).cycleRepeatMode(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton.icon(
                        onPressed: () => _cycleSpeed(speed),
                        icon: const Icon(Icons.speed_rounded, size: 18),
                        label: Text(
                          '${speed.toStringAsFixed(speed == speed.roundToDouble() ? 1 : 2)}x',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          foregroundColor: speed != 1.0
                              ? LumaColors.accent
                              : LumaColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      TextButton.icon(
                        onPressed: () => _openSleepTimerSheet(context),
                        icon: Icon(
                          sleepActive
                              ? Icons.bedtime_rounded
                              : Icons.bedtime_outlined,
                          size: 18,
                        ),
                        label: Text(
                          sleepRemaining != null
                              ? '${sleepRemaining.inMinutes + 1}m'
                              : (sleepEndOfTrack
                                    ? l10n.sleepTimerEndShort
                                    : l10n.sleepTimerShort),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          foregroundColor: sleepActive
                              ? LumaColors.accent
                              : LumaColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      TextButton.icon(
                        onPressed: () =>
                            ref.read(audioHandlerProvider).toggleRadioMode(),
                        icon: Icon(
                          radioActive
                              ? Icons.radio_rounded
                              : Icons.radio_outlined,
                          size: 18,
                        ),
                        label: Text(
                          l10n.radioShort,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          foregroundColor: radioActive
                              ? LumaColors.accent
                              : LumaColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      TextButton.icon(
                        onPressed: () => showEqualizerSheet(context),
                        icon: const Icon(Icons.equalizer_rounded, size: 18),
                        label: Text(
                          l10n.eqShort,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          foregroundColor: eqEnabled
                              ? LumaColors.accent
                              : LumaColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
