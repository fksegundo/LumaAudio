import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
    Locale('pt'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'LumaAudio'**
  String get appTitle;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// No description provided for @navLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get navLibrary;

  /// No description provided for @navStats.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get navStats;

  /// No description provided for @greetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get greetingMorning;

  /// No description provided for @greetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get greetingAfternoon;

  /// No description provided for @greetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get greetingEvening;

  /// No description provided for @actionImportSpotify.
  ///
  /// In en, this message translates to:
  /// **'Import from\nSpotify'**
  String get actionImportSpotify;

  /// No description provided for @actionCreateAi.
  ///
  /// In en, this message translates to:
  /// **'Create with\nAI'**
  String get actionCreateAi;

  /// No description provided for @tooltipCreateAiPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Create playlist with AI'**
  String get tooltipCreateAiPlaylist;

  /// No description provided for @tooltipImportSpotify.
  ///
  /// In en, this message translates to:
  /// **'Import from Spotify'**
  String get tooltipImportSpotify;

  /// No description provided for @tooltipRefreshRecommendations.
  ///
  /// In en, this message translates to:
  /// **'Refresh recommendations'**
  String get tooltipRefreshRecommendations;

  /// No description provided for @tooltipSaveAsPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Save as playlist'**
  String get tooltipSaveAsPlaylist;

  /// No description provided for @tooltipAbout.
  ///
  /// In en, this message translates to:
  /// **'About LumaAudio'**
  String get tooltipAbout;

  /// No description provided for @tooltipNewPlaylist.
  ///
  /// In en, this message translates to:
  /// **'New Playlist'**
  String get tooltipNewPlaylist;

  /// No description provided for @tooltipSyncedLyrics.
  ///
  /// In en, this message translates to:
  /// **'Synced lyrics'**
  String get tooltipSyncedLyrics;

  /// No description provided for @tooltipFollowRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get tooltipFollowRemove;

  /// No description provided for @tooltipFavoriteAlbum.
  ///
  /// In en, this message translates to:
  /// **'Favorite album'**
  String get tooltipFavoriteAlbum;

  /// No description provided for @tooltipAddToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get tooltipAddToPlaylist;

  /// No description provided for @tooltipUpdateFromSpotify.
  ///
  /// In en, this message translates to:
  /// **'Sync from Spotify'**
  String get tooltipUpdateFromSpotify;

  /// No description provided for @tooltipDeletePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Delete playlist'**
  String get tooltipDeletePlaylist;

  /// No description provided for @tooltipDownloadPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Download entire playlist'**
  String get tooltipDownloadPlaylist;

  /// No description provided for @tooltipShuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get tooltipShuffle;

  /// No description provided for @homeYourPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Your Playlists'**
  String get homeYourPlaylists;

  /// No description provided for @homeArtists.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get homeArtists;

  /// No description provided for @homeMadeForYou.
  ///
  /// In en, this message translates to:
  /// **'Made for you'**
  String get homeMadeForYou;

  /// No description provided for @homeAnalyzingProfile.
  ///
  /// In en, this message translates to:
  /// **'Analyzing your music taste...'**
  String get homeAnalyzingProfile;

  /// No description provided for @homeRecommendationsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Recommendations unavailable right now.'**
  String get homeRecommendationsUnavailable;

  /// No description provided for @homeDiscoverForYou.
  ///
  /// In en, this message translates to:
  /// **'Discover for you'**
  String get homeDiscoverForYou;

  /// No description provided for @homeAvailableOffline.
  ///
  /// In en, this message translates to:
  /// **'Available Offline'**
  String get homeAvailableOffline;

  /// No description provided for @homeRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get homeRecent;

  /// No description provided for @homeAiRefreshError.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh recommendations: {error}'**
  String homeAiRefreshError(String error);

  /// No description provided for @homePlaylistSaved.
  ///
  /// In en, this message translates to:
  /// **'Playlist \"{name}\" saved to Library!'**
  String homePlaylistSaved(String name);

  /// No description provided for @homeTrackCount.
  ///
  /// In en, this message translates to:
  /// **'{count} tracks'**
  String homeTrackCount(int count);

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @searchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchTitle;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Songs, albums, artists...'**
  String get searchHint;

  /// No description provided for @searchTabSongs.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get searchTabSongs;

  /// No description provided for @searchTabAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get searchTabAlbums;

  /// No description provided for @searchTabArtists.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get searchTabArtists;

  /// No description provided for @searchEmpty.
  ///
  /// In en, this message translates to:
  /// **'Search for songs, albums, or artists'**
  String get searchEmpty;

  /// No description provided for @searchError.
  ///
  /// In en, this message translates to:
  /// **'Search error: {error}'**
  String searchError(String error);

  /// No description provided for @searchAddToQueue.
  ///
  /// In en, this message translates to:
  /// **'Add to queue'**
  String get searchAddToQueue;

  /// No description provided for @searchAddedToQueue.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" added to queue'**
  String searchAddedToQueue(String title);

  /// No description provided for @searchToggleLike.
  ///
  /// In en, this message translates to:
  /// **'Like / Unlike'**
  String get searchToggleLike;

  /// No description provided for @searchAddToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get searchAddToPlaylist;

  /// No description provided for @searchGoToArtist.
  ///
  /// In en, this message translates to:
  /// **'Go to artist'**
  String get searchGoToArtist;

  /// No description provided for @searchAddToPlaylistTitle.
  ///
  /// In en, this message translates to:
  /// **'Add to Playlist'**
  String get searchAddToPlaylistTitle;

  /// No description provided for @searchCreatePlaylistFirst.
  ///
  /// In en, this message translates to:
  /// **'Create a playlist in Library first.'**
  String get searchCreatePlaylistFirst;

  /// No description provided for @searchAddedToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Added to \"{name}\"'**
  String searchAddedToPlaylist(String name);

  /// No description provided for @libraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Your Library'**
  String get libraryTitle;

  /// No description provided for @libraryFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get libraryFilterAll;

  /// No description provided for @libraryFilterPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get libraryFilterPlaylists;

  /// No description provided for @libraryFilterAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get libraryFilterAlbums;

  /// No description provided for @libraryFilterArtists.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get libraryFilterArtists;

  /// No description provided for @libraryFilterLiked.
  ///
  /// In en, this message translates to:
  /// **'Liked'**
  String get libraryFilterLiked;

  /// No description provided for @libraryFilterOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get libraryFilterOffline;

  /// No description provided for @libraryWifiOnly.
  ///
  /// In en, this message translates to:
  /// **'Download on Wi-Fi only'**
  String get libraryWifiOnly;

  /// No description provided for @libraryNewPlaylist.
  ///
  /// In en, this message translates to:
  /// **'New Playlist'**
  String get libraryNewPlaylist;

  /// No description provided for @libraryPlaylistNameHint.
  ///
  /// In en, this message translates to:
  /// **'Playlist name'**
  String get libraryPlaylistNameHint;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @libraryImportSpotifyTitle.
  ///
  /// In en, this message translates to:
  /// **'Import playlist from Spotify'**
  String get libraryImportSpotifyTitle;

  /// No description provided for @libraryImportSpotifySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Public link or CSV'**
  String get libraryImportSpotifySubtitle;

  /// No description provided for @libraryTracksCount.
  ///
  /// In en, this message translates to:
  /// **'{count} tracks'**
  String libraryTracksCount(int count);

  /// No description provided for @libraryNoFavAlbums.
  ///
  /// In en, this message translates to:
  /// **'No favorite albums yet.\nSearch for an album in the Search tab.'**
  String get libraryNoFavAlbums;

  /// No description provided for @libraryFavAlbumsHeader.
  ///
  /// In en, this message translates to:
  /// **'Favorite Albums'**
  String get libraryFavAlbumsHeader;

  /// No description provided for @libraryAlbumLabel.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get libraryAlbumLabel;

  /// No description provided for @libraryNoFavArtists.
  ///
  /// In en, this message translates to:
  /// **'No favorite artists yet.\nSearch for an artist in the Search tab.'**
  String get libraryNoFavArtists;

  /// No description provided for @libraryFavArtistsHeader.
  ///
  /// In en, this message translates to:
  /// **'Favorite Artists'**
  String get libraryFavArtistsHeader;

  /// No description provided for @libraryArtistLabel.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get libraryArtistLabel;

  /// No description provided for @libraryNoLikedTracks.
  ///
  /// In en, this message translates to:
  /// **'No liked tracks yet.'**
  String get libraryNoLikedTracks;

  /// No description provided for @libraryNoOfflineTracks.
  ///
  /// In en, this message translates to:
  /// **'No tracks downloaded for offline playback.'**
  String get libraryNoOfflineTracks;

  /// No description provided for @libraryWaitingWifi.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Wi-Fi ({count} queued)'**
  String libraryWaitingWifi(int count);

  /// No description provided for @libraryDownloadingTrack.
  ///
  /// In en, this message translates to:
  /// **'Downloading \"{title}\" • {percent}%'**
  String libraryDownloadingTrack(String title, int percent);

  /// No description provided for @libraryQueuedDownloads.
  ///
  /// In en, this message translates to:
  /// **'{count} download(s) queued'**
  String libraryQueuedDownloads(int count);

  /// No description provided for @libraryFailedDownloads.
  ///
  /// In en, this message translates to:
  /// **'{count} download(s) failed'**
  String libraryFailedDownloads(int count);

  /// No description provided for @aboutDisclaimerTitle.
  ///
  /// In en, this message translates to:
  /// **'Non-affiliation disclaimer'**
  String get aboutDisclaimerTitle;

  /// No description provided for @aboutDisclaimerBody.
  ///
  /// In en, this message translates to:
  /// **'LumaAudio is an independent, open-source project. It is not affiliated with, endorsed by, or sponsored by YouTube, Google, or Spotify. All trademarks belong to their respective owners.'**
  String get aboutDisclaimerBody;

  /// No description provided for @aboutLicenseTitle.
  ///
  /// In en, this message translates to:
  /// **'License'**
  String get aboutLicenseTitle;

  /// No description provided for @aboutLicenseBody.
  ///
  /// In en, this message translates to:
  /// **'Distributed under the GNU General Public License v3.0 (GPL-3.0).'**
  String get aboutLicenseBody;

  /// No description provided for @playerNowPlaying.
  ///
  /// In en, this message translates to:
  /// **'Now playing'**
  String get playerNowPlaying;

  /// No description provided for @playerOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get playerOffline;

  /// No description provided for @playerStreamingHd.
  ///
  /// In en, this message translates to:
  /// **'Streaming • HD'**
  String get playerStreamingHd;

  /// No description provided for @playerQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'Play Queue'**
  String get playerQueueTitle;

  /// No description provided for @lyricsLoading.
  ///
  /// In en, this message translates to:
  /// **'Fetching synced lyrics...'**
  String get lyricsLoading;

  /// No description provided for @lyricsError.
  ///
  /// In en, this message translates to:
  /// **'Could not load lyrics right now.'**
  String get lyricsError;

  /// No description provided for @lyricsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Lyrics not available for this track.'**
  String get lyricsUnavailable;

  /// No description provided for @lyricsVideoCaptions.
  ///
  /// In en, this message translates to:
  /// **'Video captions'**
  String get lyricsVideoCaptions;

  /// No description provided for @lyricsApproximate.
  ///
  /// In en, this message translates to:
  /// **'Approximate timing'**
  String get lyricsApproximate;

  /// No description provided for @lyricsPlaybackVersionWarning.
  ///
  /// In en, this message translates to:
  /// **'Playback switched to another recording. Lyrics may be out of sync.'**
  String get lyricsPlaybackVersionWarning;

  /// No description provided for @lyricsTimingWarning.
  ///
  /// In en, this message translates to:
  /// **'The lyrics may be out of sync with this recording.'**
  String get lyricsTimingWarning;

  /// No description provided for @lyricsCaptionWarning.
  ///
  /// In en, this message translates to:
  /// **'Captions may contain errors or timing differences.'**
  String get lyricsCaptionWarning;

  /// No description provided for @lyricsVersionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No synced lyrics for this recording.'**
  String get lyricsVersionUnavailable;

  /// No description provided for @lyricsUnsynced.
  ///
  /// In en, this message translates to:
  /// **'Unsynced lyrics'**
  String get lyricsUnsynced;

  /// No description provided for @lyricsSyncedBadge.
  ///
  /// In en, this message translates to:
  /// **'Synced karaoke'**
  String get lyricsSyncedBadge;

  /// No description provided for @lyricsTapToSeek.
  ///
  /// In en, this message translates to:
  /// **'Tap to seek'**
  String get lyricsTapToSeek;

  /// No description provided for @artistLoadError.
  ///
  /// In en, this message translates to:
  /// **'Error loading artist: {error}'**
  String artistLoadError(String error);

  /// No description provided for @artistNotFound.
  ///
  /// In en, this message translates to:
  /// **'Artist not found.'**
  String get artistNotFound;

  /// No description provided for @artistFollow.
  ///
  /// In en, this message translates to:
  /// **'Follow'**
  String get artistFollow;

  /// No description provided for @artistFollowing.
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get artistFollowing;

  /// No description provided for @artistPopular.
  ///
  /// In en, this message translates to:
  /// **'Popular'**
  String get artistPopular;

  /// No description provided for @artistAlbumsAndSingles.
  ///
  /// In en, this message translates to:
  /// **'Albums & Singles'**
  String get artistAlbumsAndSingles;

  /// No description provided for @albumLoadError.
  ///
  /// In en, this message translates to:
  /// **'Error loading album: {error}'**
  String albumLoadError(String error);

  /// No description provided for @albumNotFound.
  ///
  /// In en, this message translates to:
  /// **'Album not found.'**
  String get albumNotFound;

  /// No description provided for @albumAddToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Add album to Library'**
  String get albumAddToLibrary;

  /// No description provided for @albumSaveAsNewPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Save as new playlist'**
  String get albumSaveAsNewPlaylist;

  /// No description provided for @albumSavedAsPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Album saved as playlist \"{name}\"!'**
  String albumSavedAsPlaylist(String name);

  /// No description provided for @albumAddedToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Album added to \"{name}\"!'**
  String albumAddedToPlaylist(String name);

  /// No description provided for @albumTracksCount.
  ///
  /// In en, this message translates to:
  /// **'{count} tracks'**
  String albumTracksCount(int count);

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @saveToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Save to Library'**
  String get saveToLibrary;

  /// No description provided for @playlistShuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get playlistShuffle;

  /// No description provided for @playlistEmpty.
  ///
  /// In en, this message translates to:
  /// **'This playlist is empty.'**
  String get playlistEmpty;

  /// No description provided for @playlistSearchAnotherVersion.
  ///
  /// In en, this message translates to:
  /// **'Search another version'**
  String get playlistSearchAnotherVersion;

  /// No description provided for @playlistReplaceVersion.
  ///
  /// In en, this message translates to:
  /// **'Replace track version'**
  String get playlistReplaceVersion;

  /// No description provided for @playlistRemoveTrack.
  ///
  /// In en, this message translates to:
  /// **'Remove from playlist'**
  String get playlistRemoveTrack;

  /// No description provided for @playlistQueuedOffline.
  ///
  /// In en, this message translates to:
  /// **'Playlist queued for offline download.'**
  String get playlistQueuedOffline;

  /// No description provided for @playlistSummary.
  ///
  /// In en, this message translates to:
  /// **'{total} tracks • {offline} offline'**
  String playlistSummary(int total, int offline);

  /// No description provided for @playlistOriginSpotify.
  ///
  /// In en, this message translates to:
  /// **'Source: Spotify'**
  String get playlistOriginSpotify;

  /// No description provided for @playlistSynced.
  ///
  /// In en, this message translates to:
  /// **'Synced: +{added} new, {reused} kept.'**
  String playlistSynced(int added, int reused);

  /// No description provided for @playlistSyncError.
  ///
  /// In en, this message translates to:
  /// **'Sync error: {error}'**
  String playlistSyncError(String error);

  /// No description provided for @playlistRecTitle.
  ///
  /// In en, this message translates to:
  /// **'Recommended for this playlist'**
  String get playlistRecTitle;

  /// No description provided for @playlistRecSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Smart suggestions based on your tracks'**
  String get playlistRecSubtitle;

  /// No description provided for @playlistRecRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get playlistRecRefresh;

  /// No description provided for @playlistRecUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Suggestions unavailable right now. Tap Refresh.'**
  String get playlistRecUnavailable;

  /// No description provided for @playlistRecEmpty.
  ///
  /// In en, this message translates to:
  /// **'Tap Refresh to fetch new suggestions.'**
  String get playlistRecEmpty;

  /// No description provided for @playlistRecAdded.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" added to playlist!'**
  String playlistRecAdded(String title);

  /// No description provided for @playlistRecError.
  ///
  /// In en, this message translates to:
  /// **'Error fetching suggestions: {error}'**
  String playlistRecError(String error);

  /// No description provided for @statsTitle.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get statsTitle;

  /// No description provided for @statsAllTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get statsAllTime;

  /// No description provided for @statsAllChip.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get statsAllChip;

  /// No description provided for @statsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Error loading stats: {error}'**
  String statsLoadError(String error);

  /// No description provided for @statsEmptyAll.
  ///
  /// In en, this message translates to:
  /// **'No plays recorded yet'**
  String get statsEmptyAll;

  /// No description provided for @statsEmptyMonth.
  ///
  /// In en, this message translates to:
  /// **'No plays in {period}'**
  String statsEmptyMonth(String period);

  /// No description provided for @statsEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Listen to your favorite music to track listening time, top artists, and most played songs.'**
  String get statsEmptySubtitle;

  /// No description provided for @statsTotalTime.
  ///
  /// In en, this message translates to:
  /// **'Total listening time'**
  String get statsTotalTime;

  /// No description provided for @statsMonthTime.
  ///
  /// In en, this message translates to:
  /// **'Monthly listening time'**
  String get statsMonthTime;

  /// No description provided for @statsRecordedPlays.
  ///
  /// In en, this message translates to:
  /// **'{count} plays recorded'**
  String statsRecordedPlays(int count);

  /// No description provided for @statsKpiPlays.
  ///
  /// In en, this message translates to:
  /// **'Plays'**
  String get statsKpiPlays;

  /// No description provided for @statsKpiArtists.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get statsKpiArtists;

  /// No description provided for @statsKpiTracks.
  ///
  /// In en, this message translates to:
  /// **'Tracks'**
  String get statsKpiTracks;

  /// No description provided for @statsTopArtists.
  ///
  /// In en, this message translates to:
  /// **'Top artists'**
  String get statsTopArtists;

  /// No description provided for @statsTopTracks.
  ///
  /// In en, this message translates to:
  /// **'Top tracks'**
  String get statsTopTracks;

  /// No description provided for @statsWhenYouListen.
  ///
  /// In en, this message translates to:
  /// **'When you listen most'**
  String get statsWhenYouListen;

  /// No description provided for @onboardingSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onboardingSkip;

  /// No description provided for @onboardingNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardingNext;

  /// No description provided for @onboardingStart.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get onboardingStart;

  /// No description provided for @onboardingSlide1Title.
  ///
  /// In en, this message translates to:
  /// **'Your sound, without limits'**
  String get onboardingSlide1Title;

  /// No description provided for @onboardingSlide1Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Discover songs, albums, and artists with background playback, Bluetooth controls, and synced karaoke lyrics.'**
  String get onboardingSlide1Subtitle;

  /// No description provided for @onboardingSlide2Title.
  ///
  /// In en, this message translates to:
  /// **'Bring your Spotify playlists'**
  String get onboardingSlide2Title;

  /// No description provided for @onboardingSlide2Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Paste a public link or import a CSV from Exportify / Soundiiz. Re-importing updates without duplicates.'**
  String get onboardingSlide2Subtitle;

  /// No description provided for @onboardingSlide3Title.
  ///
  /// In en, this message translates to:
  /// **'Offline and made for you'**
  String get onboardingSlide3Title;

  /// No description provided for @onboardingSlide3Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Download tracks and playlists with live progress and enjoy smart mixes tailored to your taste.'**
  String get onboardingSlide3Subtitle;

  /// No description provided for @importTitle.
  ///
  /// In en, this message translates to:
  /// **'Import from Spotify'**
  String get importTitle;

  /// No description provided for @importSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Re-importing the same link updates the playlist without duplicates.'**
  String get importSubtitle;

  /// No description provided for @importTabUrl.
  ///
  /// In en, this message translates to:
  /// **'Public Link'**
  String get importTabUrl;

  /// No description provided for @importTabCsv.
  ///
  /// In en, this message translates to:
  /// **'CSV File'**
  String get importTabCsv;

  /// No description provided for @importButton.
  ///
  /// In en, this message translates to:
  /// **'Import Playlist'**
  String get importButton;

  /// No description provided for @importCsvNameHint.
  ///
  /// In en, this message translates to:
  /// **'Playlist name (optional)'**
  String get importCsvNameHint;

  /// No description provided for @importChooseCsv.
  ///
  /// In en, this message translates to:
  /// **'Choose CSV (Exportify / Soundiiz)'**
  String get importChooseCsv;

  /// No description provided for @importEmptyUrlError.
  ///
  /// In en, this message translates to:
  /// **'Paste a public Spotify playlist link.'**
  String get importEmptyUrlError;

  /// No description provided for @importFileReadError.
  ///
  /// In en, this message translates to:
  /// **'Could not read the selected file.'**
  String get importFileReadError;

  /// No description provided for @importCsvReadError.
  ///
  /// In en, this message translates to:
  /// **'Error reading CSV: {error}'**
  String importCsvReadError(String error);

  /// No description provided for @importDone.
  ///
  /// In en, this message translates to:
  /// **'Done! +{added} added, {reused} reused'**
  String importDone(int added, int reused);

  /// No description provided for @importToReview.
  ///
  /// In en, this message translates to:
  /// **'{count} to review'**
  String importToReview(int count);

  /// No description provided for @importOpenPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Open \"{name}\"'**
  String importOpenPlaylist(String name);

  /// No description provided for @aiSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Playlist with AI'**
  String get aiSheetTitle;

  /// No description provided for @aiSheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Builds a custom playlist based on your taste and history.'**
  String get aiSheetSubtitle;

  /// No description provided for @aiPresetWorkout.
  ///
  /// In en, this message translates to:
  /// **'Heavy workout'**
  String get aiPresetWorkout;

  /// No description provided for @aiPresetFocus.
  ///
  /// In en, this message translates to:
  /// **'Focus & Study'**
  String get aiPresetFocus;

  /// No description provided for @aiPresetRoadTrip.
  ///
  /// In en, this message translates to:
  /// **'Road Trip'**
  String get aiPresetRoadTrip;

  /// No description provided for @aiPresetNightChill.
  ///
  /// In en, this message translates to:
  /// **'Night chill'**
  String get aiPresetNightChill;

  /// No description provided for @aiPresetIndie.
  ///
  /// In en, this message translates to:
  /// **'Indie discoveries'**
  String get aiPresetIndie;

  /// No description provided for @aiPresetParty.
  ///
  /// In en, this message translates to:
  /// **'Friday vibes'**
  String get aiPresetParty;

  /// No description provided for @aiPromptHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 90s alternative rock for night drives...'**
  String get aiPromptHint;

  /// No description provided for @aiPromptEmptyError.
  ///
  /// In en, this message translates to:
  /// **'Describe the mood or style of the playlist.'**
  String get aiPromptEmptyError;

  /// No description provided for @aiCreateError.
  ///
  /// In en, this message translates to:
  /// **'Could not create playlist: {error}'**
  String aiCreateError(String error);

  /// No description provided for @aiCreating.
  ///
  /// In en, this message translates to:
  /// **'Creating playlist...'**
  String get aiCreating;

  /// No description provided for @aiGenerate.
  ///
  /// In en, this message translates to:
  /// **'Generate Playlist'**
  String get aiGenerate;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @sleepTimerTitle.
  ///
  /// In en, this message translates to:
  /// **'Sleep Timer'**
  String get sleepTimerTitle;

  /// No description provided for @sleepTimerShort.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get sleepTimerShort;

  /// No description provided for @sleepTimerEndShort.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get sleepTimerEndShort;

  /// No description provided for @sleepTimerMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes'**
  String sleepTimerMinutes(int minutes);

  /// No description provided for @sleepTimerEndOfTrack.
  ///
  /// In en, this message translates to:
  /// **'End of current track'**
  String get sleepTimerEndOfTrack;

  /// No description provided for @sleepTimerCancel.
  ///
  /// In en, this message translates to:
  /// **'Turn off timer'**
  String get sleepTimerCancel;

  /// No description provided for @queueSaveAsPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Save queue as playlist'**
  String get queueSaveAsPlaylist;

  /// No description provided for @queueRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from queue'**
  String get queueRemove;

  /// No description provided for @queueClear.
  ///
  /// In en, this message translates to:
  /// **'Clear upcoming queue'**
  String get queueClear;

  /// No description provided for @queuePlayNextAdded.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" will play next'**
  String queuePlayNextAdded(String title);

  /// No description provided for @importModeSync.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get importModeSync;

  /// No description provided for @importModeCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get importModeCopy;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsSectionSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get settingsSectionSearch;

  /// No description provided for @settingsSearchIncludeVideos.
  ///
  /// In en, this message translates to:
  /// **'Include videos in search'**
  String get settingsSearchIncludeVideos;

  /// No description provided for @settingsSearchIncludeVideosDescription.
  ///
  /// In en, this message translates to:
  /// **'Adds music videos and live recordings to song results.'**
  String get settingsSearchIncludeVideosDescription;

  /// No description provided for @settingsSectionDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get settingsSectionDownloads;

  /// No description provided for @settingsSectionLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsSectionLanguage;

  /// No description provided for @settingsLanguageLabel.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get settingsLanguageLabel;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get settingsLanguageSystem;

  /// No description provided for @settingsSectionPrivacyAi.
  ///
  /// In en, this message translates to:
  /// **'Privacy & Optional AI'**
  String get settingsSectionPrivacyAi;

  /// No description provided for @settingsAiOptInTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable AI recommendations (OpenRouter)'**
  String get settingsAiOptInTitle;

  /// No description provided for @settingsAiOptInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Disabled by default. When enabled, sends a summary of your taste profile to OpenRouter using your own API key.'**
  String get settingsAiOptInSubtitle;

  /// No description provided for @settingsAiKeyTitle.
  ///
  /// In en, this message translates to:
  /// **'OpenRouter API Key'**
  String get settingsAiKeyTitle;

  /// No description provided for @settingsAiKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Stored locally on your device only. Leave empty to clear.'**
  String get settingsAiKeyHint;

  /// No description provided for @settingsAiKeyConfigured.
  ///
  /// In en, this message translates to:
  /// **'Custom key configured'**
  String get settingsAiKeyConfigured;

  /// No description provided for @settingsAiKeyNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not configured'**
  String get settingsAiKeyNotSet;

  /// No description provided for @settingsSectionBackup.
  ///
  /// In en, this message translates to:
  /// **'Backup & Restore'**
  String get settingsSectionBackup;

  /// No description provided for @settingsBackupExport.
  ///
  /// In en, this message translates to:
  /// **'Export library (.json)'**
  String get settingsBackupExport;

  /// No description provided for @settingsBackupExportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save playlists, liked tracks, favorites, and history'**
  String get settingsBackupExportSubtitle;

  /// No description provided for @settingsBackupImport.
  ///
  /// In en, this message translates to:
  /// **'Import backup (.json)'**
  String get settingsBackupImport;

  /// No description provided for @settingsBackupImportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Restore playlists and library from a backup file'**
  String get settingsBackupImportSubtitle;

  /// No description provided for @settingsBackupExportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Backup saved to: {path}'**
  String settingsBackupExportSuccess(String path);

  /// No description provided for @settingsBackupImportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Restored {tracks} tracks and {playlists} playlists!'**
  String settingsBackupImportSuccess(int tracks, int playlists);

  /// No description provided for @settingsBackupError.
  ///
  /// In en, this message translates to:
  /// **'Backup error: {error}'**
  String settingsBackupError(String error);

  /// No description provided for @settingsSectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About & Updates'**
  String get settingsSectionAbout;

  /// No description provided for @settingsCheckUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get settingsCheckUpdates;

  /// No description provided for @settingsAutoUpdateCheckTitle.
  ///
  /// In en, this message translates to:
  /// **'Check for updates automatically'**
  String get settingsAutoUpdateCheckTitle;

  /// No description provided for @settingsAutoUpdateCheckSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Contacts GitHub on startup to notify about new releases.'**
  String get settingsAutoUpdateCheckSubtitle;

  /// No description provided for @settingsUpdateCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not check for updates right now.'**
  String get settingsUpdateCheckFailed;

  /// No description provided for @settingsUpdateAvailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Update available ({version})'**
  String settingsUpdateAvailableTitle(String version);

  /// No description provided for @settingsUpdateCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy download link'**
  String get settingsUpdateCopyLink;

  /// No description provided for @settingsUpdateLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Release download link copied!'**
  String get settingsUpdateLinkCopied;

  /// No description provided for @settingsUpdateUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You are on the latest version (v{version}).'**
  String settingsUpdateUpToDate(String version);

  /// No description provided for @radioShort.
  ///
  /// In en, this message translates to:
  /// **'Radio'**
  String get radioShort;

  /// No description provided for @statsWrappedChip.
  ///
  /// In en, this message translates to:
  /// **'Wrapped'**
  String get statsWrappedChip;

  /// No description provided for @statsWrappedTitle.
  ///
  /// In en, this message translates to:
  /// **'Wrapped {year}'**
  String statsWrappedTitle(int year);

  /// No description provided for @eqTitle.
  ///
  /// In en, this message translates to:
  /// **'Equalizer & Audio Effects'**
  String get eqTitle;

  /// No description provided for @eqSubtitle.
  ///
  /// In en, this message translates to:
  /// **'5-band EQ, loudness boost, and crossfade'**
  String get eqSubtitle;

  /// No description provided for @eqShort.
  ///
  /// In en, this message translates to:
  /// **'EQ'**
  String get eqShort;

  /// No description provided for @eqReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get eqReset;

  /// No description provided for @eqLoudness.
  ///
  /// In en, this message translates to:
  /// **'Loudness boost'**
  String get eqLoudness;

  /// No description provided for @eqCrossfade.
  ///
  /// In en, this message translates to:
  /// **'Crossfade between tracks'**
  String get eqCrossfade;

  /// No description provided for @eqOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get eqOff;

  /// No description provided for @localAudioImportTooltip.
  ///
  /// In en, this message translates to:
  /// **'Import local audio files'**
  String get localAudioImportTooltip;

  /// No description provided for @localAudioImported.
  ///
  /// In en, this message translates to:
  /// **'Imported {count} local audio file(s)!'**
  String localAudioImported(int count);

  /// No description provided for @localAudioImportError.
  ///
  /// In en, this message translates to:
  /// **'Error importing local audio: {error}'**
  String localAudioImportError(String error);

  /// No description provided for @onboardingSlide4Title.
  ///
  /// In en, this message translates to:
  /// **'100% Local & Private by Default'**
  String get onboardingSlide4Title;

  /// No description provided for @onboardingSlide4Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Daily mixes, Infinite Radio, equalizer, and stats run completely on your device. Optional AI via OpenRouter is off by default and always under your control.'**
  String get onboardingSlide4Subtitle;

  /// No description provided for @onboardingAiToggleTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable optional OpenRouter AI'**
  String get onboardingAiToggleTitle;

  /// No description provided for @onboardingAiToggleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Uses your own API key (configurable anytime in Settings).'**
  String get onboardingAiToggleSubtitle;

  /// No description provided for @watchVideo.
  ///
  /// In en, this message translates to:
  /// **'Watch video for this track'**
  String get watchVideo;

  /// No description provided for @audioOnly.
  ///
  /// In en, this message translates to:
  /// **'Audio only'**
  String get audioOnly;

  /// No description provided for @videoUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Video unavailable · Back to audio'**
  String get videoUnavailable;

  /// No description provided for @lyricsSourceLanguage.
  ///
  /// In en, this message translates to:
  /// **'Original language'**
  String get lyricsSourceLanguage;

  /// No description provided for @detectLanguage.
  ///
  /// In en, this message translates to:
  /// **'Detect automatically'**
  String get detectLanguage;

  /// No description provided for @translateLyrics.
  ///
  /// In en, this message translates to:
  /// **'Translate lyrics'**
  String get translateLyrics;

  /// No description provided for @windowMinimize.
  ///
  /// In en, this message translates to:
  /// **'Minimize'**
  String get windowMinimize;

  /// No description provided for @windowMaximize.
  ///
  /// In en, this message translates to:
  /// **'Maximize or restore'**
  String get windowMaximize;

  /// No description provided for @lyricsPanel.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get lyricsPanel;

  /// No description provided for @queuePanel.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get queuePanel;

  /// No description provided for @translationFailed.
  ///
  /// In en, this message translates to:
  /// **'Translation unavailable. Please try again.'**
  String get translationFailed;

  /// No description provided for @sameLanguage.
  ///
  /// In en, this message translates to:
  /// **'Already in the app language'**
  String get sameLanguage;

  /// No description provided for @hideTranslation.
  ///
  /// In en, this message translates to:
  /// **'Hide translation'**
  String get hideTranslation;

  /// No description provided for @localFiles.
  ///
  /// In en, this message translates to:
  /// **'Local files'**
  String get localFiles;

  /// No description provided for @downloadRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove download'**
  String get downloadRemove;

  /// No description provided for @downloadSave.
  ///
  /// In en, this message translates to:
  /// **'Download for offline listening'**
  String get downloadSave;

  /// No description provided for @playbackFailed.
  ///
  /// In en, this message translates to:
  /// **'Playback failed'**
  String get playbackFailed;

  /// No description provided for @homeSeeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get homeSeeAll;

  /// No description provided for @coverEditorTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit cover'**
  String get coverEditorTitle;

  /// No description provided for @coverSidebarPreview.
  ///
  /// In en, this message translates to:
  /// **'In the sidebar'**
  String get coverSidebarPreview;

  /// No description provided for @coverModeImage.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get coverModeImage;

  /// No description provided for @coverModeIcon.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get coverModeIcon;

  /// No description provided for @coverModeMosaic.
  ///
  /// In en, this message translates to:
  /// **'Mosaic'**
  String get coverModeMosaic;

  /// No description provided for @coverPickIcon.
  ///
  /// In en, this message translates to:
  /// **'Choose an icon'**
  String get coverPickIcon;

  /// No description provided for @coverBackgroundColor.
  ///
  /// In en, this message translates to:
  /// **'Background color'**
  String get coverBackgroundColor;

  /// No description provided for @coverTexture.
  ///
  /// In en, this message translates to:
  /// **'Texture'**
  String get coverTexture;

  /// No description provided for @coverTextureGrain.
  ///
  /// In en, this message translates to:
  /// **'Grain'**
  String get coverTextureGrain;

  /// No description provided for @coverTextureRadial.
  ///
  /// In en, this message translates to:
  /// **'Radial glow'**
  String get coverTextureRadial;

  /// No description provided for @coverTextureWaves.
  ///
  /// In en, this message translates to:
  /// **'Waves'**
  String get coverTextureWaves;

  /// No description provided for @coverTextureSmooth.
  ///
  /// In en, this message translates to:
  /// **'Smooth gradient'**
  String get coverTextureSmooth;

  /// No description provided for @coverChooseImage.
  ///
  /// In en, this message translates to:
  /// **'Choose image from device'**
  String get coverChooseImage;

  /// No description provided for @coverImageHint.
  ///
  /// In en, this message translates to:
  /// **'Copied safely into app storage so it works offline.'**
  String get coverImageHint;

  /// No description provided for @coverMosaicReady.
  ///
  /// In en, this message translates to:
  /// **'2×2 mosaic built from up to 4 album covers ({count} available).'**
  String coverMosaicReady(int count);

  /// No description provided for @coverMosaicEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add songs to this playlist to automatically build a 4-cover mosaic.'**
  String get coverMosaicEmpty;

  /// No description provided for @coverRestoreDefault.
  ///
  /// In en, this message translates to:
  /// **'Restore default'**
  String get coverRestoreDefault;

  /// No description provided for @coverSaveButton.
  ///
  /// In en, this message translates to:
  /// **'Save cover'**
  String get coverSaveButton;

  /// No description provided for @playlistMenuTitle.
  ///
  /// In en, this message translates to:
  /// **'Playlist'**
  String get playlistMenuTitle;

  /// No description provided for @playlistMenuImportTab.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get playlistMenuImportTab;

  /// No description provided for @playlistSeedCoverHint.
  ///
  /// In en, this message translates to:
  /// **'A unique cover is generated automatically from the name — editable anytime.'**
  String get playlistSeedCoverHint;

  /// No description provided for @importAnyUrlSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Paste a public Spotify or YouTube / YouTube Music playlist link.'**
  String get importAnyUrlSubtitle;

  /// No description provided for @importAnyUrlHint.
  ///
  /// In en, this message translates to:
  /// **'Spotify or YouTube playlist link...'**
  String get importAnyUrlHint;

  /// No description provided for @importAnyUrlError.
  ///
  /// In en, this message translates to:
  /// **'Paste a Spotify or YouTube playlist link.'**
  String get importAnyUrlError;

  /// No description provided for @addedToPlaylistNamed.
  ///
  /// In en, this message translates to:
  /// **'Added to \"{playlist}\"'**
  String addedToPlaylistNamed(String playlist);

  /// No description provided for @playlistRecLocalSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Local suggestions based on your tracks'**
  String get playlistRecLocalSubtitle;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es', 'pt'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
