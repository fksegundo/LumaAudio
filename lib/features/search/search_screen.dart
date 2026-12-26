import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../data/models/album_artist.dart';
import '../../data/models/track.dart';
import '../../l10n/generated/app_localizations.dart';
import '../shared/add_to_playlist_sheet.dart';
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
  int _searchRequest = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = ref.read(searchQueryProvider);
    if (initial.isNotEmpty) {
      _controller.text = initial;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runSearch(initial.trim());
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String query) {
    _debounce?.cancel();
    _searchRequest++;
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
    final request = ++_searchRequest;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final browse = ref.read(ytmBrowseClientProvider);
      if (_tab == _SearchTab.songs) {
        final results = await browse.searchRecordings(
          query,
          limit: 20,
          includeVideos: ref.read(searchIncludeVideosProvider).value ?? false,
        );
        if (mounted &&
            request == _searchRequest &&
            _controller.text.trim() == query) {
          setState(() {
            _songs = results;
            _loading = false;
          });
        }
      } else if (_tab == _SearchTab.albums) {
        final results = await browse.searchAlbums(query, limit: 20);
        if (mounted &&
            request == _searchRequest &&
            _controller.text.trim() == query) {
          setState(() {
            _albums = results;
            _loading = false;
          });
        }
      } else {
        final results = await browse.searchArtists(query, limit: 20);
        if (mounted &&
            request == _searchRequest &&
            _controller.text.trim() == query) {
          setState(() {
            _artists = results;
            _loading = false;
          });
        }
      }
    } catch (e) {
      if (mounted && request == _searchRequest) {
        final l10n = AppLocalizations.of(context);
        setState(() {
          _error = l10n.searchError(e.toString());
          _loading = false;
        });
      }
    }
  }

  void _switchTab(_SearchTab tab) {
    if (_tab == tab) return;
    _debounce?.cancel();
    _searchRequest++;
    setState(() => _tab = tab);
    final q = _controller.text.trim();
    if (q.isNotEmpty) {
      _runSearch(q);
    }
  }

  void _showTrackOptions(TrackModel track) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: TrackArtwork(url: track.thumbnailUrl, size: 42),
              title: Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                track.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.queue_music_rounded),
              title: Text(l10n.searchAddToQueue),
              onTap: () {
                ref.read(audioHandlerProvider).enqueueTrack(track);
                Navigator.pop(context);
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(content: Text(l10n.searchAddedToQueue(track.title))),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.favorite_border_rounded),
              title: Text(l10n.searchToggleLike),
              onTap: () {
                ref.read(libraryRepositoryProvider).toggleLike(track);
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.playlist_add_rounded),
              title: Text(l10n.searchAddToPlaylist),
              onTap: () {
                Navigator.pop(context);
                showAddToPlaylistSheet(this.context, ref, track);
              },
            ),
            ListTile(
              leading: const Icon(Icons.person_rounded),
              title: Text(l10n.searchGoToArtist),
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

  Widget _buildResults(AppLocalizations l10n) {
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
      if (_songs.isEmpty) return _emptyState(l10n);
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
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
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
      if (_albums.isEmpty) return _emptyState(l10n);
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

    if (_artists.isEmpty) return _emptyState(l10n);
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

  Widget _emptyState(AppLocalizations l10n) {
    return Expanded(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.search_rounded,
              size: 52,
              color: LumaColors.textMuted,
            ),
            const SizedBox(height: 10),
            Text(
              l10n.searchEmpty,
              style: const TextStyle(color: LumaColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDesktop = MediaQuery.of(context).size.width >= 840;

    ref.listen(searchIncludeVideosProvider, (previous, next) {
      if (_tab == _SearchTab.songs &&
          (previous?.value ?? false) != (next.value ?? false) &&
          _controller.text.trim().isNotEmpty) {
        _onQueryChanged(_controller.text);
      }
    });
    ref.listen<String>(searchQueryProvider, (_, next) {
      if (_controller.text != next) {
        _controller.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
        _onQueryChanged(next);
      }
    });

    return Scaffold(
      appBar: isDesktop ? null : AppBar(title: Text(l10n.searchTitle)),
      body: Column(
        children: [
          if (!isDesktop)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                controller: _controller,
                onChanged: (v) {
                  ref.read(searchQueryProvider.notifier).setQuery(v);
                  _onQueryChanged(v);
                },
                onSubmitted: (v) {
                  ref.read(searchQueryProvider.notifier).setQuery(v.trim());
                  _runSearch(v.trim());
                },
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: l10n.searchHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _controller.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _controller.clear();
                            ref.read(searchQueryProvider.notifier).setQuery('');
                            _onQueryChanged('');
                          },
                        )
                      : null,
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, isDesktop ? 16 : 0, 16, 8),
            child: Row(
              children: [
                ChoiceChip(
                  label: Text(l10n.searchTabSongs),
                  selected: _tab == _SearchTab.songs,
                  onSelected: (_) => _switchTab(_SearchTab.songs),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(l10n.searchTabAlbums),
                  selected: _tab == _SearchTab.albums,
                  onSelected: (_) => _switchTab(_SearchTab.albums),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(l10n.searchTabArtists),
                  selected: _tab == _SearchTab.artists,
                  onSelected: (_) => _switchTab(_SearchTab.artists),
                ),
              ],
            ),
          ),
          _buildResults(l10n),
        ],
      ),
    );
  }
}
