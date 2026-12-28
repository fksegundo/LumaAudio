import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/data/sources/lyrics_client.dart';
import 'package:luma_audio/services/audio/crossfade.dart';
import 'package:luma_audio/services/audio/stream_recovery.dart';
import 'package:luma_audio/services/lyrics_translation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'crossfade preserves power, reaches both endpoints and clamps overshoot',
    () {
      expect(crossfadeGains(-1).incoming, 0);
      expect(crossfadeGains(2).outgoing, closeTo(0, 1e-8));
      for (var i = 0; i <= 100; i++) {
        final g = crossfadeGains(i / 100);
        expect(
          g.outgoing * g.outgoing + g.incoming * g.incoming,
          closeTo(1, 1e-8),
        );
      }
      final half = crossfadeGains(0.5);
      expect(half.incoming, closeTo(half.outgoing, 1e-8));
    },
  );

  test('endedEarly detects truncated streams only well before the end', () {
    expect(
      endedEarly(const Duration(seconds: 60), const Duration(seconds: 200)),
      isTrue,
    );
    expect(
      endedEarly(const Duration(seconds: 198), const Duration(seconds: 200)),
      isFalse,
    );
    expect(endedEarly(const Duration(seconds: 60), null), isFalse);
    expect(
      endedEarly(const Duration(seconds: 5), const Duration(seconds: 10)),
      isFalse,
    );
  });

  test('short tracks cap the overlap and the off setting stays off', () {
    const short = Duration(seconds: 4);
    const long = Duration(minutes: 2);
    expect(overlapMs(12, short, long), 2000);
    expect(overlapMs(12, long, short), 2000);
    expect(overlapMs(0, long, null), 0);
    expect(overlapMs(6, long, long), 6000);
  });

  test(
    'translated LRC skips unmatched lines and keeps the closest timestamp',
    () {
      final original = LyricsClient.parseLrc(
        '[00:01.00]A\n[00:01.55]B\n[00:04.00]C\n[00:06.00]D',
      );
      final second = LyricsClient.parseLrc('[00:01.53]Two\n[00:06.04]Four');
      expect(alignSubtitles(original, second), ['', 'Two', '', 'Four']);
      expect(alignSubtitles(original, []), ['', '', '', '']);
    },
  );

  test(
    'direct translation preserves repeated lines and empty breaks',
    () async {
      final dio = Dio();
      addTearDown(dio.close);
      final requests = <String>[];
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options.queryParameters['q'] as String);
            expect(options.uri.host, 'api.mymemory.translated.net');
            expect(options.queryParameters['langpair'], 'en|pt');
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'responseStatus': 200,
                  'responseData': {'translatedText': 'Bom dia!\nAté breve!'},
                },
              ),
            );
          },
        ),
      );
      final result = await translateLyrics(
        [
          const LyricLine(
            timestamp: Duration.zero,
            text: 'Good morning, how are you doing today?',
          ),
          const LyricLine(timestamp: Duration(seconds: 1), text: ''),
          const LyricLine(
            timestamp: Duration(seconds: 2),
            text: 'I will see you soon, have a nice day!',
          ),
          const LyricLine(
            timestamp: Duration(seconds: 3),
            text: 'Good morning, how are you doing today?',
          ),
        ],
        'pt',
        () => false,
        dio: dio,
      );
      expect(result, ['Bom dia!', '', 'Até breve!', 'Bom dia!']);
      expect(requests, hasLength(1));
    },
  );
}
