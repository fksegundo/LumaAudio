import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/data/sources/lyrics_client.dart';
import 'package:luma_audio/services/audio/crossfade.dart';
import 'package:luma_audio/services/lyrics_translation.dart';

void main() {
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
}
