# Retained game data review

The new reporting path covers direct reverse-domain app folders in `~/Library`,
plus the existing Containers, Application Support and user Caches scopes. Game
asset/name clues and local app game-category metadata identify possible downloaded
content. Large opaque reverse-domain app folders are also reported without being
assigned an invented game identity. Ownership distinguishes a matching app,
registered app, related vendor, possible leftover, and unverified status.

These additions do not authorize removal. Findings are report-only, including
large app-data findings; the Trash boundary independently rejects them. Existing
ordinary cache/small-leftover cleanup retains its previous confirmation and
recovery checks. The [user guide](storage-and-activity.md) and
[research comparison](orphan-data-research.md) explain thresholds, evidence,
commercial-cleaner documentation, false positives and external-disk limits.

## Validation

- Focused suite: 67 checks pass under kernel network denial, including the prior
  transaction/recovery cases and 22 new reporting/ownership cases.
- Cases include nested Unreal payloads, Wuthering Waves/NTE name hints, sparse
  logical-versus-allocated sizes, opaque large folders, game Info.plist categories,
  exact/related/unknown ownership, unavailable registered paths, lookup cancellation,
  irrelevant Library siblings, personal-folder exclusion and removal rejection.
- ARM64 source typecheck passes with warnings treated as errors.

- Final optimized ARM64 build and Intel whole-module typecheck pass with warnings
  treated as errors and no compiler diagnostics. The source guard passes across
  935 runtime files; all 579 retained Watch resources pass byte validation.
- Installed final HUD: 15 Storage Optimization and 29 telemetry assertions pass.
  Deep strict code-signature verification passes, and installed/release executables
  match byte for byte. SHA-256:
  `2832762ca992822a6e3eddd630a8310e75c65e1dec00a84ca5bc34037c0c88d0`.
- A read-only metadata scan of the actual Mac completed under network denial.
  Normal installed Aster was also opened with the actual profile, capacity readings
  and an explicit analysis. Its new game-report explanation and partial-scan
  state were observed. No game-content findings were produced within these scan
  limits; this is not a claim that Wuthering Waves/NTE are installed, absent, or
  verified against an actual uninstall on this Mac.
- Nothing was selected or removed in the normal app. Profile bytes remain
  unchanged. Research, test, typecheck and build evidence is scoped to macOS;
  native Windows and physical external-monitor checks remain unrun as previously
  agreed. The broader inherited portable-suite limits remain in
  [the earlier review](english-local-review.md).
- Logs and aggregate actual-data results stay under the ignored
  `build/aster/verification/game-data/` directory. No scan filenames or inventory
  dump are committed by this reporting change. Final diff checks and Python syntax checks pass.

The game fixtures use fictional app identifiers and owned sparse files; they do
not install games or download their assets. Research reports of individual game
paths are community evidence, not a universal vendor guarantee. No actual user
data is removed during verification, and no whole-repository 100% correctness
or independent numerical quality certification is claimed.

## Concurrent remote update

The remote advanced to `0b0aa58` during verification, adding build-artifact
tracking and an editor setting. Integration preserved that work; it changed no
runtime source or build-tool source relative to the verified reporting commit.
The tracked release executable was refreshed from the exact verified build above.
Local build outputs were preserved under the operator's private local artifact
directory before integration, and verification reports were restored with a
specific `.gitignore` exclusion. No verification logs or actual-data reports are
included in the artifact update.
