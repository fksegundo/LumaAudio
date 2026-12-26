import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/database/app_database.dart';
import 'core/providers/app_providers.dart';
import 'data/repositories/library_repository.dart';
import 'data/sources/yt_stream_resolver.dart';
import 'data/sources/ytm_innertube_client.dart';
import 'services/audio/luma_audio_handler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final db = AppDatabase();
  final repository = LibraryRepository(db);
  final streamResolver = YtStreamResolver();

  final audioHandler = await AudioService.init(
    builder: () => LumaAudioHandler(
      streamResolver: streamResolver,
      repository: repository,
      musicSearch: YtmInnerTubeClient(),
    ),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.lumaaudio.luma_audio.playback',
      androidNotificationChannelName: 'LumaAudio Reprodução',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );

  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        libraryRepositoryProvider.overrideWithValue(repository),
        audioStreamResolverProvider.overrideWithValue(streamResolver),
        audioHandlerProvider.overrideWithValue(audioHandler),
      ],
      child: const LumaAudioApp(),
    ),
  );
}
