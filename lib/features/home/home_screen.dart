import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../core/utils/string_similarity.dart';
import '../../data/models/ai_recommendations.dart';
import '../../core/widgets/luma_brand.dart';
import '../../l10n/generated/app_localizations.dart';
import '../ai/create_ai_playlist_sheet.dart';
import '../shared/artist_navigation.dart';
import '../shared/track_tile.dart';
import '../spotify_import/import_spotify_sheet.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _refreshingAi = false;

  String _greeting(AppLocalizations l10n) {
    final hour = DateTime.now().hour;
    if (hour < 12) return l10n.greetingMorning;
    if (hour < 18) return l10n.greetingAfternoon;
    return l10n.greetingEvening;
  }

  List<Color> _moodColors(String mood) {
    return switch (mood.toLowerCase()) {
      'rock' => [const Color(0xFF7F1D1D), const Color(0xFF1F2937)],
      'chill' => [const Color(0xFF1E3A8A), const Color(0xFF111827)],
      'treino' => [const Color(0xFFC2410C), const Color(0xFF1C1917)],
      'foco' => [const Color(0xFF0F766E), const Color(0xFF111827)],
      'br' => [const Color(0xFF15803D), const Color(0xFF0F172A)],
      'indie' => [const Color(0xFF6D28D9), const Color(0xFF18181B)],
      _ => [const Color(0xFF166534), const Color(0xFF18181B)],
    };
  }

  Future<void> _refreshAiFeed() async {
    setState(() => _refreshingAi = true);
    try {
      await ref
          .read(aiRecommendationServiceProvider)
          .getPersonalizedHome(forceRefresh: true);
      ref.invalidate(aiHomeFeedProvider);
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.homeAiRefreshError(e.toString()))),
        );
      }
    } finally {
      if (mounted) setState(() => _refreshingAi = false);
    }
  }

  Future<void> _saveMixAsPlaylist(AiMixModel mix) async {
    final repo = ref.read(libraryRepositoryProvider);
    final playlist = await repo.createLocalPlaylist(
      name: mix.title,
      description: mix.subtitle,
      coverUrl: mix.tracks.isNotEmpty ? mix.tracks.first.thumbnailUrl : null,
    );
    for (var i = 0; i < mix.tracks.length; i++) {
      await repo.addTrackToPlaylist(playlist.id, mix.tracks[i], position: i);
    }
    if (mounted) {
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.homePlaylistSaved(mix.title))),
      );
      context.go('/library/playlist/${playlist.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final playlists = ref.watch(playlistsProvider).value ?? const [];
    final recentTracks = ref.watch(recentTracksProvider).value ?? const [];
    final downloaded = ref.watch(downloadedTracksProvider).value ?? const [];
    final favoriteArtists =
        ref.watch(favoriteArtistsProvider).value ?? const [];
    final aiFeedAsync = ref.watch(aiHomeFeedProvider);

    final seenArtists = <String>{};
    final dashboardArtists = <_HomeArtistItem>[];
    void addDashboardArtist({
      String? id,
      required String rawName,
      String? thumbnailUrl,
    }) {
      if (dashboardArtists.length >= 10) return;
      final primary = extractPrimaryArtist(rawName).trim();
      final displayName = primary.isNotEmpty ? primary : rawName.trim();
      if (displayName.isEmpty) return;
      final key = normalizeArtistName(displayName);
      if (key.isEmpty || !seenArtists.add(key)) return;
      dashboardArtists.add(
        _HomeArtistItem(
          id: id,
          name: displayName,
          thumbnailUrl: thumbnailUrl,
        ),
      );
    }

    for (final artist in favoriteArtists) {
      addDashboardArtist(
        id: artist.id,
        rawName: artist.name,
        thumbnailUrl: artist.thumbnailUrl,
      );
    }
    for (final track in recentTracks) {
      addDashboardArtist(
        rawName: track.artist,
        thumbnailUrl: track.thumbnailUrl,
      );
    }
    final aiDiscover = aiFeedAsync.value?.discoverTracks ?? const [];
    for (final track in aiDiscover) {
      addDashboardArtist(
        rawName: track.artist,
        thumbnailUrl: track.thumbnailUrl,
      );
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            floating: true,
            title: Row(
              children: [
                const LumaAudioLogoMark(size: 26),
                const SizedBox(width: 10),
                Text(_greeting(l10n)),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.auto_awesome_rounded),
                tooltip: l10n.tooltipCreateAiPlaylist,
                onPressed: () => showCreateAiPlaylistSheet(context),
              ),
              IconButton(
                icon: const Icon(Icons.playlist_add_rounded),
                tooltip: l10n.tooltipImportSpotify,
                onPressed: () => showImportSpotifySheet(context),
              ),
            ],
          ),
          // Quick action cards
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: _QuickActionCard(
                      icon: Icons.sync_rounded,
                      title: l10n.actionImportSpotify,
                      accentColor: LumaColors.accent,
                      onTap: () => showImportSpotifySheet(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickActionCard(
                      icon: Icons.auto_awesome_rounded,
                      title: l10n.actionCreateAi,
                      accentColor: LumaColors.indigo,
                      onTap: () => showCreateAiPlaylistSheet(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // User playlists grid
          if (playlists.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Text(
                  l10n.homeYourPlaylists,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 3.1,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final playlist = playlists[index];
                    return InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () =>
                          context.go('/library/playlist/${playlist.id}'),
                      child: Container(
                        decoration: BoxDecoration(
                          color: LumaColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Row(
                          children: [
                            TrackArtwork(
                              url: playlist.coverUrl,
                              size: 56,
                              radius: 0,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                playlist.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ),
                      ),
                    );
                  },
                  childCount: playlists.length > 6 ? 6 : playlists.length,
                ),
              ),
            ),
          ],
          if (dashboardArtists.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
                child: Text(
                  l10n.homeArtists,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 118,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: dashboardArtists.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 14),
                  itemBuilder: (context, index) {
                    final item = dashboardArtists[index];
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => openArtistPage(
                        context,
                        artistId: item.id,
                        artistName: item.name,
                      ),
                      child: SizedBox(
                        width: 82,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TrackArtwork(
                              url: item.thumbnailUrl,
                              size: 76,
                              radius: 38,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.name,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
          // AI Personalized Home section
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 8, 6),
              child: Row(
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    color: LumaColors.accent,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.homeMadeForYou,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: _refreshingAi
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: LumaColors.accent,
                            ),
                          )
                        : const Icon(Icons.refresh_rounded, size: 20),
                    tooltip: l10n.tooltipRefreshRecommendations,
                    onPressed: _refreshingAi ? null : _refreshAiFeed,
                  ),
                ],
              ),
            ),
          ),
          aiFeedAsync.when(
            loading: () => SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: LumaColors.accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.homeAnalyzingProfile,
                        style: const TextStyle(
                          color: LumaColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            error: (err, _) => SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: LumaColors.surface,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.cloud_off_rounded,
                        color: LumaColors.textSecondary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.homeRecommendationsUnavailable,
                          style: const TextStyle(
                            color: LumaColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _refreshAiFeed,
                        child: Text(l10n.retry),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            data: (feed) => SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (feed.headline.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Text(
                        feed.headline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: LumaColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  if (feed.mixes.isNotEmpty)
                    SizedBox(
                      height: 176,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: feed.mixes.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, i) {
                          final mix = feed.mixes[i];
                          final colors = _moodColors(mix.mood);
                          return InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => ref
                                .read(audioHandlerProvider)
                                .playTracks(mix.tracks, startIndex: 0),
                            child: Container(
                              width: 160,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: colors,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      TrackArtwork(
                                        url: mix.tracks.isNotEmpty
                                            ? mix.tracks.first.thumbnailUrl
                                            : null,
                                        size: 56,
                                        radius: 8,
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 32,
                                          minHeight: 32,
                                        ),
                                        icon: const Icon(
                                          Icons.bookmark_add_outlined,
                                          size: 20,
                                          color: Colors.white70,
                                        ),
                                        tooltip: l10n.tooltipSaveAsPlaylist,
                                        onPressed: () =>
                                            _saveMixAsPlaylist(mix),
                                      ),
                                    ],
                                  ),
                                  const Spacer(),
                                  Text(
                                    mix.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                      height: 1.15,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    mix.subtitle.isNotEmpty
                                        ? mix.subtitle
                                        : l10n.homeTrackCount(mix.tracks.length),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  if (feed.discoverTracks.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
                      child: Text(
                        l10n.homeDiscoverForYou,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    ...List.generate(
                      feed.discoverTracks.length,
                      (i) => TrackTile(
                        track: feed.discoverTracks[i],
                        onTap: () => ref
                            .read(audioHandlerProvider)
                            .playTracks(feed.discoverTracks, startIndex: i),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (downloaded.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
                child: Row(
                  children: [
                    const Icon(
                      Icons.offline_pin_rounded,
                      color: LumaColors.accent,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      l10n.homeAvailableOffline,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final track = downloaded[index];
                  return TrackTile(
                    track: track,
                    onTap: () => ref
                        .read(audioHandlerProvider)
                        .playTracks(downloaded, startIndex: index),
                  );
                },
                childCount: downloaded.length > 5 ? 5 : downloaded.length,
              ),
            ),
          ],
          if (recentTracks.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
                child: Text(
                  l10n.homeRecent,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final track = recentTracks[index];
                  return TrackTile(
                    track: track,
                    onTap: () => ref
                        .read(audioHandlerProvider)
                        .playTracks(recentTracks, startIndex: index),
                  );
                },
                childCount: recentTracks.length,
              ),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

class _HomeArtistItem {
  final String? id;
  final String name;
  final String? thumbnailUrl;

  const _HomeArtistItem({
    this.id,
    required this.name,
    this.thumbnailUrl,
  });
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color accentColor;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              accentColor.withValues(alpha: 0.25),
              LumaColors.surfaceElevated,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accentColor.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: accentColor,
              child: Icon(icon, color: Colors.black, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  height: 1.15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
