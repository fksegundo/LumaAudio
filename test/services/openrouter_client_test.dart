import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/data/sources/openrouter_client.dart';

class _SequenceAdapter implements HttpClientAdapter {
  final List<(int status, Map<String, dynamic> body)> responses;
  final List<String> requestedModels = [];
  final List<Map<String, dynamic>> requestedHeaders = [];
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
    requestedHeaders.add(Map<String, dynamic>.from(options.headers));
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

  test(
    'uses the free router directly and records its selected model',
    () async {
      final adapter = _SequenceAdapter([
        (
          200,
          {
            'model': 'provider/routed-model:free',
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
      expect(client.lastUsedModel, 'provider/routed-model:free');
      expect(adapter.requestedModels, ['openrouter/free']);
      expect(adapter.requestedHeaders.single.containsKey('HTTP-Referer'), isFalse);
    },
  );

  test('propagates router errors without trying other models', () async {
    final adapter = _SequenceAdapter([
      (
        429,
        {
          'error': {'message': 'rate limited'},
        },
      ),
    ]);
    final dio = Dio(BaseOptions(validateStatus: (_) => true))
      ..httpClientAdapter = adapter;
    final client = OpenRouterClient(dio: dio, apiKey: 'test-key');

    await expectLater(
      client.completeJson(systemPrompt: 'sys', userPrompt: 'user'),
      throwsA(isA<StateError>()),
    );
    expect(adapter.requestedModels, ['openrouter/free']);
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
