# Removed network features

Aster is a local-only fork. This catalog records intentional removals so
future work can restore them deliberately. Git history retains the original code;
no remote implementation is hidden behind an opt-in switch in this version.

| Feature | Removed behavior | Replacement | Components |
| --- | --- | --- | --- |
| Release discovery | GitHub API requests, scheduled update checks and release notifications | Local-only status in About | `HUDGitHubRelease.swift`, `HUDUpdateController.swift`, Windows `update_platform.cpp` |
| Self-updates | Sparkle downloads, upstream feed trust, installation and relaunch | Build a reviewed checkout manually | `Info.plist`, `updates/`, `HUDUpdateController.swift` |
| Account sign-in | Embedded official-site browser, injected credential bridge and browser popups | Sign-in reports unavailable; local personal profile remains | `HypergryphAccountLogin.swift`, Windows `hypergryph_account_webview.cpp` |
| Account synchronization | Authenticated profile, bindings and credential refresh requests | Local data is preserved; sync fails closed | `HypergryphAccountAPI.swift`, Windows `hypergryph_account_transport.cpp` |
| Remote avatars | HTTP image downloads | Existing local/cached profile artwork | `HypergryphAvatarLoader.swift` and Windows account transport |
| Lyrics discovery | LRCLIB and NetEase queries containing track metadata | Timed lyrics supplied locally by the player | `NowPlayingLyrics.swift`, Windows `now_playing_web.cpp` |
| Remote cover art | HTTP artwork and catalog downloads | Embedded artwork and local media remain | `NowPlayingArtwork.swift`, Windows `now_playing_web.cpp` |
| External feedback and release links | Opening a browser from HUD settings or About | Read the repository documentation locally | `AppDelegate.swift`, Windows `application.cpp` |
| Other interface languages | Chinese, Japanese and Korean UI catalogs, menus and translated READMEs | English interface; legacy preference identifiers still decode | Localization sources, locale folders and READMEs |

## Requirements before any restoration

Restoring any network feature changes the product's local-only promise. Do so in a
separately reviewed change, update the feature and privacy catalogs, revise the
network regression check and explicitly revise the macOS kernel policy. Require
specific consent before sending local context, minimize transmitted fields and
retain bounded responses, verified TLS and trusted signed updates. Never silently
fall back from a local operation to a remote service.

Original legal notices, binary asset provenance, Unicode test inputs and selectors
used to identify controls in third-party music players are retained. These are not
additional interface languages. Legacy transport type names remain to avoid
unrelated changes to callers; their implementations cannot open a connection.
