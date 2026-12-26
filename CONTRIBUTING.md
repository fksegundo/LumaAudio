# Contributing to LumaAudio

Thank you for considering contributing to **LumaAudio**!

## Development Setup

1. Install Flutter (3.x stable) and Android SDK / Java 17.
2. Clone the repository and fetch dependencies:
   ```bash
   flutter pub get
   flutter gen-l10n
   ```
3. Run static analysis and tests before opening a pull request:
   ```bash
   flutter analyze --no-fatal-infos
   flutter test -r expanded
   ```

## Guidelines

- **Localization (i18n):** Every user-facing string must be added to `lib/l10n/app_en.arb`, `lib/l10n/app_pt.arb`, and `lib/l10n/app_es.arb`. Run `flutter gen-l10n` and verify `test/l10n/localization_test.dart` passes.
- **Privacy First:** Never send user library, history, or playlist data to external services without explicit opt-in consent. Never bake API keys or secrets into release builds.
- **Tests:** Include unit or widget tests for new services, repositories, and bug fixes.
- **Pull Requests:** Keep PRs focused, explain the motivation clearly, and attach screenshots for UI changes.
