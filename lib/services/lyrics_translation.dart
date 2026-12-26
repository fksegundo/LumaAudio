import 'dart:io';

import 'package:google_mlkit_language_id/google_mlkit_language_id.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';

import '../data/sources/lyrics_client.dart';

/// Both LRC files are sorted. Never shift every subsequent subtitle when
/// a translation omits a verse or an instrumental break.
List<String> alignSubtitles(List<LyricLine> lines, List<LyricLine> translated) {
  var j = 0;
  return List.generate(lines.length, (i) {
    int distance(int k) =>
        (translated[k].timestamp - lines[i].timestamp).inMilliseconds.abs();
    while (j + 1 < translated.length && distance(j + 1) < distance(j)) {
      j++;
    }
    if (j == translated.length || distance(j) > 700) return '';
    if (i + 1 < lines.length &&
        (translated[j].timestamp - lines[i + 1].timestamp).inMilliseconds
                .abs() <
            distance(j)) {
      return '';
    }
    return translated[j++].text;
  });
}

class SameLanguage implements Exception {}

Future<List<String>> translateOnDevice(
  List<LyricLine> lines,
  String targetCode,
  bool Function() cancelled, {
  String? sourceCode,
}) async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    throw UnsupportedError(
      'On-device lyrics translation is currently available on Android and iOS.',
    );
  }
  var detected = sourceCode;
  if (detected == null) {
    final detector = LanguageIdentifier(confidenceThreshold: 0.15);
    try {
      final sample = lines.map((line) => line.text.trim()).toSet().toList()
        ..sort((a, b) => b.length.compareTo(a.length));
      detected = await detector.identifyLanguage(sample.take(18).join(' '));
    } finally {
      await detector.close();
    }
  }
  final source = BCP47Code.fromRawValue(detected.split('-').first);
  final target = BCP47Code.fromRawValue(targetCode);
  if (source == null || target == null) throw const FormatException();
  if (source == target) throw SameLanguage();
  final models = OnDeviceTranslatorModelManager();
  for (final lang in [source, target]) {
    if (cancelled()) return [];
    if (lang != TranslateLanguage.english &&
        !await models.isModelDownloaded(lang.bcpCode)) {
      if (!await models
          .downloadModel(lang.bcpCode, isWifiRequired: false)
          .timeout(const Duration(minutes: 2))) {
        throw StateError('Language model unavailable');
      }
    }
  }
  final translator = OnDeviceTranslator(
    sourceLanguage: source,
    targetLanguage: target,
  );
  final cache = <String, String>{'': ''};
  try {
    for (final line in lines) {
      if (cancelled()) return [];
      cache[line.text] ??= await translator.translateText(line.text);
    }
    return [for (final line in lines) cache[line.text]!];
  } finally {
    await translator.close();
  }
}
