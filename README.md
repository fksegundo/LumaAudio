# LumaAudio

Independent, open-source mobile music player built with Flutter, focused on high-quality streaming, offline downloads, playlist portability, and clean playback UX.

## Disclaimer

> **LumaAudio is an independent, open-source project and is not affiliated with, endorsed by, or sponsored by YouTube, Google, or Spotify.**
>
> All trademarks, service marks, and copyrights belong to their respective owners. This project does not use any third-party trademark in its application name.

## Features

- **High-quality streaming & offline downloads**: Prefers the highest available audio bitrate per platform (Opus/WebM, OGG, or AAC/M4A on Android; M4A/AAC on iOS) with atomic `.part` downloads, Wi-Fi-only gating, and live percentage/size progress.
- **Playlist import**: Import public playlists via link or CSV exports (Exportify, TuneMyMusic, Soundiiz) with weighted matching and idempotent re-sync.
- **Artist & album pages**: Spotify-style artist pages featuring Top 10 popular tracks, full albums/singles grid, follow/favorite toggles, and quick navigation from Player, Home, Search, Albums, and Stats.
- **Synced karaoke lyrics**: Time-synced lyrics powered by LRCLIB with centered active-line tracking and local caching.
- **HD artwork**: Automatic resolution upgrades for covers across the player, artist heroes, lockscreen, and Bluetooth displays with safe fallbacks.
- **Listening statistics**: Monthly and all-time summaries showing total listening time, play counts, top artists, and top tracks.
- **Personalized discovery**: Smart mixes, custom playlist creation, and end-of-playlist suggestions cached locally.
- **Background playback & Bluetooth**: Full `MediaSession` / AVRCP controls and `MediaBrowser` support.

## Architecture & Stack

- **Framework**: Flutter & Dart
- **State management**: Riverpod
- **Navigation**: `go_router`
- **Local database**: Drift (SQLite)
- **Audio & background service**: `just_audio`, `audio_service`, `audio_session`
- **Native Android extraction**: `NewPipeExtractor` via Kotlin `MethodChannel` + OkHttp
- **Lyrics**: LRCLIB API

## Getting Started

```bash
flutter pub get
flutter test -r expanded
flutter build apk --release
```

### Optional Build Configuration

Copy `.env.example` to `.env`, set your OpenRouter API key, and pass it at run/build time:

```bash
cp .env.example .env
flutter run --dart-define-from-file=.env
flutter build apk --release --dart-define-from-file=.env
```

## License

LumaAudio is licensed under the **GNU General Public License v3.0 (GPL-3.0)**. See [LICENSE](LICENSE) for the full license text.
