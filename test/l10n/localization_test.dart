import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_audio/l10n/generated/app_localizations.dart';

Locale _resolveLocale(Locale? locale, Iterable<Locale> supportedLocales) {
  if (locale != null) {
    for (final supported in supportedLocales) {
      if (supported.languageCode == locale.languageCode) {
        return supported;
      }
    }
  }
  return const Locale('en');
}

Widget _buildProbe(Locale locale) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    localeResolutionCallback: _resolveLocale,
    home: Builder(
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return Text('${l10n.navLibrary}|${l10n.artistFollow}|${l10n.playerNowPlaying}');
      },
    ),
  );
}

void main() {
  testWidgets('resolves English strings for en locale', (tester) async {
    await tester.pumpWidget(_buildProbe(const Locale('en')));
    expect(find.text('Library|Follow|Now playing'), findsOneWidget);
  });

  testWidgets('resolves Portuguese strings for pt_BR locale', (tester) async {
    await tester.pumpWidget(_buildProbe(const Locale('pt', 'BR')));
    expect(find.text('Biblioteca|Seguir|Tocando agora'), findsOneWidget);
  });

  testWidgets('resolves Spanish strings for es locale', (tester) async {
    await tester.pumpWidget(_buildProbe(const Locale('es')));
    expect(find.text('Biblioteca|Seguir|Reproduciendo ahora'), findsOneWidget);
  });

  testWidgets('falls back to English for unsupported locales', (tester) async {
    await tester.pumpWidget(_buildProbe(const Locale('fr', 'FR')));
    expect(find.text('Library|Follow|Now playing'), findsOneWidget);
  });
}
