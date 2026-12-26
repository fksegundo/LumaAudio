# LumaAudio 2.0 release review

The working tree targets `2.0.0+2`. See [CHANGELOG.md](CHANGELOG.md) for user-facing changes.

## Verified during development

- [x] **Portable backup.** Exported to Downloads through the Android document picker, uninstalled the app on a disposable API 35 device, reinstalled it and imported the file. A second export matched all 85 tracks, 2 playlists, 80 playlist entries including position, 1 favorite album and 14 plays. The fixture had no favorite artists. Unit tests cover favorite artists, repeated imports and transaction rollback.
- [x] **Statistics.** Opened monthly, annual and all-time views with 14 plays. Crashes with SwiftShader coincided with host RenderThread faults, including one during startup. The same AVD passed with `-gpu host -feature -Vulkan -no-snapshot -read-only`. Recheck on hardware if symptoms recur.
- [x] **Crossfade.** On API 35, two local 8-second silent WAV files with a 3-second overlap reached 3.58 seconds into the second track 8.7 seconds after starting. Unit tests cover equal-power gains, short tracks and disabled mixing.
- [x] **Equalizer.** Both audio pipelines receive the same settings. The controller uses dB and can initialize before Android creates the audio session. The control test checks a 3.5 dB target and reset.
- [x] **Updates and privacy.** The main shell observes the cached GitHub check. The installed package supplies the current version. OpenRouter keys use secure storage. Media browser categories and download actions use app translations.
- [x] **Karaoke.** A device test translated a sample English sentence into Portuguese with ML Kit. After selecting English as the source for a multilingual song, the Portuguese player displayed translated subtitles under the active line. Unit tests cover timestamp matching in imported translations.
- [x] **Video fallback.** In airplane mode the player reported the unavailable video, kept the offline audio playing and returned to the cover on request. Online playback remains unverified.

## Before publishing

- [ ] Compare certificates against the last distributed APK and verify signing secrets in Actions. Warn users about data loss before any signing-key change that requires a reinstall. Rotate any credentials previously distributed in release builds.
- [ ] Verify audible equalizer response, transitions across network sources, Bluetooth, Android Auto and timers on physical hardware. Check video synchronization with a compatible source, including seeking, interruptions and changing tracks.
- [ ] Validate key migration on devices with an existing key, including locked keyrings. Ensure Linux installations provide libsecret and a keyring service.
- [ ] Test clean Windows and Linux packages and a physical iOS device. Desktop uses media_kit. Native EQ controls are Android-only. Check the responsive layout at 840 logical pixels and exercise keyboard shortcuts.
- [ ] Run the release workflow only when ready to publish. Check APKs, desktop archives and SHA256SUMS.txt against the links on the website.

## Repeatable checks

Run `flutter analyze --no-fatal-infos`, `flutter test -r expanded`, `flutter build apk --debug` and `flutter build linux --release` on a Linux development host. For upgrades, exercise a schema 4 library and check that schema 5 creates the affinity table without losing playlists. Keep original audio files separate from the metadata backup.
