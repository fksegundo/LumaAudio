import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/models/playlist_cover.dart';
import 'track_tile.dart';

/// Renders any playlist cover consistently across Desktop & Mobile:
/// - Custom procedural icon cover with color + texture
/// - 2x2 Mosaic of up to 4 album covers from the playlist
/// - Local image file (`file://` or absolute path)
/// - Remote image URL (`https://...`)
class PlaylistCoverWidget extends StatelessWidget {
  final String? coverUrl;
  final String playlistName;
  final List<String> mosaicTrackUrls;
  final double size;
  final double radius;
  final PlaylistCoverSpec? specOverride;

  const PlaylistCoverWidget({
    super.key,
    required this.coverUrl,
    required this.playlistName,
    this.mosaicTrackUrls = const [],
    this.size = 56,
    this.radius = 10,
    this.specOverride,
  });

  @override
  Widget build(BuildContext context) {
    final validMosaic = mosaicTrackUrls
        .where((u) => u.trim().isNotEmpty)
        .toSet()
        .take(4)
        .toList();

    final spec = specOverride ??
        PlaylistCoverSpec.parse(
          coverUrl,
          playlistName: playlistName,
          hasTrackArtwork: validMosaic.isNotEmpty,
        );

    Widget content;
    switch (spec.mode) {
      case PlaylistCoverMode.image:
        content = _buildImageCover(spec, validMosaic);
      case PlaylistCoverMode.mosaic:
        if (validMosaic.isNotEmpty) {
          content = _buildMosaic(validMosaic);
        } else {
          content = _buildIconCover(spec);
        }
      case PlaylistCoverMode.icon:
        content = _buildIconCover(spec);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: content,
      ),
    );
  }

  Widget _buildImageCover(
    PlaylistCoverSpec spec,
    List<String> fallbackMosaic,
  ) {
    final src = spec.imagePathOrUrl ?? '';
    if (src.startsWith('http://') || src.startsWith('https://')) {
      return TrackArtwork(url: src, size: size, radius: 0);
    }

    final filePath = src.startsWith('file://')
        ? Uri.tryParse(src)?.toFilePath() ?? src.replaceFirst('file://', '')
        : src;
    final file = File(filePath);
    if (filePath.isNotEmpty && file.existsSync()) {
      return Image.file(
        file,
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, _, _) => fallbackMosaic.isNotEmpty
            ? _buildMosaic(fallbackMosaic)
            : _buildIconCover(spec),
      );
    }

    return fallbackMosaic.isNotEmpty
        ? _buildMosaic(fallbackMosaic)
        : _buildIconCover(spec);
  }

  Widget _buildMosaic(List<String> urls) {
    if (urls.length == 1) {
      return TrackArtwork(url: urls.first, size: size, radius: 0);
    }
    if (urls.length == 2 || urls.length == 3) {
      return Row(
        children: [
          Expanded(
            child: TrackArtwork(
              url: urls[0],
              size: double.infinity,
              radius: 0,
            ),
          ),
          Expanded(
            child: urls.length == 2
                ? TrackArtwork(
                    url: urls[1],
                    size: double.infinity,
                    radius: 0,
                  )
                : Column(
                    children: [
                      Expanded(
                        child: TrackArtwork(
                          url: urls[1],
                          size: double.infinity,
                          radius: 0,
                        ),
                      ),
                      Expanded(
                        child: TrackArtwork(
                          url: urls[2],
                          size: double.infinity,
                          radius: 0,
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      );
    }

    // 4-tile 2x2 mosaic
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: TrackArtwork(
                  url: urls[0],
                  size: double.infinity,
                  radius: 0,
                ),
              ),
              Expanded(
                child: TrackArtwork(
                  url: urls[1],
                  size: double.infinity,
                  radius: 0,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: TrackArtwork(
                  url: urls[2],
                  size: double.infinity,
                  radius: 0,
                ),
              ),
              Expanded(
                child: TrackArtwork(
                  url: urls[3],
                  size: double.infinity,
                  radius: 0,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildIconCover(PlaylistCoverSpec spec) {
    final palette = spec.palette;
    final iconSize = (size.isFinite ? size * 0.48 : 64.0).clamp(16.0, 120.0);
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [palette.primary, palette.secondary],
            ),
          ),
        ),
        CustomPaint(
          painter: _CoverTexturePainter(
            texture: spec.texture,
            seedKey: '${spec.iconId}_${spec.colorHex}_${spec.texture.name}',
          ),
        ),
        Center(
          child: Icon(
            spec.iconOption.icon,
            size: iconSize,
            color: const Color(0xFFFDF6E7),
            shadows: const [
              Shadow(
                color: Color(0x66000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CoverTexturePainter extends CustomPainter {
  final PlaylistCoverTexture texture;
  final String seedKey;

  const _CoverTexturePainter({
    required this.texture,
    required this.seedKey,
  });

  @override
  void paint(Canvas canvas, Size size) {
    switch (texture) {
      case PlaylistCoverTexture.grain:
        final rng = PlaylistCoverSpec.seededRandom(seedKey);
        final dotCount = (size.width * size.height / 70).clamp(90, 650).toInt();
        final lightPaint = Paint()..color = Colors.white.withValues(alpha: 0.08);
        final darkPaint = Paint()..color = Colors.black.withValues(alpha: 0.14);
        for (var i = 0; i < dotCount; i++) {
          final dx = rng.nextDouble() * size.width;
          final dy = rng.nextDouble() * size.height;
          final r = 0.6 + rng.nextDouble() * 1.4;
          canvas.drawCircle(Offset(dx, dy), r, i.isEven ? lightPaint : darkPaint);
        }
        // Subtle vignette
        final vignette = Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.transparent,
              Colors.black.withValues(alpha: 0.32),
            ],
            stops: const [0.55, 1.0],
          ).createShader(Offset.zero & size);
        canvas.drawRect(Offset.zero & size, vignette);
      case PlaylistCoverTexture.radial:
        final glow = Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.35),
            radius: 0.95,
            colors: [
              Colors.white.withValues(alpha: 0.24),
              Colors.transparent,
              Colors.black.withValues(alpha: 0.28),
            ],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(Offset.zero & size);
        canvas.drawRect(Offset.zero & size, glow);
      case PlaylistCoverTexture.waves:
        final wavePaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.13)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (size.width * 0.025).clamp(1.2, 4.0);
        for (var w = 0; w < 4; w++) {
          final path = Path();
          final yBase = size.height * (0.25 + w * 0.18);
          path.moveTo(0, yBase);
          for (var x = 0.0; x <= size.width; x += size.width / 16) {
            final y = yBase +
                math.sin((x / size.width) * math.pi * 2 + w) *
                    (size.height * 0.06);
            path.lineTo(x, y);
          }
          canvas.drawPath(path, wavePaint);
        }
      case PlaylistCoverTexture.smooth:
        final sheen = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: 0.12),
              Colors.transparent,
              Colors.black.withValues(alpha: 0.2),
            ],
          ).createShader(Offset.zero & size);
        canvas.drawRect(Offset.zero & size, sheen);
    }
  }

  @override
  bool shouldRepaint(covariant _CoverTexturePainter oldDelegate) =>
      oldDelegate.texture != texture || oldDelegate.seedKey != seedKey;
}
