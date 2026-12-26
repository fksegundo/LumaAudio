import 'track.dart';

class AlbumModel {
  final String id; // InnerTube browseId (MPREb_...)
  final String title;
  final String artist;
  final String? year;
  final String? thumbnailUrl;

  const AlbumModel({
    required this.id,
    required this.title,
    required this.artist,
    this.year,
    this.thumbnailUrl,
  });
}

class ArtistModel {
  final String id; // InnerTube browseId (UC...)
  final String name;
  final String? subtitle;
  final String? thumbnailUrl;

  const ArtistModel({
    required this.id,
    required this.name,
    this.subtitle,
    this.thumbnailUrl,
  });
}

class AlbumDetailData {
  final AlbumModel album;
  final List<TrackModel> tracks;

  const AlbumDetailData({required this.album, required this.tracks});
}

class ArtistDetailData {
  final ArtistModel artist;
  final List<TrackModel> topSongs;
  final List<AlbumModel> albums;

  const ArtistDetailData({
    required this.artist,
    required this.topSongs,
    required this.albums,
  });
}
