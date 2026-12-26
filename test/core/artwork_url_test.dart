import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/utils/artwork_url.dart';

void main() {
  group('upgradeArtworkUrl', () {
    test('returns null or empty unchanged', () {
      expect(upgradeArtworkUrl(null), isNull);
      expect(upgradeArtworkUrl(''), isEmpty);
    });

    test('upgrades Google lh3 and yt3 thumbnails to target size and quality', () {
      const lh3 =
          'https://lh3.googleusercontent.com/abc123=w60-h60-l90-rj';
      expect(
        upgradeArtworkUrl(lh3, targetSize: 1080),
        'https://lh3.googleusercontent.com/abc123=w1080-h1080-l95-rj',
      );
      expect(
        upgradeArtworkUrl(lh3, targetSize: 320),
        'https://lh3.googleusercontent.com/abc123=w320-h320-l95-rj',
      );

      const yt3 = 'https://yt3.ggpht.com/xyz=s120-c-k-c0x00ffffff-no-rj';
      expect(
        upgradeArtworkUrl(yt3, targetSize: 1080),
        'https://yt3.ggpht.com/xyz=s1080-c-k-c0x00ffffff-no-rj',
      );
    });

    test('upgrades YouTube video thumbnails preserving query string', () {
      const yt = 'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg?sqp=123';
      expect(
        upgradeArtworkUrl(yt, targetSize: 1080),
        'https://i.ytimg.com/vi/dQw4w9WgXcQ/maxresdefault.jpg?sqp=123',
      );
      expect(
        upgradeArtworkUrl(yt, targetSize: 320),
        'https://i.ytimg.com/vi/dQw4w9WgXcQ/sddefault.jpg?sqp=123',
      );

      const ytAlt = 'https://img.youtube.com/vi/abc/mqdefault.jpg';
      expect(
        upgradeArtworkUrl(ytAlt, targetSize: 1080),
        'https://img.youtube.com/vi/abc/maxresdefault.jpg',
      );
    });

    test('upgrades Spotify album covers to largest variant', () {
      const small = 'https://i.scdn.co/image/ab67616d000048511234567890abcdef';
      const medium = 'https://i.scdn.co/image/ab67616d00001e021234567890abcdef';
      expect(
        upgradeArtworkUrl(small),
        'https://i.scdn.co/image/ab67616d0000b2731234567890abcdef',
      );
      expect(
        upgradeArtworkUrl(medium),
        'https://i.scdn.co/image/ab67616d0000b2731234567890abcdef',
      );
    });
  });

  group('artworkFallbackUrl', () {
    test('steps down from maxresdefault -> sddefault -> hqdefault -> null', () {
      const maxRes = 'https://i.ytimg.com/vi/dQw4w9WgXcQ/maxresdefault.jpg';
      final sd = artworkFallbackUrl(maxRes);
      expect(sd, 'https://i.ytimg.com/vi/dQw4w9WgXcQ/sddefault.jpg');
      final hq = artworkFallbackUrl(sd);
      expect(hq, 'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg');
      expect(artworkFallbackUrl(hq), isNull);
    });

    test('returns null for non-youtube URLs', () {
      expect(
        artworkFallbackUrl('https://lh3.googleusercontent.com/abc=w1080-h1080'),
        isNull,
      );
      expect(artworkFallbackUrl(null), isNull);
    });
  });
}
