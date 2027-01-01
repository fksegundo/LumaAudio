import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../core/utils/string_similarity.dart';
import '../../data/models/ai_recommendations.dart';
import '../../services/recommendation/local_recommendation_engine.dart';
import '../../core/widgets/luma_brand.dart';
import '../../l10n/generated/app_localizations.dart';
import '../ai/create_ai_playlist_sheet.dart';
import '../library/edit_playlist_cover_dialog.dart';
import '../library/mix_detail_screen.dart';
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
      final aiEnabled =
          ref.read(aiRecommendationsEnabledProvider).value ?? false;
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

  void _openMix(AiMixModel mix) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => MixDetailScreen(mix: mix)));
  }

  List<String?> _pickMixCovers(List<AiMixModel> mixes) {
    final used = <String>{};
    final covers = <String?>[];
    for (final mix in mixes) {
      String? chosen;
      for (final t in mix.tracks) {
        final url = t.thumbnailUrl;
        if (url != null && url.isNotEmpty && used.add(url)) {
          chosen = url;
          break;
        }
      }
      chosen ??= mix.tracks.isNotEmpty ? mix.tracks.first.thumbnailUrl : null;
      covers.add(chosen);
    }
    return covers;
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
    final activePlaylistId = ref.watch(activePlaylistIdProvider).value;
    final isPlaying = ref.watch(isPlayingProvider).value ?? false;
    final mosaicMap = ref.watch(playlistMosaicCoversProvider).value ?? const {};
    final recentTracks = ref.watch(recentTracksProvider).value ?? const [];
    final downloaded = ref.watch(downloadedTracksProvider).value ?? const [];
    final favoriteArtists =
        ref.watch(favoriteArtistsProvider).value ?? const [];
    final aiConfigured = ref.watch(aiConfiguredProvider);
    final aiFeedAsync = ref.watch(aiHomeFeedProvider);
    final localRecAsync = ref.watch(localHomeRecommendationsProvider);
    final catalog = ref.watch(homeCatalogTracksProvider).value ?? const [];
    final local = localRecAsync.value;
    final ai = aiConfigured ? aiFeedAsync.value : null;
    final mixes = completeHomeMixes(
      [...?ai?.mixes, ...?local?.mixes],
      [
        ...?local?.discoverTracks,
        ...?ai?.discoverTracks,
        ...catalog,
      ],
    );
    final effectiveFeedAsync = mixes.isNotEmpty
        ? AsyncData(
            AiHomeFeed(
              headline: ai?.headline ?? '',
              mixes: mixes,
              discoverTracks:
                  ai?.discoverTracks ?? local?.discoverTracks ?? const [],
              modelUsed: ai?.modelUsed ?? 'local',
              generatedAt: ai?.generatedAt ?? DateTime.now(),
            ),
          )
        : aiConfigured
        ? aiFeedAsync
        : localRecAsync.whenData(
            (value) => AiHomeFeed(
              headline: '',
              mixes: value.mixes,
              discoverTracks: value.discoverTracks,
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
      final displayName = rawName
          .split(RegExp(r',|;|\bfeat\.?\b|\bpart\.?\b', caseSensitive: false))
          .first
          .trim();
      if (displayName.isEmpty) return;
      final key = normalizeArtistName(displayName);
      if (key.isEmpty || !seenArtists.add(key)) return;
      dashboardArtists.add(
        _HomeArtistItem(id: id, name: displayName, thumbnailUrl: thumbnailUrl),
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
    for (final track in catalog) {
      addDashboardArtist(
        rawName: track.artist,
        thumbnailUrl: track.thumbnailUrl,
      );
    }
    for (final mix in mixes) {
      for (final track in mix.tracks) {
        addDashboardArtist(
          rawName: track.artist,
          thumbnailUrl: track.thumbnailUrl,
        );
      }
    }
    final aiDiscover = effectiveFeedAsync.value?.discoverTracks ?? const [];
    for (final track in aiDiscover) {
      addDashboardArtist(
        rawName: track.artist,
        thumbnailUrl: track.thumbnailUrl,
      );
    }

    final feedValue = effectiveFeedAsync.value;
    final showMadeForYou =
        effectiveFeedAsync.isLoading ||
        effectiveFeedAsync.hasError ||
        (feedValue != null &&
            (feedValue.mixes.isNotEmpty ||
                feedValue.discoverTracks.isNotEmpty));
    final isDesktop = MediaQuery.of(context).size.width >= 840;
    if (isDesktop) {
      final screenWidth = MediaQuery.sizeOf(context).width;
      final uiScale = (screenWidth / 1280).clamp(1.0, 1.6).toDouble();
      final mixes = effectiveFeedAsync.value?.mixes ?? const <AiMixModel>[];
      final mixCovers = _pickMixCovers(mixes);
      return Scaffold(
        body: ListView(
          padding: EdgeInsets.fromLTRB(28 * uiScale, 10, 28 * uiScale, 16),
          children: [
            // Desktop Header Row
            Row(
              children: [
                const Spacer(),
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
                    padding: EdgeInsets.symmetric(
                      horizontal: 16 * uiScale,
                      vertical: 10 * uiScale,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    textStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5 * uiScale,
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
                      style: TextStyle(
                        fontSize: 17 * uiScale,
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
              _HorizontalHomeStrip(
                itemCount: playlists.length,
                height: 222 * uiScale,
                spacing: 14 * uiScale,
                itemBuilder: (context, index) {
                  final playlist = playlists[index];
                  final mosaic = mosaicMap[playlist.id] ?? const <String>[];
                  final isActive = playlist.id == activePlaylistId;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 148 * uiScale,
                    padding: EdgeInsets.all(6 * uiScale),
                    decoration: BoxDecoration(
                      color: isActive
                          ? LumaColors.accent.withValues(alpha: 0.12)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isActive
                            ? LumaColors.accent
                            : Colors.transparent,
                        width: 1.8,
                      ),
                    ),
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
                                size: 132 * uiScale,
                                radius: 11,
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
                              if (isActive)
                                Positioned(
                                  bottom: 6,
                                  left: 6,
                                  child: Container(
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      color: LumaColors.accent,
                                      borderRadius: BorderRadius.circular(8),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.45,
                                          ),
                                          blurRadius: 6,
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      isPlaying
                                          ? Icons.graphic_eq_rounded
                                          : Icons.pause_rounded,
                                      size: 15,
                                      color: const Color(0xFF06080D),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            playlist.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13 * uiScale,
                              color: isActive ? LumaColors.accent : null,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            l10n.homeTrackCount(playlist.trackCount),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: LumaColors.textSecondary,
                              fontSize: 11.5 * uiScale,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],

            // Feito para você (Full-bleed Cover Banners with Dark Overlay)
            if (mixes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    color: LumaColors.accent,
                    size: 18 * uiScale,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      l10n.homeMadeForYou,
                      style: TextStyle(
                        fontSize: 17 * uiScale,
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
              _HomeGrid(
                itemCount: mixes.length,
                tileWidth: 250 * uiScale,
                maxVisibleRows: 2,
                tileHeight: (screenWidth >= 1440 ? 132 : 112) * uiScale,
                spacing: 14 * uiScale,
                itemBuilder: (context, index) => _MixCard(
                  mix: mixes[index],
                  cover: mixCovers[index],
                  colors: _moodColors(mixes[index].mood),
                  width: 290 * uiScale,
                  scale: uiScale,
                  onTap: () => _openMix(mixes[index]),
                ),
              ),
            ],

            // Artistas
            if (dashboardArtists.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                l10n.homeArtists,
                style: TextStyle(
                  fontSize: 17 * uiScale,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              _HorizontalHomeStrip(
                itemCount: dashboardArtists.length,
                height: 152 * uiScale,
                spacing: 14 * uiScale,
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
                      width: 102 * uiScale,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4 * uiScale),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TrackArtwork(
                              url: item.thumbnailUrl,
                              size: 72 * uiScale,
                              radius: 36 * uiScale,
                            ),
                            const SizedBox(height: 5),
                            Text(
                              item.name,
                              maxLines: 3,
                              softWrap: true,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12 * uiScale,
                                fontWeight: FontWeight.w600,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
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
            title: const LumaAudioWordmark(iconSize: 28, fontSize: 19),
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
                delegate: SliverChildBuilderDelegate((context, index) {
                  final playlist = playlists[index];
                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => context.go('/library/playlist/${playlist.id}'),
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
                            mosaicTrackUrls: mosaicMap[playlist.id] ?? const [],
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
                }, childCount: playlists.length > 6 ? 6 : playlists.length),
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
          if (showMadeForYou)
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
          if (showMadeForYou)
            effectiveFeedAsync.when(
              loading: () => SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 18,
                  ),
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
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
                        height: 160,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: feed.mixes.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 12),
                          itemBuilder: (context, i) => _MixCard(
                            mix: feed.mixes[i],
                            cover: _pickMixCovers(feed.mixes)[i],
                            colors: _moodColors(feed.mixes[i].mood),
                            width: 160,
                            compact: true,
                            onTap: () => _openMix(feed.mixes[i]),
                            onSave: () => _saveMixAsPlaylist(feed.mixes[i]),
                          ),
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
              delegate: SliverChildBuilderDelegate((context, index) {
                final track = downloaded[index];
                return TrackTile(
                  track: track,
                  onTap: () => ref
                      .read(audioHandlerProvider)
                      .playTracks(downloaded, startIndex: index),
                );
              }, childCount: downloaded.length > 5 ? 5 : downloaded.length),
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
              delegate: SliverChildBuilderDelegate((context, index) {
                final track = recentTracks[index];
                return TrackTile(
                  track: track,
                  onTap: () => ref
                      .read(audioHandlerProvider)
                      .playTracks(recentTracks, startIndex: index),
                );
              }, childCount: recentTracks.length),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

class _HorizontalHomeStrip extends StatefulWidget {
  final int itemCount;
  final double height;
  final double spacing;
  final IndexedWidgetBuilder itemBuilder;

  const _HorizontalHomeStrip({
    required this.itemCount,
    required this.height,
    required this.spacing,
    required this.itemBuilder,
  });

  @override
  State<_HorizontalHomeStrip> createState() => _HorizontalHomeStripState();
}

class _HorizontalHomeStripState extends State<_HorizontalHomeStrip> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_controller.hasClients) return;
    final delta = event.scrollDelta.dx != 0
        ? event.scrollDelta.dx
        : event.scrollDelta.dy;
    if (delta == 0) return;
    final pos = _controller.position;
    if (pos.maxScrollExtent <= 0) return;
    final target = (pos.pixels + delta).clamp(0.0, pos.maxScrollExtent);
    if (target != pos.pixels) {
      _controller.jumpTo(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: Listener(
        onPointerSignal: _handlePointerSignal,
        child: Scrollbar(
          controller: _controller,
          thumbVisibility: true,
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              scrollbars: false,
              dragDevices: {
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
                PointerDeviceKind.trackpad,
              },
            ),
            child: ListView.separated(
              controller: _controller,
              scrollDirection: Axis.horizontal,
              primary: false,
              padding: const EdgeInsets.only(bottom: 12),
              itemCount: widget.itemCount,
              separatorBuilder: (_, _) => SizedBox(width: widget.spacing),
              itemBuilder: widget.itemBuilder,
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeGrid extends StatefulWidget {
  final int itemCount;
  final double tileWidth;
  final double tileHeight;
  final double spacing;
  final int maxVisibleRows;
  final IndexedWidgetBuilder itemBuilder;
  const _HomeGrid({
    required this.itemCount,
    required this.tileWidth,
    required this.tileHeight,
    required this.spacing,
    this.maxVisibleRows = 1,
    required this.itemBuilder,
  });

  @override
  State<_HomeGrid> createState() => _HomeGridState();
}

class _HomeGridState extends State<_HomeGrid> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns =
          ((constraints.maxWidth - 12 + widget.spacing) /
                  (widget.tileWidth + widget.spacing))
              .floor()
              .clamp(1, widget.itemCount);
      final rows = (widget.itemCount + columns - 1) ~/ columns;
      final visibleRows = rows.clamp(1, widget.maxVisibleRows);
      return SizedBox(
        height:
            visibleRows * widget.tileHeight +
            (visibleRows - 1) * widget.spacing,
        child: Scrollbar(
          controller: _controller,
          thumbVisibility: rows > visibleRows,
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(scrollbars: false),
            child: GridView.builder(
              controller: _controller,
              primary: false,
              padding: EdgeInsets.only(right: rows > visibleRows ? 12 : 0),
              physics: rows > visibleRows
                  ? const ClampingScrollPhysics()
                  : const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisExtent: widget.tileHeight,
                crossAxisSpacing: widget.spacing,
                mainAxisSpacing: widget.spacing,
              ),
              itemCount: widget.itemCount,
              itemBuilder: widget.itemBuilder,
            ),
          ),
        ),
      );
    },
  );
}

class _HomeArtistItem {
  final String? id;
  final String name;
  final String? thumbnailUrl;

  const _HomeArtistItem({this.id, required this.name, this.thumbnailUrl});
}

/// Full-bleed cover card for a mix: the artwork fills the whole card.
class _MixCard extends StatelessWidget {
  final AiMixModel mix;
  final String? cover;
  final List<Color> colors;
  final double width;
  final double scale;
  final bool compact;
  final VoidCallback onTap;
  final VoidCallback? onSave;

  const _MixCard({
    required this.mix,
    required this.cover,
    required this.colors,
    required this.width,
    required this.onTap,
    this.scale = 1,
    this.compact = false,
    this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final height = compact ? width : 86.0 * scale;
    return InkWell(
      borderRadius: BorderRadius.circular(compact ? 12 : 14),
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(compact ? 12 : 14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (cover != null && cover!.isNotEmpty)
              FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: TrackArtwork(url: cover, size: 600, radius: 0),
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
                    Colors.black.withValues(alpha: 0.12),
                    Colors.black.withValues(alpha: 0.40),
                    Colors.black.withValues(alpha: 0.86),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                12 * scale,
                8 * scale,
                10 * scale,
                10 * scale,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (onSave != null)
                    Align(
                      alignment: Alignment.topRight,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: onSave,
                        child: Tooltip(
                          message: l10n.tooltipSaveAsPlaylist,
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.45),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.bookmark_add_outlined,
                              size: 17,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  const Spacer(),
                  Text(
                    mix.title,
                    maxLines: compact ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: (compact ? 14.5 : 15.5) * scale,
                      height: 1.15,
                      color: Colors.white,
                      shadows: const [
                        Shadow(color: Colors.black87, blurRadius: 8),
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
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 11.5 * scale,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
