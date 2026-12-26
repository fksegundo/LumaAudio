import '../../data/sources/lyrics_client.dart';
import '../../services/lyrics_translation.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../data/models/track.dart';
import '../../l10n/generated/app_localizations.dart';

class LyricsView extends ConsumerStatefulWidget {
  final TrackModel track;

  const LyricsView({super.key, required this.track});

  @override
  ConsumerState<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends ConsumerState<LyricsView> {
  List<String>? _translated;
  bool _visible = false;
  bool _busy = false;

  Future<void> _toggle(List<LyricLine> lines) async {
    if (_translated != null) {
      setState(() {
        _visible = !_visible;
        _lastActiveIndex = -1;
      });
      return;
    }
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    setState(() => _busy = true);
    try {
      final repo = ref.read(libraryRepositoryProvider);
      final aiEnabled = await repo.getAiRecommendationsEnabled();
      if (!mounted) return;
      final ai = aiEnabled ? ref.read(openRouterClientProvider) : null;
      final result = await translateLyrics(lines, lang, () => !mounted, ai: ai);
      if (!mounted) return;
      if (!result.any((v) => v.isNotEmpty)) throw const FormatException();
      setState(() {
        _translated = result;
        _visible = true;
        _lastActiveIndex = -1;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is SameLanguage ? l10n.sameLanguage : l10n.translationFailed,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _lineKeys = {};
  int _lastActiveIndex = -1;
  String? _lastTrackId;
  bool _hasDoneInitialScroll = false;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  GlobalKey _keyForLine(int index) {
    return _lineKeys.putIfAbsent(index, () => GlobalKey());
  }

  void _scrollToActive(int activeIndex) {
    if (activeIndex < 0) return;
    if (_hasDoneInitialScroll && activeIndex == _lastActiveIndex) return;
    _lastActiveIndex = activeIndex;

    final ctx = _lineKeys[activeIndex]?.currentContext;
    if (ctx != null) {
      final duration = _hasDoneInitialScroll
          ? const Duration(milliseconds: 350)
          : Duration.zero;
      _hasDoneInitialScroll = true;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.40,
        duration: duration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lyricsAsync = ref.watch(trackLyricsProvider(widget.track));
    final position = ref.watch(positionProvider).value ?? Duration.zero;
    final duration = ref.watch(durationProvider).value;
    final alternatePlayback =
        ref.watch(alternatePlaybackProvider).value ?? false;
    final durationMismatch =
        duration != null &&
        duration > Duration.zero &&
        widget.track.durationMs > 0 &&
        (duration.inMilliseconds - widget.track.durationMs).abs() > 2000;

    return Container(
      decoration: BoxDecoration(
        color: LumaColors.surface.withValues(alpha: 0.80),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: LumaColors.divider.withValues(alpha: 0.7)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: lyricsAsync.when(
        loading: () => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(
                strokeWidth: 2.5,
                color: LumaColors.accent,
              ),
              const SizedBox(height: 12),
              Text(
                l10n.lyricsLoading,
                style: const TextStyle(
                  color: LumaColors.textSecondary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        error: (_, _) => Center(
          child: Text(
            l10n.lyricsError,
            style: const TextStyle(color: LumaColors.textSecondary),
          ),
        ),
        data: (lyrics) {
          if (lyrics == null || !lyrics.hasAnyLyrics) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.lyrics_outlined,
                    size: 44,
                    color: LumaColors.textMuted,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    LyricsClient.isAlternateRecording(widget.track)
                        ? l10n.lyricsVersionUnavailable
                        : l10n.lyricsUnavailable,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: LumaColors.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            );
          }

          final uncertain =
              lyrics.timingUncertain || durationMismatch || alternatePlayback;
          if (lyrics.isSynced) {
            if (_lastTrackId != widget.track.id) {
              _lastTrackId = widget.track.id;
              _lastActiveIndex = -1;
              _hasDoneInitialScroll = false;
              _lineKeys.clear();
            }
            final activeIndex = lyrics.activeLineIndexAt(position);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                _scrollToActive(activeIndex);
              }
            });

            // Use SingleChildScrollView + Column (instead of lazy ListView.builder)
            // so EVERY line is mounted and Scrollable.ensureVisible always finds
            // the active line immediately — even when opening mid-song!
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        lyrics.fromVideoCaptions
                            ? l10n.lyricsVideoCaptions
                            : uncertain
                            ? l10n.lyricsApproximate
                            : l10n.lyricsSyncedBadge,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: uncertain
                              ? LumaColors.warning
                              : LumaColors.accent,
                        ),
                      ),
                    ),
                    if (_busy)
                      const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: _visible
                            ? l10n.hideTranslation
                            : l10n.translateLyrics,
                        icon: Icon(
                          Icons.translate_rounded,
                          color: _visible
                              ? LumaColors.accent
                              : LumaColors.textSecondary,
                        ),
                        onPressed: () => _toggle(lyrics.syncedLines),
                      ),
                  ],
                ),
                if (uncertain)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      alternatePlayback
                          ? l10n.lyricsPlaybackVersionWarning
                          : lyrics.fromVideoCaptions
                          ? l10n.lyricsCaptionWarning
                          : l10n.lyricsTimingWarning,
                      style: const TextStyle(
                        fontSize: 12,
                        color: LumaColors.warning,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Expanded(
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 110),
                        ...List.generate(lyrics.syncedLines.length, (index) {
                          final line = lyrics.syncedLines[index];
                          final isActive = index == activeIndex;
                          final isPast = index < activeIndex;
                          return GestureDetector(
                            key: _keyForLine(index),
                            onTap: () {
                              _hasDoneInitialScroll = true;
                              _lastActiveIndex = -1;
                              ref
                                  .read(audioHandlerProvider)
                                  .seek(line.timestamp);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              padding: EdgeInsets.symmetric(
                                horizontal: isActive ? 12 : 4,
                                vertical: isActive ? 10 : 7,
                              ),
                              decoration: isActive
                                  ? BoxDecoration(
                                      color: LumaColors.accent.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                      border: const Border(
                                        left: BorderSide(
                                          color: LumaColors.cyan,
                                          width: 3,
                                        ),
                                      ),
                                    )
                                  : null,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    line.text,
                                    style: TextStyle(
                                      fontSize: isActive ? 20 : 16.5,
                                      fontWeight: isActive
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      height: 1.32,
                                      color: isActive
                                          ? LumaColors.cyan
                                          : (isPast
                                                ? Colors.white54
                                                : Colors.white30),
                                    ),
                                  ),
                                  if (_visible &&
                                      index < _translated!.length &&
                                      _translated![index].isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Text(
                                        _translated![index],
                                        style: TextStyle(
                                          fontSize: isActive ? 14 : 13,
                                          height: 1.3,
                                          fontWeight: FontWeight.w500,
                                          color: isActive
                                              ? Colors.white
                                              : Colors.white54,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 120),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }

          final lines = (lyrics.plainLyrics ?? '').split('\n');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.lyricsUnsynced,
                      style: const TextStyle(
                        color: LumaColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  _busy
                      ? const CircularProgressIndicator(strokeWidth: 2)
                      : IconButton(
                          tooltip: _visible
                              ? l10n.hideTranslation
                              : l10n.translateLyrics,
                          icon: Icon(
                            Icons.translate_rounded,
                            color: _visible ? LumaColors.accent : null,
                          ),
                          onPressed: () => _toggle([
                            for (final line in lines)
                              LyricLine(timestamp: Duration.zero, text: line),
                          ]),
                        ),
                ],
              ),
              if (LyricsClient.isAlternateRecording(widget.track))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    l10n.lyricsVersionUnavailable,
                    style: const TextStyle(
                      color: LumaColors.warning,
                      fontSize: 12,
                    ),
                  ),
                ),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < lines.length; i++) ...[
                        Text(
                          lines[i],
                          style: const TextStyle(
                            fontSize: 16,
                            height: 1.65,
                            color: LumaColors.textPrimary,
                          ),
                        ),
                        if (_visible &&
                            i < _translated!.length &&
                            _translated![i].isNotEmpty)
                          Text(
                            _translated![i],
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.4,
                              color: LumaColors.textSecondary,
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
