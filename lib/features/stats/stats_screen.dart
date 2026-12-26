import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../data/models/listening_stats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../shared/artist_navigation.dart';
import '../shared/track_tile.dart';

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  int _selectedYear = DateTime.now().year;
  bool _allTime = false;
  bool _annualWrapped = false;

  void _shiftMonth(int delta) {
    setState(() {
      _allTime = false;
      if (_annualWrapped) {
        _selectedYear += delta;
      } else {
        _selectedMonth = DateTime(
          _selectedMonth.year,
          _selectedMonth.month + delta,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final monthLabel = MaterialLocalizations.of(context).formatMonthYear(_selectedMonth);
    final currentMonth = DateTime(now.year, now.month);
    final canGoNext = !_allTime &&
        (_annualWrapped
            ? _selectedYear < now.year
            : (_selectedMonth.year < currentMonth.year ||
                (_selectedMonth.year == currentMonth.year &&
                    _selectedMonth.month < currentMonth.month)));

    final statsAsync = _annualWrapped
        ? ref.watch(annualStatsProvider(_selectedYear))
        : ref.watch(monthlyStatsProvider(_allTime ? null : _selectedMonth));

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.statsTitle),
      ),
      body: Column(
        children: [
          // Period selector
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    decoration: BoxDecoration(
                      color: LumaColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: !_allTime
                            ? LumaColors.accent.withValues(alpha: 0.45)
                            : LumaColors.divider,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints:
                              const BoxConstraints(minWidth: 34, minHeight: 34),
                          icon: const Icon(Icons.chevron_left_rounded),
                          onPressed: () => _shiftMonth(-1),
                        ),
                        Flexible(
                          child: Text(
                            _allTime
                                ? l10n.statsAllTime
                                : (_annualWrapped
                                    ? l10n.statsWrappedTitle(_selectedYear)
                                    : monthLabel),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints:
                              const BoxConstraints(minWidth: 34, minHeight: 34),
                          icon: Icon(
                            Icons.chevron_right_rounded,
                            color: canGoNext
                                ? LumaColors.textPrimary
                                : LumaColors.textMuted,
                          ),
                          onPressed: canGoNext ? () => _shiftMonth(1) : null,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(l10n.statsWrappedChip),
                  selected: _annualWrapped,
                  onSelected: (selected) => setState(() {
                    _annualWrapped = selected;
                    if (selected) _allTime = false;
                  }),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text(l10n.statsAllChip),
                  selected: _allTime,
                  onSelected: (selected) => setState(() {
                    _allTime = selected;
                    if (selected) _annualWrapped = false;
                  }),
                ),
              ],
            ),
          ),
          Expanded(
            child: statsAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: LumaColors.accent),
              ),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    l10n.statsLoadError(e.toString()),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: LumaColors.textSecondary),
                  ),
                ),
              ),
              data: (stats) {
                if (stats.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: LumaColors.surfaceElevated,
                              border: Border.all(color: LumaColors.divider),
                            ),
                            child: const Icon(
                              Icons.bar_chart_rounded,
                              size: 36,
                              color: LumaColors.accent,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _allTime
                                ? l10n.statsEmptyAll
                                : l10n.statsEmptyMonth(
                                    _annualWrapped ? _selectedYear.toString() : monthLabel,
                                  ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.statsEmptySubtitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: LumaColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return _StatsContent(stats: stats, annual: _annualWrapped);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsContent extends ConsumerWidget {
  final MonthlyListeningStats stats;

  final bool annual;

  const _StatsContent({required this.stats, required this.annual});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final maxArtistPlays = stats.topArtists.isNotEmpty
        ? stats.topArtists.first.playCount
        : 1;
    final maxTimeOfDay = stats.timeOfDayBreakdown.fold<int>(
      1,
      (prev, e) => e.playCount > prev ? e.playCount : prev,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        // Hero listening time card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF1E1B4B),
                Color(0xFF0C4A6E),
                Color(0xFF0E7490),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: LumaColors.accent.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.headphones_rounded,
                    color: LumaColors.cyan,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    annual || stats.month == null
                        ? l10n.statsTotalTime
                        : l10n.statsMonthTime,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                stats.formattedTotalTime,
                style: const TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1.0,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.statsRecordedPlays(stats.totalPlays),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Mini KPI cards
        Row(
          children: [
            Expanded(
              child: _MiniKpiCard(
                icon: Icons.play_circle_outline_rounded,
                value: '${stats.totalPlays}',
                label: l10n.statsKpiPlays,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MiniKpiCard(
                icon: Icons.person_outline_rounded,
                value: '${stats.uniqueArtists}',
                label: l10n.statsKpiArtists,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MiniKpiCard(
                icon: Icons.music_note_rounded,
                value: '${stats.uniqueTracks}',
                label: l10n.statsKpiTracks,
              ),
            ),
          ],
        ),
        // Top Artists
        if (stats.topArtists.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            l10n.statsTopArtists,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: LumaColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: LumaColors.divider),
            ),
            child: Column(
              children: List.generate(stats.topArtists.length, (i) {
                final item = stats.topArtists[i];
                final fraction =
                    (item.playCount / maxArtistPlays).clamp(0.05, 1.0);
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: i == stats.topArtists.length - 1 ? 0 : 12,
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => openArtistPage(
                      context,
                      artistName: item.artist,
                    ),
                    child: Row(
                      children: [
                      SizedBox(
                        width: 24,
                        child: Text(
                          '#${i + 1}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: i == 0
                                ? LumaColors.warning
                                : (i == 1
                                    ? LumaColors.accent
                                    : LumaColors.textSecondary),
                          ),
                        ),
                      ),
                      TrackArtwork(
                        url: item.thumbnailUrl,
                        size: 44,
                        radius: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${item.playCount}x • ${item.formattedTime}',
                                  style: const TextStyle(
                                    color: LumaColors.textSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: fraction,
                                minHeight: 5,
                                backgroundColor: LumaColors.surfaceHighlight,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  i == 0 ? LumaColors.cyan : LumaColors.accent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  ),
                );
              }),
            ),
          ),
        ],
        // Top Tracks
        if (stats.topTracks.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            l10n.statsTopTracks,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: LumaColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: LumaColors.divider),
            ),
            child: Column(
              children: List.generate(stats.topTracks.length, (i) {
                final item = stats.topTracks[i];
                return ListTile(
                  dense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  onTap: () => ref.read(audioHandlerProvider).playTracks(
                        stats.topTracks.map((t) => t.track).toList(),
                        startIndex: i,
                      ),
                  leading: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text(
                          '${i + 1}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: i == 0
                                ? LumaColors.warning
                                : LumaColors.accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      TrackArtwork(
                        url: item.track.thumbnailUrl,
                        size: 44,
                        radius: 6,
                      ),
                    ],
                  ),
                  title: Text(
                    item.track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    item.track.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: LumaColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${item.playCount}x',
                        style: const TextStyle(
                          color: LumaColors.accent,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        item.formattedTime,
                        style: const TextStyle(
                          color: LumaColors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
        // Time of day breakdown
        const SizedBox(height: 24),
        Text(
          l10n.statsWhenYouListen,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: LumaColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: LumaColors.divider),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: stats.timeOfDayBreakdown.map((bucket) {
              final ratio =
                  maxTimeOfDay > 0 ? bucket.playCount / maxTimeOfDay : 0.0;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${bucket.playCount}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: LumaColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 84,
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: ratio.clamp(0.06, 1.0),
                          widthFactor: 0.72,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [LumaColors.indigo, LumaColors.cyan],
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        bucket.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: LumaColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _MiniKpiCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _MiniKpiCard({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      decoration: BoxDecoration(
        color: LumaColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: LumaColors.divider),
      ),
      child: Column(
        children: [
          Icon(icon, color: LumaColors.accent, size: 20),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: LumaColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: LumaColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
