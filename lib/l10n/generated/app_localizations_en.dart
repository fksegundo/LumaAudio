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
  String get playerNowPlaying => 'Now playing';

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
  String get lyricsVideoCaptions => 'Video captions';

  @override
  String get lyricsApproximate => 'Approximate timing';

  @override
  String get lyricsPlaybackVersionWarning =>
      'Playback switched to another recording. Lyrics may be out of sync.';

  @override
  String get lyricsTimingWarning =>
      'The lyrics may be out of sync with this recording.';

  @override
  String get lyricsCaptionWarning =>
      'Captions may contain errors or timing differences.';

  @override
  String get lyricsVersionUnavailable => 'No synced lyrics for this recording.';

  @override
  String get lyricsUnsynced => 'Unsynced lyrics';

  @override
  String get lyricsSyncedBadge => 'Synced karaoke';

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
  String get statsTotalTime => 'Total listening time';

  @override
  String get statsMonthTime => 'Monthly listening time';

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

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonSave => 'Save';

  @override
  String get commonClose => 'Close';

  @override
  String get sleepTimerTitle => 'Sleep Timer';

  @override
  String get sleepTimerShort => 'Sleep';

  @override
  String get sleepTimerEndShort => 'End';

  @override
  String sleepTimerMinutes(int minutes) {
    return '$minutes minutes';
  }

  @override
  String get sleepTimerEndOfTrack => 'End of current track';

  @override
  String get sleepTimerCancel => 'Turn off timer';

  @override
  String get queueSaveAsPlaylist => 'Save queue as playlist';

  @override
  String get queueRemove => 'Remove from queue';

  @override
  String get queueClear => 'Clear upcoming queue';

  @override
  String queuePlayNextAdded(String title) {
    return '\"$title\" will play next';
  }

  @override
  String get importModeSync => 'Sync';

  @override
  String get importModeCopy => 'Copy';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSectionSearch => 'Search';

  @override
  String get settingsSearchIncludeVideos => 'Include videos in search';

  @override
  String get settingsSearchIncludeVideosDescription =>
      'Adds music videos and live recordings to song results.';

  @override
  String get settingsSectionDownloads => 'Downloads';

  @override
  String get settingsSectionLanguage => 'Language';

  @override
  String get settingsLanguageLabel => 'App language';

  @override
  String get settingsLanguageSystem => 'System default';

  @override
  String get settingsSectionPrivacyAi => 'Privacy & Optional AI';

  @override
  String get settingsAiOptInTitle => 'Enable AI recommendations (OpenRouter)';

  @override
  String get settingsAiOptInSubtitle =>
      'Disabled by default. When enabled, sends a summary of your taste profile to OpenRouter using your own API key.';

  @override
  String get settingsAiKeyTitle => 'OpenRouter API Key';

  @override
  String get settingsAiKeyHint =>
      'Stored locally on your device only. Leave empty to clear.';

  @override
  String get settingsAiKeyConfigured => 'Custom key configured';

  @override
  String get settingsAiKeyNotSet => 'Not configured';

  @override
  String get settingsSectionBackup => 'Backup & Restore';

  @override
  String get settingsBackupExport => 'Export library (.json)';

  @override
  String get settingsBackupExportSubtitle =>
      'Save playlists, liked tracks, favorites, and history';

  @override
  String get settingsBackupImport => 'Import backup (.json)';

  @override
  String get settingsBackupImportSubtitle =>
      'Restore playlists and library from a backup file';

  @override
  String settingsBackupExportSuccess(String path) {
    return 'Backup saved to: $path';
  }

  @override
  String settingsBackupImportSuccess(int tracks, int playlists) {
    return 'Restored $tracks tracks and $playlists playlists!';
  }

  @override
  String settingsBackupError(String error) {
    return 'Backup error: $error';
  }

  @override
  String get settingsSectionAbout => 'About & Updates';

  @override
  String get settingsCheckUpdates => 'Check for updates';

  @override
  String get settingsAutoUpdateCheckTitle => 'Check for updates automatically';

  @override
  String get settingsAutoUpdateCheckSubtitle =>
      'Contacts GitHub on startup to notify about new releases.';

  @override
  String get settingsUpdateCheckFailed =>
      'Could not check for updates right now.';

  @override
  String settingsUpdateAvailableTitle(String version) {
    return 'Update available ($version)';
  }

  @override
  String get settingsUpdateCopyLink => 'Copy download link';

  @override
  String get settingsUpdateLinkCopied => 'Release download link copied!';

  @override
  String settingsUpdateUpToDate(String version) {
    return 'You are on the latest version (v$version).';
  }

  @override
  String get radioShort => 'Radio';

  @override
  String get statsWrappedChip => 'Wrapped';

  @override
  String statsWrappedTitle(int year) {
    return 'Wrapped $year';
  }

  @override
  String get eqTitle => 'Equalizer & Audio Effects';

  @override
  String get eqSubtitle => '5-band EQ, loudness boost, and crossfade';

  @override
  String get eqShort => 'EQ';

  @override
  String get eqReset => 'Reset';

  @override
  String get eqLoudness => 'Loudness boost';

  @override
  String get eqCrossfade => 'Crossfade between tracks';

  @override
  String get eqOff => 'Off';

  @override
  String get localAudioImportTooltip => 'Import local audio files';

  @override
  String localAudioImported(int count) {
    return 'Imported $count local audio file(s)!';
  }

  @override
  String localAudioImportError(String error) {
    return 'Error importing local audio: $error';
  }

  @override
  String get onboardingSlide4Title => '100% Local & Private by Default';

  @override
  String get onboardingSlide4Subtitle =>
      'Daily mixes, Infinite Radio, equalizer, and stats run completely on your device. Optional AI via OpenRouter is off by default and always under your control.';

  @override
  String get onboardingAiToggleTitle => 'Enable optional OpenRouter AI';

  @override
  String get onboardingAiToggleSubtitle =>
      'Uses your own API key (configurable anytime in Settings).';

  @override
  String get watchVideo => 'Watch video for this track';

  @override
  String get audioOnly => 'Audio only';

  @override
  String get videoUnavailable => 'Video unavailable · Back to audio';

  @override
  String get lyricsSourceLanguage => 'Original language';

  @override
  String get detectLanguage => 'Detect automatically';

  @override
  String get translateLyrics => 'Translate lyrics';

  @override
  String get windowMinimize => 'Minimize';

  @override
  String get windowMaximize => 'Maximize or restore';

  @override
  String get lyricsPanel => 'Lyrics';

  @override
  String get queuePanel => 'Queue';

  @override
  String get translationFailed => 'Translation unavailable. Please try again.';

  @override
  String get sameLanguage => 'Already in the app language';

  @override
  String get hideTranslation => 'Hide translation';

  @override
  String get localFiles => 'Local files';

  @override
  String get downloadRemove => 'Remove download';

  @override
  String get downloadSave => 'Download for offline listening';

  @override
  String get playbackFailed => 'Playback failed';

  @override
  String get homeSeeAll => 'See all';

  @override
  String get coverEditorTitle => 'Edit cover';

  @override
  String get coverSidebarPreview => 'In the sidebar';

  @override
  String get coverModeImage => 'Image';

  @override
  String get coverModeIcon => 'Icon';

  @override
  String get coverModeMosaic => 'Mosaic';

  @override
  String get coverPickIcon => 'Choose an icon';

  @override
  String get coverBackgroundColor => 'Background color';

  @override
  String get coverTexture => 'Texture';

  @override
  String get coverTextureGrain => 'Grain';

  @override
  String get coverTextureRadial => 'Radial glow';

  @override
  String get coverTextureWaves => 'Waves';

  @override
  String get coverTextureSmooth => 'Smooth gradient';

  @override
  String get coverChooseImage => 'Choose image from device';

  @override
  String get coverImageHint =>
      'Copied safely into app storage so it works offline.';

  @override
  String coverMosaicReady(int count) {
    return '2×2 mosaic built from up to 4 album covers ($count available).';
  }

  @override
  String get coverMosaicEmpty =>
      'Add songs to this playlist to automatically build a 4-cover mosaic.';

  @override
  String get coverRestoreDefault => 'Restore default';

  @override
  String get coverSaveButton => 'Save cover';

  @override
  String get playlistMenuTitle => 'Playlist';

  @override
  String get playlistMenuImportTab => 'Import';

  @override
  String get playlistSeedCoverHint =>
      'A unique cover is generated automatically from the name — editable anytime.';

  @override
  String get importAnyUrlSubtitle =>
      'Paste a public Spotify or YouTube / YouTube Music playlist link.';

  @override
  String get importAnyUrlHint => 'Spotify or YouTube playlist link...';

  @override
  String get importAnyUrlError => 'Paste a Spotify or YouTube playlist link.';

  @override
  String addedToPlaylistNamed(String playlist) {
    return 'Added to \"$playlist\"';
  }

  @override
  String get playlistRecLocalSubtitle =>
      'Local suggestions based on your tracks';
}
