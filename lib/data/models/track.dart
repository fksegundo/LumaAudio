enum DownloadStatus {
  none,
  queued,
  downloading,
  completed,
  failed;

  static DownloadStatus fromString(String value) {
    return DownloadStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => DownloadStatus.none,
    );
  }
}

class TrackModel {
  final String id;
  final String title;
  final String artist;
  final String? album;
  final int durationMs;
  final String? thumbnailUrl;
  final String? localFilePath;
  final DownloadStatus downloadStatus;
  final bool isLiked;
  final String? spotifyTrackKey;
  final double? matchScore;

  const TrackModel({
    required this.id,
    required this.title,
    required this.artist,
    this.album,
    this.durationMs = 0,
    this.thumbnailUrl,
    this.localFilePath,
    this.downloadStatus = DownloadStatus.none,
    this.isLiked = false,
    this.spotifyTrackKey,
    this.matchScore,
  });

  static bool isLocalId(String id) => id.startsWith('local:');

  bool get isDownloaded =>
      downloadStatus == DownloadStatus.completed &&
      localFilePath != null &&
      localFilePath!.isNotEmpty;

  String get formattedDuration {
    if (durationMs <= 0) return '';
    final totalSeconds = durationMs ~/ 1000;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  TrackModel copyWith({
    String? id,
    String? title,
    String? artist,
    String? album,
    int? durationMs,
    String? thumbnailUrl,
    String? localFilePath,
    bool clearLocalFilePath = false,
    DownloadStatus? downloadStatus,
    bool? isLiked,
    String? spotifyTrackKey,
    double? matchScore,
  }) {
    return TrackModel(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      durationMs: durationMs ?? this.durationMs,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      localFilePath: clearLocalFilePath
          ? null
          : (localFilePath ?? this.localFilePath),
      downloadStatus: downloadStatus ?? this.downloadStatus,
      isLiked: isLiked ?? this.isLiked,
      spotifyTrackKey: spotifyTrackKey ?? this.spotifyTrackKey,
      matchScore: matchScore ?? this.matchScore,
    );
  }
}
