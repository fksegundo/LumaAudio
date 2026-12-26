import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../data/models/album_artist.dart';
import '../../data/models/track.dart';
import '../shared/artist_navigation.dart';
import '../shared/track_tile.dart';

enum _SearchTab { songs, albums, artists }

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  _SearchTab _tab = _SearchTab.songs;
  List<TrackModel> _songs = const [];
  List<AlbumModel> _albums = const [];
  List<ArtistModel> _artists = const [];
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String query) {
    _debounce?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _songs = const [];
        _albums = const [];
        _artists = const [];
        _loading = false;
        _error = null;
      });
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 400), () {
      _runSearch(query.trim());
    });
  }

  Future<void> _runSearch(String query) async {
    if (query.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final browse = ref.read(ytmBrowseClientProvider);
      if (_tab == _SearchTab.songs) {
        final results = await ref
            .read(ytmSearchClientProvider)
            .searchSongs(query, limit: 20);
        if (mounted && _controller.text.trim() == query) {
          setState(() {
            _songs = results;
            _loading = false;
          });
        }
      } else if (_tab == _SearchTab.albums) {
        final results = await browse.searchAlbums(query, limit: 20);
        if (mounted && _controller.text.trim() == query) {
          setState(() {
            _albums = results;
            _loading = false;
          });
        }
      } else {
        final results = await browse.searchArtists(query, limit: 20);
        if (mounted && _controller.text.trim() == query) {
          setState(() {
            _artists = results;
            _loading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Erro ao buscar: $e';
          _loading = false;
        });
      }
    }
  }

  void _switchTab(_SearchTab tab) {
    if (_tab == tab) return;
    setState(() => _tab = tab);
    final q = _controller.text.trim();
    if (q.isNotEmpty) {
      _runSearch(q);
    }
  }

  void _showTrackOptions(TrackModel track) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: TrackArtwork(url: track.thumbnailUrl, size: 42),
              title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.queue_music_rounded),
              title: const Text('Adicionar à fila'),
              onTap: () {
                ref.read(audioHandlerProvider).enqueueTrack(track);
                Navigator.pop(context);
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(content: Text('"${track.title}" adicionada à fila')),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.favorite_border_rounded),
              title: const Text('Curtir / Descurtir'),
              onTap: () {
                ref.read(libraryRepositoryProvider).toggleLike(track);
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.playlist_add_rounded),
              title: const Text('Adicionar a uma playlist'),
              onTap: () {
                Navigator.pop(context);
                _showAddToPlaylistDialog(track);
              },
            ),
            ListTile(
              leading: const Icon(Icons.person_rounded),
              title: const Text('Ir para o artista'),
              onTap: () {
                Navigator.pop(context);
                openArtistPage(this.context, artistName: track.artist);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showAddToPlaylistDialog(TrackModel track) {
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
                'Adicionar à Playlist',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            if (playlists.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'Crie uma playlist na Biblioteca primeiro.',
                  style: TextStyle(color: LumaColors.textSecondary),
                ),
              )
            else
              ...playlists.map(
                (p) => ListTile(
                  leading: const Icon(Icons.queue_music_rounded),
                  title: Text(p.name),
                  subtitle: Text('${p.trackCount} músicas'),
                  onTap: () async {
                    await ref
                        .read(libraryRepositoryProvider)
                        .addTrackToPlaylist(p.id, track);
                    if (context.mounted) Navigator.pop(context);
                    if (mounted) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(content: Text('Adicionada em "${p.name}"')),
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

  Widget _buildResults() {
    if (_loading) {
      return const Expanded(
        child: Center(
          child: CircularProgressIndicator(color: LumaColors.accent),
        ),
      );
    }
    if (_error != null) {
      return Expanded(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: LumaColors.textSecondary),
            ),
          ),
        ),
      );
    }

    if (_tab == _SearchTab.songs) {
      if (_songs.isEmpty) return _emptyState();
      return Expanded(
        child: ListView.builder(
          itemCount: _songs.length,
          itemBuilder: (context, index) {
            final track = _songs[index];
            return TrackTile(
              track: track,
              onTap: () => ref
                  .read(audioHandlerProvider)
                  .playTracks(_songs, startIndex: index),
              extraActions: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: const EdgeInsets.all(4),
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    color: LumaColors.textSecondary,
                  ),
                  onPressed: () => _showTrackOptions(track),
                ),
              ],
            );
          },
        ),
      );
    }

    if (_tab == _SearchTab.albums) {
      if (_albums.isEmpty) return _emptyState();
      final favAlbumIds = (ref.watch(favoriteAlbumsProvider).value ?? const [])
          .map((a) => a.id)
          .toSet();
      return Expanded(
        child: ListView.builder(
          itemCount: _albums.length,
          itemBuilder: (context, index) {
            final album = _albums[index];
            final isFav = favAlbumIds.contains(album.id);
            return ListTile(
              leading: TrackArtwork(url: album.thumbnailUrl, size: 52),
              title: Text(
                album.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                album.year != null
                    ? '${album.artist} • ${album.year}'
                    : album.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: LumaColors.textSecondary,
                  fontSize: 12.5,
                ),
              ),
              trailing: IconButton(
                icon: Icon(
                  isFav
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: isFav ? LumaColors.accent : LumaColors.textSecondary,
                ),
                onPressed: () => ref
                    .read(libraryRepositoryProvider)
                    .toggleFavoriteAlbum(album),
              ),
              onTap: () => context.push('/library/album/${album.id}'),
            );
          },
        ),
      );
    }

    if (_artists.isEmpty) return _emptyState();
    final favArtistIds = (ref.watch(favoriteArtistsProvider).value ?? const [])
        .map((a) => a.id)
        .toSet();
    return Expanded(
      child: ListView.builder(
        itemCount: _artists.length,
        itemBuilder: (context, index) {
          final artist = _artists[index];
          final isFav = favArtistIds.contains(artist.id);
          return ListTile(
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
            subtitle: artist.subtitle != null
                ? Text(
                    artist.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: LumaColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  )
                : null,
            trailing: IconButton(
              icon: Icon(
                isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: isFav ? LumaColors.accent : LumaColors.textSecondary,
              ),
              onPressed: () => ref
                  .read(libraryRepositoryProvider)
                  .toggleFavoriteArtist(artist),
            ),
            onTap: () => context.push('/library/artist/${artist.id}'),
          );
        },
      ),
    );
  }

  Widget _emptyState() {
    return const Expanded(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_rounded,
              size: 52,
              color: LumaColors.textMuted,
            ),
            SizedBox(height: 10),
            Text(
              'Busque músicas, álbuns ou artistas',
              style: TextStyle(color: LumaColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Buscar')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _controller,
              onChanged: _onQueryChanged,
              onSubmitted: (v) => _runSearch(v.trim()),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Músicas, álbuns, artistas...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _controller.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _controller.clear();
                          _onQueryChanged('');
                        },
                      )
                    : null,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Músicas'),
                  selected: _tab == _SearchTab.songs,
                  onSelected: (_) => _switchTab(_SearchTab.songs),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Álbuns'),
                  selected: _tab == _SearchTab.albums,
                  onSelected: (_) => _switchTab(_SearchTab.albums),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Artistas'),
                  selected: _tab == _SearchTab.artists,
                  onSelected: (_) => _switchTab(_SearchTab.artists),
                ),
              ],
            ),
          ),
          _buildResults(),
        ],
      ),
    );
  }
}
