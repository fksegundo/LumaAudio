# LumaAudio

<p align="center">
  <a href="https://fksegundo.github.io/LumaAudio/"><img src="https://img.shields.io/badge/Website-LumaAudio-22D3EE?logo=githubpages&logoColor=white" alt="Website" /></a>
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/License-GPL--3.0-blue.svg" alt="License GPL-3.0" />
  <img src="https://github.com/fksegundo/LumaAudio/actions/workflows/ci.yml/badge.svg" alt="CI" />
  <img src="https://github.com/fksegundo/LumaAudio/actions/workflows/release.yml/badge.svg" alt="Release" />
  <img src="https://img.shields.io/badge/Languages-EN%20%7C%20PT%20%7C%20ES-22D3EE" alt="i18n" />
</p>

<p align="center">
  <a href="https://fksegundo.github.io/LumaAudio/"><strong>🌐 Visit the LumaAudio Website →</strong></a>
</p>

Independent, open-source mobile music player built with Flutter, focused on high-quality audio streaming, offline downloads, playlist portability, synced karaoke lyrics, and clean playback UX.

## Disclaimer

> **LumaAudio is an independent, open-source project and is not affiliated with, endorsed by, or sponsored by YouTube, Google, or Spotify.**
>
> All trademarks, service marks, and copyrights belong to their respective owners. This project does not use any third-party trademark in its application name.

## Screenshots

| Home | Now Playing | Synced Karaoke |
|:---:|:---:|:---:|
| <img src="docs/screenshots/home.png" width="230" alt="Home screen" /> | <img src="docs/screenshots/player.png" width="230" alt="Full player screen" /> | <img src="docs/screenshots/karaoke.png" width="230" alt="Synced karaoke lyrics" /> |
| **Album Detail** | **Listening Stats** | **Onboarding** |
| <img src="docs/screenshots/album.png" width="230" alt="Album detail screen" /> | <img src="docs/screenshots/stats.png" width="230" alt="Monthly stats screen" /> | <img src="docs/screenshots/onboarding.png" width="230" alt="Onboarding screen" /> |

## Features

- **Highest-quality streaming & offline downloads**: Prefers the highest available audio bitrate per platform (Opus/WebM, OGG, or AAC/M4A on Android; M4A/AAC on iOS) with atomic `.part` downloads, Wi-Fi-only gating, and live percentage/size progress.
- **Multilingual (i18n)**: Follows the device language automatically with **English**, **Portuguese**, and **Spanish** translations — falling back to **English** for any other locale.
- **Playlist import**: Import public playlists via link or CSV exports (Exportify, TuneMyMusic, Soundiiz) with weighted matching and idempotent re-sync.
- **Artist & album pages**: Spotify-style artist pages featuring Top 10 popular tracks, full albums/singles grid, follow/favorite toggles, and quick navigation from Player, Home, Search, Albums, and Stats.
- **Synced karaoke lyrics**: Time-synced lyrics powered by LRCLIB with centered active-line tracking and local caching.
- **HD artwork**: Automatic resolution upgrades for covers across the player, artist heroes, lockscreen, and Bluetooth displays with safe fallbacks.
- **Listening statistics**: Monthly and all-time summaries showing total listening time, play counts, top artists, top tracks, and peak listening hours.
- **Personalized discovery**: Smart mixes, custom playlist creation, and end-of-playlist suggestions cached locally.
- **Background playback & Bluetooth**: Full `MediaSession` / AVRCP controls and `MediaBrowser` support.

## Architecture & Stack

- **Framework**: Flutter & Dart (`flutter_localizations`, `intl`)
- **State management**: Riverpod
- **Navigation**: `go_router`
- **Local database**: Drift (SQLite)
- **Audio & background service**: `just_audio`, `audio_service`, `audio_session`
- **Native Android extraction**: `NewPipeExtractor` via Kotlin `MethodChannel` + OkHttp
- **Lyrics**: LRCLIB API

## Getting Started

```bash
cp .env.example .env
# Edit .env with your OpenRouter API key (optional, for AI recommendations)

flutter pub get
flutter gen-l10n
flutter run --dart-define-from-file=.env
```

### Running Checks

```bash
flutter analyze --no-fatal-infos
flutter test -r expanded
```

### Building a Release APK Locally

```bash
flutter build apk --release --dart-define-from-file=.env
```

## Automated Releases (GitHub Actions)

This repository includes two workflows:

- **[CI](.github/workflows/ci.yml)**: Runs `flutter pub get`, `flutter gen-l10n`, `flutter analyze`, and `flutter test` on every push and pull request to `main`.
- **[Release](.github/workflows/release.yml)**: Automatically builds universal and split-per-ABI APKs (`arm64-v8a`, `armeabi-v7a`, `x86_64`), generates `SHA256SUMS.txt`, and publishes a GitHub Release when pushing a version tag (or triggered manually via `workflow_dispatch`):

```bash
git tag v1.0.0
git push --tags
```

> Optionally configure `OPENROUTER_API_KEY` in **Settings → Secrets and variables → Actions** to bake AI recommendations into CI-built releases.

## License

LumaAudio is licensed under the **GNU General Public License v3.0 (GPL-3.0)**. See [LICENSE](LICENSE) for the full license text.
