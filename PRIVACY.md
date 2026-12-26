# Privacy Policy — LumaAudio

LumaAudio is designed as a **local-first, privacy-respecting** open-source music player.

## What LumaAudio Stores on Your Device

- Your music library, playlists, liked tracks, favorite artists, and favorite albums.
- Your listening history and monthly/annual statistics.
- Your offline downloaded audio files and cached lyrics.
- All app settings and preferences (stored locally in SQLite via Drift).

LumaAudio does **not** require an account, does **not** operate a tracking backend, and does **not** operate its own analytics service.

## Network Requests Made by the App

When loading recommendations or using online features, LumaAudio communicates directly from your device with:

- **Audio / Metadata sources** (YouTube / YouTube Music InnerTube & NewPipeExtractor) to search tracks, browse artists/albums, and stream or download audio.
- **LRCLIB** (`lrclib.net`) to fetch time-synced karaoke lyrics. The player may also request available captions for an alternate video recording when opening its lyrics.
- **Spotify public embed/page** only when you explicitly paste a public playlist link to import it.
- **GitHub Releases API** on opening the main interface (successful checks are cached for 24 hours) and when checking manually.
- **Optional video** requests a video stream from YouTube for the current track only after tapping the video control. This can use mobile data even when audio is cached.
- **Optional karaoke translation** sends the lyric lines displayed in the player to OpenRouter when AI is enabled and configured, or to MyMemory (api.mymemory.translated.net) and public LibreTranslate servers (translate.fedilab.app and translate.cutie.dating) when requested via the translation button. If those services are unavailable on Android or iOS, Google ML Kit can translate locally. Google supplies language models and its SDK can send diagnostic data.

Taste scores are computed on the device. Discovery and radio can send artist names or song searches derived from your library to YouTube Music even with AI disabled.

JSON backups contain library metadata, favorites, playlists and up to 2,000 recent plays. They exclude audio files and the OpenRouter key. Anyone with access to the exported file can read it.

## Optional AI Features (Opt-In Only)

- Optional natural-language AI features powered by **OpenRouter** are **disabled by default**.
- Nothing from your listening history, liked tracks, or playlists is ever sent to OpenRouter unless you explicitly enable AI recommendations in Settings and provide your own API key.

- The app stores a key entered in Settings in platform secure storage. A previous SQLite key is migrated when read. Remove it in Settings when you no longer need it.
