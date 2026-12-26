import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../data/models/track.dart';
import '../../core/theme/luma_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../services/audio/luma_audio_handler.dart';
import '../player/equalizer_sheet.dart';
import '../player/full_player_screen.dart';
import '../player/sleep_timer_sheet.dart';
import '../shared/track_tile.dart';

class DesktopPlayerBar extends ConsumerStatefulWidget {
  final VoidCallback? onClose;
  const DesktopPlayerBar({super.key, this.onClose});

  @override
  ConsumerState<DesktopPlayerBar> createState() => _DesktopPlayerBarState();
}

class _DesktopPlayerBarState extends ConsumerState<DesktopPlayerBar> {
  double _volume = 1.0;
  double _lastNonZeroVolume = 1.0;
  double? _seekMs;

  @override
  void initState() {
    super.initState();
    _volume = ref.read(audioHandlerProvider).volume;
    if (_volume > 0) _lastNonZeroVolume = _volume;
  }

  String _fmt(Duration d) {
    final s = d.inSeconds;
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  void _setVolume(double value) {
    final clamped = value.clamp(0.0, 1.0);
    setState(() {
      _volume = clamped;
      if (clamped > 0) _lastNonZeroVolume = clamped;
    });
    ref.read(audioHandlerProvider).setVolume(clamped);
  }

  void _toggleMute() {
    if (_volume > 0) {
      _setVolume(0.0);
    } else {
      _setVolume(_lastNonZeroVolume > 0 ? _lastNonZeroVolume : 1.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final track = ref.watch(currentTrackProvider);
    final persisted = track != null
        ? (ref.watch(trackByIdProvider(track.id)).value ?? track)
        : null;
    final isPlaying = ref.watch(isPlayingProvider).value ?? false;
    final isLoading = ref.watch(isLoadingAudioProvider).value ?? false;
    final shuffle = ref.watch(shuffleProvider).value ?? false;
    final repeatMode =
        ref.watch(repeatModeProvider).value ?? RepeatModeOption.off;
    final position = ref.watch(positionProvider).value ?? Duration.zero;
    final duration =
        ref.watch(durationProvider).value ??
        Duration(milliseconds: track?.durationMs ?? 0);
    final radioActive = ref.watch(radioModeProvider).value ?? false;
    final eqEnabled = ref.watch(equalizerStateProvider).value?.enabled ?? false;
    final handler = ref.read(audioHandlerProvider);
    _volume = handler.volume;

    final maxMs = duration.inMilliseconds > 0
        ? duration.inMilliseconds.toDouble()
        : 1.0;
    final currentMs = (_seekMs ?? position.inMilliseconds.toDouble())
        .clamp(0, maxMs.toInt())
        .toDouble();
    final barWidth = MediaQuery.sizeOf(context).width;
    final full = widget.onClose != null;
    final showSecondaryControls = !full && barWidth >= 1400;
    final showVolumeSlider = full ? barWidth >= 980 : barWidth >= 1120;

    return Container(
      height: 86,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: const BoxDecoration(
        color: LumaColors.surfaceElevated,
        border: Border(top: BorderSide(color: LumaColors.divider, width: 0.7)),
      ),
      child: Row(
        children: [
          // Left: Track info
          Expanded(
            flex: 3,
            child: track == null
                ? Text(
                    'LumaAudio',
                    style: const TextStyle(
                      color: LumaColors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: full
                              ? widget.onClose
                              : () => Navigator.of(context, rootNavigator: true)
                                    .push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            const FullPlayerScreen(),
                                      ),
                                    ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 4,
                            ),
                            child: Row(
                              children: [
                                TrackArtwork(
                                  url: track.thumbnailUrl,
                                  size: 52,
                                  radius: 8,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        track.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                      Text(
                                        track.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: LumaColors.textSecondary,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (persisted != null)
                        IconButton(
                          icon: Icon(
                            persisted.isLiked
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: persisted.isLiked
                                ? LumaColors.accent
                                : LumaColors.textSecondary,
                            size: 20,
                          ),
                          onPressed: () => ref
                              .read(libraryRepositoryProvider)
                              .toggleLike(track),
                        ),
                    ],
                  ),
          ),

          // Center: Transport controls + seek bar
          Expanded(
            flex: 5,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.shuffle_rounded,
                        size: 19,
                        color: shuffle
                            ? LumaColors.accent
                            : LumaColors.textSecondary,
                      ),
                      onPressed: handler.toggleShuffle,
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.skip_previous_rounded, size: 26),
                      onPressed: handler.skipToPrevious,
                    ),
                    const SizedBox(width: 6),
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: Material(
                        color: LumaColors.accent,
                        shape: const CircleBorder(),
                        child: isLoading
                            ? const Padding(
                                padding: EdgeInsets.all(10),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  color: Color(0xFF06080D),
                                ),
                              )
                            : InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () => isPlaying
                                    ? handler.pause()
                                    : handler.play(),
                                child: Icon(
                                  isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: const Color(0xFF06080D),
                                  size: 24,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.skip_next_rounded, size: 26),
                      onPressed: handler.skipToNext,
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        repeatMode == RepeatModeOption.one
                            ? Icons.repeat_one_rounded
                            : Icons.repeat_rounded,
                        size: 19,
                        color: repeatMode != RepeatModeOption.off
                            ? LumaColors.accent
                            : LumaColors.textSecondary,
                      ),
                      onPressed: handler.cycleRepeatMode,
                    ),
                  ],
                ),
                Row(
                  children: [
                    Text(
                      _fmt(Duration(milliseconds: currentMs.round())),
                      style: const TextStyle(
                        fontSize: 11,
                        color: LumaColors.textSecondary,
                      ),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 5,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 11,
                          ),
                        ),
                        child: Slider(
                          min: 0,
                          max: maxMs,
                          value: currentMs,
                          onChangeStart: track == null
                              ? null
                              : (_) => setState(() => _seekMs = currentMs),
                          onChanged: track == null
                              ? null
                              : (v) => setState(() => _seekMs = v),
                          onChangeEnd: track == null
                              ? null
                              : (v) {
                                  final target = Duration(
                                    milliseconds: v.toInt(),
                                  );
                                  setState(() => _seekMs = null);
                                  handler.seek(target);
                                },
                        ),
                      ),
                    ),
                    Text(
                      _fmt(duration),
                      style: const TextStyle(
                        fontSize: 11,
                        color: LumaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Right: Radio, EQ, Sleep Timer, Expand, Volume
          Expanded(
            flex: 4,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!full &&
                    barWidth >= 1120 &&
                    track != null &&
                    !TrackModel.isLocalId(track.id))
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: l10n.watchVideo,
                    icon: const Icon(Icons.ondemand_video_rounded, size: 19),
                    onPressed: () =>
                        Navigator.of(context, rootNavigator: true).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                const FullPlayerScreen(initialShowVideo: true),
                          ),
                        ),
                  ),
                if (!full)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: l10n.tooltipSyncedLyrics,
                    icon: const Icon(
                      Icons.lyrics_outlined,
                      size: 19,
                      color: LumaColors.textSecondary,
                    ),
                    onPressed: track == null
                        ? null
                        : () => Navigator.of(context, rootNavigator: true).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const FullPlayerScreen(
                                initialShowLyrics: true,
                              ),
                            ),
                          ),
                  ),
                if (!full)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: l10n.playerNowPlaying,
                    icon: const Icon(
                      Icons.open_in_full_rounded,
                      size: 18,
                      color: LumaColors.textSecondary,
                    ),
                    onPressed: track == null
                        ? null
                        : () => Navigator.of(context, rootNavigator: true).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const FullPlayerScreen(),
                            ),
                          ),
                  ),
                if (full)
                  IconButton(
                    tooltip: l10n.commonClose,
                    icon: const Icon(Icons.keyboard_arrow_down_rounded),
                    onPressed: widget.onClose,
                  ),
                if (!full)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: l10n.radioShort,
                    icon: Icon(
                      radioActive ? Icons.radio_rounded : Icons.radio_outlined,
                      size: 19,
                      color: radioActive
                          ? LumaColors.accent
                          : LumaColors.textSecondary,
                    ),
                    onPressed: handler.toggleRadioMode,
                  ),
                if (showSecondaryControls) ...[
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: l10n.eqTitle,
                    icon: Icon(
                      Icons.equalizer_rounded,
                      size: 19,
                      color: eqEnabled
                          ? LumaColors.accent
                          : LumaColors.textSecondary,
                    ),
                    onPressed: () => showEqualizerSheet(context),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: l10n.sleepTimerTitle,
                    icon: const Icon(
                      Icons.bedtime_outlined,
                      size: 19,
                      color: LumaColors.textSecondary,
                    ),
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      backgroundColor: LumaColors.surface,
                      builder: (_) => const SleepTimerSheet(),
                    ),
                  ),
                ],
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    _volume == 0
                        ? Icons.volume_off_rounded
                        : (_volume < 0.5
                              ? Icons.volume_down_rounded
                              : Icons.volume_up_rounded),
                    size: 19,
                    color: LumaColors.textSecondary,
                  ),
                  onPressed: _toggleMute,
                ),
                if (showVolumeSlider)
                  SizedBox(
                    width: 92,
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 5,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 10,
                        ),
                      ),
                      child: Slider(
                        min: 0,
                        max: 1,
                        value: _volume,
                        onChanged: _setVolume,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
