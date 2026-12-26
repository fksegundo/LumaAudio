import 'dart:math' as math;

import 'package:flutter/material.dart';

enum PlaylistCoverMode { image, icon, mosaic }

enum PlaylistCoverTexture { grain, radial, waves, smooth }

class PlaylistCoverIconOption {
  final String id;
  final IconData icon;
  final List<String> keywords;

  const PlaylistCoverIconOption({
    required this.id,
    required this.icon,
    this.keywords = const [],
  });
}

class PlaylistCoverPalette {
  final String hex;
  final Color primary;
  final Color secondary;

  const PlaylistCoverPalette({
    required this.hex,
    required this.primary,
    required this.secondary,
  });
}

/// Describes how a playlist cover is rendered. Serialized cleanly into
/// `Playlists.coverUrl` without needing a database schema change:
/// - `luma:mosaic` -> 2x2 mosaic of up to 4 track artworks
/// - `luma:icon?icon=bolt&color=EA580C&texture=grain` -> procedural icon cover
/// - `file:///...` or absolute path -> local image file
/// - `https://...` -> remote cover URL
class PlaylistCoverSpec {
  static const String mosaicUri = 'luma:mosaic';
  static const String iconSchemePrefix = 'luma:icon';

  static const List<PlaylistCoverIconOption> icons = [
    PlaylistCoverIconOption(
      id: 'bolt',
      icon: Icons.bolt_rounded,
      keywords: ['workout', 'treino', 'energy', 'energia', 'gym', 'run', 'power'],
    ),
    PlaylistCoverIconOption(
      id: 'flame',
      icon: Icons.local_fire_department_rounded,
      keywords: ['metal', 'rock', 'hard', 'fire', 'fogo', 'heavy', 'punk'],
    ),
    PlaylistCoverIconOption(
      id: 'headphones',
      icon: Icons.headphones_rounded,
      keywords: ['focus', 'foco', 'study', 'estudo', 'lofi', 'lo-fi', 'beats'],
    ),
    PlaylistCoverIconOption(
      id: 'heart',
      icon: Icons.favorite_rounded,
      keywords: ['love', 'amor', 'romantic', 'favorit', 'curtid', 'liked'],
    ),
    PlaylistCoverIconOption(
      id: 'guitar',
      icon: Icons.music_note_rounded,
      keywords: ['acoustic', 'acustico', 'acústico', 'indie', 'folk', 'mpb'],
    ),
    PlaylistCoverIconOption(
      id: 'star',
      icon: Icons.star_rounded,
      keywords: ['top', 'best', 'hits', 'classic', 'melhores', 'gold'],
    ),
    PlaylistCoverIconOption(
      id: 'queue',
      icon: Icons.queue_music_rounded,
      keywords: ['mix', 'playlist', 'radio', 'rádio', 'discover'],
    ),
    PlaylistCoverIconOption(
      id: 'moon',
      icon: Icons.nightlight_round,
      keywords: ['night', 'noite', 'sleep', 'dormir', 'synth', 'midnight', 'drive'],
    ),
    PlaylistCoverIconOption(
      id: 'sun',
      icon: Icons.wb_sunny_rounded,
      keywords: ['morning', 'manha', 'manhã', 'summer', 'verao', 'verão', 'happy'],
    ),
    PlaylistCoverIconOption(
      id: 'mountain',
      icon: Icons.landscape_rounded,
      keywords: ['road', 'trip', 'viagem', 'nature', 'ambient', 'chill'],
    ),
    PlaylistCoverIconOption(
      id: 'waves',
      icon: Icons.waves_rounded,
      keywords: ['mare', 'maré', 'ocean', 'mar', 'azul', 'blue', 'beach', 'surf'],
    ),
    PlaylistCoverIconOption(
      id: 'dumbbell',
      icon: Icons.fitness_center_rounded,
      keywords: ['academia', 'cardio', 'crossfit', 'pump', 'beast'],
    ),
  ];

  static const List<PlaylistCoverPalette> palettes = [
    PlaylistCoverPalette(
      hex: 'DC2626',
      primary: Color(0xFFEA4215),
      secondary: Color(0xFF7F1D1D),
    ),
    PlaylistCoverPalette(
      hex: 'F97316',
      primary: Color(0xFFF97316),
      secondary: Color(0xFF9A3412),
    ),
    PlaylistCoverPalette(
      hex: 'EAB308',
      primary: Color(0xFFEAB308),
      secondary: Color(0xFF854D0E),
    ),
    PlaylistCoverPalette(
      hex: '22C55E',
      primary: Color(0xFF22C55E),
      secondary: Color(0xFF14532D),
    ),
    PlaylistCoverPalette(
      hex: '06B6D4',
      primary: Color(0xFF00D4FF),
      secondary: Color(0xFF0E4F6E),
    ),
    PlaylistCoverPalette(
      hex: '3B82F6',
      primary: Color(0xFF3B82F6),
      secondary: Color(0xFF1E3A8A),
    ),
    PlaylistCoverPalette(
      hex: '8B5CF6',
      primary: Color(0xFF8B5CF6),
      secondary: Color(0xFF4C1D95),
    ),
    PlaylistCoverPalette(
      hex: 'EC4899',
      primary: Color(0xFFEC4899),
      secondary: Color(0xFF831843),
    ),
  ];

  final PlaylistCoverMode mode;
  final String iconId;
  final String colorHex;
  final PlaylistCoverTexture texture;
  final String? imagePathOrUrl;

  const PlaylistCoverSpec({
    required this.mode,
    this.iconId = 'bolt',
    this.colorHex = '06B6D4',
    this.texture = PlaylistCoverTexture.grain,
    this.imagePathOrUrl,
  });

  PlaylistCoverIconOption get iconOption => icons.firstWhere(
        (i) => i.id == iconId,
        orElse: () => icons.first,
      );

  PlaylistCoverPalette get palette => palettes.firstWhere(
        (p) => p.hex.toUpperCase() == colorHex.toUpperCase(),
        orElse: () => palettes[4],
      );

  PlaylistCoverSpec copyWith({
    PlaylistCoverMode? mode,
    String? iconId,
    String? colorHex,
    PlaylistCoverTexture? texture,
    String? imagePathOrUrl,
  }) {
    return PlaylistCoverSpec(
      mode: mode ?? this.mode,
      iconId: iconId ?? this.iconId,
      colorHex: colorHex ?? this.colorHex,
      texture: texture ?? this.texture,
      imagePathOrUrl: imagePathOrUrl ?? this.imagePathOrUrl,
    );
  }

  /// Serializes this spec to a string storable in `Playlists.coverUrl`.
  String toStorageUri() {
    switch (mode) {
      case PlaylistCoverMode.mosaic:
        return mosaicUri;
      case PlaylistCoverMode.icon:
        return '$iconSchemePrefix?icon=$iconId&color=$colorHex&texture=${texture.name}';
      case PlaylistCoverMode.image:
        return imagePathOrUrl ?? mosaicUri;
    }
  }

  /// Parses a stored `Playlists.coverUrl` string, falling back to mosaic
  /// (when tracks exist) or a deterministic name-seeded icon cover.
  static PlaylistCoverSpec parse(
    String? rawCoverUrl, {
    required String playlistName,
    bool hasTrackArtwork = false,
  }) {
    final trimmed = rawCoverUrl?.trim() ?? '';
    if (trimmed.isEmpty) {
      if (hasTrackArtwork) {
        return fromNameSeed(playlistName).copyWith(mode: PlaylistCoverMode.mosaic);
      }
      return fromNameSeed(playlistName);
    }

    if (trimmed == mosaicUri) {
      return fromNameSeed(playlistName).copyWith(mode: PlaylistCoverMode.mosaic);
    }

    if (trimmed.startsWith(iconSchemePrefix)) {
      final uri = Uri.tryParse(trimmed);
      final iconId = uri?.queryParameters['icon'] ?? 'bolt';
      final colorHex = uri?.queryParameters['color'] ?? '06B6D4';
      final textureName = uri?.queryParameters['texture'] ?? 'grain';
      final texture = PlaylistCoverTexture.values.firstWhere(
        (t) => t.name == textureName,
        orElse: () => PlaylistCoverTexture.grain,
      );
      return PlaylistCoverSpec(
        mode: PlaylistCoverMode.icon,
        iconId: iconId,
        colorHex: colorHex,
        texture: texture,
      );
    }

    return fromNameSeed(playlistName).copyWith(
      mode: PlaylistCoverMode.image,
      imagePathOrUrl: trimmed,
    );
  }

  /// Deterministically generates a rich procedural cover using [playlistName]
  /// as a seed (with smart keyword hints for icons and palettes).
  static PlaylistCoverSpec fromNameSeed(String playlistName) {
    final normalized = playlistName.trim().toLowerCase();
    var hash = 0x811c9dc5;
    for (final code in normalized.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0x7FFFFFFF;
    }

    // Try keyword match first for expressive icon defaults.
    String? matchedIcon;
    for (final option in icons) {
      for (final kw in option.keywords) {
        if (normalized.contains(kw)) {
          matchedIcon = option.id;
          break;
        }
      }
      if (matchedIcon != null) break;
    }

    final iconId = matchedIcon ?? icons[hash % icons.length].id;
    final palette = palettes[(hash >> 4) % palettes.length];
    final texture =
        PlaylistCoverTexture.values[(hash >> 8) % PlaylistCoverTexture.values.length];

    return PlaylistCoverSpec(
      mode: PlaylistCoverMode.icon,
      iconId: iconId,
      colorHex: palette.hex,
      texture: texture,
    );
  }

  /// Deterministic pseudo-random generator for procedural grain/waves painters.
  static math.Random seededRandom(String seedKey) {
    var h = 2166136261;
    for (final c in seedKey.codeUnits) {
      h ^= c;
      h = (h * 16777619) & 0x7FFFFFFF;
    }
    return math.Random(h);
  }
}
