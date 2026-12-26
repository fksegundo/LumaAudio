import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/core/database/app_database.dart';
import 'package:luma_audio/data/repositories/library_repository.dart';
import 'package:luma_audio/data/sources/ytm_innertube_client.dart';

void main() {
  test('video results are opt-in and preference persists', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = LibraryRepository(db);
    expect(await repository.watchSearchIncludeVideos().first, isFalse);
    await repository.setSearchIncludeVideos(true);
    expect(
      await LibraryRepository(db).watchSearchIncludeVideos().first,
      isTrue,
    );
    await repository.setSearchIncludeVideos(false);
    expect(await repository.watchSearchIncludeVideos().first, isFalse);
  });

  test(
    'song-only search does not fall back to general video results',
    () async {
      final dio = Dio();
      var catalogCalls = 0;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            catalogCalls++;
            expect(options.uri.host, 'music.youtube.com');
            handler.resolve(
              Response(requestOptions: options, data: <String, dynamic>{}),
            );
          },
        ),
      );
      final client = YtmInnerTubeClient(dio: dio);
      expect(await client.searchRecordings('example recording'), isEmpty);
      expect(catalogCalls, 1);
    },
  );
}
