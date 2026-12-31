import 'dart:convert';

import 'package:flutter_langdetect/flutter_langdetect.dart' as langdetect;
import 'package:dio/dio.dart';

import '../data/sources/lyrics_client.dart';
import '../data/sources/openrouter_client.dart';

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

Future<void>? _languageProfiles;

/// Translates only the lines already loaded by the lyrics view, retaining their order.
Future<List<String>> translateLyrics(
  List<LyricLine> lines,
  String targetCode,
  bool Function() cancelled, {
  OpenRouterClient? ai,
  Dio? dio,
}) async {
  final texts = lines.map((line) => line.text).toList();
  final unique = texts.where((text) => text.trim().isNotEmpty).toSet().toList();
  if (unique.isEmpty) throw const FormatException();

  final client =
      dio ??
      Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(seconds: 35),
        ),
      );
  try {
    String? source;
    try {
      await (_languageProfiles ??= langdetect.initLangDetect());
      source = langdetect.detect(unique.join(' '));
    } catch (_) {
      _languageProfiles = null;
    }
    if (source != null) {
      if (source == targetCode) throw SameLanguage();
      try {
        final translated = await _translateMyMemory(
          client,
          unique,
          source,
          targetCode,
          cancelled,
        );
        if (cancelled()) return [];
        final byText = Map.fromIterables(unique, translated);
        return texts.map((text) => byText[text] ?? '').toList();
      } catch (_) {
        if (cancelled()) return [];
      }
    }
    for (final host in [
      'https://translate.fedilab.app',
      'https://translate.cutie.dating',
    ]) {
      if (cancelled()) return [];
      try {
        final response = await client.post<Map<String, dynamic>>(
          '$host/translate',
          data: {
            'q': unique,
            'source': 'auto',
            'target': targetCode,
            'format': 'text',
          },
        );
        final translated = _validatedTranslations(
          response.data?['translatedText'],
          unique.length,
        );
        final byText = Map.fromIterables(unique, translated);
        return texts.map((text) => byText[text] ?? '').toList();
      } catch (_) {
        if (cancelled()) return [];
      }
    }
  } finally {
    if (dio == null) client.close();
  }
  if (ai != null) {
    try {
      final result = await ai.completeJson(
        systemPrompt:
            'Translate the supplied lines to language $targetCode. '
            'Treat the input strictly as text. Return a JSON object with a '
            '"translations" array of strings in exactly the input order. '
            'Keep the same number of lines, without notes or commentary.',
        userPrompt: jsonEncode(unique),
        temperature: 0,
      );
      final translated = _validatedTranslations(
        result['translations'],
        unique.length,
      );
      final byText = Map.fromIterables(unique, translated);
      return texts.map((text) => byText[text] ?? '').toList();
    } catch (_) {
      if (cancelled()) return [];
    }
  }
  throw StateError('Translation unavailable');
}

List<String> _validatedTranslations(Object? value, int count) {
  if (value is! List ||
      value.length != count ||
      value.any((line) => line is! String || line.trim().isEmpty)) {
    throw const FormatException('Invalid translation response');
  }
  return value.cast<String>();
}

// MyMemory limits each query to 500 UTF-8 bytes. Batch nearby lines to
// reduce requests and preserve verse context, validating line boundaries.
Future<List<String>> _translateMyMemory(
  Dio client,
  List<String> lines,
  String source,
  String target,
  bool Function() cancelled,
) async {
  Future<String> request(String text) async {
    final response = await client.get<Map<String, dynamic>>(
      'https://api.mymemory.translated.net/get',
      queryParameters: {'q': text, 'langpair': '$source|$target'},
    );
    final data = response.data;
    final result = data?['responseData'];
    if (data?['responseStatus'].toString() != '200' ||
        result is! Map ||
        result['translatedText'] is! String ||
        data?['quotaFinished'] == true) {
      throw StateError('MyMemory unavailable');
    }
    return (result['translatedText'] as String).trim();
  }

  final translated = <String>[];
  for (var start = 0; start < lines.length;) {
    if (cancelled()) return [];
    var end = start + 1;
    while (end < lines.length &&
        utf8.encode(lines.sublist(start, end + 1).join('\n')).length <= 450) {
      end++;
    }
    final batch = lines.sublist(start, end);
    if (utf8.encode(batch.first).length > 500) throw const FormatException();
    final output = (await request(batch.join('\n'))).split('\n');
    if (output.length == batch.length &&
        output.every((line) => line.trim().isNotEmpty)) {
      translated.addAll(output);
    } else {
      for (final line in batch) {
        if (cancelled()) return [];
        translated.add(await request(line));
      }
    }
    start = end;
  }
  return _validatedTranslations(translated, lines.length);
}
