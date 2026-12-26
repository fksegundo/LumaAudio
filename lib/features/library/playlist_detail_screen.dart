import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../data/models/playlist.dart';
import '../../data/models/track.dart';
import '../shared/track_tile.dart';

class PlaylistDetailScreen extends ConsumerStatefulWidget {
  final String playlistId;

  const PlaylistDetailScreen({super.key, required this.playlistId});

  @override
  ConsumerState<PlaylistDetailScreen> createState() =>
      _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends ConsumerState<PlaylistDetailScreen> {
  bool _syncing = false;
  bool _refreshingSuggestions = false;

  Future<void> _refreshSuggestions() async {
    setState(() => _refreshingSuggestions = true);
    try {
      await ref
          .read(aiRecommendationServiceProvider)
          .getPlaylistSuggestions(widget.playlistId, forceRefresh: true);
      ref.invalidate(playlistAiSuggestionsProvider(widget.playlistId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao buscar sugestões IA: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _refreshingSuggestions = false);
    }
  }

  Future<void> _syncSpotify(PlaylistModel playlist) async {
    final sourceId = playlist.externalSourceId;
    if (sourceId == null || !sourceId.startsWith('spotify:playlist:')) return;

    setState(() => _syncing = true);
    try {
      final stream = ref
          .read(spotifyImportServiceProvider)
          .importFromSpotifyUrl(sourceId);
      await for (final progress in stream) {
        if (progress.isDone && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Sincronizado: +${progress.addedCount} novas, ${progress.reusedCount} mantidas.',
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao sincronizar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _showReplaceTrackSheet(TrackModel oldTrack) async {
    final searchClient = ref.read(ytmSearchClientProvider);
    final query = '${oldTrack.title} ${oldTrack.artist}';
    final controller = TextEditingController(text: query);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.75,
            builder: (context, scrollController) => FutureBuilder<List<TrackModel>>(
              future: searchClient.searchSongs(controller.text.trim(), limit: 10),
              builder: (context, snapshot) {
                final candidates = snapshot.data ?? const [];
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: TextField(
                        controller: controller,
                        decoration: InputDecoration(
                          labelText: 'Buscar outra versão da faixa',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.arrow_forward_rounded),
                            onPressed: () => setModalState(() {}),
                          ),
                        ),
                        onSubmitted: (_) => setModalState(() {}),
                      ),
                    ),
                    if (snapshot.connectionState == ConnectionState.waiting)
                      const Expanded(
                        child: Center(
                          child: CircularProgressIndicator(
                            color: LumaColors.accent,
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: ListView.builder(
                          controller: scrollController,
                          itemCount: candidates.length,
                          itemBuilder: (context, i) {
                            final candidate = candidates[i];
                            return ListTile(
                              leading: TrackArtwork(
                                url: candidate.thumbnailUrl,
                                size: 44,
                              ),
                              title: Text(
                                candidate.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                '${candidate.artist} • ${candidate.formattedDuration}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: LumaColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                              onTap: () async {
                                await ref
                                    .read(libraryRepositoryProvider)
                                    .replaceTrackInPlaylist(
                                      playlistId: widget.playlistId,
                                      oldTrackId: oldTrack.id,
                                      newTrack: candidate,
                                    );
                                if (context.mounted) Navigator.pop(context);
                              },
                            );
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final playlist = ref.watch(playlistDetailProvider(widget.playlistId)).value;
    final tracks =
        ref.watch(playlistTracksProvider(widget.playlistId)).value ?? const [];
    final suggestionsAsync =
        ref.watch(playlistAiSuggestionsProvider(widget.playlistId));

    if (playlist == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(
          child: CircularProgressIndicator(color: LumaColors.accent),
        ),
      );
    }

    final downloadedCount = tracks.where((t) => t.isDownloaded).length;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 240,
            pinned: true,
            backgroundColor: LumaColors.background,
            actions: [
              if (playlist.isSpotify &&
                  (playlist.externalSourceId?.startsWith('spotify:playlist:') ??
                      false))
                IconButton(
                  icon: _syncing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_rounded),
                  tooltip: 'Atualizar do Spotify',
                  onPressed: _syncing ? null : () => _syncSpotify(playlist),
                ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded),
                tooltip: 'Excluir playlist',
                onPressed: () async {
                  await ref
                      .read(libraryRepositoryProvider)
                      .deletePlaylist(playlist.id);
                  if (context.mounted) context.pop();
                },
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      LumaColors.accent.withValues(alpha: 0.35),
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
                        url: playlist.coverUrl ??
                            (tracks.isNotEmpty
                                ? tracks.first.thumbnailUrl
                                : null),
                        size: 132,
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
                    playlist.name,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${tracks.length} músicas • $downloadedCount offline'
                    '${playlist.isSpotify ? ' • Origem: Spotify' : ''}',
                    style: const TextStyle(
                      color: LumaColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      ElevatedButton.icon(
                        onPressed: tracks.isEmpty
                            ? null
                            : () => ref
                                .read(audioHandlerProvider)
                                .playTracks(tracks, startIndex: 0),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('Tocar'),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: tracks.isEmpty
                            ? null
                            : () {
                                final shuffled = List<TrackModel>.from(tracks)
                                  ..shuffle(Random());
                                ref
                                    .read(audioHandlerProvider)
                                    .playTracks(shuffled, startIndex: 0);
                              },
                        icon: const Icon(Icons.shuffle_rounded, size: 18),
                        label: const Text('Aleatório'),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: Icon(
                          playlist.keepOffline
                              ? Icons.offline_pin_rounded
                              : Icons.download_for_offline_outlined,
                          color: playlist.keepOffline
                              ? LumaColors.accent
                              : LumaColors.textPrimary,
                          size: 28,
                        ),
                        tooltip: 'Baixar playlist inteira',
                        onPressed: () async {
                          if (playlist.keepOffline) {
                            await ref
                                .read(libraryRepositoryProvider)
                                .setPlaylistKeepOffline(playlist.id, false);
                          } else {
                            await ref
                                .read(downloadManagerProvider)
                                .downloadPlaylist(playlist.id);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Playlist adicionada à fila de downloads offline.',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (tracks.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  'Esta playlist está vazia.',
                  style: TextStyle(color: LumaColors.textSecondary),
                ),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final track = tracks[index];
                  return TrackTile(
                    track: track,
                    showMatchBadge: playlist.isSpotify,
                    onLowConfidenceTap: () => _showReplaceTrackSheet(track),
                    onTap: () => ref
                        .read(audioHandlerProvider)
                        .playTracks(tracks, startIndex: index),
                    extraActions: [
                      PopupMenuButton<String>(
                        icon: const Icon(
                          Icons.more_vert_rounded,
                          color: LumaColors.textSecondary,
                        ),
                        onSelected: (value) {
                          if (value == 'replace') {
                            _showReplaceTrackSheet(track);
                          } else if (value == 'remove') {
                            ref
                                .read(libraryRepositoryProvider)
                                .removeTrackFromPlaylist(playlist.id, track.id);
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'replace',
                            child: Text('Trocar versão da faixa'),
                          ),
                          PopupMenuItem(
                            value: 'remove',
                            child: Text('Remover da playlist'),
                          ),
                        ],
                      ),
                    ],
                  );
                },
                childCount: tracks.length,
              ),
            ),
          // Spotify-style end-of-playlist AI recommendations
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 28, 8, 6),
              child: Row(
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    color: LumaColors.accent,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recomendado para esta playlist',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Sugestões inteligentes com base nas suas músicas',
                          style: TextStyle(
                            color: LumaColors.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed:
                        _refreshingSuggestions ? null : _refreshSuggestions,
                    icon: _refreshingSuggestions
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: LumaColors.accent,
                            ),
                          )
                        : const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Atualizar'),
                  ),
                ],
              ),
            ),
          ),
          suggestionsAsync.when(
            loading: () => const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: LumaColors.accent,
                  ),
                ),
              ),
            ),
            error: (_, _) => SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  'Sugestões IA indisponíveis no momento. Toque em Atualizar.',
                  style: const TextStyle(
                    color: LumaColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
            data: (suggestions) {
              final existingIds = tracks.map((t) => t.id).toSet();
              final filtered =
                  suggestions.where((s) => !existingIds.contains(s.id)).toList();
              if (filtered.isEmpty) {
                return const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Text(
                      'Toque em Atualizar para buscar novas sugestões.',
                      style: TextStyle(
                        color: LumaColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                );
              }
              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final suggested = filtered[index];
                    return TrackTile(
                      track: suggested,
                      onTap: () => ref
                          .read(audioHandlerProvider)
                          .playTracks(filtered, startIndex: index),
                      extraActions: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          padding: const EdgeInsets.all(4),
                          icon: const Icon(
                            Icons.add_circle_outline_rounded,
                            color: LumaColors.accent,
                            size: 24,
                          ),
                          tooltip: 'Adicionar à playlist',
                          onPressed: () async {
                            await ref
                                .read(libraryRepositoryProvider)
                                .addTrackToPlaylist(playlist.id, suggested);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '"${suggested.title}" adicionada à playlist!',
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    );
                  },
                  childCount: filtered.length,
                ),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}
