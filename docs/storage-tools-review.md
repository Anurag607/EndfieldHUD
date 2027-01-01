# Storage Optimization tools review

This records the initial six-tool release (`a79c65b`). The cursor/lifecycle
limitation below is resolved, and the tools expanded to ten, in the
[current foreground and cleaner review](foreground-and-cleaner-review.md).

## Delivered scope

The six core tools are reachable only through **Storage → Optimize Storage →
Tools**. No desktop module, online cleaner integration or commercial executable
was added. The feature catalog and [user guide](storage-and-activity.md#tools-inside-storage-optimization-macos)
identify each tool, its removal behavior, storage locations, read budgets and
limitations. Existing category inspection continues to enumerate actual children.

- App footprints read bounded installed bundle metadata and measure bundle files.
  Exact-identifier data paths/estimates come from the last category overview.
  Bundle removal is intentionally a Finder/official-uninstaller action. Apps
  beyond the sizing budget remain visible with unmeasured sizes and authenticated
  individual inspection, rather than disappearing or showing dummy zero sizes. Associated app data is
  explicitly marked not analyzed until an overview exists.
- Leftovers and cache review reuse the existing category classifier and reviewed
  Trash transaction. Game downloads and large opaque app-data findings remain
  report-only, including direct reverse-domain Library folders.
- Large files use actual regular-file metadata, a 100 MiB threshold, Downloads
  and Documents by default, or one explicitly chosen personal folder.
- Exact duplicates use size, full SHA-256 and byte comparison. They retain a
  fixed copy per group; copies are revalidated before and after private staging.
- Keep/ignore paths persist in private versioned JSON and apply recursively.
  A kept descendant prevents removing its parent; a kept keeper invalidates an
  old duplicate comparison. Failed state reads disable removal.

All tools share one utility worker, cancellation token and busy state. Hiding
Storage or enabling Recording cancels scans and closes the folder picker.
Started file transactions finish recovery handling. Dynamic folder scopes have
unique IDs so switching folders cannot redirect an existing Restore receipt.
Unused scopes are pruned; receipt scopes remain available during the session.
When a path appears in both the overview and a file tool, selection retains the
tool’s reviewed file proof; a regression exercises scan → select → Trash → Restore.
A retained copy is checked again after private staging; an equality failure rolls
back without overwriting any recreated source path. Reports distinguish logical
size from allocated blocks; no reclaimable-space guarantee is presented.
Module compilation caches now use ignored `.build/aster/` rather than modifying
tracked SDK caches. The user's tracked release bundle remains tracked.

## Verification

- `make check`: passes across 941 first-party runtime files.
- `make test`: passes, including 67 existing storage and 47 cleaner-tool checks
  under kernel network denial, plus policy/media/display/wallpaper/map/lifecycle probes.
- Native Trash/Restore probe: 69 checks pass using owned disposable fixtures.
- Optimized ARM64 build: zero warnings/errors with warnings treated as errors;
  579 retained Watch resources passed byte verification.
- Installed HUD diagnostics: 25 Storage Optimization and 29 telemetry assertions
  pass. The six tool routes are part of the 25-assertion suite.
- The final lifecycle diagnostic fails its opening cursor-ownership assertion
  with `appActive=false` and a non-key window. Direct and Launch Services launches
  reproduce it on this desktop. It is not recorded as a pass on the final build;
  this leaves automated foreground cursor/lifecycle coverage unresolved. No test
  was weakened or disabled to hide the failure.
- Intel whole-module typecheck: zero diagnostics with warnings treated as errors;
  this is source validation, not an Intel runtime test.

The earlier interactive candidate displayed the six nested tools, real installed
app sizes and the actual Contents directory during folder inspection. On the
final install, normal launch left a running process but computer-use could not
find a visible HUD window; foreground activation remains an explicit verification
limitation alongside the lifecycle failure above. The final tool routes and
Recording/confirmation behavior passed the installed diagnostic.

Probe files live only in owned UUID fixture directories; no actual user data is moved.
Strict deep signing verification passes. The installed executable matches the
tracked release byte for byte (SHA-256
`b7985ca96bbc2b30d3d26c8bd9b974e1be97783048d1a6e5021f5ed367697d1d`).
Runtime source hashes stayed unchanged throughout release compilation and
installation. The user profile remained byte-identical.
Private reports/screenshots stay in ignored `build/aster/verification/`.

## Security Report

**Unintended file removal / path substitution**
- **Issue**: Wrong-path cleanup and time-of-check/time-of-use races (CWE-22/CWE-367).
- **Location**: `StorageFileAccess`, `StorageFilePolicy`, `StorageOptimizationTrash`.
- **Severity**: High.
- **Status**: Mitigated.
- **Action**: Reuse descriptor-relative no-follow traversal and inode/owner checks;
  disallow protected roots/packages/cloud-only/remote/hard-linked personal files;
  authenticate bytes before and after staging; compare exclusion/root paths
  conservatively across capitalization and identify selected keeper inodes;
  never remove a duplicate's keeper
  in the same batch. Explicit review/confirmation, exclusive rename, native
  Trash, rollback and Restore remain the only mutation path.
- **Residual risk**: Another process under the same user can modify data between
  checks. Close related apps. Trash is recoverable until independently emptied;
  no scan can decide whether an equal-content file is unnecessary.

**Lost exclusions or unintended scanning**
- **Issue**: Unsafe persistent configuration or silent state failure (CWE-20/CWE-732).
- **Location**: `StorageKeepListStore`, controller and independent Trash eligibility.
- **Severity**: Medium.
- **Status**: Mitigated.
- **Action**: Bound JSON to 64 KiB/256 normalized paths; require owner-only leaf and
  state file, reject links/special files, use exclusive temporary writes and
  atomic replacement. Recheck paths at removal; fail closed on unreadable state.
  Root, descendant and alternate-capitalization exclusions have regression coverage.
- **Residual risk**: Paths renamed outside Aster need updated rules. Another
  process with the same user's privileges can edit that user's private state.

**Content access and resource consumption**
- **Issue**: Excessive local reads or private-data exposure (CWE-400/CWE-200).
- **Location**: `StorageFileWalker`, `StorageFileAccess`, tools view and controller.
- **Severity**: Low.
- **Status**: Mitigated.
- **Action**: Manual bounded scans, chunked reads, cancellation, no cloud hydration,
  no network capability; no content/hashes saved. Recording hides private
  controls/text and cancels a pending picker. Private keep/recovery records are
  the only new persistent metadata. No new dependency or privileged helper.
- **Residual risk**: OS filesystem calls can exceed cooperative time budgets;
  duplicate scans perform local disk I/O. Other local sync software has its own
  behavior and permissions. APFS shared blocks limit reclaimable-size estimates.

Guided by CodeGuard references: file-handling-and-uploads,
privacy-data-protection, write-memory-safe-systems-code, xml-and-serialization.
This is a scoped engineering review, not an independent audit or a whole-repo
95/100 certification. Inherited portable-suite failures, native Windows runtime
and physical external-display coverage remain documented in
[the earlier review](english-local-review.md). No tests were disabled to claim
100% correctness.
