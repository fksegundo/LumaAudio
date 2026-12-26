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
import '../library/edit_playlist_cover_dialog.dart';
import '../library/playlist_action_sheet.dart';
import '../shared/artist_navigation.dart';
import '../shared/playlist_cover_widget.dart';
import '../shared/track_tile.dart';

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
      final aiEnabled = ref.read(aiRecommendationsEnabledProvider).value ?? false;
      if (aiEnabled) {
        await ref
            .read(aiRecommendationServiceProvider)
            .getPersonalizedHome(forceRefresh: true);
        ref.invalidate(aiHomeFeedProvider);
      }
      ref.invalidate(localHomeRecommendationsProvider);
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
    final mosaicMap = ref.watch(playlistMosaicCoversProvider).value ?? const {};
    final recentTracks = ref.watch(recentTracksProvider).value ?? const [];
    final downloaded = ref.watch(downloadedTracksProvider).value ?? const [];
    final favoriteArtists =
        ref.watch(favoriteArtistsProvider).value ?? const [];
    final aiConfigured = ref.watch(aiConfiguredProvider);
    final aiFeedAsync = ref.watch(aiHomeFeedProvider);
    final localRecAsync = ref.watch(localHomeRecommendationsProvider);
    final effectiveFeedAsync = aiConfigured
        ? aiFeedAsync
        : localRecAsync.whenData(
            (local) => AiHomeFeed(
              headline: '',
              mixes: local.mixes,
              discoverTracks: local.discoverTracks,
              modelUsed: 'local',
              generatedAt: DateTime.now(),
            ),
          );

    final seenArtists = <String>{};
    final dashboardArtists = <_HomeArtistItem>[];
    void addDashboardArtist({
      String? id,
      required String rawName,
      String? thumbnailUrl,
    }) {
      if (dashboardArtists.length >= 10) return;
      final displayName = rawName
          .split(RegExp(r',|;|&|\bfeat\.?\b|\bpart\.?\b', caseSensitive: false))
          .first
          .trim();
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
    final aiDiscover = effectiveFeedAsync.value?.discoverTracks ?? const [];
    for (final track in aiDiscover) {
      addDashboardArtist(
        rawName: track.artist,
        thumbnailUrl: track.thumbnailUrl,
      );
    }

    final isDesktop = MediaQuery.of(context).size.width >= 840;
    if (isDesktop) {
      final mixes = effectiveFeedAsync.value?.mixes ?? const <AiMixModel>[];
      final usedMixCovers = <String>{};
      final mixCovers = <String?>[];
      for (final mix in mixes) {
        String? chosen;
        for (final t in mix.tracks) {
          final url = t.thumbnailUrl;
          if (url != null && url.isNotEmpty && usedMixCovers.add(url)) {
            chosen = url;
            break;
          }
        }
        chosen ??= mix.tracks.isNotEmpty ? mix.tracks.first.thumbnailUrl : null;
        mixCovers.add(chosen);
      }
      return Scaffold(
        body: ListView(
          padding: const EdgeInsets.fromLTRB(28, 10, 28, 16),
          children: [
            // Desktop Header Row
            Row(
              children: [
                Expanded(
                  child: Text(
                    _greeting(l10n),
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
                if (aiConfigured) ...[
                  OutlinedButton.icon(
                    onPressed: () => showCreateAiPlaylistSheet(context),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                    label: Text(l10n.tooltipCreateAiPlaylist),
                  ),
                  const SizedBox(width: 10),
                ],
                ElevatedButton.icon(
                  onPressed: () => showPlaylistActionSheet(context),
                  icon: const Icon(Icons.add_rounded, size: 19),
                  label: Text(l10n.libraryNewPlaylist),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: LumaColors.accent,
                    foregroundColor: const Color(0xFF06080D),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ],
            ),

            // Suas Playlists (Square Cards)
            if (playlists.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.homeYourPlaylists,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.go('/library'),
                    style: TextButton.styleFrom(
                      foregroundColor: LumaColors.accent,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text('${l10n.homeSeeAll} →'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 182,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: playlists.length > 8 ? 8 : playlists.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 14),
                  itemBuilder: (context, index) {
                    final playlist = playlists[index];
                    final mosaic = mosaicMap[playlist.id] ?? const <String>[];
                    return SizedBox(
                      width: 136,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () =>
                            context.go('/library/playlist/${playlist.id}'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Stack(
                              children: [
                                PlaylistCoverWidget(
                                  coverUrl: playlist.coverUrl,
                                  playlistName: playlist.name,
                                  mosaicTrackUrls: mosaic,
                                  size: 136,
                                  radius: 12,
                                ),
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: Material(
                                    color: Colors.black.withValues(alpha: 0.62),
                                    borderRadius: BorderRadius.circular(7),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(7),
                                      onTap: () => showEditPlaylistCoverModal(
                                        context,
                                        playlist: playlist,
                                        mosaicTrackUrls: mosaic,
                                      ),
                                      child: const Padding(
                                        padding: EdgeInsets.all(5),
                                        child: Icon(
                                          Icons.edit_outlined,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            Text(
                              playlist.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              l10n.homeTrackCount(playlist.trackCount),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: LumaColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],

            // Feito para você (Full-bleed Cover Banners with Dark Overlay)
            if (mixes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    color: LumaColors.accent,
                    size: 18,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      l10n.homeMadeForYou,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: _refreshingAi
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: LumaColors.accent,
                            ),
                          )
                        : const Icon(Icons.refresh_rounded, size: 18),
                    tooltip: l10n.tooltipRefreshRecommendations,
                    onPressed: _refreshingAi ? null : _refreshAiFeed,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 86,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: mixes.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 14),
                  itemBuilder: (context, index) {
                    final mix = mixes[index];
                    final colors = _moodColors(mix.mood);
                    final cover = mixCovers[index];
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        if (mix.tracks.isNotEmpty) {
                          ref
                              .read(audioHandlerProvider)
                              .playTracks(mix.tracks, startIndex: 0);
                        }
                      },
                      child: Container(
                        width: 290,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.10),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (cover != null && cover.isNotEmpty)
                              TrackArtwork(
                                url: cover,
                                size: 290,
                                radius: 0,
                              )
                            else
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: colors,
                                  ),
                                ),
                              ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  stops: const [0.0, 0.45, 1.0],
                                  colors: [
                                    Colors.black.withValues(alpha: 0.18),
                                    Colors.black.withValues(alpha: 0.45),
                                    Colors.black.withValues(alpha: 0.86),
                                  ],
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 10, 12, 11),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          mix.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15.5,
                                            color: Colors.white,
                                            shadows: [
                                              Shadow(
                                                color: Colors.black87,
                                                blurRadius: 8,
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (mix.subtitle.isNotEmpty) ...[
                                          const SizedBox(height: 1),
                                          Text(
                                            mix.subtitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Colors.white
                                                  .withValues(alpha: 0.78),
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.24),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.25),
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.play_arrow_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],

            // Artistas
            if (dashboardArtists.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                l10n.homeArtists,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 98,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: dashboardArtists.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 20),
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
                              size: 72,
                              radius: 36,
                            ),
                            const SizedBox(height: 5),
                            Text(
                              item.name,
                              maxLines: 1,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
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
              if (aiConfigured)
                IconButton(
                  icon: const Icon(Icons.auto_awesome_rounded),
                  tooltip: l10n.tooltipCreateAiPlaylist,
                  onPressed: () => showCreateAiPlaylistSheet(context),
                ),
              IconButton(
                icon: const Icon(Icons.playlist_add_rounded),
                tooltip: l10n.tooltipNewPlaylist,
                onPressed: () => showPlaylistActionSheet(context),
              ),
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: l10n.settingsTitle,
                onPressed: () => context.push('/settings'),
              ),
            ],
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
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 300,
                  mainAxisExtent: 60,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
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
                            PlaylistCoverWidget(
                              coverUrl: playlist.coverUrl,
                              playlistName: playlist.name,
                              mosaicTrackUrls:
                                  mosaicMap[playlist.id] ?? const [],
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
          effectiveFeedAsync.when(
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
