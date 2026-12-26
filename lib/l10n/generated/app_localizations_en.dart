// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'LumaAudio';

  @override
  String get navHome => 'Home';

  @override
  String get navSearch => 'Search';

  @override
  String get navLibrary => 'Library';

  @override
  String get navStats => 'Stats';

  @override
  String get greetingMorning => 'Good morning';

  @override
  String get greetingAfternoon => 'Good afternoon';

  @override
  String get greetingEvening => 'Good evening';

  @override
  String get actionImportSpotify => 'Import from\nSpotify';

  @override
  String get actionCreateAi => 'Create with\nAI';

  @override
  String get tooltipCreateAiPlaylist => 'Create playlist with AI';

  @override
  String get tooltipImportSpotify => 'Import from Spotify';

  @override
  String get tooltipRefreshRecommendations => 'Refresh recommendations';

  @override
  String get tooltipSaveAsPlaylist => 'Save as playlist';

  @override
  String get tooltipAbout => 'About LumaAudio';

  @override
  String get tooltipNewPlaylist => 'New Playlist';

  @override
  String get tooltipSyncedLyrics => 'Synced lyrics';

  @override
  String get tooltipFollowRemove => 'Remove from favorites';

  @override
  String get tooltipFavoriteAlbum => 'Favorite album';

  @override
  String get tooltipAddToPlaylist => 'Add to playlist';

  @override
  String get tooltipUpdateFromSpotify => 'Sync from Spotify';

  @override
  String get tooltipDeletePlaylist => 'Delete playlist';

  @override
  String get tooltipDownloadPlaylist => 'Download entire playlist';

  @override
  String get tooltipShuffle => 'Shuffle';

  @override
  String get homeYourPlaylists => 'Your Playlists';

  @override
  String get homeArtists => 'Artists';

  @override
  String get homeMadeForYou => 'Made for you';

  @override
  String get homeAnalyzingProfile => 'Analyzing your music taste...';

  @override
  String get homeRecommendationsUnavailable =>
      'Recommendations unavailable right now.';

  @override
  String get homeDiscoverForYou => 'Discover for you';

  @override
  String get homeAvailableOffline => 'Available Offline';

  @override
  String get homeRecent => 'Recent';

  @override
  String homeAiRefreshError(String error) {
    return 'Could not refresh recommendations: $error';
  }

  @override
  String homePlaylistSaved(String name) {
    return 'Playlist \"$name\" saved to Library!';
  }

  @override
  String homeTrackCount(int count) {
    return '$count tracks';
  }

  @override
  String get retry => 'Retry';

  @override
  String get searchTitle => 'Search';

  @override
  String get searchHint => 'Songs, albums, artists...';

  @override
  String get searchTabSongs => 'Songs';

  @override
  String get searchTabAlbums => 'Albums';

  @override
  String get searchTabArtists => 'Artists';

  @override
  String get searchEmpty => 'Search for songs, albums, or artists';

  @override
  String searchError(String error) {
    return 'Search error: $error';
  }

  @override
  String get searchAddToQueue => 'Add to queue';

  @override
  String searchAddedToQueue(String title) {
    return '\"$title\" added to queue';
  }

  @override
  String get searchToggleLike => 'Like / Unlike';

  @override
  String get searchAddToPlaylist => 'Add to playlist';

  @override
  String get searchGoToArtist => 'Go to artist';

  @override
  String get searchAddToPlaylistTitle => 'Add to Playlist';

  @override
  String get searchCreatePlaylistFirst => 'Create a playlist in Library first.';

  @override
  String searchAddedToPlaylist(String name) {
    return 'Added to \"$name\"';
  }

  @override
  String get libraryTitle => 'Your Library';

  @override
  String get libraryFilterAll => 'All';

  @override
  String get libraryFilterPlaylists => 'Playlists';

  @override
  String get libraryFilterAlbums => 'Albums';

  @override
  String get libraryFilterArtists => 'Artists';

  @override
  String get libraryFilterLiked => 'Liked';

  @override
  String get libraryFilterOffline => 'Offline';

  @override
  String get libraryWifiOnly => 'Download on Wi-Fi only';

  @override
  String get libraryNewPlaylist => 'New Playlist';

  @override
  String get libraryPlaylistNameHint => 'Playlist name';

  @override
  String get cancel => 'Cancel';

  @override
  String get create => 'Create';

  @override
  String get libraryImportSpotifyTitle => 'Import playlist from Spotify';

  @override
  String get libraryImportSpotifySubtitle => 'Public link or CSV';

  @override
  String libraryTracksCount(int count) {
    return '$count tracks';
  }

  @override
  String get libraryNoFavAlbums =>
      'No favorite albums yet.\nSearch for an album in the Search tab.';

  @override
  String get libraryFavAlbumsHeader => 'Favorite Albums';

  @override
  String get libraryAlbumLabel => 'Album';

  @override
  String get libraryNoFavArtists =>
      'No favorite artists yet.\nSearch for an artist in the Search tab.';

  @override
  String get libraryFavArtistsHeader => 'Favorite Artists';

  @override
  String get libraryArtistLabel => 'Artist';

  @override
  String get libraryNoLikedTracks => 'No liked tracks yet.';

  @override
  String get libraryNoOfflineTracks =>
      'No tracks downloaded for offline playback.';

  @override
  String libraryWaitingWifi(int count) {
    return 'Waiting for Wi-Fi ($count queued)';
  }

  @override
  String libraryDownloadingTrack(String title, int percent) {
    return 'Downloading \"$title\" • $percent%';
  }

  @override
  String libraryQueuedDownloads(int count) {
    return '$count download(s) queued';
  }

  @override
  String libraryFailedDownloads(int count) {
    return '$count download(s) failed';
  }

  @override
  String get aboutDisclaimerTitle => 'Non-affiliation disclaimer';

  @override
  String get aboutDisclaimerBody =>
      'LumaAudio is an independent, open-source project. It is not affiliated with, endorsed by, or sponsored by YouTube, Google, or Spotify. All trademarks belong to their respective owners.';

  @override
  String get aboutLicenseTitle => 'License';

  @override
  String get aboutLicenseBody =>
      'Distributed under the GNU General Public License v3.0 (GPL-3.0).';

  @override
  String get playerNowPlaying => 'NOW PLAYING';

  @override
  String get playerOffline => 'Offline';

  @override
  String get playerStreamingHd => 'Streaming • HD';

  @override
  String get playerQueueTitle => 'Play Queue';

  @override
  String get lyricsLoading => 'Fetching synced lyrics...';

  @override
  String get lyricsError => 'Could not load lyrics right now.';

  @override
  String get lyricsUnavailable => 'Lyrics not available for this track.';

  @override
  String get lyricsSyncedBadge => 'SYNCED KARAOKE';

  @override
  String get lyricsTapToSeek => 'Tap to seek';

  @override
  String artistLoadError(String error) {
    return 'Error loading artist: $error';
  }

  @override
  String get artistNotFound => 'Artist not found.';

  @override
  String get artistFollow => 'Follow';

  @override
  String get artistFollowing => 'Following';

  @override
  String get artistPopular => 'Popular';

  @override
  String get artistAlbumsAndSingles => 'Albums & Singles';

  @override
  String albumLoadError(String error) {
    return 'Error loading album: $error';
  }

  @override
  String get albumNotFound => 'Album not found.';

  @override
  String get albumAddToLibrary => 'Add album to Library';

  @override
  String get albumSaveAsNewPlaylist => 'Save as new playlist';

  @override
  String albumSavedAsPlaylist(String name) {
    return 'Album saved as playlist \"$name\"!';
  }

  @override
  String albumAddedToPlaylist(String name) {
    return 'Album added to \"$name\"!';
  }

  @override
  String albumTracksCount(int count) {
    return '$count tracks';
  }

  @override
  String get play => 'Play';

  @override
  String get saveToLibrary => 'Save to Library';

  @override
  String get playlistShuffle => 'Shuffle';

  @override
  String get playlistEmpty => 'This playlist is empty.';

  @override
  String get playlistSearchAnotherVersion => 'Search another version';

  @override
  String get playlistReplaceVersion => 'Replace track version';

  @override
  String get playlistRemoveTrack => 'Remove from playlist';

  @override
  String get playlistQueuedOffline => 'Playlist queued for offline download.';

  @override
  String playlistSummary(int total, int offline) {
    return '$total tracks • $offline offline';
  }

  @override
  String get playlistOriginSpotify => 'Source: Spotify';

  @override
  String playlistSynced(int added, int reused) {
    return 'Synced: +$added new, $reused kept.';
  }

  @override
  String playlistSyncError(String error) {
    return 'Sync error: $error';
  }

  @override
  String get playlistRecTitle => 'Recommended for this playlist';

  @override
  String get playlistRecSubtitle => 'Smart suggestions based on your tracks';

  @override
  String get playlistRecRefresh => 'Refresh';

  @override
  String get playlistRecUnavailable =>
      'Suggestions unavailable right now. Tap Refresh.';

  @override
  String get playlistRecEmpty => 'Tap Refresh to fetch new suggestions.';

  @override
  String playlistRecAdded(String title) {
    return '\"$title\" added to playlist!';
  }

  @override
  String playlistRecError(String error) {
    return 'Error fetching suggestions: $error';
  }

  @override
  String get statsTitle => 'Stats';

  @override
  String get statsAllTime => 'All time';

  @override
  String get statsAllChip => 'All';

  @override
  String statsLoadError(String error) {
    return 'Error loading stats: $error';
  }

  @override
  String get statsEmptyAll => 'No plays recorded yet';

  @override
  String statsEmptyMonth(String period) {
    return 'No plays in $period';
  }

  @override
  String get statsEmptySubtitle =>
      'Listen to your favorite music to track listening time, top artists, and most played songs.';

  @override
  String get statsTotalTime => 'TOTAL LISTENING TIME';

  @override
  String get statsMonthTime => 'MONTHLY LISTENING TIME';

  @override
  String statsRecordedPlays(int count) {
    return '$count plays recorded';
  }

  @override
  String get statsKpiPlays => 'Plays';

  @override
  String get statsKpiArtists => 'Artists';

  @override
  String get statsKpiTracks => 'Tracks';

  @override
  String get statsTopArtists => 'Top artists';

  @override
  String get statsTopTracks => 'Top tracks';

  @override
  String get statsWhenYouListen => 'When you listen most';

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingStart => 'Get started';

  @override
  String get onboardingSlide1Title => 'Your sound, without limits';

  @override
  String get onboardingSlide1Subtitle =>
      'Discover songs, albums, and artists with background playback, Bluetooth controls, and synced karaoke lyrics.';

  @override
  String get onboardingSlide2Title => 'Bring your Spotify playlists';

  @override
  String get onboardingSlide2Subtitle =>
      'Paste a public link or import a CSV from Exportify / Soundiiz. Re-importing updates without duplicates.';

  @override
  String get onboardingSlide3Title => 'Offline and made for you';

  @override
  String get onboardingSlide3Subtitle =>
      'Download tracks and playlists with live progress and enjoy smart mixes tailored to your taste.';

  @override
  String get importTitle => 'Import from Spotify';

  @override
  String get importSubtitle =>
      'Re-importing the same link updates the playlist without duplicates.';

  @override
  String get importTabUrl => 'Public Link';

  @override
  String get importTabCsv => 'CSV File';

  @override
  String get importButton => 'Import Playlist';

  @override
  String get importCsvNameHint => 'Playlist name (optional)';

  @override
  String get importChooseCsv => 'Choose CSV (Exportify / Soundiiz)';

  @override
  String get importEmptyUrlError => 'Paste a public Spotify playlist link.';

  @override
  String get importFileReadError => 'Could not read the selected file.';

  @override
  String importCsvReadError(String error) {
    return 'Error reading CSV: $error';
  }

  @override
  String importDone(int added, int reused) {
    return 'Done! +$added added, $reused reused';
  }

  @override
  String importToReview(int count) {
    return '$count to review';
  }

  @override
  String importOpenPlaylist(String name) {
    return 'Open \"$name\"';
  }

  @override
  String get aiSheetTitle => 'Create Playlist with AI';

  @override
  String get aiSheetSubtitle =>
      'Builds a custom playlist based on your taste and history.';

  @override
  String get aiPresetWorkout => 'Heavy workout';

  @override
  String get aiPresetFocus => 'Focus & Study';

  @override
  String get aiPresetRoadTrip => 'Road Trip';

  @override
  String get aiPresetNightChill => 'Night chill';

  @override
  String get aiPresetIndie => 'Indie discoveries';

  @override
  String get aiPresetParty => 'Friday vibes';

  @override
  String get aiPromptHint => 'e.g. 90s alternative rock for night drives...';

  @override
  String get aiPromptEmptyError =>
      'Describe the mood or style of the playlist.';

  @override
  String aiCreateError(String error) {
    return 'Could not create playlist: $error';
  }

  @override
  String get aiCreating => 'Creating playlist...';

  @override
  String get aiGenerate => 'Generate Playlist';
}
