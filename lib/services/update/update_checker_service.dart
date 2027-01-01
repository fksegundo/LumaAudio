import 'dart:convert';

import 'package:dio/dio.dart';

import '../../data/repositories/library_repository.dart';

class AppUpdateInfo {
  final String currentVersion;
  final String latestVersion;
  final String releaseUrl;
  final String? downloadUrl;
  final String releaseNotes;

  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.releaseUrl,
    this.downloadUrl,
    this.releaseNotes = '',
  });

  bool get isUpdateAvailable =>
      UpdateCheckerService.compareSemVer(latestVersion, currentVersion) > 0;
}

class UpdateCheckerService {
  /// Set via `--dart-define=DISABLE_UPDATE_CHECK=true` (e.g. for F-Droid builds)
  /// to completely disable GitHub update checks.
  static const bool isDisabledByBuild = bool.fromEnvironment(
    'DISABLE_UPDATE_CHECK',
  );
  static String currentAppVersion = '';
  static const String latestReleaseEndpoint =
      'https://api.github.com/repos/fksegundo/LumaAudio/releases/latest';
  static const String _cacheKey = 'github_update_check_cache';
  static const Duration _cacheTtl = Duration(hours: 24);

  final String assetSuffix;
  final Dio _dio;
  final LibraryRepository _repository;

  UpdateCheckerService({
    required this._repository,
    this.assetSuffix = '-universal.apk',
    Dio? dio,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 12),
                validateStatus: (status) => status != null && status < 500,
              ),
            );

  /// Compares two semantic version strings (e.g. `v1.2.0` vs `1.1.5`).
  /// Returns > 0 if [a] > [b], 0 if equal, < 0 if [a] < [b].
  static int compareSemVer(String a, String b) {
    List<int> parse(String v) {
      final clean = v.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first.split('-').first;
      final parts = clean.split('.');
      return List<int>.generate(
        3,
        (i) => i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0,
      );
    }

    final pa = parse(a);
    final pb = parse(b);
    for (var i = 0; i < 3; i++) {
      if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
    }
    return 0;
  }

  Future<AppUpdateInfo?> checkForUpdate({
    String? currentVersion,
    bool force = false,
  }) async {
    if (isDisabledByBuild) return null;
    currentVersion ??= currentAppVersion;
    if (!force) {
      final cachedRaw = await _repository.getSetting(_cacheKey);
      if (cachedRaw != null) {
        try {
          final map = jsonDecode(cachedRaw) as Map<String, dynamic>;
          final checkedAt = DateTime.tryParse(map['checkedAt'] as String? ?? '');
          if (checkedAt != null &&
              DateTime.now().difference(checkedAt) < _cacheTtl) {
            return AppUpdateInfo(
              currentVersion: currentVersion,
              latestVersion: map['latestVersion'] as String? ?? currentVersion,
              releaseUrl: map['releaseUrl'] as String? ?? '',
              downloadUrl: map['downloadUrl'] as String?,
              releaseNotes: map['releaseNotes'] as String? ?? '',
            );
          }
        } catch (_) {
          // Ignore corrupt cache.
        }
      }
    }

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        latestReleaseEndpoint,
        options: Options(
          headers: const {'Accept': 'application/vnd.github+json'},
        ),
      );
      if (response.statusCode != 200 || response.data == null) return null;

      final data = response.data!;
      final tag = (data['tag_name'] as String? ?? '').trim();
      final htmlUrl = (data['html_url'] as String? ?? '').trim();
      final body = (data['body'] as String? ?? '').trim();
      if (tag.isEmpty) return null;

      String? downloadUrl;
      final assets = data['assets'] as List? ?? const [];
      for (final asset in assets.whereType<Map<String, dynamic>>()) {
        final name = (asset['name'] as String? ?? '').toLowerCase();
        if (name.endsWith(assetSuffix)) {
          downloadUrl = asset['browser_download_url'] as String?;
          break;
        }
      }

      await _repository.setSetting(
        _cacheKey,
        jsonEncode({
          'checkedAt': DateTime.now().toIso8601String(),
          'latestVersion': tag,
          'releaseUrl': htmlUrl,
          'downloadUrl': downloadUrl,
          'releaseNotes': body,
        }),
      );

      return AppUpdateInfo(
        currentVersion: currentVersion,
        latestVersion: tag,
        releaseUrl: htmlUrl,
        downloadUrl: downloadUrl,
        releaseNotes: body,
      );
    } catch (_) {
      return null;
    }
  }
}
