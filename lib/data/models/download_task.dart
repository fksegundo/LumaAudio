import 'track.dart';

class DownloadTask {
  final String trackId;
  final String title;
  final double progress;
  final int receivedBytes;
  final int totalBytes;
  final DownloadStatus status;
  final String? errorMessage;

  const DownloadTask({
    required this.trackId,
    this.title = '',
    this.progress = 0.0,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.status = DownloadStatus.queued,
    this.errorMessage,
  });

  int get percent => (progress.clamp(0.0, 1.0) * 100).round();

  String get formattedSize {
    if (totalBytes <= 0) return '';
    final recMb = (receivedBytes / (1024 * 1024)).toStringAsFixed(1);
    final totMb = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
    return '$recMb / $totMb MB';
  }
}
