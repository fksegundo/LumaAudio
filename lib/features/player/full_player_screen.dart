import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:palette_generator/palette_generator.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../core/utils/artwork_url.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../services/audio/luma_audio_handler.dart';
import '../shared/track_tile.dart';
import 'lyrics_view.dart';

class FullPlayerScreen extends ConsumerStatefulWidget {
  const FullPlayerScreen({super.key});

  @override
  ConsumerState<FullPlayerScreen> createState() => _FullPlayerScreenState();
}

class _FullPlayerScreenState extends ConsumerState<FullPlayerScreen> {
  Color _dominantColor = LumaColors.surfaceElevated;
  String? _lastPaletteUrl;
  bool _showLyrics = false;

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
      final color = generator.mutedColor?.color ??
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

  void _openQueueSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: LumaColors.surface,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final queue = ref.watch(currentQueueProvider).value ?? const [];
          final currentIndex = ref.watch(currentIndexProvider).value ?? -1;
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Text(
                    l10n.playerQueueTitle,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: queue.length,
                    itemBuilder: (context, i) {
                      final item = queue[i];
                      final active = i == currentIndex;
                      return ListTile(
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
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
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
                        onTap: () {
                          ref.read(audioHandlerProvider).skipToQueueItem(i);
                          Navigator.pop(context);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final track = ref.watch(currentTrackProvider);
    if (track == null) {
      return const SizedBox.shrink();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updatePalette(track.thumbnailUrl);
    });

    final persisted = ref.watch(trackByIdProvider(track.id)).value ?? track;
    final isPlaying = ref.watch(isPlayingProvider).value ?? false;
    final isLoading = ref.watch(isLoadingAudioProvider).value ?? false;
    final shuffle = ref.watch(shuffleProvider).value ?? false;
    final repeatMode =
        ref.watch(repeatModeProvider).value ?? RepeatModeOption.off;
    final position = ref.watch(positionProvider).value ?? Duration.zero;
    final duration = ref.watch(durationProvider).value ??
        Duration(milliseconds: track.durationMs);
    final tasksMap = ref.watch(downloadTasksProvider).value ?? const {};
    final task = tasksMap[track.id];
    final progressMap = ref.watch(downloadProgressProvider).value ?? const {};
    final downloadProgress = task?.progress ?? progressMap[track.id];

    final maxMs = duration.inMilliseconds > 0
        ? duration.inMilliseconds.toDouble()
        : 1.0;
    final currentMs = position.inMilliseconds.clamp(0, maxMs.toInt()).toDouble();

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
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                const SizedBox(height: 6),
              Row(
                children: [
                  SizedBox(
                    width: 88,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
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
                          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                          icon: Icon(
                            _showLyrics
                                ? Icons.lyrics_rounded
                                : Icons.lyrics_outlined,
                            color: _showLyrics
                                ? LumaColors.accent
                                : LumaColors.textPrimary,
                          ),
                          tooltip: l10n.tooltipSyncedLyrics,
                          onPressed: () =>
                              setState(() => _showLyrics = !_showLyrics),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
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
                  child: _showLyrics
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
                                    color: Colors.black.withValues(alpha: 0.48),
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
                          maxLines: 1,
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
                  else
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
                onChanged: (value) {
                  ref
                      .read(audioHandlerProvider)
                      .seek(Duration(milliseconds: value.toInt()));
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatDuration(position),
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
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
