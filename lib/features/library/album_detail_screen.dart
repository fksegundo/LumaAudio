import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../data/models/album_artist.dart';
import '../shared/artist_navigation.dart';
import '../shared/track_tile.dart';

class AlbumDetailScreen extends ConsumerWidget {
  final String albumId;

  const AlbumDetailScreen({super.key, required this.albumId});

  Future<void> _showAddAlbumToPlaylist(
    BuildContext context,
    WidgetRef ref,
    AlbumDetailData data,
  ) async {
    final playlists = ref.read(playlistsProvider).value ?? const [];
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                'Adicionar álbum à Biblioteca',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: LumaColors.accent,
                child: Icon(Icons.playlist_add_rounded, color: Colors.black),
              ),
              title: const Text('Salvar como nova playlist'),
              subtitle: Text('${data.tracks.length} faixas'),
              onTap: () async {
                final repo = ref.read(libraryRepositoryProvider);
                final created = await repo.saveAlbumAsPlaylist(data);
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Álbum salvo como playlist "${created.name}"!',
                      ),
                    ),
                  );
                }
              },
            ),
            if (playlists.isNotEmpty) const Divider(height: 1),
            ...playlists.map(
              (p) => ListTile(
                leading: const Icon(Icons.queue_music_rounded),
                title: Text(p.name),
                subtitle: Text('${p.trackCount} músicas'),
                onTap: () async {
                  await ref
                      .read(libraryRepositoryProvider)
                      .addAlbumToPlaylist(p.id, data.tracks);
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Álbum adicionado em "${p.name}"!'),
                      ),
                    );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(albumDetailProvider(albumId));
    final isFav = ref.watch(isAlbumFavoriteProvider(albumId)).value ?? false;

    return Scaffold(
      body: detailAsync.when(
        loading: () => Scaffold(
          appBar: AppBar(),
          body: const Center(
            child: CircularProgressIndicator(color: LumaColors.accent),
          ),
        ),
        error: (e, _) => Scaffold(
          appBar: AppBar(),
          body: Center(
            child: Text(
              'Erro ao carregar álbum: $e',
              style: const TextStyle(color: LumaColors.textSecondary),
            ),
          ),
        ),
        data: (data) {
          if (data == null) {
            return Scaffold(
              appBar: AppBar(),
              body: const Center(
                child: Text('Álbum não encontrado.'),
              ),
            );
          }

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 240,
                pinned: true,
                backgroundColor: LumaColors.background,
                actions: [
                  IconButton(
                    icon: Icon(
                      isFav
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: isFav ? LumaColors.accent : LumaColors.textPrimary,
                    ),
                    tooltip: isFav ? 'Remover dos favoritos' : 'Favoritar álbum',
                    onPressed: () => ref
                        .read(libraryRepositoryProvider)
                        .toggleFavoriteAlbum(data.album),
                  ),
                  IconButton(
                    icon: const Icon(Icons.playlist_add_rounded),
                    tooltip: 'Adicionar à playlist',
                    onPressed: () =>
                        _showAddAlbumToPlaylist(context, ref, data),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          LumaColors.indigo.withValues(alpha: 0.45),
                          LumaColors.background,
                        ],
                      ),
                    ),
                    child: SafeArea(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(height: 24),
                          TrackArtwork(
                            url: data.album.thumbnailUrl,
                            size: 136,
                            radius: 10,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data.album.title,
                        style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => openArtistPage(
                          context,
                          artistName: data.album.artist,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  '${data.album.artist}${data.album.year != null ? ' • ${data.album.year}' : ''} • ${data.tracks.length} faixas',
                                  style: const TextStyle(
                                    color: LumaColors.textSecondary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color: LumaColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          ElevatedButton.icon(
                            onPressed: data.tracks.isEmpty
                                ? null
                                : () => ref
                                    .read(audioHandlerProvider)
                                    .playTracks(data.tracks, startIndex: 0),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Tocar'),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            onPressed: () =>
                                _showAddAlbumToPlaylist(context, ref, data),
                            icon: const Icon(Icons.playlist_add_rounded, size: 18),
                            label: const Text('Salvar na Biblioteca'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final track = data.tracks[index];
                    return TrackTile(
                      track: track,
                      onTap: () => ref
                          .read(audioHandlerProvider)
                          .playTracks(data.tracks, startIndex: index),
                    );
                  },
                  childCount: data.tracks.length,
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          );
        },
      ),
    );
  }
}
