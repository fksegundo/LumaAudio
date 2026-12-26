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

LumaAudio is an independent, multi-platform Flutter music player for **Android, Linux, Windows, and macOS**. Stream in high quality, download for offline listening, import playlists from Spotify or YouTube, customize playlist covers, and build mixes locally without an AI account.

Check [GitHub Releases](https://github.com/fksegundo/LumaAudio/releases/latest) for pre-built downloads and [the changelog](CHANGELOG.md) for everything new in **v2.0.0**. iOS requires a separate local build.

## Disclaimer

> **LumaAudio is an independent, open-source project and is not affiliated with, endorsed by, or sponsored by YouTube, Google, or Spotify.**
>
> All trademarks, service marks, and copyrights belong to their respective owners. This project does not use any third-party trademark in its application name.

## Screenshots

### Desktop (Linux / Windows / macOS)

<p align="center">
  <img src="docs/screenshots/desktop-home.png" width="760" alt="LumaAudio Desktop Home" />
</p>

### Mobile (Android)

| Home | Now Playing | Synced Karaoke |
|:---:|:---:|:---:|
| <img src="docs/screenshots/home.png" width="230" alt="Home screen" /> | <img src="docs/screenshots/player.png" width="230" alt="Full player screen" /> | <img src="docs/screenshots/karaoke.png" width="230" alt="Synced karaoke lyrics" /> |
| **Album Detail** | **Listening Stats** | **Onboarding** |
| <img src="docs/screenshots/album.png" width="230" alt="Album detail screen" /> | <img src="docs/screenshots/stats.png" width="230" alt="Monthly stats screen" /> | <img src="docs/screenshots/onboarding.png" width="230" alt="Onboarding screen" /> |
| **Library** | **Equalizer** | **Settings** |
| <img src="docs/screenshots/library.png" width="230" alt="Library" /> | <img src="docs/screenshots/equalizer.png" width="230" alt="Equalizer" /> | <img src="docs/screenshots/settings.png" width="230" alt="Settings" /> |

## Features

- **Local files** — Import MP3, FLAC, AAC, M4A, Opus, OGG and WAV by path. Keep the source files available.
- **Discovery and radio** — LumaAudio scores favorites and listening history on your device. Discovery and continuous radio can search the online catalog for related songs.
- **Playback** — Reorder the queue, play a song next, set a sleep timer or adjust speed from 0.5× to 2×. Android adds equalizer presets and loudness gain on supported devices. Crossfade overlaps two tracks for up to 12 seconds when the next source is ready.
- **Library backup** — Export playlists, track metadata, favorites and up to 2,000 recent plays as JSON in Settings. Back up audio files separately. Choose a destination outside the app with the system file picker. To restore, choose Import backup in Settings.
- **Desktop app (Linux, Windows & macOS)** — Wide responsive layout with a persistent sidebar, bottom player bar, integrated frameless titlebar on Linux (Wayland/X11), and keyboard shortcuts (`Space` play/pause, `Ctrl + Left/Right` skip, `Ctrl + K` search).
- **Playlist covers & unified import** — Every playlist automatically gets a unique offline procedural cover seeded by its name, or a 2×2 album cover mosaic, or a custom local image. Import public playlists via **Spotify** or **YouTube / YouTube Music** links or CSV exports (Exportify, TuneMyMusic, Soundiiz) with idempotent ordered sync or independent copy.
- **Highest-quality streaming & offline downloads**: Prefers the highest available audio bitrate per platform (Opus/WebM, OGG, or AAC/M4A on Android; M4A/AAC on iOS) with atomic `.part` downloads, Wi-Fi-only gating, and live percentage/size progress.
- **Multilingual (i18n)**: Follows the device language automatically with **English**, **Portuguese**, and **Spanish** translations — falling back to **English** for any other locale.
- **Artist & album pages**: Spotify-style artist pages featuring Top 10 popular tracks, full albums/singles grid, follow/favorite toggles, and quick navigation from Player, Home, Search, Albums, and Stats.
- **Bilingual karaoke** — Tap the translation icon on synced lyrics to open a translated LRC. On Android and iOS, you can also translate locally into the app language using Google ML Kit. If detection struggles with a multilingual song, select the original language in the dialog. The first language download needs internet. No OpenRouter key is required.
- **Optional video** — Tap the screen icon on Android or iOS to request a video-only stream for the current online track. The original audio stays in control. Availability depends on the source. Closing the player or changing tracks resets the choice.
- **HD artwork**: Automatic resolution upgrades for covers across the player, artist heroes, lockscreen, and Bluetooth displays with safe fallbacks.
- **Listening statistics**: Monthly, annual and all-time summaries showing total listening time, play counts, top artists, top tracks, and peak listening hours.
- **Background playback & Bluetooth**: Full `MediaSession` / AVRCP controls and `MediaBrowser` support.

## Architecture & Stack

```mermaid
flowchart LR
    UI["Flutter UI (Riverpod + GoRouter)"] --> Handler["LumaAudioHandler (just_audio + audio_service)"]
    UI --> Repo["LibraryRepository (Drift / SQLite)"]
    UI --> Backup["JSON backup and restore"] --> Repo
    UI --> Local["LocalRecommendationEngine"] --> Repo
    Handler --> Local
    Handler --> Desktop["media_kit (Linux / Windows) & AVPlayer (macOS)"]
    UI --> Import["PlaylistImportService (Spotify / YouTube / CSV)"]
    Handler --> Stream["YtStreamResolver (NewPipeExtractor / InnerTube)"]
    Handler --> Downloads["DownloadManager (.part + Content-Range)"]
    UI --> Lyrics["LyricsClient (LRCLIB)"]
    UI -.->|"Optional Opt-In (BYOK)"| AI["OpenRouterClient"]
```

- **Framework**: Flutter & Dart (`flutter_localizations`, `intl`)
- **State management**: Riverpod
- **Navigation**: `go_router`
- **Local database**: Drift (SQLite)
- **Audio & background service**: `just_audio`, `audio_service`, `audio_session`
- **Native Android extraction**: `NewPipeExtractor` via Kotlin `MethodChannel` + OkHttp
- **Lyrics**: LRCLIB API
- **Privacy**: Local storage, online catalog lookups and optional OpenRouter (see [PRIVACY.md](PRIVACY.md))

## Getting Started

```bash
flutter pub get
flutter gen-l10n
flutter run
```

For desktop, use `flutter run -d linux` or `flutter run -d windows` on the corresponding host. Linux needs Clang, CMake, Ninja, pkg-config, GTK 3 and libsecret development files and libmpv. See the [release workflow](.github/workflows/release.yml) for Ubuntu packages.

Optional AI recommendations are off by default. Enter your own OpenRouter key in Settings and enable recommendations there.

### Running Checks

```bash
flutter analyze --no-fatal-infos
flutter test -r expanded
```

### Building a Release APK Locally

Set `storeFile` (relative to `android/app` or absolute), `storePassword`, `keyAlias` and `keyPassword` in an untracked `android/key.properties`. Without it, local builds use debug signing. Never distribute those builds. Switching signing keys can require uninstalling the old app, which removes its data. Back up before uninstalling.

```bash
flutter build apk --release
```

## Automated Releases (GitHub Actions)

Review the [2.0 release checklist](RELEASE_CHECKLIST.md) before tagging.

This repository includes two workflows:

- **[CI](.github/workflows/ci.yml)**: Runs `flutter pub get`, `flutter gen-l10n`, `flutter analyze`, and `flutter test` on every push and pull request to `main`.
- **[Release](.github/workflows/release.yml)**: Automatically builds universal and split-per-ABI APKs (`arm64-v8a`, `armeabi-v7a`, `x86_64`), packages Linux (`.AppImage` & `.tar.gz`, plus [`scripts/install-linux.sh`](scripts/install-linux.sh)), Windows (Inno Setup `.exe` installer & `.zip`), and macOS Universal (`.dmg` & `.zip`), generates `SHA256SUMS.txt`, and publishes a GitHub Release when pushing a version tag (or triggered manually via `workflow_dispatch`). Match the tag to the version in `pubspec.yaml`.

> Configure Android release signing secrets (`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`) in **Settings → Secrets and variables → Actions** so every release APK is signed with your permanent production keystore. No AI API keys are embedded in release builds.

## License

LumaAudio is licensed under the **GNU General Public License v3.0 (GPL-3.0)**. See [LICENSE](LICENSE) for the full license text.
