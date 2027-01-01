import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/locale_helper.dart';
import '../../data/models/ai_recommendations.dart';
import '../../data/models/album_artist.dart';
import '../../data/models/download_task.dart';
import '../../data/models/equalizer_models.dart';
import '../../data/models/listening_stats.dart';
import '../../data/models/playlist.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/sources/lyrics_client.dart';
import '../../data/sources/openrouter_client.dart';
import '../../data/sources/po_token_bridge.dart';
import '../../data/sources/spotify_playlist_source.dart';
import '../../data/sources/yt_stream_resolver.dart';
import '../../data/sources/ytm_innertube_client.dart';
import '../../services/ai/ai_recommendation_service.dart';
import '../../services/audio/luma_audio_handler.dart';
import '../../services/backup/library_backup_service.dart';
import '../../services/download/download_manager.dart';
import '../../services/import/local_audio_import_service.dart';
import '../../services/import/spotify_import_service.dart';
import '../../services/recommendation/local_recommendation_engine.dart';
import '../../services/update/update_checker_service.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  return LibraryRepository(ref.watch(appDatabaseProvider));
});

final ytmSearchClientProvider = Provider<MusicSearchClient>((ref) {
  return YtmInnerTubeClient(
    localeResolver: () => resolveYouTubeLocale(
      localeOverride: ref.read(appLocaleOverrideProvider).value,
    ),
  );
});

final ytmBrowseClientProvider = Provider<YtmInnerTubeClient>((ref) {
  return YtmInnerTubeClient(
    localeResolver: () => resolveYouTubeLocale(
      localeOverride: ref.read(appLocaleOverrideProvider).value,
    ),
  );
});

final lyricsClientProvider = Provider<LyricsClient>((ref) {
  return LyricsClient(repository: ref.watch(libraryRepositoryProvider));
});

final trackLyricsProvider = FutureProvider.family<LyricsData?, TrackModel>((
  ref,
  track,
) {
  return ref.watch(lyricsClientProvider).fetchLyrics(track);
});

final onboardingCompletedProvider = FutureProvider<bool>((ref) {
  return ref.watch(libraryRepositoryProvider).getOnboardingCompleted();
});

final favoriteArtistsProvider = StreamProvider<List<ArtistModel>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchFavoriteArtists();
});

final favoriteAlbumsProvider = StreamProvider<List<AlbumModel>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchFavoriteAlbums();
});

final isArtistFavoriteProvider = StreamProvider.family<bool, String>((
  ref,
  artistId,
) {
  return ref.watch(libraryRepositoryProvider).watchIsArtistFavorite(artistId);
});

final isAlbumFavoriteProvider = StreamProvider.family<bool, String>((
  ref,
  albumId,
) {
  return ref.watch(libraryRepositoryProvider).watchIsAlbumFavorite(albumId);
});

final albumDetailProvider = FutureProvider.family<AlbumDetailData?, String>((
  ref,
  browseId,
) {
  return ref.watch(ytmBrowseClientProvider).getAlbumDetail(browseId);
});

final artistDetailProvider = FutureProvider.family<ArtistDetailData?, String>((
  ref,
  browseId,
) {
  return ref.watch(ytmBrowseClientProvider).getArtistDetail(browseId);
});

final artistDetailByNameProvider =
    FutureProvider.family<ArtistDetailData?, String>((ref, artistName) {
      return ref
          .watch(ytmBrowseClientProvider)
          .getArtistDetailByName(artistName);
    });

final downloadTasksProvider = StreamProvider<Map<String, DownloadTask>>((ref) {
  return ref.watch(downloadManagerProvider).tasksStream;
});

final availableStatsMonthsProvider = FutureProvider<List<DateTime>>((ref) {
  return ref.watch(libraryRepositoryProvider).getAvailableStatsMonths();
});

final monthlyStatsProvider =
    StreamProvider.family<MonthlyListeningStats, DateTime?>((ref, month) {
      return ref.watch(libraryRepositoryProvider).watchMonthlyStats(month);
    });

final annualStatsProvider = StreamProvider.family<MonthlyListeningStats, int>((
  ref,
  year,
) {
  return ref.watch(libraryRepositoryProvider).watchAnnualStats(year);
});

final poTokenBridgeProvider = Provider<PoTokenBridge>((ref) {
  return PoTokenBridge();
});

final searchIncludeVideosProvider = StreamProvider<bool>((ref) {
  return ref.watch(libraryRepositoryProvider).watchSearchIncludeVideos();
});

final aiRecommendationsEnabledProvider = StreamProvider<bool>((ref) {
  return ref.watch(libraryRepositoryProvider).watchAiRecommendationsEnabled();
});

final openRouterApiKeyProvider = FutureProvider<String?>((ref) {
  return ref.watch(libraryRepositoryProvider).getOpenRouterApiKey();
});

/// True only when the user explicitly opted into AI recommendations AND
/// has a non-empty OpenRouter API key configured.
final aiConfiguredProvider = Provider<bool>((ref) {
  final enabled = ref.watch(aiRecommendationsEnabledProvider).value ?? false;
  if (!enabled) return false;
  final savedKey = (ref.watch(openRouterApiKeyProvider).value ?? '').trim();
  final effectiveKey = savedKey.isNotEmpty
      ? savedKey
      : OpenRouterClient.defaultApiKey.trim();
  return effectiveKey.isNotEmpty;
});

final appLocaleOverrideProvider = StreamProvider<String?>((ref) {
  return ref.watch(libraryRepositoryProvider).watchAppLocaleOverride();
});

final libraryBackupServiceProvider = Provider<LibraryBackupService>((ref) {
  return LibraryBackupService(ref.watch(libraryRepositoryProvider));
});

final localAudioImportServiceProvider = Provider<LocalAudioImportService>((
  ref,
) {
  return LocalAudioImportService(ref.watch(libraryRepositoryProvider));
});

final updateCheckerServiceProvider = Provider<UpdateCheckerService>((ref) {
  return UpdateCheckerService(
    repository: ref.watch(libraryRepositoryProvider),
    assetSuffix: Platform.isWindows
        ? '-windows-x64-setup.exe'
        : Platform.isLinux
        ? '-linux-x64.AppImage'
        : Platform.isMacOS
        ? '-macos-universal.dmg'
        : Platform.isAndroid
        ? '-universal.apk'
        : '-ios.ipa',
  );
});

final localRecommendationEngineProvider = Provider<LocalRecommendationEngine>((
  ref,
) {
  return LocalRecommendationEngine(
    repository: ref.watch(libraryRepositoryProvider),
    musicSearch: ref.watch(ytmSearchClientProvider),
  );
});

final localHomeRecommendationsProvider =
    FutureProvider<LocalHomeRecommendations>((ref) {
      return ref
          .watch(localRecommendationEngineProvider)
          .buildHomeRecommendations();
    });

final autoUpdateCheckEnabledProvider = StreamProvider<bool>((ref) {
  return ref.watch(libraryRepositoryProvider).watchAutoUpdateCheckEnabled();
});

final appUpdateInfoProvider = FutureProvider<AppUpdateInfo?>((ref) async {
  if (UpdateCheckerService.isDisabledByBuild) return null;
  final enabled = await ref.watch(autoUpdateCheckEnabledProvider.future);
  if (!enabled) return null;
  return ref.watch(updateCheckerServiceProvider).checkForUpdate();
});

final openRouterClientProvider = Provider<OpenRouterClient>((ref) {
  final repo = ref.watch(libraryRepositoryProvider);
  return OpenRouterClient(apiKeyProvider: repo.getOpenRouterApiKey);
});

final aiRecommendationServiceProvider = Provider<AiRecommendationService>((
  ref,
) {
  return AiRecommendationService(
    openRouter: ref.watch(openRouterClientProvider),
    musicSearch: ref.watch(ytmSearchClientProvider),
    repository: ref.watch(libraryRepositoryProvider),
  );
});

final aiHomeFeedProvider = FutureProvider<AiHomeFeed>((ref) {
  final enabled = ref.watch(aiRecommendationsEnabledProvider).value ?? false;
  if (!enabled) {
    return AiHomeFeed(
      headline: '',
      mixes: const [],
      discoverTracks: const [],
      modelUsed: 'disabled',
      generatedAt: DateTime.now(),
    );
  }
  return ref.watch(aiRecommendationServiceProvider).getPersonalizedHome();
});

final playlistAiSuggestionsProvider =
    FutureProvider.family<List<TrackModel>, String>((ref, playlistId) {
      final enabled =
          ref.watch(aiRecommendationsEnabledProvider).value ?? false;
      if (!enabled) return Future.value(const []);
      return ref
          .watch(aiRecommendationServiceProvider)
          .getPlaylistSuggestions(playlistId);
    });

final playlistLocalSuggestionsProvider =
    FutureProvider.family<List<TrackModel>, String>((ref, playlistId) async {
      final tracks = await ref
          .watch(libraryRepositoryProvider)
          .getPlaylistTracks(playlistId);
      return ref
          .watch(localRecommendationEngineProvider)
          .getPlaylistSuggestions(tracks);
    });

final audioStreamResolverProvider = Provider<AudioStreamResolver>((ref) {
  final resolver = YtStreamResolver(
    poTokenBridge: ref.watch(poTokenBridgeProvider),
  );
  ref.onDispose(resolver.dispose);
  return resolver;
});

final spotifyPlaylistSourceProvider = Provider<PlaylistImportSource>((ref) {
  return SpotifyPlaylistSource();
});

final downloadManagerProvider = Provider<DownloadManager>((ref) {
  final manager = DownloadManager(
    repository: ref.watch(libraryRepositoryProvider),
    streamResolver: ref.watch(audioStreamResolverProvider),
  );
  ref.onDispose(manager.dispose);
  return manager;
});

final spotifyImportServiceProvider = Provider<SpotifyImportService>((ref) {
  return SpotifyImportService(
    spotifySource: ref.watch(spotifyPlaylistSourceProvider),
    musicSearch: ref.watch(ytmSearchClientProvider),
    repository: ref.watch(libraryRepositoryProvider),
    downloadManager: ref.watch(downloadManagerProvider),
  );
});

/// Overridden in `main.dart` with the initialized `AudioService` handler.
final audioHandlerProvider = Provider<LumaAudioHandler>((ref) {
  final handler = LumaAudioHandler(
    streamResolver: ref.watch(audioStreamResolverProvider),
    repository: ref.watch(libraryRepositoryProvider),
    musicSearch: ref.watch(ytmSearchClientProvider),
  );
  ref.onDispose(handler.dispose);
  return handler;
});

// Library streams
final playlistsProvider = StreamProvider<List<PlaylistModel>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchPlaylists();
});

final playlistMosaicCoversProvider = StreamProvider<Map<String, List<String>>>((
  ref,
) {
  return ref.watch(libraryRepositoryProvider).watchAllPlaylistMosaicCovers();
});

final playlistDetailProvider = StreamProvider.family<PlaylistModel?, String>((
  ref,
  playlistId,
) {
  return ref.watch(libraryRepositoryProvider).watchPlaylistById(playlistId);
});

final playlistTracksProvider = StreamProvider.family<List<TrackModel>, String>((
  ref,
  playlistId,
) {
  return ref.watch(libraryRepositoryProvider).watchPlaylistTracks(playlistId);
});

final likedTracksProvider = StreamProvider<List<TrackModel>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchLikedTracks();
});

final downloadedTracksProvider = StreamProvider<List<TrackModel>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchDownloadedTracks();
});

final homeCatalogTracksProvider = StreamProvider<List<TrackModel>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchRecentTracks(limit: 500);
});

final recentTracksProvider = StreamProvider<List<TrackModel>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchRecentTracks();
});

final trackByIdProvider = StreamProvider.family<TrackModel?, String>((
  ref,
  trackId,
) {
  return ref.watch(libraryRepositoryProvider).watchTrack(trackId);
});

final wifiOnlyDownloadsProvider = StreamProvider<bool>((ref) {
  return ref.watch(libraryRepositoryProvider).watchWifiOnlyDownloads();
});

final downloadProgressProvider = StreamProvider<Map<String, double>>((ref) {
  return ref.watch(downloadManagerProvider).progressStream;
});

// Player streams
final currentQueueProvider = StreamProvider<List<TrackModel>>((ref) {
  return ref.watch(audioHandlerProvider).trackQueueStream;
});

final currentIndexProvider = StreamProvider<int>((ref) {
  return ref.watch(audioHandlerProvider).currentIndexStream;
});

final activePlaylistIdProvider = StreamProvider<String?>((ref) {
  return ref.watch(audioHandlerProvider).activePlaylistIdStream;
});

final currentTrackProvider = Provider<TrackModel?>((ref) {
  final queue = ref.watch(currentQueueProvider).value ?? const [];
  final index = ref.watch(currentIndexProvider).value ?? -1;
  if (index < 0 || index >= queue.length) return null;
  return queue[index];
});

final isPlayingProvider = StreamProvider<bool>((ref) {
  return ref.watch(audioHandlerProvider).playingStream;
});

final alternatePlaybackProvider = StreamProvider<bool>((ref) {
  return ref.watch(audioHandlerProvider).alternatePlaybackStream;
});

final positionProvider = StreamProvider<Duration>((ref) {
  return ref.watch(audioHandlerProvider).positionStream;
});

final durationProvider = StreamProvider<Duration?>((ref) {
  return ref.watch(audioHandlerProvider).durationStream;
});

final shuffleProvider = StreamProvider<bool>((ref) {
  return ref.watch(audioHandlerProvider).shuffleStream;
});

final repeatModeProvider = StreamProvider<RepeatModeOption>((ref) {
  return ref.watch(audioHandlerProvider).repeatModeStream;
});

final playerErrorProvider = StreamProvider<String?>((ref) {
  return ref.watch(audioHandlerProvider).errorStream;
});

final isLoadingAudioProvider = StreamProvider<bool>((ref) {
  return ref.watch(audioHandlerProvider).isLoadingStream;
});

final playbackSpeedProvider = StreamProvider<double>((ref) {
  return ref.watch(audioHandlerProvider).speedStream;
});

final sleepTimerRemainingProvider = StreamProvider<Duration?>((ref) {
  return ref.watch(audioHandlerProvider).sleepTimerRemainingStream;
});

final sleepAtEndOfTrackProvider = StreamProvider<bool>((ref) {
  return ref.watch(audioHandlerProvider).sleepAtEndOfTrackStream;
});

final radioModeProvider = StreamProvider<bool>((ref) {
  return ref.watch(audioHandlerProvider).radioModeStream;
});

final equalizerStateProvider = StreamProvider<EqualizerState>((ref) {
  return ref.watch(audioHandlerProvider).equalizer.stateStream;
});

class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String value) => state = value;
}

final searchQueryProvider = NotifierProvider<SearchQueryNotifier, String>(
  SearchQueryNotifier.new,
);

class SearchFocusTickNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void requestFocus() => state++;
}

final searchFocusTickProvider = NotifierProvider<SearchFocusTickNotifier, int>(
  SearchFocusTickNotifier.new,
);
