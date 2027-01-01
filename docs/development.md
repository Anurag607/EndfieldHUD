# Development

## Structure

| Location | Responsibility |
| --- | --- |
| `Sources/` | Native macOS app, local feature controllers, stores and renderer |
| `Sources/LocalOnlyPolicy.swift` | Kernel network-deny boundary, applied before AppKit starts |
| `Sources/HUDWallpaperBackdrop.swift` | Bounded local wallpaper decode and Gaussian blur; native fallback |
| `Sources/OfflineMapLocation.swift` | Approximate map origin from the OS time-zone table and region |
| `Sources/HUDPeripheralInstruments.swift` | Passive screen-margin instruments using existing snapshots |
| `Sources/StorageOptimizationModel.swift` | Scan scopes, category model, identities and cancellation |
| `Sources/StorageOptimizationFileSystem.swift` | Local-only, descriptor-relative path checks and private recovery records |
| `Sources/StorageAppDataFinding.swift` | Report-only game/download evidence, owner status and bounded macOS app registration corroboration |
| `Sources/StorageOptimizationScanner.swift` | Bounded metadata scan, app inventory and conservative categorization |
| `Sources/StorageOptimizationTrash.swift` | Rechecked eligibility, exclusive staging, native Trash and conflict-safe restore |
| `Sources/StorageOptimizationController.swift` | One worker, explicit selection, running-app checks and in-memory session state |
| `Sources/StorageOptimizationView.swift` | Storage subpages, category lists, item review and confirmation |
| `Sources/Localization.swift` | English presentation and safe interpolation |
| `windows/app/` | Windows host, module ownership and UI lifecycle |
| `windows/modules/`, `windows/core/` | Local models, presentation and storage |
| `windows/native/` | OS adapters; former network adapters now return unavailable |
| `windows/packaging/` | Local package tooling; update transport cannot connect |
| `Resources/` | Bundled artwork, fonts and byte-exact renderer inputs |
| `tools/develop.py` | Argument-based build orchestration; no install or launch action |
| `tools/check_local_only.py` | Source regression guard for outbound network APIs |
| `scripts/package-watch-resources.py` | Existing bounded, lossless resource packager |

Compatibility types and legacy preference/data identifiers intentionally retain
some original names. Renaming those keys would disconnect existing data. The new macOS bundle
identifier intentionally separates this fork's preference domain from upstream;
appearance and settings preferences are not automatically migrated. User documents and credentials are not deleted. The map store migrates only the
former fixed starter camera, preserving all pins and custom cameras; see [map.md](map.md).

## Build and validation

Run `make check` before compilation. `make test` checks known outbound API patterns and, on macOS, compiles an isolated policy probe that verifies local file access and kernel rejection of a loopback connection. It also checks local wallpaper blur, offline time-zone/region parsing, map starter migration and saved-camera/pin preservation under that policy. It does not build or launch the HUD. Use `make typecheck` to validate macOS source
without an application artifact, and `make build` for the optimized local bundle.
The release build uses Swift whole-module optimization. Resource packaging keeps
only the runtime dependency inventory and verifies retained bytes against source.
No benchmark improvement is claimed without a representative before/after run.

`make windows` requires a Windows host and builds against installed dependencies.
`make windows-test` runs the inherited CTest suites. Some inherited parity tests
assert removed multilingual or online behavior and require replacement before
being used as release gates for this fork. Renderer input exports are not all
present in the upstream checkout. Do not treat an incomplete developer package
as a tested distributable release.

The source guard is deliberately narrow and reviewable. It catches known outbound
API calls, missing startup enforcement, updater metadata and bundle-name errors.
It cannot replace review, traffic observation or native platform testing. A
separate application can still access the network after a user launches it.

## Review rubric

A 95/100 score is a target, not an independently measured result. Use this rubric
for a human review or configure an agreed scoring tool before assigning a score:

| Area | Points | Acceptance evidence |
| --- | --- | --- |
| Security and privacy boundaries | 25 | No outbound implementation, fail-closed macOS policy, documented limits |
| Functional correctness | 25 | Platform compilation, focused regression checks, local-feature smoke tests |
| Readability and structure | 20 | Named boundaries, small adapters, no shell interpolation in new tooling |
| Documentation | 20 | Reproducible commands, storage/permission disclosure, architecture and limitations |
| Feature catalog and maintenance | 10 | Retained/removed feature tables, component references and restoration requirements |

Do not award points for unrun Windows tests, unverified runtime behavior or assumed
performance gains. Existing rendering and store code is substantial; this fork
has not rewritten or independently proven every inherited algorithm.

## Validation for this change

The optimized ARM64 app built successfully with `-O`, whole-module optimization
and warnings treated as errors. Intel source also passed a whole-module
warnings-as-errors type check. The declared deployment targets are macOS 11 for
Apple Silicon and 10.15.4 for Intel; the build SDK must be macOS 26 or newer.
Runtime testing on those older OS versions has not been performed.

`make test` passes the network guard, kernel network-deny/file-access probe, local
video metadata/frame decoder, logical display scaling, portable C++ backdrop and
scaling checks, and HUD lifecycle state transitions. The app's ad-hoc signature
and packaged resources were independently verified. The later installed-app verification is recorded in [review.md](review.md).

Swift 6.4.4's closure specializer asserted on the original entrance callback graph.
Named callback factories retain weak ownership and generation checks while keeping
the release optimizer enabled. The finite callback construction boundaries use
`@inline(never)`; there is no global optimization or diagnostic suppression.

See [the final review](review.md) for the requirement matrix, evidence, ratings and
remaining native Windows/interactive validation limits.

The [English-only follow-up](english-local-review.md) records the later portable
build, nine focused CTest passes and the 52 failures in the broad inherited suite.
Use that report for the current validation boundary.

## Storage Optimization validation

`make test` also runs `tools/verify_storage_optimization.swift` against owned,
disposable fixtures under the kernel network-deny policy. It covers category and
sparse/hard-link accounting, partial/incomplete scans, FIFO metadata, symlink and
inode replacement, fresh app inventory, rollback, recovery permissions, restore
and controller cancellation/selection. It does not scan or clean real user data.

After `make test`, the optional
`build/aster/verify-storage-optimization --native-trash` exercises native macOS
Trash and targeted restore using only a disposable fixture. It neither enumerates
nor empties the user's Trash. A failed native test can leave that dummy item in
Trash or its owned temporary recovery folder; inspect before rerunning.

After building, run the fixture-only graphical diagnostic:

```sh
build/aster/release/Aster.app/Contents/MacOS/Aster --ui-test --storage-optimization-smoke-test
```

This opens categories, selects a synthetic item, reviews confirmation and checks
Recording mode privacy and clean exit. It never confirms a real removal. Quit any
normal instance first. `--ui-test` uses isolated stores and synthetic identity;
launch normally afterward to return to your actual profile. See
[the storage review](storage-optimization-review.md) for verification evidence.
