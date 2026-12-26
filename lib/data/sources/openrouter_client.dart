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

  /// OpenRouter selects an available free model for each request.
  static const String freeRouterModel = 'openrouter/free';

  final Dio _dio;
  final String apiKey;
  final Future<String?> Function()? apiKeyProvider;
  String? _lastUsedModel;

  OpenRouterClient({Dio? dio, this.apiKey = defaultApiKey, this.apiKeyProvider})
    : _dio =
          dio ??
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
    final resolvedKey = (dynamicKey != null && dynamicKey.isNotEmpty)
        ? dynamicKey
        : apiKey.trim();
    if (resolvedKey.isEmpty) {
      throw StateError(
        'OpenRouter API key not configured. Provide your own key in Settings.',
      );
    }

    final response = await _dio.post<Map<String, dynamic>>(
      _endpoint,
      data: {
        'model': freeRouterModel,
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
    final data = response.data;
    if (status < 200 || status >= 300 || data == null) {
      throw StateError('Erro OpenRouter (HTTP $status)');
    }

    final choices = data['choices'];
    if (choices is! List || choices.isEmpty) {
      throw StateError('Resposta vazia do OpenRouter');
    }

    final content =
        (choices.first as Map<String, dynamic>)['message']?['content']
            as String?;
    if (content == null || content.trim().isEmpty) {
      throw StateError('Conteúdo vazio do OpenRouter');
    }

    final parsed = extractJsonObject(content);
    if (parsed == null) {
      throw const FormatException('JSON inválido retornado pelo OpenRouter');
    }

    _lastUsedModel = (data['model'] as String?) ?? freeRouterModel;
    return parsed;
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
