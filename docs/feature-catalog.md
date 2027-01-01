# Feature catalog

The running HUD performs no intentional network requests. macOS additionally
applies a kernel network-deny policy before AppKit starts and exits if it fails.
Windows has no production HTTP or embedded-browser implementation; Windows native
runtime behavior must be validated on Windows before distribution.

| Feature | Local inputs | Local behavior and storage | Permission or boundary |
| --- | --- | --- | --- |
| HUD and themes (macOS refinements) | Preferences, bundled artwork | Animated overlay, clock, colors, 60% black tint, 20-point wallpaper blur defaults, adaptive monitor sizing and passive margin instruments | Local wallpaper/display information; no screen capture or upload |
| Branding | Bundled original icon | Aster app icon, monochrome macOS menu-bar mark and Windows tray preset | No permission or remote asset service |
| Notes | Typed text, drawings, chosen media | Local notes database and media | Selected files |
| File shelf | Dropped or selected file references | Bookmarks and previews; original files stay in place | Selected files |
| Clipboard | System clipboard | In-memory history during the app session | May contain sensitive copied text; quit clears history |
| Archive | Selected documents and media | Local categories, document content and previews | Selected files |
| App shortcuts | Selected installed apps | User-triggered application launch | Launched applications have their own permissions and network behavior |
| Reader | Selected text, PDF and EPUB files | Local parsing, bookmarks and reading position | Selected files; no web reader |
| Media assembly | Selected images and videos | Local filters, edits and exports | Selected files and chosen output location |
| Projection | Local drawings and media | Local overlay and canvas | Display access |
| Now Playing | Local music-player metadata | Playback controls, embedded artwork and supplied timed lyrics | Music automation/accessibility where needed; no song metadata queries |
| Personal Profile | Local Mac account identity, typed values and selected pictures | Editable local card and image store; no account linking, credential reader or sync locks | Local account information and selected files; Recording mode hides private identity |
| Work Mode | Timer settings | Local timers and Focus controls | Accessibility or configured system shortcuts |
| Volume | Audio devices and selected apps | Local volume routing | Optional system audio capture; no recording or transmission |
| Calendar | Manually entered events | Local event store, timer, stopwatch and reminders | Optional notifications; no cloud calendar sync |
| Storage Optimization (macOS) | User-initiated local metadata scan and bounded installed-app inventory | Eight category buckets plus nested Tools: app footprints, leftovers, cache review, large files, exact duplicates, private keep/ignore paths, disk breakdown, downloads/installers, Trash review, startup review and fresh app-data drill-down; ownership evidence, explicit selection/review, recoverable Trash and in-session restore; reports in RAM, private keep/recovery records on disk | No automatic cleanup, permanent deletion, elevated access or outbound request; [scope and recovery](storage-and-activity.md) |
| Battery and activity | OS battery, disk, process and activity counters | Local live display | OS information access; no telemetry upload |
| Map | Bundled terrain, OS time-zone table/region (Mac), configured OS geographic region (Windows) and user pins | Offline map, approximate country default and local pin store | No tile server, geolocation service or location history |
| Minigame | Bundled scripts and player input | Local game state | Embedded JavaScript engine; no web browser |
| Event log | Local application events | Local event history | Logs may reveal usage; no upload |
| Launch at login | Explicit setting | OS login registration | Review the toggle in Settings |

## Storage and limits

Existing document directories and preference key names are retained,
including macOS `~/Library/Application Support/EndfieldCharge`. Renaming the app
does not migrate, erase or upload existing data. The new bundle identifier uses a
separate preferences domain, so existing appearance/settings preferences may need
to be entered again; the original domain is left intact. Data is not encrypted by this fork;
other processes running as your user may access ordinary application files.

The policy applies to the HUD process and its children on macOS. It cannot make
other applications, music players, cloud-synced folders or the operating system
local-only. Opening a file or launching an app deliberately hands control to that
application. Do not use external applications or synchronized locations for data
that must never leave your machine.

See [removed features](../REMOVED_FEATURES.md) for disabled functionality and
[security review](security-review.md) for verification scope and remaining limits.

Account Linking, its header gauge and profile sync locks have been removed; see [the removal record](account-linking.md). The local Personal Profile remains editable.

The interface is English-only. Former language preferences safely resolve to English;
there is no language menu. Unicode documents and original asset/license metadata
remain supported. Required third-party terms are in [NOTICE.md](../NOTICE.md).

Unreadable wallpaper originals use native behind-window blur while preserving the
live desktop. Its radius is controlled by macOS. If Reduce Transparency would make
that material opaque, dimming remains without the fallback blur. The HUD never
substitutes an invented wallpaper or changes the system wallpaper.
