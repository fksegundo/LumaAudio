import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/data/sources/spotify_playlist_source.dart';

void main() {
  group('SpotifyPlaylistSource.extractPlaylistId', () {
    test('supports open.spotify URL, URI, and raw ID', () {
      expect(
        SpotifyPlaylistSource.extractPlaylistId(
          'https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M?si=abc123',
        ),
        '37i9dQZF1DXcBWIGoYBM5M',
      );
      expect(
        SpotifyPlaylistSource.extractPlaylistId(
          'spotify:playlist:37i9dQZF1DXcBWIGoYBM5M',
        ),
        '37i9dQZF1DXcBWIGoYBM5M',
      );
      expect(
        SpotifyPlaylistSource.extractPlaylistId('37i9dQZF1DXcBWIGoYBM5M'),
        '37i9dQZF1DXcBWIGoYBM5M',
      );
      expect(
        SpotifyPlaylistSource.extractPlaylistId('https://example.com/nope'),
        isNull,
      );
    });
  });

  group('SpotifyPlaylistSource.parseEmbedHtml', () {
    test('extracts playlist metadata and tracks from __NEXT_DATA__', () {
      final data = {
        'props': {
          'pageProps': {
            'state': {
              'data': {
                'entity': {
                  'name': 'Rock Brasil',
                  'description': 'Clássicos nacionais',
                  'coverArt': {
                    'sources': [
                      {'url': 'https://i.scdn.co/image/cover123'},
                    ],
                  },
                  'trackList': [
                    {
                      'title': 'Tempo Perdido',
                      'subtitle': 'Legião\u00A0Urbana',
                      'duration': 302000,
                      'uri': 'spotify:track:aaa111',
                    },
                    {
                      'title': 'Anna Júlia',
                      'subtitle': 'Los Hermanos',
                      'duration': 213000,
                      'uri': 'spotify:track:bbb222',
                    },
                  ],
                },
              },
            },
          },
        },
      };
      final html =
          '<html><body><script id="__NEXT_DATA__" type="application/json">${jsonEncode(data)}</script></body></html>';

      final payload = SpotifyPlaylistSource.parseEmbedHtml(html, 'abc1234567890123456789');

      expect(payload.externalId, 'spotify:playlist:abc1234567890123456789');
      expect(payload.name, 'Rock Brasil');
      expect(payload.coverUrl, 'https://i.scdn.co/image/cover123');
      expect(payload.tracks, hasLength(2));
      expect(payload.tracks[0].title, 'Tempo Perdido');
      expect(payload.tracks[0].artist, 'Legião Urbana');
      expect(payload.tracks[0].durationMs, 302000);
      expect(payload.tracks[0].stableKey, 'spotify:track:aaa111');
    });
  });

  group('SpotifyPlaylistSource.parseCsvExport', () {
    test('parses Exportify CSV with ms duration', () {
      const csv = '''
Track URI,Track Name,Artist Name(s),Duration (ms)
spotify:track:1,"Blinding Lights","The Weeknd",200040
spotify:track:2,"Starboy","The Weeknd;Daft Punk",230453
''';
      final source = SpotifyPlaylistSource();
      final payload = source.parseCsvExport(csv, 'My Favs');

      expect(payload.name, 'My Favs');
      expect(payload.tracks, hasLength(2));
      expect(payload.tracks[0].title, 'Blinding Lights');
      expect(payload.tracks[0].durationMs, 200040);
      expect(payload.tracks[1].artist, 'The Weeknd, Daft Punk');
      expect(payload.tracks[1].stableKey, 'spotify:track:2');
    });

    test('parses TuneMyMusic CSV with mm:ss duration', () {
      const csv = '''
Title,Artist,Duration
"Everlong","Foo Fighters","4:10"
''';
      final source = SpotifyPlaylistSource();
      final payload = source.parseCsvExport(csv, 'Gym');

      expect(payload.tracks, hasLength(1));
      expect(payload.tracks.first.title, 'Everlong');
      expect(payload.tracks.first.durationMs, 250000);
    });
  });
}
