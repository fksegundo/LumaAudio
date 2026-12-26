import 'track.dart';

class AiSongSuggestion {
  final String title;
  final String artist;
  final String reason;

  const AiSongSuggestion({
    required this.title,
    required this.artist,
    this.reason = '',
  });

  factory AiSongSuggestion.fromJson(Map<String, dynamic> json) {
    return AiSongSuggestion(
      title: (json['title'] as String? ?? '').trim(),
      artist: (json['artist'] as String? ?? '').trim(),
      reason: (json['reason'] as String? ?? '').trim(),
    );
  }
}

class AiMixModel {
  final String title;
  final String subtitle;
  final String mood;
  final List<TrackModel> tracks;

  const AiMixModel({
    required this.title,
    required this.subtitle,
    required this.mood,
    required this.tracks,
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'subtitle': subtitle,
        'mood': mood,
        'tracks': tracks.map(_trackToJson).toList(),
      };

  factory AiMixModel.fromJson(Map<String, dynamic> json) {
    final rawTracks = json['tracks'] as List? ?? const [];
    return AiMixModel(
      title: json['title'] as String? ?? 'Mix Personalizado',
      subtitle: json['subtitle'] as String? ?? '',
      mood: json['mood'] as String? ?? 'default',
      tracks: rawTracks
          .whereType<Map<String, dynamic>>()
          .map(_trackFromJson)
          .toList(),
    );
  }
}

class AiHomeFeed {
  final String headline;
  final List<AiMixModel> mixes;
  final List<TrackModel> discoverTracks;
  final String modelUsed;
  final DateTime generatedAt;

  const AiHomeFeed({
    required this.headline,
    required this.mixes,
    required this.discoverTracks,
    required this.modelUsed,
    required this.generatedAt,
  });

  Map<String, dynamic> toJson() => {
        'headline': headline,
        'mixes': mixes.map((m) => m.toJson()).toList(),
        'discoverTracks': discoverTracks.map(_trackToJson).toList(),
        'modelUsed': modelUsed,
        'generatedAt': generatedAt.toIso8601String(),
      };

  factory AiHomeFeed.fromJson(Map<String, dynamic> json) {
    final rawMixes = json['mixes'] as List? ?? const [];
    final rawDiscover = json['discoverTracks'] as List? ?? const [];
    return AiHomeFeed(
      headline: json['headline'] as String? ?? 'Feito para você',
      mixes: rawMixes
          .whereType<Map<String, dynamic>>()
          .map(AiMixModel.fromJson)
          .toList(),
      discoverTracks: rawDiscover
          .whereType<Map<String, dynamic>>()
          .map(_trackFromJson)
          .toList(),
      modelUsed: json['modelUsed'] as String? ?? 'openrouter/free',
      generatedAt: DateTime.tryParse(json['generatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

Map<String, dynamic> _trackToJson(TrackModel t) => {
      'id': t.id,
      'title': t.title,
      'artist': t.artist,
      'album': t.album,
      'durationMs': t.durationMs,
      'thumbnailUrl': t.thumbnailUrl,
    };

TrackModel _trackFromJson(Map<String, dynamic> json) => TrackModel(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      artist: json['artist'] as String? ?? '',
      album: json['album'] as String?,
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      thumbnailUrl: json['thumbnailUrl'] as String?,
    );

List<Map<String, dynamic>> encodeTrackList(List<TrackModel> tracks) =>
    tracks.map(_trackToJson).toList();

List<TrackModel> decodeTrackList(List<dynamic> raw) => raw
    .whereType<Map<String, dynamic>>()
    .map(_trackFromJson)
    .where((t) => t.id.isNotEmpty)
    .toList();
