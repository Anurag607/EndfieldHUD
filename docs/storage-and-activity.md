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
not uninstall applications, remove personal files, delete protected data, run a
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

The scan reads names, metadata and bounded app `Info.plist` files, not personal
file contents. It does not follow symlinks, descend into other mounts, hydrate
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
