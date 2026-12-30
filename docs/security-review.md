# Security review

## Scope

Reviewed the first-party outbound HTTP paths, embedded sign-in browser, update
configuration, external settings links, local storage boundaries and build tooling.
This is a source hardening pass, not a claim that arbitrary inherited code or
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

- Static source guard: passed across 972 runtime files.
- Focused network-guard regression cases: passed.
- macOS kernel policy: networking denied; ordinary local file access passed.
- Local video metadata and bounded frame decoding: passed under that policy.
- ARM64 optimized release build: passed with zero compiler warnings or errors.
- Intel whole-module source type check: passed with zero compiler warnings or errors.
- Display scaling, portable C++ backdrop/scaling and lifecycle tests: passed.
- App bundle identity, icon containers/hashes, packaged resource bytes and ad-hoc
  code signature: verified.
- Python syntax and `git diff --check`: passed.

The HUD was not installed or launched. Native Windows compilation/runtime and
interactive visual/hardware testing remain unverified. The source guard is not a
substitute for review or a claim that all inherited parsers are defect-free.
See [the final review](review.md) for ratings and validation scope.
