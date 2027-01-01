# Storage and Activity Monitor

## Storage

See total, used and available space for a selected volume. Refresh checks the
readings again. Storage Settings opens the system storage page.

On macOS, choose **Storage → Optimize Storage → Analyze storage** for an
on-demand breakdown of this user's local folders. The volume selector above is
for capacity monitoring; optimization scans the documented user folders, not the
entire selected disk. Opening the page alone starts no scan.

| Category | What belongs here | Removal in Aster |
| --- | --- | --- |
| Rebuildable caches | User caches, known macOS user compiler/shader caches, npm download cache, Gradle caches, Xcode Derived Data | Complete, supported top-level candidates can be selected for review |
| Possible app leftovers | Reverse-domain items in Application Support, Containers, Preferences and Saved Application State whose app/vendor was not found | Complete candidates only, after another app inventory check |
| Application data | Installed-app data and folders with an uncertain owner | Retained; inspect in Finder |
| Developer data | SDKs, toolchains, archives and project-related data | Retained; manage in the owning tool |
| Games and virtual machines | Possible downloaded game assets, game libraries, compatibility tools and virtual disks | Retained; use the owning application's controls |
| Personal files | Documents and Downloads | Retained; inspect in Finder |
| System and shared data | Apple-managed, hidden, group-container, recognized cloud-client, linked and cloud-only entries | Excluded from removal; protected entries are not measured recursively |
| Unscanned or unavailable | Missing folders, permission restrictions and scan limits | Never treated as empty or reclaimable |

A category opens an allocated/logical size list, largest allocated estimate first.
Open an item for its path, explanation and Finder action. **Inspect folder** opens a direct-child list with the actual folder path and
a bounded metadata scan; it clears the previous selection. Back restores the
previous list, and nested inspection stays within the approved scope. **Back
to overview** restores the earlier report. Classification is conservative and
heuristic: a `com.*` name alone does not establish that an item is stale.

### Review and removal

Nothing is preselected. Select up to 16 supported candidates, choose **Review
selected**, inspect every path, then use **Move selected to Trash** and its separate
confirmation. Close related apps first. Aster checks running apps and refreshes
its installed-app inventory before removal. Apps found through LaunchServices
are also retained when reviewing possible leftovers.

Caches may need rebuilding or downloading by their owning apps. Possible app
leftovers can contain valuable preferences or documents, or belong to a helper,
portable app or unrecognized installation. Keep anything uncertain. Aster does
not uninstall applications, automatically remove personal files, delete protected data, run a
shell cleanup command, request administrator access or empty Trash. Moving data
to Trash does not release its disk space until you separately empty Trash.

Reports and restore receipts survive closing and reopening the HUD.
Use **Restore removed items** before quitting Aster to restore this session's
items to their original paths. Restoration never overwrites or merges an existing
path. A conflict or denied permission leaves the item recoverable. **Show removed
items** selects the specific returned Trash items without enumerating all Trash.

Each move uses private, durable staging under
`~/Library/Application Support/EndfieldCharge/StorageRecovery/Removal-*`.
The **Recovery folder** button opens that location. Each transaction records the
original path in `.aster-original.json` and, when available, the returned Trash
path in `.aster-trash.json`. Directories are owner-only (`0700`), records are
owner-only (`0600`). These small records persist after quitting; analysis results
and in-session restore buttons do not. No document contents are copied into the
records. A failed move rolls back unless the original name has been recreated;
in that case both versions are retained, with the original in the recovery folder.

After restarting Aster, manually restore from Finder Trash using the recorded
original path. Finder's Put Back may return an item to its private staging folder,
since that is the location passed to the Trash API; then move it to the recorded
original location. Check the recovery folder after an interrupted operation.
Recovery records are not automatically purged. Emptying Trash or independently
removing recovery data can make restoration impossible.

### Scope, privacy and estimates

Analysis runs on a single utility worker, with cooperative cancellation and
limits of 120,000 visited entries, 700 results, 256 children per scope, depth 24,
one second per scope and 15 seconds overall, plus a separately bounded app
inventory. Result slots are shared across remaining scopes so a large Library
folder cannot starve later personal-file categories. Limits are checked between filesystem operations; a slow OS operation
can exceed a time budget. Closing Storage or enabling Recording mode cancels
analysis. Recording mode also hides paths and removal controls and dismisses a
pending confirmation. A file move already started finishes its recovery handling.

The category overview reads names, metadata and bounded app `Info.plist` files, not personal
file contents. The separately invoked Exact duplicates tool reads file bytes locally. It does not follow symlinks, descend into other mounts, hydrate
cloud-only files, bypass denied permissions or request Full Disk Access. Protected
and partial entries cannot be selected. Shared vendor prefixes are retained when
an installed app may still own the data. An incomplete app inventory disables
possible-leftover removal. There is no guarantee that every stale folder is found.

Allocated size uses filesystem blocks; logical size describes file length.
Sparse virtual disks can have a very large logical capacity with little allocated
space. Hard links are deduplicated within each scanned scope. Scopes can overlap
(for example Developer and Derived Data), and APFS clones, compression, snapshots
and permissions prevent exact reconciliation with free space or System Data.
Category totals are estimates, not promised recoverable bytes.

Reports stay in memory; recovery records stay on this Mac. The existing kernel
network-deny policy applies. Other applications, including sync tools watching
local folders, have their own behavior. Windows retains capacity monitoring;
this optimization workflow currently exists only on macOS.

## Activity Monitor

Overview shows CPU, RAM, network and disk activity graphs. Apps shows a sortable
list of running applications with available usage readings. Scroll through the
list and switch tabs without leaving the HUD. Unavailable readings show a dash.
The HUD does not terminate applications from this section.

## Large retained game downloads

Analysis also examines direct reverse-domain app folders under `~/Library`.
It reports possible game-download directories found by local app game-category
metadata, folder-name hints, asset directory names, Unreal `.ucas`/`.utoc` files,
and `.pak`/`.obb`/`.bundle` files with at least 128 MiB logical size. These folder reports exclude Preferences and Saved Application State. They are
heuristics; game assets can coexist with saves, screenshots and settings.

Opaque reverse-domain folders in Application Support, Containers and the direct
Library app scope are also reported when their logical or allocated size reaches
1 GiB, even without game evidence. Aster does not invent a game identity
for them. Open Item Details for the full path, size and ownership evidence.
Matching app, macOS registration, related vendor, possible leftover and unverified
ownership are shown separately. Registration is checked only for detected
candidates, at most 32 lookups per scan; unavailable registered paths and lookup
limits remain uncertain. No app is launched by the lookup.

The new direct Library scope and every detected game/download or large-data
finding are **report-only**. Use Finder or the owning game's uninstaller to review
them; their removal controls are disabled in Aster. Incomplete scans or an absent
app registration do not prove that the app was removed, especially when an
external application disk is disconnected. No game archive or personal file
contents are read, unpacked or decrypted. The bounded app metadata scan and
existing local-only protections remain in place.

See [research and cleaner comparison](orphan-data-research.md) for sources,
commercial-cleaner behavior, implemented signals and approaches considered.

## Tools inside Storage Optimization (macOS)

Open **Storage → Optimize Storage → Tools**. These are subpages of Storage
Optimization, not additional desktop modules. Nothing runs until you press
Analyze; each report uses real local files and shows partial results explicitly.
The existing eight-category overview and review/Trash/Restore flow remain available.

| Tool | What it reports | Removal behavior |
| --- | --- | --- |
| App footprints | Installed bundle names/identifiers and measured bundle sizes; a fresh bounded scan for exact-identifier data matches, with Related app data drill-down and separate estimates | Read-only. Inspect the actual bundle or Show in Finder; use its official uninstaller/Finder |
| App leftovers | Existing possible-leftover category, including retained game/app download evidence | Only complete eligible small leftovers can enter the existing review flow; games, direct Library and large app-data findings stay report-only |
| Cache review | Existing rebuildable-cache category with an Analyze action | Individual review, selection, confirmation and recoverable Trash |
| Large files | Regular personal files of at least 100 MiB logical size in Downloads/Documents or one chosen local folder | Explicit review/Trash; nothing preselected |
| Exact duplicates | Files 1 MiB–1 GiB each, grouped by size, full SHA-256 and full byte equality | A fixed retained copy cannot be selected. Each other copy requires review; the keeper and bytes are checked again before and after staging |
| Keep / ignore list | Paths you have explicitly excluded, including descendants | Add from the picker or Item Details. Removing an exclusion never deletes files |
| Disk breakdown | Allocated/logical estimates of a local folder or volume's direct children; nested inspection | Read-only; bounded estimates, not full disk/System Data reconciliation |
| Downloads / installers | Regular installers or files modified at least 90 days ago, in Downloads or a chosen personal folder | The same explicit review/Trash/Restore transaction; age does not imply disposable |
| Trash review | Real home Trash items when macOS permits; Finder handoff otherwise | Read-only; no emptying or permanent deletion |
| Login / startup review | Classic LaunchAgents/LaunchDaemons and macOS Settings handoff | Read-only; does not execute, disable or edit startup items |


App footprints performs a fresh bounded data scan alongside bundle sizing.
Open **Related app data** from Item Details to inspect the actual associated
paths. Bundle totals exclude data totals. Shared vendor data is never automatically
attributed to one app. App footprint inspection shows actual bundle children.
A missing application never proves its remaining data is disposable.

Large-file/duplicate scans skip hidden paths, application/system libraries,
packages (including photo libraries and VMs), symbolic/hard links, other mounts
within a traversal, non-local mounts, cloud-only files and unowned files. Folder
selection cannot authorize system locations, whole-home scans or app libraries.
A local external folder can be analyzed, but Aster will not copy/delete across
volumes to remove its files: the recoverable move requires the home/recovery
filesystem. Use Finder for those cases. Denied access is not bypassed.

The personal-file walker has a shared 120,000-entry, depth-24, 20-second budget
and at most 20,000 file candidates per root. Large-file output is capped at 700
entries. Duplicate comparison has a separate 30-second, 2 GiB total-read budget
(including byte verification), at most 700 displayed items, and bounded 256 KiB
read buffers. File metadata is rechecked after reads. Limits are cooperative;
a blocked OS call can take longer. Exact duplicates describe equal bytes, not
whether either path is unnecessary. APFS clone/shared blocks mean deleting a
copy may release less than the allocated estimate. No archive is unpacked.

Unlike the metadata-only overview, **Exact duplicates reads the selected files'
contents locally** to establish equality. No bytes, names, hashes, reports or
keep rules leave Aster through the network. Hashes and reports remain in RAM.
The app inventory reads bounded `Info.plist` metadata to protect installed app
ownership even when associated storage is kept. Footprints are bounded to 200
apps and 20 seconds of bundle traversal, plus the bounded metadata inventory.
When the sizing budget expires, remaining inventoried apps stay visible with
unmeasured sizes and individual inspection; unknown sizes are never shown as zero.

Keep rules persist as a versioned, bounded JSON file at
`~/Library/Application Support/EndfieldCharge/StorageOptimization/keep-list.json`
(directory `0700`, file `0600`, up to 256 paths/64 KiB). Rules are path-based:
renamed paths need a new rule. Exclusions match capitalization conservatively; on a case-sensitive volume this can also keep a distinct path with the same spelling in another case. A kept child also blocks removal of its ancestor.
The rule list is read again immediately before a removal batch. Unreadable,
linked or malformed state disables removal instead of silently treating it as
an empty list. Repair the private file manually while Aster is closed if needed;
Aster never resets a broken list automatically. Recording mode hides all tools'
private text/actions, cancels scans and closes a pending folder picker.

Only reviewed selections enter the durable Trash transaction described above.
No app uninstaller, browser-history cleaner, startup manager, malware scanner,
software updater, memory cleaner, automatic purge or commercial SDK is added.


The ten-tool launcher fits within the existing Storage Optimization screen.
Reports can be sorted by allocated size, name or modification time; duplicate
groups retain their keeper/copy ordering. The startup reader caps each plist at
1 MiB, total bytes at 8 MiB and parsing work at three seconds after the bounded
metadata scan. It shows only the program, label and configuration flags; argument
values after the executable and environment variables are never displayed or
saved. Classic launch configuration is not a complete inventory of macOS's
modern login/background-item database. Use **Login Item settings** for that view.

Disk/Trash/startup scans have separate read-only scopes. A selected local volume
never gains cleanup authority through Disk breakdown. The metadata scan is capped
at 12 seconds, four seconds per root, 200 results and the existing traversal limits.
Denied home Trash access remains unavailable; Aster does not request Full Disk
Access or use a private bypass. See the [commercial-workflow comparison](cleaner-feature-map.md).
