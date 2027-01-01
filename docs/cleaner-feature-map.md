# Cleaner feature map

Aster implements its own local storage tools. It does not embed either commercial
product, use their private databases, or claim full feature parity. The useful
storage workflows below remain inside **Storage → Optimize Storage → Tools**.

| Commercial workflow | Aster implementation | Boundary |
| --- | --- | --- |
| CleanMyMac Space Lens / disk exploration | Disk breakdown: real allocated/logical direct-child estimates and nested folder inspection; choose a local folder or volume | Read-only; bounded scans, partial sizes and access errors explicit; snapshots/shared blocks not reconciled |
| CleanMyMac application resources / CCleaner app review | App footprints with a fresh associated-data scan, Related app data drill-down, actual bundle inspection and Finder reveal | Exact identifiers only; bundle removal stays in Finder/official uninstaller; shared vendor ownership remains uncertain |
| Application leftovers | Existing orphan/app-data classifier, registration evidence, game downloads and opaque large app directories | Missing app is not proof of junk; game/direct-Library/large app-data findings remain report-only |
| Clutter and caches | Cache review plus Downloads / installers | Explicit selection, review, confirmation and recoverable Trash; no automatic cleaning |
| Large / old files | Large files ≥100 MiB; installers and files modified ≥90 days ago; local folder selection | Age is not last-opened time or proof a file is unnecessary; in-progress downloads excluded |
| Duplicate finder | Size, full SHA-256 and byte equality, one fixed retained copy, revalidation before/after staging | No visual-similarity/photo-quality guessing; equal content can serve different purposes |
| Trash cleanup | Trash review, per-item inspection and Open Trash in Finder | Aster never empties Trash or permanently deletes data; denied access stays unavailable |
| Startup review | Classic user/machine LaunchAgents and LaunchDaemons with program/label and configured flags; macOS Login Item settings link | Read-only; no execution, disabling, plist editing, private background-item database, or claim every configured item is running |
| Ignore lists | Persistent private recursive path exclusions checked again before removal | Errors disable removal; case matching is conservative |
| Review convenience | Name/allocated-size/modified sorting, actual nested children, exact app-data lists, selected-path review, Recording redaction | Duplicate groups retain their keeper order; no dummy production values |

Cloud/email cleanup and online updaters conflict with Aster's local-only scope.
Browser credential/history wiping, malware/security ratings, automatic Trash
emptying, memory purges, snapshot removal and system maintenance commands are not
implemented. The selected expansion adds review tools, not an all-purpose system
administrator. Login/background settings remain under macOS control.

Sources checked during this change:

- [CleanMyMac Applications](https://macpaw.com/support/cleanmymac/knowledgebase/uninstaller)
- [CleanMyMac Space Lens](https://macpaw.com/support/cleanmymac/knowledgebase/space-lens)
- [CCleaner for Mac feature list](https://www.ccleaner.com/ccleaner-mac)

Those pages document product workflows, not their private matching algorithms or
proof of their effectiveness. Aster's detection evidence, limits and safeguards
are specified in [the storage guide](storage-and-activity.md).
