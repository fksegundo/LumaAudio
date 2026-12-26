import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/data/sources/openrouter_client.dart';

class _SequenceAdapter implements HttpClientAdapter {
  final List<(int status, Map<String, dynamic> body)> responses;
  final List<String> requestedModels = [];
  int _idx = 0;

  _SequenceAdapter(this.responses);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final data = options.data as Map<String, dynamic>;
    requestedModels.add(data['model'] as String);
    final (status, body) = responses[_idx++];
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

void main() {
  test('extractJsonObject strips markdown fences and surrounding prose', () {
    const raw = '''
Aqui está a resposta:
```json
{"headline": "Mix da noite", "songs": []}
```
Espero que goste!
''';
    final parsed = OpenRouterClient.extractJsonObject(raw);
    expect(parsed, isNotNull);
    expect(parsed!['headline'], 'Mix da noite');
  });

  test('prioritizes free Gemma models and falls back on 429', () async {
    final adapter = _SequenceAdapter([
      (429, {'error': {'message': 'rate limited'}}),
      (429, {'error': {'message': 'rate limited'}}),
      (
        200,
        {
          'model': 'openrouter/free',
          'choices': [
            {
              'message': {'content': '{"ok": true, "headline": "Para você"}'},
            },
          ],
        },
      ),
    ]);
    final dio = Dio(BaseOptions(validateStatus: (_) => true))
      ..httpClientAdapter = adapter;

    final client = OpenRouterClient(dio: dio, apiKey: 'test-key');
    final result = await client.completeJson(
      systemPrompt: 'sys',
      userPrompt: 'user',
    );

    expect(result['ok'], isTrue);
    expect(client.lastUsedModel, 'openrouter/free');
    expect(
      adapter.requestedModels,
      [
        'google/gemma-4-26b-a4b-it:free',
        'google/gemma-4-31b-it:free',
        'openrouter/free',
      ],
    );
  });

  test('refuses to call OpenRouter when API key is empty', () async {
    final adapter = _SequenceAdapter([]);
    final dio = Dio(BaseOptions(validateStatus: (_) => true))
      ..httpClientAdapter = adapter;

    final client = OpenRouterClient(dio: dio, apiKey: '');
    await expectLater(
      client.completeJson(systemPrompt: 'sys', userPrompt: 'user'),
      throwsA(isA<StateError>()),
    );
    expect(adapter.requestedModels, isEmpty);
  });
}
