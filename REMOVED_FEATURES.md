# Removed features

Aster is a local-only fork. This catalog records intentional removals so
future work can restore them deliberately. Git history retains the original code;
no remote implementation is hidden behind an opt-in switch in this version.

| Feature | Removed behavior | Replacement | Components |
| --- | --- | --- | --- |
| About metadata rows | Network, Author, Credits and License rows and the Credits subpage | App/version plate and local build status; required notices remain in the bundle/repository | macOS `HUDSettingsCanvas.swift`, Windows `settings_canvas.*` |
| Release discovery | GitHub API requests, scheduled update checks and release notifications | Local-only status in About | `HUDGitHubRelease.swift`, `HUDUpdateController.swift`, Windows `update_platform.cpp` |
| Self-updates | Sparkle downloads, upstream feed trust, installation and relaunch | Build a reviewed checkout manually | `Info.plist`, `updates/`, `HUDUpdateController.swift` |
| Account Linking page and controls | Entire linking page, navigation tile, Connect action, credential access, sync controller, header Sanity gauge/recovery popover and profile sync locks | Editable local Personal Profile; no linking interface | Former macOS `HypergryphAccount*.swift`, `HUDAccount*.swift`; Windows account sources, dedicated tests, preview assets and registration removed |
| Account synchronization | Authenticated profile, bindings and credential refresh requests | Old caches/Keychain entries are left untouched and are no longer read by the Mac app | Git history; no retained Windows account transport or test helper |
| Remote avatars | HTTP image downloads | Existing local/cached profile artwork | Former `HypergryphAvatarLoader.swift` (Git history) and Windows account transport |
| Lyrics discovery | LRCLIB and NetEase queries containing track metadata | Timed lyrics supplied locally by the player | `NowPlayingLyrics.swift`, Windows `now_playing_web.cpp` |
| Remote cover art | HTTP artwork and catalog downloads | Embedded artwork and local media remain | `NowPlayingArtwork.swift`, Windows `now_playing_web.cpp` |
| External feedback and release links | Opening a browser from HUD settings or About | Read the repository documentation locally | `AppDelegate.swift`, Windows `application.cpp` |
| Other interface languages | Translated UI catalogs, language menus and obsolete documentation artwork | English interface; legacy preference identifiers still decode | Localization sources, menus, catalog generators, locale folders and READMEs |
| Generated wallpaper replacement | Opaque gradient/contour image when the configured original was unavailable | Native translucent backdrop; dimming alone when needed for system accessibility settings | `HUDWallpaperBackdrop.geometricFallback` (Git history) |

## Requirements before any restoration

Restoring any network feature changes the product's local-only promise. Do so in a
separately reviewed change, update the feature and privacy catalogs, revise the
network regression check and explicitly revise the macOS kernel policy. Require
specific consent before sending local context, minimize transmitted fields and
retain bounded responses, verified TLS and trusted signed updates. Never silently
fall back from a local operation to a remote service.

Original legal notices, binary asset provenance and Unicode test inputs are retained.
These do not enable additional interface languages. English player controls remain available.

The account-page removal also removes its optional Work Mode header display;
Work Mode itself and its own timer remain available. The archived `sanity`
placement and related preference fields are accepted only to preserve old layouts;
they have no drawing, click target, setting or account service behind them.
No stored credential or user profile is deleted as part of removing the feature.

The retired Windows account paths are listed in [the removal inventory](docs/retired-account-files.txt). Local Archive storage protections now live in `windows/native/protected_storage.*`; their owner-only file handling and DPAPI operations are preserved.

The generated geometric wallpaper fallback was removed because it could hide the
actual desktop when the configured original was unavailable. A native translucent
backdrop now preserves the live background instead.
