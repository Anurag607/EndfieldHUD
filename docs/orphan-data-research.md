# Detecting retained app and game downloads

## What the research establishes

Removing an app and removing all of its data are separate operations. Apple says
that uninstalling an app does not remove documents or other user-created files.
Its sandbox documentation places app containers under `~/Library/Containers` and
explains that access to another app's container can require permission even for
an app without the App Sandbox entitlement. Denied access must remain unknown.

Sources: [Apple uninstall guidance](https://support.apple.com/en-sg/102610),
[Apple sandbox file access](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox).

Community reports describe Wuthering Waves resources beneath
`~/Library/Containers/com.kurogame.wutheringwaves.global/Data/Library/Client/Saved`
and NTE content beneath a container's `Data/Documents` in `Patcher` and `HT`.
These are examples reported by users, not vendor contracts or a universal path
catalog. Finder may display a friendly game name instead of its physical
container identifier. Version, distribution channel and permissions can change
what is visible. Aster does not hard-code a publisher's bundle ID or run relocation
commands from these posts.

Sources: [Wuthering Waves resource discussion](https://www.reddit.com/r/WutheringWaves/comments/1q16kio/moving_resources_into_external_drive_to_save/),
[NTE download-layout discussion](https://www.reddit.com/r/macgaming/comments/1sxjugr).

## What commercial cleaners document

| Product | Documented behavior | What this does not establish |
| --- | --- | --- |
| CleanMyMac | Applications scans related app components outside Applications, supports reviewing leftovers, and offers exclusions for apps and leftover files | Its current matching algorithm, confidence thresholds and complete ownership database are not disclosed in these public pages |
| CCleaner for Mac | Separate application-uninstall and clutter scans; large files are grouped for user review; running apps may need closing before cleanup | The Mac help pages examined do not describe a complete algorithm for detecting data from an already-deleted game |

Sources: [CleanMyMac Applications](https://macpaw.com/support/cleanmymac/knowledgebase/uninstaller),
[CleanMyMac exclusions](https://macpaw.com/support/cleanmymac/knowledgebase/ignore-lists),
[CCleaner Mac Uninstall apps](https://support.ccleaner.com/s/article/what-is-uninstall-apps?language=en_US),
[CCleaner Mac Clean clutter](https://support.ccleaner.com/s/article/what-is-clean-clutter?language=en_US),
[CCleaner running-app precautions](https://support.ccleaner.com/s/article/why-do-i-need-to-close-open-applications-before-the-new-ccleaner-for-mac-continues-cleaning?language=en_US).

CCleaner's general explanation describes researched and tested cleaning rules;
its example discusses Windows Custom Clean, so it is not evidence that the Mac
product uses the same orphan detector. An older CleanMyMac 3 guide describes a
Safety Database and personal Ignore List. That is historical product
information, not proof of the current implementation. These sources support
using reviewed rules and exclusions, not copying broad deletion patterns.

Sources: [CCleaner rule development](https://www.ccleaner.com/ccleaner/is-ccleaner-safe),
[historical CleanMyMac 3 guide](https://cms-assets-proxy.macpaw.com/0911b417-25c5-4f52-831e-b18058c76f66.pdf?svn=40592024.1777503600).

Open-source cleaner discussions also document mistakes from name/bundle-ID
association. An app absent from a limited search, a similar filename, or a
package-installer receipt is not an authoritative map of files downloaded later
by a running game.

Sources: [Pearcleaner ownership discussion](https://github.com/alienator88/Pearcleaner/issues/23),
[Pearcleaner reported false positives](https://github.com/alienator88/Pearcleaner/issues/477).

## Signals implemented in Aster

1. **Search the relevant local roots.** Include direct reverse-domain directories
   under `~/Library`, plus the existing Application Support, Containers and Caches
   scopes. The direct Library scope does not recurse into unrelated sibling folders.
2. **Corroborate the owner.** Read bounded local app `Info.plist` metadata, compare
   exact identifiers and related vendors, and query public macOS app registration
   for detected candidates. Registration lookups are cached and limited to 32 per
   scan. A registered but unavailable app path remains uncertain.
3. **Recognize game metadata and asset layouts.** App categories can explicitly
   declare a game. During the existing metadata walk, note Unreal container
   extensions, game asset directory names and sufficiently large package files.
   No asset archive is opened, unpacked or decrypted. Regular settings files,
   Preferences and Saved Application State are excluded from this inference. A matching name, including
   a Wuthering Waves or whole-token NTE name, is supporting evidence only.
4. **Catch opaque large folders.** A reverse-domain Application Support, Containers or direct Library folder at
   least 1 GiB in logical or allocated size is reported even without game evidence.
   It stays app data or a possible leftover; its game identity is not invented.
5. **Explain the finding.** Show path, allocated/logical size, partial measurement,
   ownership status and fixed evidence labels. Matching app, registered app,
   related vendor, not found in searched locations, and unknown remain distinct.
   All new game/download and large-data findings are report-only in Aster.

Apple documents `LSApplicationCategoryType` game categories and a thread-safe
bundle-ID lookup. Epic documents `.ucas`/`.utoc` asset containers and `.pak` data.
Unity documents persistent data locations that vary by platform and historical
version. These support several independent clues; none proves that data is junk.

Sources: [Apple app category key](https://developer.apple.com/documentation/bundleresources/information-property-list/lsapplicationcategorytype),
[Apple app registration lookup](https://developer.apple.com/documentation/appkit/nsworkspace/urlforapplication%28withbundleidentifier%3A%29),
[Epic Zen Loader](https://dev.epicgames.com/documentation/unreal-engine/zen-loader-in-unreal-engine),
[Unity persistentDataPath](https://docs.unity.com/en-us/engine/6000.0/script-reference/unityengine/application/persistentdatapath).

Apple permits large App Store apps on an external APFS disk. A disconnected disk
can therefore explain an unavailable app while its internal data remains. Stale
registrations can give the same symptom. Aster reports uncertainty instead of
claiming either case is confirmed uninstallation.

Source: [Apple external app installation](https://support.apple.com/guide/app-store/download-install-large-apps-a-separate-disk-fir06754f864/mac).

## Additional approaches considered

- **Optional local scan history:** compare an exact app identity seen on a previous
  explicit scan with a later absent identity, retaining a minimal local record.
  This could strengthen a disappearance report, but unplugged disks and incomplete
  scans still matter. Not implemented: it would introduce persistent inventory
  history and needs a clear opt-in/retention design.
- **Container ownership metadata:** optional bounded parsing can help associate
  UUID/friendly-name containers with an app. Container-manager plist layouts are
  implementation details and permission-sensitive. Not used in this release as
  an authoritative ownership source; no private API or permission bypass is added.
- **Spotlight and installer receipts:** potentially useful corroboration, but an
  incomplete/stale index or an installer receipt cannot establish current file
  ownership or enumerate runtime-downloaded content. Not used as deletion authority.
- **Candidate prioritization and deeper targeted scans:** game-name/category clues
  could be ranked before generic metadata entries when a scope has many folders.
  Current entry/time/result limits can miss candidates; incomplete results remain
  explicit and no exhaustive game-detection guarantee is made.
- **Ignore lists and reviewed per-game rules:** useful future improvements for
  preserving known installations and accounting for version-specific layouts.
  Aster currently bundles small, auditable metadata rules with its source; it does
  not download a remote cleaning database or adopt another cleaner's private rules.

No third-party cleaner was installed, executed, decompiled or benchmarked for this
research. Runtime analysis remains local; the web research happens outside Aster.

## Core tools delivered inside Storage Optimization

The selected core scope is implemented as Aster-owned, local code: app footprints,
leftovers, cache review, large files, byte-verified duplicates and keep/ignore
paths. Commercial cleaner binaries/SDKs are not embedded. App bundle uninstall,
browser history, startup control, software updates and malware detection are
outside this scope. See [tool behavior](storage-and-activity.md#tools-inside-storage-optimization-macos)
and [verification and security limits](storage-tools-review.md).
