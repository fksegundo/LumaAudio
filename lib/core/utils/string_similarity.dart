const Map<String, String> _diacriticsMap = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
  'ç': 'c', 'ñ': 'n', 'ý': 'y', 'ÿ': 'y',
};

const List<String> _variantKeywords = [
  'live',
  'ao vivo',
  'remix',
  'cover',
  'karaoke',
  'sped up',
  'slowed',
  'reverb',
  '8d',
  'acoustic',
  'acustico',
  'instrumental',
  'nightcore',
  'parody',
];

final RegExp _featRegex = RegExp(
  r'[\(\[]\s*(?:feat\.?|ft\.?|featuring|with|part\.?)\b[^\)\]]*[\)\]]',
  caseSensitive: false,
);

final RegExp _noiseBracketRegex = RegExp(
  r'[\(\[]\s*(?:official(?:\s+(?:music\s+)?video|\s+audio|\s+lyric(?:\s+video)?|\s+visualizer)?|'
  r'video\s+oficial|clipe\s+oficial|audio\s+oficial|lyric(?:\s+video)?|lyrics|letra|'
  r'hd|hq|4k|remaster(?:ed)?(?:\s+\d{4})?|\d{4}\s+remaster(?:ed)?|radio\s+edit|'
  r'explicit|clean|version|album\s+version|single\s+version)\s*[\)\]]',
  caseSensitive: false,
);

final RegExp _remasterSuffixRegex = RegExp(
  r'\s*[-–—]\s*(?:remaster(?:ed)?(?:\s+\d{4})?|\d{4}\s+remaster(?:ed)?|'
  r'radio\s+edit|single\s+version|album\s+version|official\s+(?:audio|video)|'
  r'bonus\s+track|deluxe\s+edition).*$',
  caseSensitive: false,
);

final RegExp _nonAlnumRegex = RegExp(r'[^a-z0-9\s]');
final RegExp _multiSpaceRegex = RegExp(r'\s+');

String stripDiacritics(String input) {
  final buffer = StringBuffer();
  for (final rune in input.toLowerCase().runes) {
    final char = String.fromCharCode(rune);
    buffer.write(_diacriticsMap[char] ?? char);
  }
  return buffer.toString();
}

String normalizeTrackTitle(String title) {
  var value = stripDiacritics(title);
  value = value.replaceAll(_featRegex, ' ');
  value = value.replaceAll(_noiseBracketRegex, ' ');
  value = value.replaceAll(_remasterSuffixRegex, ' ');
  value = value.replaceAll(RegExp(r'\s+(?:feat\.?|ft\.?|featuring)\s+.*$'), ' ');
  value = value.replaceAll(_nonAlnumRegex, ' ');
  value = value.replaceAll(_multiSpaceRegex, ' ').trim();
  return value;
}

String normalizeArtistName(String artist) {
  var value = stripDiacritics(artist);
  // Remove YouTube auto-generated "- Topic" suffix.
  value = value.replaceAll(RegExp(r'\s*[-–—]\s*topic\s*$'), '');
  value = value.replaceAll(RegExp(r'\bvevo\b'), '');
  value = value.replaceAll(_nonAlnumRegex, ' ');
  value = value.replaceAll(_multiSpaceRegex, ' ').trim();
  return value;
}

String extractPrimaryArtist(String artist) {
  final parts = artist.split(RegExp(r',|;|&|\bfeat\.?\b|\bft\.?\b', caseSensitive: false));
  final primary = parts.isNotEmpty ? parts.first.trim() : artist.trim();
  return normalizeArtistName(primary);
}

bool hasUnwantedVariant(String candidateTitle, String sourceTitle) {
  final candidateNorm = stripDiacritics(candidateTitle);
  final sourceNorm = stripDiacritics(sourceTitle);

  for (final keyword in _variantKeywords) {
    final pattern = RegExp(r'\b' + RegExp.escape(keyword) + r'\b');
    if (pattern.hasMatch(candidateNorm) && !pattern.hasMatch(sourceNorm)) {
      return true;
    }
  }
  return false;
}

/// Computes Sørensen–Dice bigram coefficient combined with token Jaccard
/// overlap so short titles and reordered words both score accurately.
double diceCoefficient(String a, String b) {
  final s1 = a.trim().toLowerCase();
  final s2 = b.trim().toLowerCase();

  if (s1.isEmpty && s2.isEmpty) return 1.0;
  if (s1.isEmpty || s2.isEmpty) return 0.0;
  if (s1 == s2) return 1.0;

  double bigramScore;
  if (s1.length < 2 || s2.length < 2) {
    bigramScore = s1 == s2 ? 1.0 : 0.0;
  } else {
    final bigrams1 = <String, int>{};
    for (var i = 0; i < s1.length - 1; i++) {
      final gram = s1.substring(i, i + 2);
      bigrams1[gram] = (bigrams1[gram] ?? 0) + 1;
    }
    var intersection = 0;
    for (var i = 0; i < s2.length - 1; i++) {
      final gram = s2.substring(i, i + 2);
      final count = bigrams1[gram] ?? 0;
      if (count > 0) {
        bigrams1[gram] = count - 1;
        intersection++;
      }
    }
    bigramScore = (2.0 * intersection) / ((s1.length - 1) + (s2.length - 1));
  }

  final tokens1 = s1.split(_multiSpaceRegex).where((t) => t.isNotEmpty).toSet();
  final tokens2 = s2.split(_multiSpaceRegex).where((t) => t.isNotEmpty).toSet();
  final unionSize = tokens1.union(tokens2).length;
  final tokenJaccard = unionSize == 0
      ? 0.0
      : tokens1.intersection(tokens2).length / unionSize;

  return (bigramScore * 0.65 + tokenJaccard * 0.35).clamp(0.0, 1.0);
}

double computeMatchScore({
  required String sourceTitle,
  required String sourceArtist,
  required int sourceDurationMs,
  required String candidateTitle,
  required String candidateArtist,
  required int candidateDurationMs,
}) {
  final normSourceTitle = normalizeTrackTitle(sourceTitle);
  final normCandidateTitle = normalizeTrackTitle(candidateTitle);
  final titleScore = diceCoefficient(normSourceTitle, normCandidateTitle);

  final normSourceArtist = extractPrimaryArtist(sourceArtist);
  final normCandidateArtist = normalizeArtistName(candidateArtist);
  var artistScore = diceCoefficient(normSourceArtist, normCandidateArtist);
  if (normSourceArtist.isNotEmpty && normCandidateArtist.contains(normSourceArtist)) {
    artistScore = artistScore < 0.9 ? 0.9 : artistScore;
  }

  double durationScore = 0.6;
  if (sourceDurationMs > 0 && candidateDurationMs > 0) {
    final diffSec = (sourceDurationMs - candidateDurationMs).abs() / 1000.0;
    if (diffSec <= 5) {
      durationScore = 1.0;
    } else if (diffSec <= 15) {
      durationScore = 0.6;
    } else {
      durationScore = 0.1;
    }
  }

  var score = (titleScore * 0.45) + (artistScore * 0.35) + (durationScore * 0.20);
  if (hasUnwantedVariant(candidateTitle, sourceTitle)) {
    score -= 0.25;
  }

  return score.clamp(0.0, 1.0);
}
