class SpotifyTrackItem {
  final String title;
  final String artist;
  final int durationMs;
  final String? spotifyUri;

  const SpotifyTrackItem({
    required this.title,
    required this.artist,
    this.durationMs = 0,
    this.spotifyUri,
  });

  /// Stable key used for idempotent re-sync across Spotify imports.
  String get stableKey {
    if (spotifyUri != null && spotifyUri!.trim().isNotEmpty) {
      return spotifyUri!.trim();
    }
    return '${title.trim().toLowerCase()}::${artist.trim().toLowerCase()}';
  }
}

class SpotifyPlaylistPayload {
  final String externalId;
  final String name;
  final String? description;
  final String? coverUrl;
  final List<SpotifyTrackItem> tracks;

  const SpotifyPlaylistPayload({
    required this.externalId,
    required this.name,
    this.description,
    this.coverUrl,
    required this.tracks,
  });
}
