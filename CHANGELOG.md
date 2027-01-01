# Changelog

All notable changes to **LumaAudio** are documented in this file.

## [2.1.4] - 2027-01-01

### F-Droid Review Fixes & Improvements
- Copied imported local audio files into persistent app storage (`local_audio/`) so they survive cache clears without throwing `FileSystemException`.
- Added a pure-Dart embedded audio tag reader (MP3 ID3v2/ID3v1, FLAC, OGG/Opus, M4A/MP4), content-based deduplication, and a delete action with confirmation for imported local tracks.
- Made automatic GitHub update checks opt-in (off by default) and added `--dart-define=DISABLE_UPDATE_CHECK=true` to disable them completely in F-Droid builds.
- Fixed failed downloads getting stuck on an endless spinner in `TrackTile` and added direct retry on the track row.
- Replaced hardcoded `hl: 'pt'` / `gl: 'BR'` YouTube InnerTube parameters with dynamic locale resolution.
- Replaced the unowned `lumaaudio.app` URL in LRCLIB `User-Agent` with the repository URL and removed the optional `HTTP-Referer` header from OpenRouter requests.

### UI
- Displayed the `LumaAudio` wordmark next to the logo in the Home screen app bar.

## [2.1.3] - 2026-12-31

### FOSS & F-Droid Preparation
- Removed proprietary Google ML Kit dependencies (`google_mlkit_translation`, `google_mlkit_language_id`) and the on-device ML Kit fallback.
- Reordered karaoke lyrics translation fallback to prefer MyMemory and public LibreTranslate servers before falling back to OpenRouter when AI is enabled and configured.
- Added Fastlane Android metadata (`en-US` and `pt-BR`) and mobile screenshots under `fastlane/metadata/android/`.

### Dependencies
- Updated `com.squareup.okhttp3:okhttp` from `4.12.0` to `5.5.1` and set Android `compileSdk = 37`.

## [2.1.2] - 2026-12-28

### Android & Mobile Fixes
- Fixed background playback permanently stopping when notification sounds play: audio interruptions are now centralized in the playback handler (just_audio's per-player handling disabled), transient focus losses report playback suppression (`playing` with `speed: 0`) so the foreground service and wakelock survive the interruption and playback auto-resumes, duck interruptions only lower the volume to 30% without pausing, and permanent focus loss pauses cleanly without ghost resumes.
- Fixed tracks stopping or skipping to the next after roughly 1 minute: mid-stream HTTP 403s from YouTube's CDN now trigger a seamless in-place stream splice when a fresh URL matches the byte length and format, the failing extraction strategy (`newpipe`, `VISIONOS`, InnerTube, ...) is deprioritized for 30 minutes in favor of alternate sources, and premature end-of-stream or player errors re-resolve and resume the same track from the last position (up to 3 attempts) instead of skipping ahead.

## [2.1.1] - 2026-12-26

### Android & Mobile Fixes
- Fixed playback failure on Android 16 devices when `just_audio`'s `AndroidEqualizer` throws `NullPointerException` (`getNumberOfBands()`) during `setAudioSource`, automatically falling back to a clean `AudioPlayer` and retrying transparently.
- Fixed ~1-minute audio playback cutoff on Android by enforcing the 1 MB cold-start Range probe on `NewPipeExtractor` streams (`hasPoToken: false`), falling back automatically to `VISIONOS` whenever a stream is cold-start gated.
- Fixed mobile video playback ("Video unavailable") by serving a local loopback HLS master playlist combining adaptive `VISIONOS` HLS video (preferring up to 1080p) and AAC audio on ExoPlayer/AVPlayer's single native clock.

### Website & SEO
- Added a custom `1280×640` social preview image (`docs/assets/social-preview.png`), Open Graph/Twitter Card tags, JSON-LD `SoftwareApplication` metadata, `robots.txt`, and `sitemap.xml`.

## [2.1.0] - 2026-12-26

### Video Playback & Official Music Videos
- Unified video and audio playback on a single playback clock (`VideoPlaybackAdapter` + `media_kit` on desktop, `video_player` on mobile) to eliminate A/V sync drift and stuttering.
- Prioritized the highest available video resolution (up to 1080p+), pairing adaptive desktop video streams with the highest-bitrate audio track inside the same player.
- Added automatic official music video lookup when opening video mode from YouTube Music audio/Art Tracks, allowing official clips to play alongside synchronized lyrics and translations.

### Desktop Home & Navigation
- Switched Home **Your Playlists** and **Artists** sections to horizontal scrolling strips with visible scrollbars, drag/wheel support, and expanded artist discovery.
- Wrapped long artist names across multiple lines instead of truncating horizontally.
- Guaranteed 3 filled mixes in **Made for You** with taller mix cards in fullscreen desktop mode.
- Removed the redundant playlist list from the left sidebar and highlighted the currently playing playlist on the Home screen with an accent border and playback badge.
- Added desktop video + lyrics and bilingual translation screenshots to the README and landing page.

### Dependencies & Tooling
- Updated GitHub Actions (`checkout` v7, `setup-java` v6, `upload-artifact` v7, `configure-pages` v6, `deploy-pages` v5), `cupertino_icons` 2.0.0, Gradle wrapper 9.9.4, Android Gradle Plugin 9.5.3, Kotlin Android 2.5.0, and `desugar_jdk_libs_nio` 2.1.5.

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
