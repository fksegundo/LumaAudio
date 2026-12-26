import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../core/utils/artwork_url.dart';
import '../../l10n/generated/app_localizations.dart';
import '../shared/track_tile.dart';

class ArtistDetailScreen extends ConsumerWidget {
  final String artistId;
  final String? artistName;

  const ArtistDetailScreen({
    super.key,
    required this.artistId,
    this.artistName,
  });

  Widget _buildHeroImage(String? rawUrl) {
    final upgraded = upgradeArtworkUrl(rawUrl, targetSize: 1080);
    if (upgraded == null || upgraded.isEmpty) {
      return Container(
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
        child: const Center(
          child: Icon(
            Icons.person_rounded,
            size: 84,
            color: LumaColors.textMuted,
          ),
        ),
      );
    }

    Widget loadWithFallback(String url) {
      final fallback = artworkFallbackUrl(url);
      return CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
        placeholder: (context, _) => Container(
          color: LumaColors.surfaceElevated,
        ),
        errorWidget: (context, _, _) {
          if (fallback != null && fallback != url) {
            return loadWithFallback(fallback);
          }
          return Container(
            color: LumaColors.surfaceElevated,
            child: const Center(
              child: Icon(
                Icons.person_rounded,
                size: 84,
                color: LumaColors.textMuted,
              ),
            ),
          );
        },
      );
    }

    return loadWithFallback(upgraded);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final shouldResolveByName =
        artistId == 'resolve' && artistName != null && artistName!.isNotEmpty;
    final detailAsync = shouldResolveByName
        ? ref.watch(artistDetailByNameProvider(artistName!))
        : ref.watch(artistDetailProvider(artistId));

    return Scaffold(
      body: detailAsync.when(
        loading: () => Scaffold(
          appBar: AppBar(
            title: shouldResolveByName ? Text(artistName!) : null,
          ),
          body: const Center(
            child: CircularProgressIndicator(color: LumaColors.accent),
          ),
        ),
        error: (e, _) => Scaffold(
          appBar: AppBar(),
          body: Center(
            child: Text(
              l10n.artistLoadError(e.toString()),
              style: const TextStyle(color: LumaColors.textSecondary),
            ),
          ),
        ),
        data: (data) {
          if (data == null) {
            return Scaffold(
              appBar: AppBar(),
              body: Center(child: Text(l10n.artistNotFound)),
            );
          }

          final isFav =
              ref.watch(isArtistFavoriteProvider(data.artist.id)).value ?? false;
          final shuffleEnabled = ref.watch(shuffleProvider).value ?? false;

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 280,
                pinned: true,
                backgroundColor: LumaColors.background,
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      _buildHeroImage(data.artist.thumbnailUrl),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0x55000000),
                              Colors.transparent,
                              Color(0xAA070A10),
                              LumaColors.background,
                            ],
                            stops: [0.0, 0.35, 0.78, 1.0],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 14,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              data.artist.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                                color: Colors.white,
                                height: 1.1,
                              ),
                            ),
                            if (data.artist.subtitle != null &&
                                data.artist.subtitle!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                data.artist.subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      if (isFav)
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                LumaColors.accent.withValues(alpha: 0.18),
                            foregroundColor: LumaColors.accent,
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                          ),
                          onPressed: () => ref
                              .read(libraryRepositoryProvider)
                              .toggleFavoriteArtist(data.artist),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: Text(
                            l10n.artistFollowing,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        )
                      else
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: LumaColors.textPrimary,
                            side: const BorderSide(color: LumaColors.divider),
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 10,
                            ),
                          ),
                          onPressed: () => ref
                              .read(libraryRepositoryProvider)
                              .toggleFavoriteArtist(data.artist),
                          child: Text(
                            l10n.artistFollow,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      const Spacer(),
                      IconButton(
                        icon: Icon(
                          Icons.shuffle_rounded,
                          color: shuffleEnabled
                              ? LumaColors.accent
                              : LumaColors.textSecondary,
                          size: 26,
                        ),
                        tooltip: l10n.tooltipShuffle,
                        onPressed: data.topSongs.isEmpty
                            ? null
                            : () async {
                                final handler = ref.read(audioHandlerProvider);
                                if (!shuffleEnabled) {
                                  handler.toggleShuffle();
                                }
                                final startIdx =
                                    Random().nextInt(data.topSongs.length);
                                await handler.playTracks(
                                  data.topSongs,
                                  startIndex: startIdx,
                                );
                              },
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: Material(
                          color: data.topSongs.isEmpty
                              ? LumaColors.surfaceElevated
                              : LumaColors.accent,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: data.topSongs.isEmpty
                                ? null
                                : () => ref
                                    .read(audioHandlerProvider)
                                    .playTracks(data.topSongs, startIndex: 0),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.black,
                              size: 30,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (data.topSongs.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                    child: Text(
                      l10n.artistPopular,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final track = data.topSongs[index];
                      return Row(
                        children: [
                          SizedBox(
                            width: 34,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 10),
                              child: Text(
                                '${index + 1}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: LumaColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: TrackTile(
                              track: track,
                              onTap: () => ref
                                  .read(audioHandlerProvider)
                                  .playTracks(data.topSongs, startIndex: index),
                            ),
                          ),
                        ],
                      );
                    },
                    childCount: data.topSongs.length,
                  ),
                ),
              ],
              if (data.albums.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
                    child: Text(
                      l10n.artistAlbumsAndSingles,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.76,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final album = data.albums[index];
                        return InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () =>
                              context.push('/library/album/${album.id}'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AspectRatio(
                                aspectRatio: 1,
                                child: TrackArtwork(
                                  url: album.thumbnailUrl,
                                  size: double.infinity,
                                  radius: 10,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                album.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  height: 1.15,
                                ),
                              ),
                              if (album.year != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  album.year!,
                                  style: const TextStyle(
                                    color: LumaColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                      childCount: data.albums.length,
                    ),
                  ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 28)),
            ],
          );
        },
      ),
    );
  }
}
