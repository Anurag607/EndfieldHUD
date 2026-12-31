# English-only and offline-map follow-up

This report covers the follow-up to the installed macOS review in `review.md`.
It does not certify every inherited Windows implementation or parity fixture.

## Changes reviewed

- Removed the old credits document at the user's request. `NOTICE.md` and the
  component license files retain required third-party terms and provenance.
- Repository-wide case-insensitive search for the requested country name now
  returns three text matches, all in `Resources/WorldMap/Countries-SOURCES.json`:
  two map country labels and the original dataset URL. No search exclusion was
  added. Both map binaries are byte-identical to the preceding commit.
- The interface has one language. Retired preferences resolve to English, with
  no language selector. Unicode documents and their glyph fallbacks remain
  supported; original legal notices and immutable renderer data are retained.
- Removed the dedicated Windows account implementation, fixtures, preview
  resources, catalog generators and unused embedded-browser SDK. The removed
  account paths are recorded in `retired-account-files.txt`; behavior and
  restoration requirements are in `../REMOVED_FEATURES.md`.
- Extracted Archive's existing owner-only file handling and current-user DPAPI
  helpers into `windows/native/protected_storage.*`. Function-body comparison
  confirmed those operations were preserved, apart from error-message wording.
  Existing user credentials and documents were not deleted.
- macOS resolves canonical time-zone paths and older aliases before formatting
  region. Former starter coordinates migrate at every saved zoom, including
  version-4 archives. Custom centers and pins survive save/reopen tests.
- Windows no longer starts at a fixed country: it reads configured OS geographic
  region metadata offline, or uses a neutral origin when unavailable. This is
  an approximation, not verified physical location. Native execution is untested.
- Removed the opaque generated wallpaper fallback. Missing/unreadable originals
  now use [native behind-window blur](https://developer.apple.com/documentation/appkit/nsvisualeffectview/blendingmode-swift.enum/behindwindow), preserving the live desktop. With Reduce
  Transparency enabled, that fallback uses dimming alone to avoid an opaque
  system material. Readable images retain the bounded 20-point Gaussian path;
  the native fallback radius is controlled by macOS. No wallpaper setting,
  capture permission, private cache or network access is added.
- The build recreates only its managed output bundle and refuses symlinked
  output paths, so retired packaged resources cannot survive a successful build.

## Verification

- `make check`: passes across 927 first-party runtime files.
- `make typecheck`: passes with warnings treated as errors.
- Intel whole-module source check: passes with no compiler warnings/errors;
  this is not an Intel runtime test.
- `make test`: passes source-guard cases, kernel network denial/local file
  access, bounded local media decode, display geometry, wallpaper blur/fallback,
  offline region parsing, map migration/persistence and lifecycle probes.
- Portable C++ build with installed ICU/SQLite: completes. The incremental
  checked build has no compiler warnings; the broader portable build emits
  existing static-library duplication advisories from the macOS linker.
- Nine focused CTest suites pass: English settings migration, localization,
  font fallback, map state, map store, map geography, map raster, map loading,
  and third-party package notices.
- The broad inherited CTest run passes 145 of 197 suites; 52 fail. Failures
  include obsolete translated/online behavior, old product/default assertions,
  frozen layout oracles and unrelated runtime expectations. They were not
  disabled or relabeled as passing. That suite is not a passing release gate.
- `git diff --check`, Python syntax and map binary comparisons pass.

The final optimized ARM64 release built with zero compiler warnings/errors and
was installed at `/Applications/Aster.app`. Strict deep signature verification
passes and the installed executable matches the release byte for byte. Its
SHA-256 is `50480be0e31a7dcf6f498d8573f15b37069bb235d80e6eb4bdd039518af7ad1b`. The bundle contains `NOTICE.md` and no retired credits
resource. Its 579 retained Watch resources passed byte verification.

The installed final build passes **815 navigation** and **144 lifecycle**
assertions. The normal interface was inspected with the saved profile: correct
username/portrait, COMMAND DECK / LOCAL OPERATIONS, four margin panels, 3× local
map, no account entry or language menu, 40% brightness and 20% blur, Low Power off.
The profile file remained byte-identical. The app is left in normal mode on Map.

The user confirmed that Reset view restores the expected country on the second
Mac. That screenshot showed a saved zoom/pin view alongside a correct offline
region reference; the installed version alone was not the cause of that view.
The second Mac's wallpaper appearance after this final fallback change remains
unverified. A window-only capture on the connected Mac does not establish the
appearance of the composited desktop beneath native blur. No claim of exact
20-point blur is made for the OS-controlled native fallback.

Diagnostic logs are under ignored `build/aster/verification/english-local/`;
user profile contents, screenshots and host settings are not committed.

## Security review and limits

CodeGuard guided the source review of file handling, serialization, native code
and interpolation boundaries. The change adds no outbound service or permission.
Map parsing retains numeric, size and coordinate bounds; unsafe records retain
existing rejection/preservation behavior. No new security issue was identified
within these changed boundaries. This is not an independent security audit.

The previous numerical ratings apply to the scoped macOS review they describe.
No new whole-repository 95+/100 or 100% correctness claim is made while the
broader port suites remain failing. Native Windows, physical monitor changes,
older macOS execution and the second laptop itself have not been tested here.
