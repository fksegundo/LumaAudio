import 'dart:io' show Platform;
import 'dart:ui' show PlatformDispatcher;

typedef YouTubeLocaleResolver = ({String hl, String gl}) Function();

/// Resolves YouTube InnerTube `hl` (language) and `gl` (region) parameters
/// from an optional app locale override and the device's system locale.
({String hl, String gl}) resolveYouTubeLocale({String? localeOverride}) {
  final override = localeOverride?.trim().toLowerCase();
  final system = _readSystemLocale();

  final hl = (override != null && override.isNotEmpty && override != 'system')
      ? override
      : (system.hl.isNotEmpty ? system.hl : 'en');

  final gl = system.gl.isNotEmpty ? system.gl : _defaultRegionForLanguage(hl);
  return (hl: hl, gl: gl);
}

({String hl, String gl}) _readSystemLocale() {
  try {
    final locale = PlatformDispatcher.instance.locale;
    final lang = locale.languageCode.trim().toLowerCase();
    final country = (locale.countryCode ?? '').trim().toUpperCase();
    if (lang.isNotEmpty && lang != 'und') {
      return (hl: lang, gl: country);
    }
  } catch (_) {
    // Fallback to Platform.localeName below.
  }

  try {
    final raw = Platform.localeName.split('.').first;
    final parts = raw.split(RegExp(r'[_-]'));
    final lang = parts.isNotEmpty ? parts.first.trim().toLowerCase() : '';
    final country = parts.length >= 2 ? parts[1].trim().toUpperCase() : '';
    if (lang.isNotEmpty && lang != 'c' && lang != 'posix') {
      return (hl: lang, gl: country);
    }
  } catch (_) {
    // Ignore unsupported platform locale lookups.
  }

  return (hl: 'en', gl: 'US');
}

String _defaultRegionForLanguage(String hl) {
  return switch (hl) {
    'pt' => 'BR',
    'es' => 'ES',
    'fr' => 'FR',
    'de' => 'DE',
    'it' => 'IT',
    'ja' => 'JP',
    'ko' => 'KR',
    _ => 'US',
  };
}
