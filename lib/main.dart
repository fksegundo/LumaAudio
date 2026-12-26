import 'package:package_info_plus/package_info_plus.dart';

import 'services/update/update_checker_service.dart';

import 'dart:io';
import 'dart:async';

import 'package:flutter/services.dart';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';

import 'app.dart';
import 'core/database/app_database.dart';
import 'core/providers/app_providers.dart';
import 'data/repositories/library_repository.dart';
import 'data/sources/yt_stream_resolver.dart';
import 'data/sources/ytm_innertube_client.dart';
import 'services/audio/luma_audio_handler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  UpdateCheckerService.currentAppVersion =
      (await PackageInfo.fromPlatform()).version;
  final isDesktop = Platform.isLinux || Platform.isWindows || Platform.isMacOS;
  if (Platform.isLinux || Platform.isWindows) {
    JustAudioMediaKit.ensureInitialized(linux: true, windows: true);
  }

  final db = AppDatabase();
  final repository = LibraryRepository(db);
  final streamResolver = YtStreamResolver();

  final LumaAudioHandler audioHandler;
  if (isDesktop) {
    audioHandler = LumaAudioHandler(
      streamResolver: streamResolver,
      repository: repository,
      musicSearch: YtmInnerTubeClient(),
    );
  } else {
    audioHandler = await AudioService.init(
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
        androidBrowsableRootExtras: {
          'android.media.browse.SEARCH_SUPPORTED': true,
          AndroidContentStyle.supportedKey: true,
          AndroidContentStyle.playableHintKey:
              AndroidContentStyle.listItemHintValue,
          AndroidContentStyle.browsableHintKey:
              AndroidContentStyle.listItemHintValue,
        },
      ),
    );
  }

  if (Platform.isAndroid) {
    const channel = MethodChannel('com.lumaaudio.luma_audio/voice');
    Future<void> takeVoiceSearch() async {
      final payload = await channel.invokeMapMethod<String, String>(
        'takeSearch',
      );
      if (payload == null) return;
      final query = payload.remove('query') ?? '';
      await audioHandler.playFromSearch(query, payload);
    }

    channel.setMethodCallHandler((call) async {
      if (call.method == 'voiceSearch') await takeVoiceSearch();
    });
    unawaited(takeVoiceSearch());
  }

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
