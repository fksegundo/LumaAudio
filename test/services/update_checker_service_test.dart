import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/database/app_database.dart';
import 'package:luma_audio/data/repositories/library_repository.dart';
import 'package:luma_audio/services/update/update_checker_service.dart';

class _FakeGitHubAdapter implements HttpClientAdapter {
  int requests = 0;
  final Map<String, dynamic> body;

  _FakeGitHubAdapter(this.body);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests++;
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

void main() {
  test('compareSemVer compares version tags accurately', () {
    expect(UpdateCheckerService.compareSemVer('v1.2.0', '1.1.0'), greaterThan(0));
    expect(UpdateCheckerService.compareSemVer('v1.1.0', '1.1.0'), 0);
    expect(UpdateCheckerService.compareSemVer('v1.0.9', '1.1.0'), lessThan(0));
    expect(UpdateCheckerService.compareSemVer('v2.0.0', '1.9.9'), greaterThan(0));
  });

  test('checkForUpdate parses GitHub release and caches for 24h', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = LibraryRepository(db);
    final adapter = _FakeGitHubAdapter({
      'tag_name': 'v1.2.0',
      'html_url': 'https://github.com/fksegundo/LumaAudio/releases/tag/v1.2.0',
      'body': 'Local recommendations and infinite radio!',
      'assets': [
        {
          'name': 'LumaAudio-v1.2.0-universal.apk',
          'browser_download_url':
              'https://github.com/fksegundo/LumaAudio/releases/download/v1.2.0/LumaAudio-v1.2.0-universal.apk',
        },
      ],
    });
    final dio = Dio()..httpClientAdapter = adapter;
    final checker = UpdateCheckerService(repository: repo, dio: dio);

    final first = await checker.checkForUpdate(currentVersion: '1.1.0');
    expect(first, isNotNull);
    expect(first!.isUpdateAvailable, isTrue);
    expect(first.latestVersion, 'v1.2.0');
    expect(first.downloadUrl, contains('universal.apk'));
    expect(adapter.requests, 1);

    // Second check uses cached result without hitting GitHub API.
    final second = await checker.checkForUpdate(currentVersion: '1.1.0');
    expect(second, isNotNull);
    expect(second!.latestVersion, 'v1.2.0');
    expect(adapter.requests, 1);

    await db.close();
  });

  test('autoUpdateCheckEnabled defaults to false (opt-in)', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = LibraryRepository(db);
    try {
      expect(await repo.getAutoUpdateCheckEnabled(), isFalse);
      await repo.setAutoUpdateCheckEnabled(true);
      expect(await repo.getAutoUpdateCheckEnabled(), isTrue);
    } finally {
      await db.close();
    }
  });
}
