import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/data/sources/lyrics_client.dart';

void main() {
  test('parseLrc parses mm:ss.xx, mm:ss.xxx, and multi-timestamp lines', () {
    const lrc = '''
[00:12.50]First line
[00:20.125]Second line
[00:30.00][01:05.00]Chorus
[ti:Ignored metadata]
''';
    final lines = LyricsClient.parseLrc(lrc);
    expect(lines, hasLength(4));
    expect(lines[0].text, 'First line');
    expect(lines[0].timestamp, const Duration(seconds: 12, milliseconds: 500));
    expect(lines[1].timestamp, const Duration(seconds: 20, milliseconds: 125));
    expect(lines[2].text, 'Chorus');
    expect(lines[2].timestamp, const Duration(seconds: 30));
    expect(lines[3].text, 'Chorus');
    expect(lines[3].timestamp, const Duration(minutes: 1, seconds: 5));
  });

  test('activeLineIndexAt tracks current karaoke line accurately', () {
    final data = LyricsData(
      syncedLines: LyricsClient.parseLrc('''
[00:05.00]Line A
[00:10.00]Line B
[00:20.00]Line C
'''),
    );
    expect(data.activeLineIndexAt(const Duration(seconds: 2)), 0);
    expect(data.activeLineIndexAt(const Duration(seconds: 5)), 0);
    expect(data.activeLineIndexAt(const Duration(seconds: 12)), 1);
    expect(data.activeLineIndexAt(const Duration(seconds: 25)), 2);
  });
}
