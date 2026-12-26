import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/providers/app_providers.dart';
import 'core/theme/luma_theme.dart';
import 'core/widgets/luma_brand.dart';
import 'features/home/home_screen.dart';
import 'features/library/album_detail_screen.dart';
import 'features/library/artist_detail_screen.dart';
import 'features/library/library_screen.dart';
import 'features/library/playlist_detail_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/search/search_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/shell/app_shell.dart';
import 'features/stats/stats_screen.dart';
import 'l10n/generated/app_localizations.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter _buildRouter(String initialLocation) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/search',
                builder: (context, state) => const SearchScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/library',
                builder: (context, state) => const LibraryScreen(),
                routes: [
                  GoRoute(
                    path: 'playlist/:id',
                    builder: (context, state) {
                      final id = state.pathParameters['id']!;
                      return PlaylistDetailScreen(playlistId: id);
                    },
                  ),
                  GoRoute(
                    path: 'album/:id',
                    builder: (context, state) {
                      final id = state.pathParameters['id']!;
                      return AlbumDetailScreen(albumId: id);
                    },
                  ),
                  GoRoute(
                    path: 'artist/:id',
                    builder: (context, state) {
                      final id = state.pathParameters['id']!;
                      final name = state.uri.queryParameters['name'];
                      return ArtistDetailScreen(
                        artistId: id,
                        artistName: name,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/stats',
                builder: (context, state) => const StatsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

class LumaAudioApp extends ConsumerStatefulWidget {
  const LumaAudioApp({super.key});

  @override
  ConsumerState<LumaAudioApp> createState() => _LumaAudioAppState();
}

class _LumaAudioAppState extends ConsumerState<LumaAudioApp> {
  GoRouter? _router;

  static const List<LocalizationsDelegate<dynamic>> _localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];

  static Locale _resolveLocale(
    Locale? locale,
    Iterable<Locale> supportedLocales,
  ) {
    if (locale != null) {
      for (final supported in supportedLocales) {
        if (supported.languageCode == locale.languageCode) {
          return supported;
        }
      }
    }
    return const Locale('en');
  }

  @override
  Widget build(BuildContext context) {
    final onboardAsync = ref.watch(onboardingCompletedProvider);
    final localeCode = ref.watch(appLocaleOverrideProvider).value;
    final overrideLocale = (localeCode != null && localeCode.isNotEmpty)
        ? Locale(localeCode)
        : null;

    return onboardAsync.when(
      loading: () => MaterialApp(
        title: 'LumaAudio',
        debugShowCheckedModeBanner: false,
        theme: LumaTheme.dark(),
        locale: overrideLocale,
        localizationsDelegates: _localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        localeResolutionCallback: _resolveLocale,
        home: const Scaffold(
          body: Center(
            child: LumaAudioLogoMark(size: 84),
          ),
        ),
      ),
      error: (_, _) {
        _router ??= _buildRouter('/home');
        return MaterialApp.router(
          title: 'LumaAudio',
          debugShowCheckedModeBanner: false,
          theme: LumaTheme.dark(),
          locale: overrideLocale,
          localizationsDelegates: _localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          localeResolutionCallback: _resolveLocale,
          routerConfig: _router!,
        );
      },
      data: (completed) {
        _router ??= _buildRouter(completed ? '/home' : '/onboarding');
        return MaterialApp.router(
          title: 'LumaAudio',
          debugShowCheckedModeBanner: false,
          theme: LumaTheme.dark(),
          locale: overrideLocale,
          localizationsDelegates: _localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          localeResolutionCallback: _resolveLocale,
          routerConfig: _router!,
        );
      },
    );
  }
}
