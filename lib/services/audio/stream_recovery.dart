import 'package:dio/dio.dart';

bool isForbiddenError(Object error) =>
    error is DioException && error.response?.statusCode == 403;

/// True when playback "completed" well before the real end (truncated stream).
bool endedEarly(Duration position, Duration? duration) =>
    duration != null &&
    duration > const Duration(seconds: 15) &&
    position < duration - const Duration(seconds: 8);
