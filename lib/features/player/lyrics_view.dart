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
                    l10n.lyricsUnavailable,
                    style: const TextStyle(
                      color: LumaColors.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            );
          }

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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: LumaColors.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        l10n.lyricsSyncedBadge,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                          color: LumaColors.accent,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      l10n.lyricsTapToSeek,
                      style: const TextStyle(
                        fontSize: 11,
                        color: LumaColors.textMuted,
                      ),
                    ),
                  ],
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
                                      color: LumaColors.accent
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(10),
                                      border: const Border(
                                        left: BorderSide(
                                          color: LumaColors.cyan,
                                          width: 3,
                                        ),
                                      ),
                                    )
                                  : null,
                              child: Text(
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

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              lyrics.plainLyrics ?? '',
              style: const TextStyle(
                fontSize: 16,
                height: 1.65,
                fontWeight: FontWeight.w500,
                color: LumaColors.textPrimary,
              ),
            ),
          );
        },
      ),
    );
  }
}
