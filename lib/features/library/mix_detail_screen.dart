import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../data/models/ai_recommendations.dart';
import '../../l10n/generated/app_localizations.dart';
import '../shared/playlist_cover_widget.dart';
import '../shared/track_tile.dart';

/// Track list view for a generated mix, with play / save-as-playlist.
class MixDetailScreen extends ConsumerWidget {
  final AiMixModel mix;

  const MixDetailScreen({super.key, required this.mix});

  Future<void> _save(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(libraryRepositoryProvider);
    final l10n = AppLocalizations.of(context);
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final playlist = await repo.createLocalPlaylist(
      name: mix.title,
      description: mix.subtitle,
      coverUrl: mix.tracks.isNotEmpty ? mix.tracks.first.thumbnailUrl : null,
    );
    for (var i = 0; i < mix.tracks.length; i++) {
      await repo.addTrackToPlaylist(playlist.id, mix.tracks[i], position: i);
    }
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.homePlaylistSaved(mix.title))),
    );
    if (context.mounted) Navigator.of(context).pop();
    router.go('/library/playlist/${playlist.id}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tracks = mix.tracks;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              children: [
                PlaylistCoverWidget(
                  coverUrl: tracks.isNotEmpty ? tracks.first.thumbnailUrl : null,
                  playlistName: mix.title,
                  mosaicTrackUrls: tracks
                      .map((t) => t.thumbnailUrl)
                      .whereType<String>()
                      .toList(),
                  size: 120,
                  radius: 12,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mix.title,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (mix.subtitle.isNotEmpty)
                        Text(
                          mix.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: LumaColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.homeTrackCount(tracks.length),
                        style: const TextStyle(
                          color: LumaColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                ElevatedButton.icon(
                  onPressed: tracks.isEmpty
                      ? null
                      : () => ref
                          .read(audioHandlerProvider)
                          .playTracks(tracks, startIndex: 0),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(l10n.play),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: tracks.isEmpty ? null : () => _save(context, ref),
                  icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                  label: Text(l10n.tooltipSaveAsPlaylist),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < tracks.length; i++)
            TrackTile(
              track: tracks[i],
              onTap: () => ref
                  .read(audioHandlerProvider)
                  .playTracks(tracks, startIndex: i),
            ),
        ],
      ),
    );
  }
}
