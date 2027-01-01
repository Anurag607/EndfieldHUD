import AppKit
import Darwin

/// One user-initiated operation at a time. Results and recovery receipts stay
/// in memory; hiding cancels analysis, never a file transaction already started.
final class StorageOptimizationController {
    private let baseEnvironment: StorageOptimizationEnvironment
    private var extraScopes: [StorageOptimizationScope] = []
    var environment: StorageOptimizationEnvironment {
        StorageOptimizationEnvironment(home: baseEnvironment.home, scopes: baseEnvironment.scopes + extraScopes, applicationRoots: baseEnvironment.applicationRoots, startupRoots: baseEnvironment.startupRoots)
    }
    private(set) var toolsReport: StorageToolsReport?
    private(set) var keptPaths: [String] = []
    private(set) var keepError: String?
    private let keepStore: StorageKeepListStore
    private(set) var report = StorageOptimizationReport()
    private(set) var isAnalyzing = false
    private(set) var isRemoving = false
    private(set) var selected = Set<String>()
    private(set) var receipts: [StorageOptimizationReceipt] = []
    private(set) var recoveryLocations: [URL] = []
    private(set) var status = "Analyze to find reviewable storage recommendations."
    var onChange: (() -> Void)?
    private var token: StorageOptimizationCancellation?
    private let worker: (@escaping () -> Void) -> Void
    private let recycler: StorageOptimizationTrash.Recycler
    private let scanner: ((StorageOptimizationEnvironment, StorageOptimizationCancellation, (scope: String, components: [String])?) -> StorageOptimizationReport)?
    private let applicationInventory: () -> StorageOptimizationApps
    private let liveApps: () -> Set<String>
    private let isFixture: Bool
    private(set) var history: [StorageOptimizationReport] = []

    init(environment: StorageOptimizationEnvironment = .current(),
         worker: ((@escaping () -> Void) -> Void)? = nil,
         recycler: @escaping StorageOptimizationTrash.Recycler = StorageOptimizationTrash.recycle,
         scanner: ((StorageOptimizationEnvironment, StorageOptimizationCancellation, (scope: String, components: [String])?) -> StorageOptimizationReport)? = nil,
         applicationInventory: (() -> StorageOptimizationApps)? = nil,
         liveApps: (() -> Set<String>)? = nil, fixture: Bool = false) {
        self.baseEnvironment = environment;
        self.keepStore = StorageKeepListStore(home: fixture ? nil : environment.home); self.recycler = recycler; self.isFixture = fixture
        let queue = DispatchQueue(label: "Aster.storage-optimization", qos: .utility)
        self.worker = worker ?? { action in queue.async(execute: action) }
        self.scanner = scanner
        self.applicationInventory = applicationInventory ?? {
            StorageOptimizationApps.read(roots: environment.applicationRoots, cancellation: StorageOptimizationCancellation())
        }
        do { keptPaths = try keepStore.load() }
        catch { keepError = "Keep list unavailable. Removal is disabled until the private list can be read."; status = keepError! }
        self.liveApps = liveApps ?? { Set(NSWorkspace.shared.runningApplications.compactMap { $0.bundleIdentifier?.lowercased() }) }
    }

    private var availableEntries: [StorageOptimizationEntry] {
        let related = toolsReport.map { report in report.appData.keys.sorted().flatMap { report.appData[$0] ?? [] } } ?? []
        return (toolsReport?.entries ?? []) + related + report.entries
    }
    var selectedEntries: [StorageOptimizationEntry] {
        var seen = Set<String>()
        // Tool results carry the reviewed file proof. Prefer them over a
        // same-path, metadata-only entry retained in the category overview.
        return availableEntries.filter { selected.contains($0.id) && seen.insert($0.id).inserted }
    }
    var busy: Bool { isAnalyzing || isRemoving }
    var allowsFileActions: Bool { !isFixture }

    /// A recreated canvas starts at the saved overview. Cancelled inspection
    /// callbacks cannot replace it, and removal receipts remain in this owner.
    func prepareForPresentation() {
        precondition(Thread.isMainThread)
        guard !isRemoving, let overview = history.first else { return }
        cancelAnalysis()
        report = overview
        history.removeAll()
        selected.removeAll()
    }

    func analyze(inspecting: (scope: String, components: [String])? = nil) {
        precondition(Thread.isMainThread)
        guard !busy else { return }
        if inspecting == nil { history.removeAll() }
        selected.removeAll()
        let cancellation = StorageOptimizationCancellation()
        token = cancellation; isAnalyzing = true; status = "Analyzing local metadata… Closing Storage cancels this scan."
        onChange?()
        let scan = scanner, environment = inspecting == nil ? baseEnvironment : environment, kept = keptPaths
        worker { [weak self] in
            let value = scan?(environment, cancellation, inspecting)
                ?? StorageOptimizationScanner.scan(environment: environment, cancellation: cancellation, keptPaths: kept, inspecting: inspecting)
            Self.onMain {
                guard let self, self.token === cancellation else { return }
                self.token = nil; self.isAnalyzing = false
                if !cancellation.isCancelled {
                    self.report = value
                    self.status = value.isPartial ? "Analysis is partial. Inspect a specific folder for more detail." : "Analysis finished. Review recommendations before selecting anything."
                } else { self.status = "Analysis stopped. Analyze again or return to the previous overview." }
                self.onChange?()
            }
        }
    }

    func inspect(_ entry: StorageOptimizationEntry) {
        guard !busy, entry.isDirectory else { return }
        history.append(report)
        report = StorageOptimizationReport()
        analyze(inspecting: (entry.scopeID, entry.components))
    }

    func restoreParent() {
        guard !busy, let previous = history.popLast() else { return }
        report = previous
        selected.removeAll()
        status = "Previous folder report restored."
        onChange?()
    }

    func restoreOverview() {
        guard !busy, let first = history.first else { return }
        report = first; history.removeAll(); selected.removeAll(); status = "Previous overview restored."; onChange?()
    }

    func cancelAnalysis() {
        precondition(Thread.isMainThread)
        guard let token else { return }
        token.cancel()
        // Keep the in-flight slot until its worker returns; never overlap scans.
        status = "Stopping analysis…"; onChange?()
    }

    @discardableResult func select(_ entry: StorageOptimizationEntry) -> Bool {
        precondition(Thread.isMainThread)
        guard !busy, canSelect(entry), availableEntries.contains(entry) else { return false }
        if selected.contains(entry.id) { selected.remove(entry.id) }
        else {
            guard selected.count < 16 else { status = "Review up to 16 items at a time."; onChange?(); return false }
            selected.insert(entry.id)
        }
        onChange?(); return true
    }

    /// Called only by the explicit confirmation on the reviewed selection page.
    func removeSelected() {
        precondition(Thread.isMainThread)
        guard !busy, !isFixture, keepError == nil else { return }
        let entries = selectedEntries
        guard !entries.isEmpty else { return }
        let running = StorageOptimizationApps(identifiers: liveApps())
        if entries.contains(where: { $0.bundleIdentifier.map(running.mayOwn) == true }) {
            status = "Close related applications before moving their data to Trash."; onChange?(); return
        }
        // LaunchServices also catches applications outside the scanned folders.
        var registered = Set<String>()
        for identifier in entries.compactMap(\.bundleIdentifier) {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier),
               let descriptor = try? StorageOptimizationFileSystem.openDirectory(url) {
                close(descriptor); registered.insert(identifier)
            }
        }
        isRemoving = true; status = "Moving reviewed items to Trash…"; onChange?()
        let environment = environment, recycler = recycler, readApps = applicationInventory, keepStore = keepStore
        worker { [weak self] in
            var apps = readApps(); apps.identifiers.formUnion(registered)
            let value: StorageOptimizationRemovalResult
            do {
                let kept = try keepStore.load()
                value = StorageOptimizationTrash.remove(entries, environment: environment, apps: apps, kept: kept, recycler: recycler)
            } catch {
                value = StorageOptimizationRemovalResult(failures: ["Keep list could not be verified; nothing was moved."])
            }
            Self.onMain {
                guard let self else { return }
                self.isRemoving = false; self.selected.removeAll()
                self.receipts.append(contentsOf: value.receipts)
                self.recoveryLocations.append(contentsOf: value.recoveryLocations)
                let removed = Set(value.receipts.map { $0.entry.id })
                self.report.entries.removeAll { removed.contains($0.id) }
                if var tools = self.toolsReport {
                    tools.entries.removeAll { removed.contains($0.id) }
                    for key in Array(tools.appData.keys) { tools.appData[key]?.removeAll { removed.contains($0.id) } }
                    self.toolsReport = tools
                }
                self.status = "Moved \(value.receipts.count) item(s) to Trash. \(value.failures.first ?? "Space is not released until you empty Trash in Finder.")"
                self.onChange?()
            }
        }
    }

    func restoreLastRemoval() {
        precondition(Thread.isMainThread)
        guard !busy, !receipts.isEmpty, !isFixture else { return }
        isRemoving = true; status = "Restoring items without overwriting existing data…"; onChange?()
        let pending = receipts, environment = environment
        worker { [weak self] in
            var retained: [StorageOptimizationReceipt] = [], failures = 0
            for receipt in pending {
                do { try StorageOptimizationTrash.restore(receipt, environment: environment) }
                catch { retained.append(receipt); failures += 1 }
            }
            Self.onMain {
                guard let self else { return }
                self.receipts = retained; self.isRemoving = false
                self.status = failures == 0 ? "Items restored. Analyze again to refresh the report." : "Some items could not be restored. Use Finder or the recovery folder; existing data was not overwritten."
                self.onChange?()
            }
        }
    }


    func canSelect(_ entry: StorageOptimizationEntry) -> Bool {
        guard keepError == nil else { return false }
        // Fixtures have no real scope and never reach a filesystem action.
        if isFixture { return entry.removalAllowed }
        return StorageOptimizationTrash.eligible(entry, environment: environment,
            apps: StorageOptimizationApps(identifiers: [], complete: report.inventoryComplete), kept: keptPaths)
    }

    func keep(_ url: URL) {
        guard !busy, allowsFileActions else { return }
        updateKept(Array(Set(keptPaths + [url.standardizedFileURL.path])))
    }

    func unkeep(_ path: String) { guard !busy else { return }; updateKept(keptPaths.filter { $0 != path }) }

    private func updateKept(_ paths: [String]) {
        guard keepError == nil else { status = keepError ?? "Keep list unavailable."; onChange?(); return }
        do {
            try keepStore.save(paths); keptPaths = try keepStore.load(); selected.removeAll()
            status = "Keep list saved locally. Scan again to refresh results."
        } catch { keepError = "Keep list could not be saved. Removal is disabled."; status = keepError! }
        onChange?()
    }

    func analyzeTool(_ tool: StorageOptimizationTool, folder: URL? = nil) {
        precondition(Thread.isMainThread)
        guard !busy else { return }
        if tool == .leftovers || tool == .caches { analyze(); return }
        guard tool != .keepList, extraScopes.count < 512 else { return }
        var roots = baseEnvironment.scopes.filter { $0.rule == .personal }
        let inspection = tool == .diskBreakdown || tool == .trashReview || tool == .startupItems
        if tool == .startupItems {
            roots = baseEnvironment.startupRoots.map {
                StorageOptimizationScope(id: "startup-" + UUID().uuidString, title: $0.path, url: $0, rule: .inspection)
            }
        } else if inspection || tool == .oldDownloads || folder != nil {
            let root = folder ?? (tool == .trashReview ? baseEnvironment.home.appendingPathComponent(".Trash")
                : (tool == .oldDownloads ? baseEnvironment.home.appendingPathComponent("Downloads") : baseEnvironment.home))
            guard inspection || StorageFilePolicy.reviewRootAllowed(root, home: environment.home) else {
                status = "Choose a personal folder outside app libraries and system locations."; onChange?(); return
            }
            roots = [StorageOptimizationScope(id: "review-" + UUID().uuidString, title: root.lastPathComponent,
                url: root, rule: inspection ? .inspection : .reviewFiles)]
        }
        extraScopes.append(contentsOf: roots.filter { baseEnvironment.scope($0.id) == nil })
        selected.removeAll()
        let cancellation = StorageOptimizationCancellation()
        token = cancellation; isAnalyzing = true
        status = tool == .duplicates ? "Comparing file bytes locally… Closing Storage cancels this scan." : "Analyzing local files…"
        onChange?()
        let environment = environment, kept = keptPaths, overview = report, fixture = isFixture
        worker { [weak self] in
            let value = fixture ? Self.fixtureToolReport(tool)
                : StorageOptimizationTools.scan(tool, environment: environment, roots: roots, kept: kept, cancellation: cancellation, overview: overview)
            Self.onMain {
                guard let self, self.token === cancellation else { return }
                self.token = nil; self.isAnalyzing = false
                if !cancellation.isCancelled {
                    let retained = Set(self.receipts.map { $0.entry.scopeID } + self.report.entries.map(\.scopeID)
                        + self.history.flatMap { $0.entries.map(\.scopeID) } + value.scopes.map(\.id))
                    self.extraScopes.removeAll { !retained.contains($0.id) }
                    self.extraScopes.append(contentsOf: value.scopes.filter { scope in !self.environment.scopes.contains { $0.id == scope.id } })
                    self.toolsReport = value
                    if value.partial {
                        self.status = tool == .footprints ? "Partial app sizes. Inspect an app folder for a narrower breakdown."
                            : "Partial results: access, time or read limits reached. Choose a narrower folder."
                    } else { self.status = "Analysis complete. Review paths before selecting anything." }
                } else { self.status = "Analysis stopped. Previous results retained." }
                self.onChange?()
            }
        }
    }

    private static func fixtureToolReport(_ tool: StorageOptimizationTool) -> StorageToolsReport {
        var report = StorageToolsReport(tool: tool, note: "Synthetic UI diagnostic; no host files read.")
        guard tool == .footprints else { return report }
        var info = stat(); info.st_mode = S_IFDIR; info.st_uid = getuid(); info.st_ino = 700
        let app = StorageOptimizationEntry(id: "fixture-app", scopeID: "fixture", components: ["Sample.app"],
            title: "Sample App", displayPath: "/AsterFixture/Sample.app", bucket: .applications,
            reason: "Isolated UI fixture", allocatedBytes: 1_000, logicalBytes: 2_000, isPartial: false,
            identity: StorageOptimizationIdentity(info), removalAllowed: false, bundleIdentifier: "local.fixture.app")
        let data = StorageOptimizationEntry(id: "fixture-related", scopeID: "fixture", components: ["Cache"],
            title: "Related cache", displayPath: "/AsterFixture/Cache", bucket: .caches,
            reason: "Isolated UI fixture", allocatedBytes: 1_000, logicalBytes: 2_000, isPartial: false,
            identity: StorageOptimizationIdentity(info), removalAllowed: true, bundleIdentifier: "local.fixture.app")
        report.entries = [app]; report.appData[app.id] = [data]; return report
    }

    private static func onMain(_ action: @escaping () -> Void) {
        if Thread.isMainThread { action() } else { DispatchQueue.main.async(execute: action) }
    }

    static func fixture() -> StorageOptimizationController {
        let environment = StorageOptimizationEnvironment(home: URL(fileURLWithPath: "/AsterFixture"), scopes: [], applicationRoots: [])
        let value = StorageOptimizationController(environment: environment, worker: { $0() }, scanner: { _, _, inspecting in
            var report = StorageOptimizationReport(); report.date = Date(timeIntervalSince1970: 1_700_000_000)
            report.entries = StorageOptimizationBucket.allCases.enumerated().map { index, bucket in
                var info = stat(); info.st_mode = S_IFDIR; info.st_uid = getuid(); info.st_ino = ino_t(index + 1)
                return StorageOptimizationEntry(id: "fixture-\(index)", scopeID: "fixture", components: ["Sample"], title: bucket.title,
                    displayPath: "~/Library/Sample", bucket: bucket, reason: bucket.explanation,
                    allocatedBytes: Int64(index + 1) * 1_000_000_000, logicalBytes: Int64(index + 2) * 2_000_000_000,
                    isPartial: false, identity: StorageOptimizationIdentity(info), removalAllowed: bucket == .caches, bundleIdentifier: nil)
            }
            if inspecting != nil {
                var info = stat(); info.st_mode = S_IFREG; info.st_uid = getuid(); info.st_ino = 99
                report.entries = [StorageOptimizationEntry(id: "fixture-child", scopeID: "fixture", components: ["Sample", "artifact"],
                    title: "Build artifact", displayPath: "~/Library/Sample/artifact", bucket: .caches,
                    reason: "Synthetic child used only by explicit UI diagnostics.", allocatedBytes: 1_000, logicalBytes: 2_000,
                    isPartial: false, identity: StorageOptimizationIdentity(info), removalAllowed: false, bundleIdentifier: nil)]
            }
            return report
        }, applicationInventory: { StorageOptimizationApps() }, liveApps: { [] }, fixture: true)
        return value
    }

    deinit { token?.cancel() }
}
