import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../core/widgets/luma_brand.dart';
import '../../data/models/track.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../services/import/local_audio_import_service.dart';
import '../shared/playlist_cover_widget.dart';
import '../shared/track_tile.dart';
import 'playlist_action_sheet.dart';

enum _LibraryFilter { all, playlists, albums, artists, liked, offline }

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  _LibraryFilter _filter = _LibraryFilter.all;

  void _showAboutSheet() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: LumaColors.surface,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  LumaAudioWordmark(iconSize: 28, fontSize: 20),
                  SizedBox(width: 10),
                  Text(
                    'v1.0.0',
                    style: TextStyle(
                      color: LumaColors.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                l10n.aboutDisclaimerTitle,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: LumaColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.aboutDisclaimerBody,
                style: const TextStyle(
                  color: LumaColors.textSecondary,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
              if (Localizations.localeOf(context).languageCode != 'en') ...[
                const SizedBox(height: 8),
                const Text(
                  'LumaAudio is not affiliated with or endorsed by YouTube, Google, or Spotify.',
                  style: TextStyle(
                    color: LumaColors.textMuted,
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),
              Text(
                l10n.aboutLicenseTitle,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: LumaColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.aboutLicenseBody,
                style: const TextStyle(
                  color: LumaColors.textSecondary,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _importLocalAudio() async {
    final l10n = AppLocalizations.of(context);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: LocalAudioImportService.supportedExtensions.toList(),
      );
      if (files.isEmpty) return;
      final paths = files.map((f) => f.path).whereType<String>().toList();
      if (paths.isEmpty) return;

      final result = await ref
          .read(localAudioImportServiceProvider)
          .importFilePaths(paths);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.localAudioImported(result.importedCount)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.localAudioImportError(e.toString()))),
        );
      }
    }
  }

  Widget _buildActiveDownloadsBanner(AppLocalizations l10n) {
    final tasks = ref.watch(downloadTasksProvider).value ?? const {};
    final active = tasks.values
        .where((t) =>
            t.status == DownloadStatus.downloading ||
            t.status == DownloadStatus.queued ||
            t.status == DownloadStatus.failed)
        .toList();
    if (active.isEmpty) return const SizedBox.shrink();

    final downloading =
        active.where((t) => t.status == DownloadStatus.downloading).toList();
    final queuedCount =
        active.where((t) => t.status == DownloadStatus.queued).length;
    final failedCount =
        active.where((t) => t.status == DownloadStatus.failed).length;
    final waitingWifi = ref.read(downloadManagerProvider).isWaitingForWifi;
    final avgProgress = downloading.isNotEmpty
        ? downloading.fold<double>(0, (acc, t) => acc + t.progress) /
            downloading.length
        : 0.0;
    final avgPercent = (avgProgress * 100).round();

    String statusLabel;
    if (waitingWifi) {
      statusLabel = l10n.libraryWaitingWifi(queuedCount);
    } else if (downloading.isNotEmpty) {
      final current = downloading.first;
      statusLabel =
          '${l10n.libraryDownloadingTrack(current.title, current.percent)}'
          '${current.formattedSize.isNotEmpty ? ' (${current.formattedSize})' : ''}';
    } else if (queuedCount > 0) {
      statusLabel = l10n.libraryQueuedDownloads(queuedCount);
    } else {
      statusLabel = l10n.libraryFailedDownloads(failedCount);
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: LumaColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: failedCount > 0 && downloading.isEmpty
              ? LumaColors.error.withValues(alpha: 0.4)
              : LumaColors.accent.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                waitingWifi
                    ? Icons.wifi_off_rounded
                    : (downloading.isNotEmpty
                        ? Icons.downloading_rounded
                        : Icons.error_outline_rounded),
                size: 18,
                color: failedCount > 0 && downloading.isEmpty
                    ? LumaColors.error
                    : LumaColors.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  statusLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (downloading.isNotEmpty)
                Text(
                  '$avgPercent%',
                  style: const TextStyle(
                    color: LumaColors.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          if (downloading.isNotEmpty || queuedCount > 0) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: downloading.isNotEmpty && avgProgress > 0
                    ? avgProgress
                    : null,
                minHeight: 4,
                backgroundColor: Colors.white12,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(LumaColors.accent),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final playlists = ref.watch(playlistsProvider).value ?? const [];
    final mosaicMap = ref.watch(playlistMosaicCoversProvider).value ?? const {};
    final favAlbums = ref.watch(favoriteAlbumsProvider).value ?? const [];
    final favArtists = ref.watch(favoriteArtistsProvider).value ?? const [];
    final liked = ref.watch(likedTracksProvider).value ?? const [];
    final offline = ref.watch(downloadedTracksProvider).value ?? const [];
    final wifiOnly = ref.watch(wifiOnlyDownloadsProvider).value ?? true;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.libraryTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.folder_open_rounded),
            tooltip: l10n.localAudioImportTooltip,
            onPressed: _importLocalAudio,
          ),
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: l10n.tooltipNewPlaylist,
            onPressed: () => showPlaylistActionSheet(context),
          ),
          IconButton(
            icon: const Icon(Icons.info_outline_rounded),
            tooltip: l10n.tooltipAbout,
            onPressed: _showAboutSheet,
          ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                _buildFilterChip(l10n.libraryFilterAll, _LibraryFilter.all),
                const SizedBox(width: 8),
                _buildFilterChip(
                  l10n.libraryFilterPlaylists,
                  _LibraryFilter.playlists,
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  l10n.libraryFilterAlbums,
                  _LibraryFilter.albums,
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  l10n.libraryFilterArtists,
                  _LibraryFilter.artists,
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  l10n.libraryFilterLiked,
                  _LibraryFilter.liked,
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  l10n.libraryFilterOffline,
                  _LibraryFilter.offline,
                ),
              ],
            ),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            title: Text(
              l10n.libraryWifiOnly,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
            ),
            secondary: const Icon(
              Icons.wifi_rounded,
              color: LumaColors.accent,
              size: 20,
            ),
            value: wifiOnly,
            activeTrackColor: LumaColors.accent,
            activeThumbColor: Colors.white,
            onChanged: (value) async {
              await ref
                  .read(libraryRepositoryProvider)
                  .setWifiOnlyDownloads(value);
              if (!value) {
                await ref.read(downloadManagerProvider).resumeQueueIfAllowed();
              }
            },
          ),
          _buildActiveDownloadsBanner(l10n),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              children: [
                if (_filter == _LibraryFilter.all ||
                    _filter == _LibraryFilter.playlists) ...[
                  if (_filter == _LibraryFilter.all && playlists.isEmpty)
                    ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: LumaColors.surfaceElevated,
                        child: Icon(Icons.sync_rounded, color: LumaColors.accent),
                      ),
                      title: Text(l10n.libraryImportSpotifyTitle),
                      subtitle: Text(l10n.libraryImportSpotifySubtitle),
                      onTap: () =>
                          showPlaylistActionSheet(context, initialTab: 1),
                    ),
                  ...playlists.map(
                    (playlist) => ListTile(
                      leading: PlaylistCoverWidget(
                        coverUrl: playlist.coverUrl,
                        playlistName: playlist.name,
                        mosaicTrackUrls: mosaicMap[playlist.id] ?? const [],
                        size: 52,
                        radius: 8,
                      ),
                      title: Text(
                        playlist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Row(
                        children: [
                          if (playlist.keepOffline) ...[
                            const Icon(
                              Icons.offline_pin_rounded,
                              size: 14,
                              color: LumaColors.accent,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Expanded(
                            child: Text(
                              '${playlist.isSpotify ? 'Spotify • ' : ''}${l10n.libraryTracksCount(playlist.trackCount)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: LumaColors.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () =>
                          context.go('/library/playlist/${playlist.id}'),
                    ),
                  ),
                ],
                if (_filter == _LibraryFilter.all ||
                    _filter == _LibraryFilter.albums) ...[
                  if (_filter == _LibraryFilter.albums && favAlbums.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                        child: Text(
                          l10n.libraryNoFavAlbums,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: LumaColors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  else ...[
                    if (_filter == _LibraryFilter.all && favAlbums.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                        child: Text(
                          l10n.libraryFavAlbumsHeader,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: LumaColors.textSecondary,
                          ),
                        ),
                      ),
                    ...favAlbums.map(
                      (album) => ListTile(
                        leading: TrackArtwork(url: album.thumbnailUrl, size: 52),
                        title: Text(
                          album.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          album.year != null
                              ? '${l10n.libraryAlbumLabel} • ${album.artist} • ${album.year}'
                              : '${l10n.libraryAlbumLabel} • ${album.artist}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: LumaColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push('/library/album/${album.id}'),
                      ),
                    ),
                  ],
                ],
                if (_filter == _LibraryFilter.all ||
                    _filter == _LibraryFilter.artists) ...[
                  if (_filter == _LibraryFilter.artists && favArtists.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                        child: Text(
                          l10n.libraryNoFavArtists,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: LumaColors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  else ...[
                    if (_filter == _LibraryFilter.all && favArtists.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                        child: Text(
                          l10n.libraryFavArtistsHeader,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: LumaColors.textSecondary,
                          ),
                        ),
                      ),
                    ...favArtists.map(
                      (artist) => ListTile(
                        leading: TrackArtwork(
                          url: artist.thumbnailUrl,
                          size: 52,
                          radius: 26,
                        ),
                        title: Text(
                          artist.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          l10n.libraryArtistLabel,
                          style: const TextStyle(
                            color: LumaColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () =>
                            context.push('/library/artist/${artist.id}'),
                      ),
                    ),
                  ],
                ],
                if (_filter == _LibraryFilter.liked) ...[
                  if (liked.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                        child: Text(
                          l10n.libraryNoLikedTracks,
                          style: const TextStyle(
                            color: LumaColors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  else
                    ...List.generate(
                      liked.length,
                      (i) => TrackTile(
                        track: liked[i],
                        onTap: () => ref
                            .read(audioHandlerProvider)
                            .playTracks(liked, startIndex: i),
                      ),
                    ),
                ],
                if (_filter == _LibraryFilter.offline) ...[
                  if (offline.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                        child: Text(
                          l10n.libraryNoOfflineTracks,
                          style: const TextStyle(
                            color: LumaColors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  else
                    ...List.generate(
                      offline.length,
                      (i) => TrackTile(
                        track: offline[i],
                        onTap: () => ref
                            .read(audioHandlerProvider)
                            .playTracks(offline, startIndex: i),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, _LibraryFilter filter) {
    final selected = _filter == filter;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _filter = filter),
    );
  }
}
