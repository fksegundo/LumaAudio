import 'track.dart';

class TopTrackStat {
  final TrackModel track;
  final int playCount;
  final int totalMs;

  const TopTrackStat({
    required this.track,
    required this.playCount,
    required this.totalMs,
  });

  String get formattedTime => formatListeningDuration(totalMs);
}

class TopArtistStat {
  final String artist;
  final String? thumbnailUrl;
  final int playCount;
  final int totalMs;

  const TopArtistStat({
    required this.artist,
    this.thumbnailUrl,
    required this.playCount,
    required this.totalMs,
  });

  String get formattedTime => formatListeningDuration(totalMs);
}

class TimeOfDayStat {
  final String label;
  final int playCount;

  const TimeOfDayStat({required this.label, required this.playCount});
}

class MonthlyListeningStats {
  /// Null means "All time".
  final DateTime? month;
  final int totalPlays;
  final int totalListenedMs;
  final int uniqueTracks;
  final int uniqueArtists;
  final List<TopTrackStat> topTracks;
  final List<TopArtistStat> topArtists;
  final Map<int, int> playsByDay;
  final List<TimeOfDayStat> timeOfDayBreakdown;

  const MonthlyListeningStats({
    required this.month,
    required this.totalPlays,
    required this.totalListenedMs,
    required this.uniqueTracks,
    required this.uniqueArtists,
    required this.topTracks,
    required this.topArtists,
    required this.playsByDay,
    required this.timeOfDayBreakdown,
  });

  String get formattedTotalTime => formatListeningDuration(totalListenedMs);

  bool get isEmpty => totalPlays == 0;
}

String formatListeningDuration(int totalMs) {
  if (totalMs <= 0) return '0 min';
  final totalSeconds = totalMs ~/ 1000;
  if (totalSeconds < 60) return '< 1 min';
  final totalMinutes = totalSeconds ~/ 60;
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (hours == 0) return '$minutes min';
  if (minutes == 0) return '${hours}h';
  return '${hours}h ${minutes}min';
}

const List<String> _ptMonths = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];

String formatMonthYearPt(DateTime month) {
  final name = _ptMonths[(month.month - 1).clamp(0, 11)];
  return '$name ${month.year}';
}
