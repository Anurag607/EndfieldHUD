# Security review

## Scope

Reviewed the first-party outbound HTTP paths, embedded sign-in browser, update
configuration, external settings links, local storage boundaries and build tooling.
This covers source hardening and the installed Mac checks below, not a claim that
arbitrary inherited code or
third-party binary parsers are free of vulnerabilities.

| Finding | Severity | Status | Action | Residual risk |
| --- | --- | --- | --- | --- |
| Local context sent to remote services (privacy exposure, CWE-359) | High for this local-only requirement | Remediated | Removed production HTTP implementations for account/profile, avatars, lyrics and cover art on both platforms | Windows needs native validation; source guard is not an OS firewall |
| Automatic remote code delivery (supply-chain exposure) | High for this local-only requirement | Remediated | Removed Sparkle controller, upstream feed/key settings and update feed; disabled Windows update transport | Builds must still use trusted installed compilers and reviewed source |
| Embedded sign-in and credential extraction | Medium | Remediated | Removed WebKit/WebView2 login implementation and macOS bridge scripts | Existing local credentials may remain in the OS credential store; no destructive cleanup is performed |
| Indirect browser hand-off | Medium | Mitigated | Removed settings/About URL hand-offs | User-launched apps and opened documents have their own network behavior |
| Framework or future accidental networking | Medium | Mitigated | Fail-closed macOS kernel network deny before AppKit, plus source API regression guard | Deprecated sandbox API may become unavailable; failure exits. Windows has source removal rather than equivalent kernel enforcement |
| Sensitive local history | Informational | Identified | Clipboard and event history retained as requested; storage documented | Other processes under the same user may read unencrypted ordinary application files |

The removed services are not described as malware. Their original network
behavior is incompatible with the local-only requirement, which is why it was
removed. No evidence of intentional exfiltration is claimed.

Guided by CodeGuard references: input-validation-injection,
file-handling-and-uploads, privacy-data-protection, supply-chain-security,
devops-ci-cd-containers, write-memory-safe-systems-code, logging and api-web-services.

## Verification record

- Static source guard: passed across 927 runtime files in the follow-up.
- Focused network-guard regression cases: passed.
- macOS kernel policy: networking denied; ordinary local file access passed.
- Local video metadata and bounded frame decoding: passed under that policy.
- ARM64 optimized release build: passed with zero compiler warnings or errors.
- Intel whole-module source type check: passed with zero compiler warnings or errors.
- Display scaling, portable C++ backdrop/scaling and lifecycle tests: passed.
- App bundle identity, icon containers/hashes, packaged resource bytes and ad-hoc
  code signature: verified.
- Python syntax and `git diff --check`: passed.

The HUD was installed and its normal interface inspected; 815 navigation and
144 lifecycle assertions pass. Native Windows compilation/runtime and physical
multi-monitor testing were explicitly skipped; older OS execution remains unverified. The source guard is not a
substitute for review or a claim that all inherited parsers are defect-free.
See [the final review](review.md) for ratings and validation scope.

## Wallpaper and region refinement

- Local wallpaper is read through `NSWorkspace.desktopImageURL`, decoded with a
  3072-pixel ImageIO limit, blurred on a serial worker, and retained only in RAM.
  No desktop/window capture, permission grant, screenshot file or upload occurs.
- The country reference reads the OS time-zone table and configured time zone/
  region. It makes no Core Location, IP lookup, Wi-Fi scan or geocoding request.
  The existing camera store still saves a user-selected map viewport and pins.
- The macOS kernel network-denial policy remains in force for these features.
  Regression probes render wallpaper and resolve region inside that policy.
- Residual limits: OS settings can give an inaccurate country, local files remain
  readable to this unsandboxed-with-filesystem-access app, and native material
  fallback appearance is controlled by the OS. Guided by: input-validation-injection
  and write-memory-safe-systems-code.

## Account Linking retirement

The macOS linking page, sign-in types, credential vault, sync controller,
avatar loader, header recovery gauge and their isolated UI fixture have been
deleted. No account service is instantiated or credential cache read at startup.
The local profile has no sync locks. Saved credentials/caches are not erased.
Windows no longer registers the account owner, exposes its tile, accepts its
saved/CLI module route, or reads its hidden-header cache during startup. Dedicated
account libraries and fixtures are deleted. Shared Archive protections were extracted
without changing owner-only file handling or DPAPI operations. Native Windows
behavior has not been executed on this host.

## Current validation boundary

The installed Mac bundle passes strict signature/hash checks and the network-deny
probes. Graphical suites and the normal installed interface have been checked; see [review.md](review.md) for results and the intermittent clock-check observation.
No current claim of complete runtime or cross-platform verification is made.

Missing wallpaper files leave the live desktop visible through the native
behind-window blur. No generated opaque wallpaper, directory search, cached
lock-screen photo, replacement download or screen capture is used at runtime.
If Reduce Transparency would make the native material opaque, it is hidden and
the configured dimming remains; the system setting is never changed.

See [the follow-up review](english-local-review.md) for current source-removal,
map-migration, English-preference and portable-suite results.
