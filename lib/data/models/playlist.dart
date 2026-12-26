enum PlaylistSourceType {
  local,
  spotify,
  youtube;

  static PlaylistSourceType fromString(String value) {
    return PlaylistSourceType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => PlaylistSourceType.local,
    );
  }
}

class PlaylistModel {
  final String id;
  final String name;
  final String? description;
  final String? coverUrl;
  final PlaylistSourceType sourceType;
  final String? externalSourceId;
  final bool keepOffline;
  final DateTime? lastSyncedAt;
  final DateTime createdAt;
  final int trackCount;

  const PlaylistModel({
    required this.id,
    required this.name,
    this.description,
    this.coverUrl,
    this.sourceType = PlaylistSourceType.local,
    this.externalSourceId,
    this.keepOffline = false,
    this.lastSyncedAt,
    required this.createdAt,
    this.trackCount = 0,
  });

  bool get isSpotify => sourceType == PlaylistSourceType.spotify;
}
