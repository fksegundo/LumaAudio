import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luma_audio/core/providers/app_providers.dart';
import 'package:luma_audio/features/shell/app_shell.dart';
import 'package:luma_audio/l10n/generated/app_localizations.dart';
import 'package:luma_audio/services/audio/luma_audio_handler.dart';

class _Handler implements LumaAudioHandler {
  int plays = 0;

  @override
  double get volume => 1;

  @override
  Future<void> play() async {
    plays++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('search accepts spaces and back restores the previous section', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final handler = _Handler();
    final router = GoRouter(
      initialLocation: '/library',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => AppShell(navigationShell: shell),
          branches: [
            for (final path in ['home', 'search', 'library', 'stats'])
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/$path',
                    builder: (_, _) => Center(child: Text('view $path')),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioHandlerProvider.overrideWithValue(handler),
          currentTrackProvider.overrideWithValue(null),
          playerErrorProvider.overrideWith((_) => Stream.value(null)),
          appUpdateInfoProvider.overrideWith((_) async => null),
          playlistsProvider.overrideWith((_) => Stream.value([])),
          playlistMosaicCoversProvider.overrideWith((_) => Stream.value({})),
          isPlayingProvider.overrideWith((_) => Stream.value(false)),
          isLoadingAudioProvider.overrideWith((_) => Stream.value(false)),
          positionProvider.overrideWith((_) => Stream.value(Duration.zero)),
          durationProvider.overrideWith((_) => Stream.value(Duration.zero)),
          shuffleProvider.overrideWith((_) => Stream.value(false)),
          repeatModeProvider.overrideWith(
            (_) => Stream.value(RepeatModeOption.off),
          ),
          radioModeProvider.overrideWith((_) => Stream.value(false)),
          equalizerStateProvider.overrideWith((_) => const Stream.empty()),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('view library'), findsOneWidget);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.text('view search'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Scorpions');
    final handled = await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(handled, isFalse);
    expect(handler.plays, 0);
    await tester.enterText(find.byType(TextField), 'Scorpions live');
    expect(find.text('Scorpions live'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('view library'), findsOneWidget);
  });
}
