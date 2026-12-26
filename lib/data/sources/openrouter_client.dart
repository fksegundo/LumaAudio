import 'dart:convert';

import 'package:dio/dio.dart';

class OpenRouterClient {
  /// Loaded at build/run time via `--dart-define-from-file=.env`
  /// or `--dart-define=OPENROUTER_API_KEY=...`.
  static const String defaultApiKey = String.fromEnvironment(
    'OPENROUTER_API_KEY',
  );

  static const String _endpoint =
      'https://openrouter.ai/api/v1/chat/completions';

  /// Free Gemma models prioritized first, followed by automatic free fallbacks.
  static const List<String> defaultFreeModels = [
    'google/gemma-4-26b-a4b-it:free',
    'google/gemma-4-31b-it:free',
    'openrouter/free',
    'nvidia/nemotron-3.5-lightning:free',
  ];

  final Dio _dio;
  final String apiKey;
  final Future<String?> Function()? apiKeyProvider;
  final List<String> models;
  String? _lastUsedModel;

  OpenRouterClient({
    Dio? dio,
    this.apiKey = defaultApiKey,
    this.apiKeyProvider,
    this.models = defaultFreeModels,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 35),
                validateStatus: (_) => true,
              ),
            );

  String? get lastUsedModel => _lastUsedModel;

  Future<Map<String, dynamic>> completeJson({
    required String systemPrompt,
    required String userPrompt,
    double temperature = 0.7,
  }) async {
    final dynamicKey = (await apiKeyProvider?.call())?.trim();
    final resolvedKey =
        (dynamicKey != null && dynamicKey.isNotEmpty) ? dynamicKey : apiKey.trim();
    if (resolvedKey.isEmpty) {
      throw StateError(
        'OpenRouter API key not configured. Provide your own key in Settings.',
      );
    }

    Object? lastError;

    for (final model in models) {
      try {
        final response = await _dio.post<Map<String, dynamic>>(
          _endpoint,
          data: {
            'model': model,
            'temperature': temperature,
            'messages': [
              {'role': 'system', 'content': systemPrompt},
              {'role': 'user', 'content': userPrompt},
            ],
          },
          options: Options(
            headers: {
              'Authorization': 'Bearer $resolvedKey',
              'Content-Type': 'application/json',
              'HTTP-Referer': 'https://lumaaudio.app',
              'X-Title': 'LumaAudio',
            },
          ),
        );

        final status = response.statusCode ?? 0;
        if (status == 429 || status == 404 || status >= 500) {
          lastError = StateError('Modelo $model indisponível (HTTP $status)');
          continue;
        }

        if (status < 200 || status >= 300 || response.data == null) {
          lastError = StateError(
            'Erro OpenRouter em $model (HTTP $status): ${response.data}',
          );
          continue;
        }

        final choices = response.data!['choices'];
        if (choices is! List || choices.isEmpty) {
          lastError = StateError('Resposta vazia de $model');
          continue;
        }

        final content =
            (choices.first as Map<String, dynamic>)['message']?['content']
                as String?;
        if (content == null || content.trim().isEmpty) {
          lastError = StateError('Conteúdo vazio de $model');
          continue;
        }

        final parsed = extractJsonObject(content);
        if (parsed != null) {
          _lastUsedModel =
              (response.data!['model'] as String?) ?? model;
          return parsed;
        }
        lastError = FormatException('JSON inválido retornado por $model');
      } catch (e) {
        lastError = e;
      }
    }

    throw StateError(
      'Todos os modelos gratuitos do OpenRouter falharam: $lastError',
    );
  }

  /// Strips markdown fences and extracts the outermost JSON object from text.
  static Map<String, dynamic>? extractJsonObject(String raw) {
    var cleaned = raw.trim();
    final fenceMatch = RegExp(
      r'```(?:json)?\s*([\s\S]*?)```',
      caseSensitive: false,
    ).firstMatch(cleaned);
    if (fenceMatch != null && fenceMatch.group(1) != null) {
      cleaned = fenceMatch.group(1)!.trim();
    }

    try {
      final direct = jsonDecode(cleaned);
      if (direct is Map<String, dynamic>) return direct;
    } catch (_) {
      // Try slicing between first '{' and last '}'.
    }

    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start >= 0 && end > start) {
      try {
        final sliced = jsonDecode(cleaned.substring(start, end + 1));
        if (sliced is Map<String, dynamic>) return sliced;
      } catch (_) {
        return null;
      }
    }
    return null;
  }
}
