# Changelog

All notable changes to **LumaAudio** are documented in this file.

## [2.0.0] - 2026-12-26

### Listening and discovery
- Added on-device taste scoring, mixes, continuous radio and annual listening summaries.
- Added queue editing, play next, speed controls, a sleep timer and two-player crossfade.
- Added Android equalizer presets, loudness controls and a local files category in the media browser.

- Added per-track video on mobile, translated LRC subtitles and optional on-device translation with ML Kit.

### Library, Playlists & Settings
- Added custom playlist covers: deterministic offline procedural covers seeded by playlist name (12 icons, 8 palettes, 4 textures), automatic 2×2 4-album mosaics, and local image uploads.
- Unified the `+` playlist menu to create new playlists with live cover preview or import public **Spotify**, **YouTube / YouTube Music**, and **CSV** playlists with Sync or Copy modes.
- Added local audio import, ordered playlist synchronization, JSON export and restore, language preferences and GitHub release checks.
- Backups include up to 2,000 recent plays. Choose the destination in the system save dialog. Restore runs in one transaction. Audio files must be copied separately.

### Desktop
- Added Linux, Windows, and macOS desktop support with `media_kit` (Linux/Windows) and native `AVPlayer` (macOS), responsive sidebar navigation, persistent bottom player bar, keyboard shortcuts, and an integrated frameless titlebar on Linux (Wayland/X11).
- Added automated desktop release packaging: Linux `.AppImage` + `.tar.gz` + one-line installer (`scripts/install-linux.sh`), Windows Inno Setup `.exe` installer + `.zip`, and macOS Universal `.dmg` + `.zip`.


### Security & Privacy
- Moved the OpenRouter key to platform secure storage and added migration for existing keys.
- Added support for Android production signing via `android/key.properties` and GitHub Actions Secrets (removed debug signing from CI releases).
- Removed `OPENROUTER_API_KEY` build-time injection from `.github/workflows/release.yml` so no API credentials are ever embedded in distributed APKs.
- Added explicit **opt-in** consent (`ai_recommendations_enabled`, disabled by default) and user-supplied API key (BYOK) support for OpenRouter AI features.

### Reliability
- Protected imported audio originals from download removal and excluded local tracks from network downloads.
- Fixed the period shown in annual listening summaries and localized month names.
- Hardened `DownloadManager` with `Content-Range` parsing/validation, strict final file-size verification before atomic `.part` rename, and persistent resume support on network interruptions (`DioException`).

### Website & Repository Governance
- Redesigned the landing page (`docs/index.html`) for multi-platform v2.0.0 with a multi-device Hero, 6-card Bento feature grid, interactive Desktop & Mobile screen tour, OS-detecting Download Hub (Linux, Windows, macOS, Android), `og:image` / Twitter Card metadata, and a transparent privacy FAQ.
- Added `CONTRIBUTING.md`, `SECURITY.md`, `PRIVACY.md`, `CHANGELOG.md`, GitHub issue templates, Dependabot configuration, and an architecture diagram in `README.md`.

## [1.0.0] - 2026-12-25
- Initial public release of LumaAudio with high-quality streaming, offline downloads, Spotify link/CSV playlist import, synced karaoke lyrics (LRCLIB), HD artwork, listening stats, and EN/PT/ES localization.
