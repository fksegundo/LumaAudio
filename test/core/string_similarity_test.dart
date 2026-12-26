import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/utils/string_similarity.dart';

void main() {
  group('normalizeTrackTitle', () {
    test('strips feat, official video, remaster suffixes, and accents', () {
      expect(
        normalizeTrackTitle('Blinding Lights (Official Video)'),
        'blinding lights',
      );
      expect(
        normalizeTrackTitle('Tempo Perdido - Remastered 2006'),
        'tempo perdido',
      );
      expect(
        normalizeTrackTitle('Sway (feat. Artist B) [Official Audio]'),
        'sway',
      );
      expect(
        normalizeTrackTitle('Garota de Ipanema - Radio Edit'),
        'garota de ipanema',
      );
      expect(
        normalizeTrackTitle('Ação & Emoção (Lyrics)'),
        'acao emocao',
      );
    });
  });

  group('hasUnwantedVariant', () {
    test('flags live, remix, cover when absent in source title', () {
      expect(
        hasUnwantedVariant('Bohemian Rhapsody (Live at Wembley)', 'Bohemian Rhapsody'),
        isTrue,
      );
      expect(
        hasUnwantedVariant('Blinding Lights (Remix)', 'Blinding Lights'),
        isTrue,
      );
      expect(
        hasUnwantedVariant('Everlong (Acoustic Cover)', 'Everlong'),
        isTrue,
      );
      expect(
        hasUnwantedVariant('Hotel California (Live)', 'Hotel California (Live)'),
        isFalse,
      );
      expect(
        hasUnwantedVariant('Blinding Lights (Official Audio)', 'Blinding Lights'),
        isFalse,
      );
    });
  });

  group('computeMatchScore', () {
    test('prefers studio match over live or wrong duration', () {
      final studio = computeMatchScore(
        sourceTitle: 'Blinding Lights',
        sourceArtist: 'The Weeknd',
        sourceDurationMs: 200000,
        candidateTitle: 'Blinding Lights',
        candidateArtist: 'The Weeknd - Topic',
        candidateDurationMs: 201000,
      );
      final live = computeMatchScore(
        sourceTitle: 'Blinding Lights',
        sourceArtist: 'The Weeknd',
        sourceDurationMs: 200000,
        candidateTitle: 'Blinding Lights (Live)',
        candidateArtist: 'The Weeknd',
        candidateDurationMs: 245000,
      );

      expect(studio, greaterThan(0.95));
      expect(live, lessThan(0.70));
      expect(studio, greaterThan(live));
    });
  });
}
