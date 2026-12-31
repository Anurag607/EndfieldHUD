# Verified macOS review: Aster

For the later English-only, notice cleanup and map-migration changes, see
[the follow-up review](english-local-review.md). The evidence and ratings below
refer to the preceding installed build.

## Result and scope

The reviewed optimized build is installed at `/Applications/Aster.app` and runs
normally with the saved local profile. Its executable matches the build byte for
byte and passes strict deep signature verification. All implementation changes
were finished before the final build/install. Source, executable probes, graphical
fixtures and the normal installed interface were reviewed before committing.

The installed UI was observed after the opening animation: **COMMAND DECK /
LOCAL OPERATIONS**, four peripheral panels, the approximate-country map, the
saved username/portrait and no Account Linking or Sanity gauge. Display settings
show 40% background brightness (60% black tint), 20% blur, Low Power off and
Recording mode off. The local profile file's checksum is unchanged across normal
launch and manual inspection. The app is left in normal mode on Map, not in a
fixture profile.

This is verification of the connected Mac and reviewed changes, not a claim of
100% correctness on every OS, display configuration or inherited code path.

## Requirement review

| Requirement | Result and evidence |
| --- | --- |
| Local-only HUD | First-party outbound implementations and updater removed; kernel network denial enforced before AppKit; policy/local-file probes pass; installed process had no IP sockets in the observation |
| Retain local tools | 22 center sections pass navigation checks; local profile, stores and permissions remain cataloged |
| Record removals | `REMOVED_FEATURES.md` records behavior, affected components and restoration requirements |
| English interface | English-authored UI and catalogs; an unused source slot's foreign accessibility label was corrected; hidden/recycled slots are omitted from AX enumeration |
| One-word name and minimal icon | Aster bundle identity, original icon containers and menu-bar mark retained from the preceding verified build |
| New heading | COMMAND DECK / LOCAL OPERATIONS replaces the default top-left heading; app name remains Aster |
| Dark overlay and blur | Uniform 60% black tint; 20-point Gaussian radius on a 0–100-point range; final model opacity retained after opening; observed in the settled UI |
| Missing wallpaper | Original bounded geometric fallback receives the same blur; no download, screen capture, lock-screen photo or desktop setting change |
| Fuller composition | Four passive margin panels use existing snapshots/static metadata; narrowed to preserve space beside navigation; observed on the built-in display |
| Local map origin | OS time-zone table, then region; parsing/fallback and production camera migration/reopen tests pass; country highlight observed |
| Preserve user data | Former starter cameras alone migrate; custom cameras/pins pass preservation tests; saved profile remains byte-identical |
| Remove Account Linking | Mac page, services, credential bridge, avatar loader, gauge/recovery menu and profile sync locks deleted; installed navigation/16-module settings catalog have no linking entry |
| Windows account removal | Navigation/settings entry, saved/CLI route, application owner registration and startup account-cache read removed; dedicated libraries and fixtures removed in the follow-up |
| Responsive layout | Compact through 5K/ultrawide geometry probes pass; Retina layout observed; physical monitor changes explicitly skipped |
| Compiler warnings | Zero warnings/errors in optimized ARM64 release and Intel whole-module source checks; warnings are errors |
| Convenient builds | `make build`, `make typecheck`, `make check` and `make test` remain explicit; no Make target installs or launches the HUD |

## Final verification

- `make build`: optimized ARM64 release, whole-module optimization and warnings
  as errors; zero compiler warnings/errors.
- Intel whole-module source check: zero compiler warnings/errors, without claiming
  an Intel runtime test.
- `make test`: source-guard cases, kernel network denial/local file access, local
  media decoding, eight display geometries, wallpaper detail suppression and
  missing-image fallback, offline region parsing, starter-camera migration,
  custom-camera/pin preservation, portable C++ backdrop/scaling and lifecycle
  state-machine transitions.
- Installed graphical navigation: **815 assertions passed**, all 22 center
  sections, retained panel/source/host, latest-request handling, close/reopen,
  bounded motion and zero hidden animations.
- Installed graphical lifecycle: **144 assertions passed**, pointer/cursor
  ownership, finite transitions, quit cancellation and one-shot cleanup.
- Normal installed UI: saved username/portrait, new heading, map, four panels,
  appearance settings, module catalog and scrolling checked; no account entry or
  foreign authored labels in the inspected accessibility tree.
- Source guard: **966 runtime files**, including retirement checks.
- Watch packaging: 579 retained files; packed source bytes verified.
- `codesign --verify --deep --strict /Applications/Aster.app`: passed.
- Installed/release executable hashes match; retired account page/controller
  strings absent; Python syntax and `git diff --check` pass.

The final installed executable SHA-256 is
`c8901090cc4c004fcc21dfc39acf698ad0c6b1953b95b1c503e321ecdcf8f9c9`.
Diagnostic logs remain under ignored `build/aster/verification/`; screenshots,
profile contents and host location settings are not committed.

## Limits and observed intermittency

Early desktop inspection returned `cgWindowNotFound`; early timing/clock fixture
runs failed. Once the desktop was accessible, both unchanged graphical suites
passed. One later navigation attempt stopped at its active-display-clock check
while Reader was selected; the immediate unchanged recheck passed all 815
assertions, followed by all 144 lifecycle assertions. The cause of that isolated
clock-check failure is not proven. It remains a validation limitation to monitor,
not a silently relaxed assertion or a guarantee of long-session timing stability.

Physical multi-monitor testing and native Windows testing were explicitly skipped
at the user's request. Older supported macOS versions and Intel execution remain
untested. Windows retains its prior native backdrop/map presentation; the new
wallpaper renderer and margin panels are macOS refinements. Inherited Windows
parity fixtures that require retired online/multilingual behavior are not release
gates for this fork.

Wallpaper is centered aspect-fill and decoded to at most 3072 pixels per side.
If the configured original is missing/unreadable, the original geometric fallback
is generated at at most 2048 pixels per side and receives the same blur. Native
material is the last fallback if image rendering fails; macOS controls its radius.
Low Power mode sets the wallpaper radius to zero; saved custom preferences can
override defaults. No system wallpaper or security setting is changed.

The map origin is an approximation from configured OS metadata, not verified
physical location. Credentials/caches from the retired feature are preserved and
unused by the Mac app. Work Mode and the local Personal Profile remain available.
No independent security audit, performance benchmark, notarization or universal
cross-platform certification is claimed.

## Ratings after verification

Maintainer assessments using `development.md`, scoped to the reviewed fork and
changes. These are not external or automated quality certifications.

| Area | Points | Basis |
| --- | --- | --- |
| Security/privacy | 24 / 25 | Kernel denial and executable probes; retired credential/network paths; documented filesystem/other-app boundaries |
| Functional correctness | 23 / 25 | Installed UI, 815 navigation and 144 lifecycle assertions; intermittent clock observation and untested platforms remain explicit |
| Structure/readability | 19 / 20 | Small wallpaper/location/instrument components; account services removed; inherited large controllers remain |
| Documentation | 19 / 20 | Build, runtime evidence, data boundaries, fallback behavior, removals and limitations recorded |
| Feature catalog | 10 / 10 | Retained/removed behavior, local inputs/storage, permissions and restoration requirements cataloged |
| **Overall engineering review** | **95 / 100** | Verified macOS scope with the limits above |

Normalized structure/readability and documentation ratings are **95/100** each;
feature cataloging is **100/100**. A numerical review score does not mean 100%
correctness or eliminate the recorded validation limits.
