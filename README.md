# Aster

A local desktop HUD for macOS and Windows, based on EndfieldHUD. Keep notes,
files, timers and desktop tools close at hand in an animated overlay. The
interface is English.

**Local-only:** the app has no production HTTP downloader or embedded sign-in
browser. Updates, account syncing, remote artwork and lyrics searches are
unavailable. macOS also denies networking in the kernel before application
startup and refuses to run if that policy cannot be applied.

## Build

Use the checked-out source and installed platform tools. Build commands never
install, open, upload, publish or download dependencies.

```sh
make help        # Commands and output locations
make check       # Static checks only; no application build
make test        # Regression guard + macOS kernel policy probe; no HUD launch
make typecheck   # macOS: check Swift without producing an application
make build       # macOS: optimized build/aster/release/Aster.app
make debug       # macOS: debug build/aster/debug/Aster.app
make windows     # Windows: CMake + Windows SDK, x64
make clean       # Remove only build/aster
```

macOS requires Xcode with a macOS 26 or newer SDK and Python 3. The verified
toolchain is Swift 6.4.4 with SDK 27.3. Windows
requires CMake 3.25+, Visual Studio with C++20 and a current Windows SDK, Python 3
and a Make implementation. `python tools/develop.py windows` works without Make.
The Windows port retains its upstream incomplete-developer-build safeguards:
missing exported renderer inputs can prevent a distributable Windows package.
See [development](docs/development.md) for validation and build limitations.

## Use

The app lives in the menu bar on macOS and the notification area on Windows.
Its default summon shortcut is Control + backtick. Use Settings to adjust the
appearance, shortcut and launch-at-login behavior. Close the overlay to leave
the app running; Quit ends the session and clears clipboard history.

Local notes, files, clipboard history, reader, media editing, music controls,
calendar, activity displays, offline map, minigame and personal profile remain.
Permissions are requested by the features that need them. Audio controls may
require system audio capture; Focus and music controls may require Accessibility
or Automation. Existing document paths remain. The new macOS bundle identity has separate
preferences; existing appearance settings are not automatically migrated.

## Documentation

- [Feature catalog and data boundaries](docs/feature-catalog.md)
- [Removed features and restoration requirements](REMOVED_FEATURES.md)
- [Security review and remaining limits](docs/security-review.md)
- [Development, architecture and quality rubric](docs/development.md)
- [Verified results and final review ratings](docs/review.md)
- [Third-party notices](NOTICE.md)

English-only refers to the interface and authored documentation. Original legal
notices, third-party artwork/provenance, Unicode parser test vectors and foreign
application control selectors remain intact. User documents may use any language.

## License

Original code is MIT licensed; see [LICENSE](LICENSE). Upstream copyright notices
are preserved. Bundled game artwork, fonts and third-party components retain their
own terms. This unofficial fork is not affiliated with the original game owners.

Storage cleaner tools are under **Storage → Optimize Storage → Tools**: app footprints, possible leftovers, cache review, large files, exact duplicates and keep/ignore paths. See [storage behavior and limits](docs/storage-and-activity.md#tools-inside-storage-optimization-macos).

The expanded [cleaner feature map](docs/cleaner-feature-map.md) covers disk breakdown, downloads/installers, read-only Trash/startup review, fresh associated app data and report sorting. All remain inside Storage Optimization.
