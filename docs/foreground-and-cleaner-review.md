# Foreground lifecycle and cleaner expansion review

## Foreground correction

The failing launch started a full HUD directly inside
`applicationDidFinishLaunching`, before AppKit completed its activation handoff.
The panel could remain non-key while its opening animation was already running.
A separate issue left the host without its cursor tracking area until AppKit's
first mouse/layout tracking pass. An isolated AppKit probe under the same kernel
network-deny policy established that activation is asynchronous; initial key and
active flags are false before the next event-loop turn.

The shared panel also used the nonactivating style for an explicitly activating
HUD, which made the focus handoff unreliable on reopen. It is now an ordinary
borderless panel; passive battery display still has `allowsKey=false` and uses
`orderFrontRegardless` without requesting activation. A standalone passive-panel
probe remained inactive/non-key throughout. Apple documents that
[nonactivating panels do not activate their app](https://developer.apple.com/documentation/appkit/nswindow/stylemask-swift.struct/nonactivatingpanel)
and [orderFrontRegardless does not change the key/main window](https://developer.apple.com/documentation/appkit/nswindow/orderfrontregardless%28%29).

Startup now continues once on the next main-loop turn after setting accessory
policy. The host and source install their tracking areas when attached to the
window, before deployment. The existing checks for key-window ownership, native
editor/drag cursors, bounded motion and clean teardown remain intact. The lifecycle
assertions were not relaxed, skipped, delayed with arbitrary sleeps, or replaced
with synthetic cursor ownership. No recurring activation retry or global cursor
polling was introduced.

## Cleaner scope and polish

The user selected all the proposed storage additions plus polish. The ten tools
remain inside Storage Optimization; [the feature map](cleaner-feature-map.md)
compares implemented workflows with the documented commercial tools.

- Disk breakdown and nested inspection measure actual local metadata in read-only
  scopes. No selected volume gains cleanup authority.
- Downloads/installers reviews regular installer candidates by extension and
  files modified at least 90 days ago. In-progress downloads are excluded. The
  existing review/confirm/Trash/Restore boundary independently rechecks eligibility.
- Home Trash review is read-only. Denied access stays unavailable; Finder is a
  manual handoff. No permanent deletion or emptying was added.
- Login/startup review reads classic user/machine launch plists only and links to
  macOS Settings. It neither executes nor disables entries. Arguments after the
  executable and environment variables are not displayed or saved. Modern macOS
  background items are not inferred from private databases.
- App footprints now run a fresh bounded app-data scan and expose exact-identifier
  Related app data with actual nested inspection. Shared-vendor association is
  deliberately not guessed. Selected data retains its current reviewed snapshot.
- Reports sort by allocated size, name or modification time. Duplicate groups
  retain their keeper/copy order. The ten-card launcher fits the existing canvas.

## Verification

The final optimized build is installed at `/Applications/Aster.app`.

- Installed lifecycle: **144 assertions pass on three fresh launches**, including
  a cold launch, a repeat, and another launch after storage/telemetry testing.
  All original opening/reopen/native-cursor/idle/quit/teardown assertions remain.
- Installed Storage Optimization: **35 assertions pass**, covering ten tool routes,
  app-data drill-down, selection, confirmation, Recording redaction and clean exit.
- Installed telemetry: **29 assertions pass**, including reader shutdown and reopen.
- Optimized ARM64 build and Intel whole-module source check: zero diagnostics
  with warnings treated as errors. All 579 retained Watch resources pass byte checks.
- Native Trash/Restore: **69 checks pass**, using disposable fixtures only.
- Normal app: cold foreground launch, saved real profile, all ten menu cards,
  real startup metadata, real folder sizes and direct-child inspection observed.
  The native folder picker opens and Cancel returns to the same tool page.
  Unavailable/partial scopes are reported; no real user files are selected/moved.
- Strict deep code-sign verification passes; installed and tracked release
  executable hashes match. Runtime source hashes remained frozen throughout
  the final build. The saved profile remained byte-identical.

Executable SHA-256:
`dcb9174c8db60600ee6adc3969b2d2de5f30042df4de91c63e607eb018856388`.
Private logs are in ignored `build/aster/verification/foreground/`.
Tests use owned UUID fixture directories; no actual user data is selected or moved.

- Source guard: 942 first-party runtime files; local-only boundary retained.
- Backend suite: 67 storage checks and 61 cleaner-tool checks, including fresh
  app data, installer Trash/Restore, read-only disk/Trash/startup review, malformed
  configuration handling and omission of startup argument/environment secrets.
- Additional limits: startup plists ≤1 MiB each, ≤8 MiB total, three seconds of
  reading/parsing after a bounded metadata scan; read-only scans ≤200 results,
  ≤12 seconds total and four seconds per root, with cooperative cancellation.

Native Windows and physical external-monitor testing remain skipped as requested.
The inherited broad portable-suite failures remain in the earlier review; this
change does not turn that suite into a passing gate. No independent numerical
quality certification or universal 100% correctness claim is made.

## Security Report

**Unsafe cleanup authority**
- **Issue**: Unintended deletion of inspected disk, Trash or startup data (CWE-22).
- **Location**: Inspection scope, `StorageReadOnlyTools`, independent Trash eligibility.
- **Severity**: Medium.
- **Status**: Prevented.
- **Action**: Inspection scopes have no cleanup authority. Startup is never run or
  edited. Only regular reviewed personal downloads enter the existing transaction;
  known game/large app-data restrictions and protected roots remain intact.
- **Residual risk**: Age/installer extension is a review clue, not proof of junk.
  Users must review selected files; Trash remains recoverable until emptied elsewhere.

**Foreground and native cursor ownership**
- **Issue**: Startup and tracking initialization races affecting reliable input ownership.
- **Location**: `AppDelegate.startApplication`, `SystemHUDView.viewDidMoveToWindow`,
  `HUDSourceWatchView.viewDidMoveToWindow`.
- **Severity**: Low.
- **Status**: Remediated; installed lifecycle and normal-mode verification pass.
- **Action**: Defer startup until AppKit completes launch; install tracking when
  attached. Retain key-window checks, native-control yielding and teardown.
- **Residual risk**: Other apps can legitimately take focus; Aster retains its
  configured close-on-focus-loss behavior rather than repeatedly stealing focus.

**Local metadata and configuration privacy**
- **Issue**: Excessive reads, malformed plists or disclosure of launch arguments
  and environment secrets (CWE-400/CWE-200).
- **Location**: `StorageReadOnlyTools` and Recording-mode tool pages.
- **Severity**: Low.
- **Status**: Mitigated.
- **Action**: Bound reads/parsing, authenticate no-follow file descriptors, avoid
  executing configurations, omit arguments/environment from reports, keep all
  results in RAM and apply Recording redaction. Network policy is unchanged.
- **Residual risk**: OS I/O can exceed cooperative deadlines. Filesystems, APFS
  shared blocks and permissions limit completeness and reclaimable-size estimates.

Guided by CodeGuard: privacy-data-protection, file-handling-and-uploads,
xml-and-serialization and write-memory-safe-systems-code. Existing storage
safeguards and residual risks remain in [the storage review](storage-tools-review.md).
