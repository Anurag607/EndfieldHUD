# Storage Optimization review

## Delivered scope

macOS Storage now includes a manual optimization workflow with eight categories:
rebuildable caches, possible app leftovers, application data, developer data,
games and virtual machines, personal files, system/shared data, and unavailable
items. Category lists show allocated and logical sizes, explanations, item details
and bounded folder inspection. Existing capacity monitoring remains intact.

Only complete supported cache/possible-leftover candidates can be selected, with
nothing preselected. Review and a separate confirmation precede native Trash.
App inventory/running-app checks, private durable staging, no-overwrite rollback
and in-session restore protect recovery. Protected/personal/game/developer data
is retained. The feature adds no outbound service, dependency, shell cleanup,
privilege escalation, automatic cleanup or permanent deletion.

Inspect Folder opens the actual direct-child list rather than returning to the
category overview; Back restores the parent report. Result slots are shared across
scopes to prevent a large Library folder from starving later personal-file scopes.
Reports and undo receipts belong to the session's Storage controller, so recreating
the HUD window does not lose them. Status/path readouts are exposed to accessibility. Closing begins cancellation
and ends foreground Storage/Activity readers before the visual retraction ends.

Components are separated into model, filesystem adapter, scanner/classifier,
Trash transaction, controller and HUD subpages. The [feature guide](storage-and-activity.md)
explains scopes, heuristics, overlap/partial sizes, original-path recovery records,
Finder Put Back behavior and the macOS-only boundary. The [catalog](feature-catalog.md)
and [security review](security-review.md) cover data retention and risks.

## Verification

- `make test`: passed, including 45 synthetic Storage Optimization checks and
  the existing source, kernel-policy, wallpaper/region, display and lifecycle probes.
- Optional native Trash probe: 47 checks passed, including actual Trash and restore
  of an owned disposable fixture; networking denied.
- ARM64 and Intel whole-module typechecks: passed with warnings treated as errors,
  no compiler diagnostics.
- Source guard: passed across 934 runtime files. Map binary hashes are unchanged;
  only three required geographic references remain in the tracked text search.

- Optimized ARM64 release: passed with warnings treated as errors and no
  compiler diagnostics. All 579 retained Watch resources passed byte validation.
- Installed final app: strict deep signature verification passed; its executable
  matches the release byte for byte. SHA-256:
  `3ba6b4a242f4ac3db3b49dabae259f4b96b163a4b50bc30f44b15468011ada8c`.
- Installed category/review/confirmation/Recording diagnostic: 15 assertions
  passed, including direct-child inspection and returning to its parent report.
- Installed telemetry suite: 29 assertions passed, including immediate reader
  shutdown on closing, Storage Settings handoff and clean reopen.
- Installed lifecycle suite: 144 assertions passed.
- Normal installed app: real capacity readings, actual account name/portrait,
  manual metadata analysis and `Mozilla → updates → Applications` folder
  navigation were observed. Inspection showed actual children rather than category
  buckets. Back to Overview restored the report, with nothing selected or moved.
  The normal process was launched with `--power --no-onboarding`, without test flags.
- The final normal app's permission-limited scan reported partial/unavailable
  scopes explicitly. Standalone metadata probes and the GUI can have different
  macOS file permissions; neither bypasses them. Zero listed entries in a category
  do not prove the underlying folders are empty when scopes are unavailable.
- Profile bytes remained unchanged; final diff/format and Python syntax checks
  passed. Logs and aggregate local scan evidence stay in the ignored
  `build/aster/verification/storage-optimization/` directory.

Read-only metadata scans of the connected Mac were also performed under network
denial. They reached real Library and personal-file scopes; unavailable/partial
results remained explicit, and an incomplete app inventory disabled possible-
leftover removal. Private filenames, scan output and host screenshots are not
committed. The profile file remained byte-identical during these checks.

No real user cache or application data is intentionally removed during testing.
Native Trash tests use owned disposable fixtures. There is no whole-repository
100% or independent 95/100 quality certification. The broad inherited portable
suite's existing 52 failures are recorded in [the earlier review](english-local-review.md);
this macOS-only change does not resolve them. Native Windows and physical
external-monitor tests remain explicitly out of scope for this host.
