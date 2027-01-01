import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../core/utils/artwork_url.dart';
import '../../data/models/track.dart';
import '../../l10n/generated/app_localizations.dart';
import 'add_to_playlist_sheet.dart';

class TrackArtwork extends StatelessWidget {
  final String? url;
  final double size;
  final double radius;

  const TrackArtwork({
    super.key,
    required this.url,
    this.size = 48,
    this.radius = 6,
  });

  Widget _placeholder() {
    return Container(
      color: LumaColors.surfaceElevated,
      child: const Icon(
        Icons.music_note_rounded,
        color: LumaColors.textMuted,
        size: 20,
      ),
    );
  }

  Widget _buildImage(String imageUrl) {
    final fallback = artworkFallbackUrl(imageUrl);
    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.high,
      placeholder: (context, _) => _placeholder(),
      errorWidget: (context, _, _) {
        if (fallback != null && fallback != imageUrl) {
          return _buildImage(fallback);
        }
        return _placeholder();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final targetSize = (size.isInfinite || size >= 180) ? 1080 : 320;
    final resolvedUrl = upgradeArtworkUrl(url, targetSize: targetSize);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: (resolvedUrl != null && resolvedUrl.isNotEmpty)
            ? _buildImage(resolvedUrl)
            : _placeholder(),
      ),
    );
  }
}

class TrackTile extends ConsumerWidget {
  final TrackModel track;
  final VoidCallback onTap;
  final List<Widget>? extraActions;
  final bool showMatchBadge;
  final VoidCallback? onLowConfidenceTap;
  final bool showAddToPlaylist;

  const TrackTile({
    super.key,
    required this.track,
    required this.onTap,
    this.extraActions,
    this.showMatchBadge = false,
    this.onLowConfidenceTap,
    this.showAddToPlaylist = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentTrack = ref.watch(currentTrackProvider);
    final isCurrent = currentTrack?.id == track.id;
    final tasksMap = ref.watch(downloadTasksProvider).value ?? const {};
    final task = tasksMap[track.id];
    final progressMap = ref.watch(downloadProgressProvider).value ?? const {};
    final progress = task?.progress ?? progressMap[track.id];
    final persisted = ref.watch(trackByIdProvider(track.id)).value ?? track;
    final isFailed =
        !persisted.isDownloaded &&
        (task?.status == DownloadStatus.failed ||
            (task == null &&
                persisted.downloadStatus == DownloadStatus.failed));
    final isActivelyDownloading =
        !persisted.isDownloaded &&
        !isFailed &&
        (task?.status == DownloadStatus.downloading ||
            task?.status == DownloadStatus.queued ||
            (task == null && progress != null && progress < 1.0));
    final isLowConfidence =
        showMatchBadge && (track.matchScore != null && track.matchScore! < 0.70);

    return ListTile(
      contentPadding: const EdgeInsets.only(left: 16, right: 8),
      horizontalTitleGap: 12,
      onTap: onTap,
      onLongPress: () {
        final l10n = AppLocalizations.of(context);
        ref.read(audioHandlerProvider).enqueueNext(track);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.queuePlayNextAdded(track.title))),
        );
      },
      leading: TrackArtwork(url: track.thumbnailUrl, size: 48, radius: 6),
      title: Text(
        track.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: isCurrent ? LumaColors.accent : LumaColors.textPrimary,
          fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
          fontSize: 15,
        ),
      ),
      subtitle: Row(
        children: [
          if (persisted.isDownloaded) ...[
            const Icon(
              Icons.download_done_rounded,
              size: 14,
              color: LumaColors.accent,
            ),
            const SizedBox(width: 4),
          ],
          if (isLowConfidence) ...[
            GestureDetector(
              onTap: onLowConfidenceTap,
              child: const Padding(
                padding: EdgeInsets.only(right: 4),
                child: Icon(
                  Icons.warning_amber_rounded,
                  size: 14,
                  color: LumaColors.warning,
                ),
              ),
            ),
          ],
          Expanded(
            child: Text(
              track.formattedDuration.isNotEmpty
                  ? '${track.artist} • ${track.formattedDuration}'
                  : track.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: LumaColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isActivelyDownloading)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (task != null && task.totalBytes > 0)
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: Text(
                        '${task.percent}%',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: LumaColors.accent,
                        ),
                      ),
                    ),
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      value: (progress != null && progress > 0) ? progress : null,
                      strokeWidth: 2.2,
                      color: LumaColors.accent,
                    ),
                  ),
                ],
              ),
            )
          else if (TrackModel.isLocalId(track.id))
            IconButton(
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              padding: const EdgeInsets.all(4),
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: LumaColors.textSecondary,
                size: 22,
              ),
              tooltip: AppLocalizations.of(context).downloadRemove,
              onPressed: () async {
                final l10n = AppLocalizations.of(context);
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    backgroundColor: LumaColors.surface,
                    title: Text(l10n.downloadRemove),
                    content: Text(track.title),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: Text(l10n.commonCancel),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: Text(
                          l10n.downloadRemove,
                          style: const TextStyle(color: LumaColors.error),
                        ),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) {
                  await ref
                      .read(localAudioImportServiceProvider)
                      .removeLocalTrack(track.id);
                }
              },
            )
          else
            IconButton(
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              padding: const EdgeInsets.all(4),
              icon: Icon(
                persisted.isDownloaded
                    ? Icons.offline_pin_rounded
                    : (isFailed
                        ? Icons.error_outline_rounded
                        : (persisted.downloadStatus == DownloadStatus.queued
                            ? Icons.schedule_rounded
                            : Icons.download_for_offline_outlined)),
                color: persisted.isDownloaded
                    ? LumaColors.accent
                    : (isFailed ? LumaColors.error : LumaColors.textSecondary),
                size: 22,
              ),
              tooltip: persisted.isDownloaded
                  ? AppLocalizations.of(context).downloadRemove
                  : (isFailed
                      ? AppLocalizations.of(context).retry
                      : AppLocalizations.of(context).downloadSave),
              onPressed: () {
                final dm = ref.read(downloadManagerProvider);
                if (persisted.isDownloaded) {
                  dm.removeDownload(track.id);
                } else {
                  dm.downloadTrack(track);
                }
              },
            ),
          if (showAddToPlaylist)
            IconButton(
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              padding: const EdgeInsets.all(4),
              icon: const Icon(
                Icons.playlist_add_rounded,
                color: LumaColors.textSecondary,
                size: 22,
              ),
              tooltip: AppLocalizations.of(context).tooltipAddToPlaylist,
              onPressed: () => showAddToPlaylistSheet(context, ref, track),
            ),
          ...?extraActions,
        ],
      ),
    );
  }
}
