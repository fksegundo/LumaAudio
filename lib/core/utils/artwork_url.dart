/// Upgrades low-resolution YouTube Music, YouTube, and Spotify artwork URLs
/// to crisp HD variants suitable for full-screen player and artist hero views.
String? upgradeArtworkUrl(String? url, {int targetSize = 1080}) {
  if (url == null || url.isEmpty) return url;

  // Google CDN (YouTube Music lh3.googleusercontent.com / yt3.ggpht.com)
  if (url.contains('googleusercontent.com') || url.contains('yt3.ggpht.com')) {
    var upgraded = url.replaceAll(
      RegExp(r'=w\d+-h\d+'),
      '=w$targetSize-h$targetSize',
    );
    upgraded = upgraded.replaceAll(RegExp(r'-l\d+'), '-l95');
    upgraded = upgraded.replaceAll(RegExp(r'=s\d+'), '=s$targetSize');
    return upgraded;
  }

  // YouTube video thumbnails
  if (url.contains('i.ytimg.com/vi/') || url.contains('img.youtube.com/vi/')) {
    final targetFile = targetSize >= 600 ? 'maxresdefault.jpg' : 'sddefault.jpg';
    return url.replaceAllMapped(
      RegExp(r'/(default|mqdefault|hqdefault|sddefault)\.jpg(\?.*)?$'),
      (match) => '/$targetFile${match.group(2) ?? ''}',
    );
  }

  // Spotify CDN album covers
  if (url.contains('i.scdn.co/image/')) {
    return url
        .replaceAll('ab67616d00004851', 'ab67616d0000b273')
        .replaceAll('ab67616d00001e02', 'ab67616d0000b273');
  }

  return url;
}

/// Returns the next lower-resolution YouTube thumbnail fallback URL when
/// `maxresdefault.jpg` or `sddefault.jpg` returns 404.
String? artworkFallbackUrl(String? url) {
  if (url == null || url.isEmpty) return null;
  if (url.contains('/maxresdefault.jpg')) {
    return url.replaceFirst('/maxresdefault.jpg', '/sddefault.jpg');
  }
  if (url.contains('/sddefault.jpg')) {
    return url.replaceFirst('/sddefault.jpg', '/hqdefault.jpg');
  }
  return null;
}
