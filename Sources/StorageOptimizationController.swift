import AppKit
import Darwin

/// One user-initiated operation at a time. Results and recovery receipts stay
/// in memory; hiding cancels analysis, never a file transaction already started.
final class StorageOptimizationController {
    let environment: StorageOptimizationEnvironment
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
    private let scanner: (StorageOptimizationEnvironment, StorageOptimizationCancellation, (scope: String, components: [String])?) -> StorageOptimizationReport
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
        self.environment = environment; self.recycler = recycler; self.isFixture = fixture
        let queue = DispatchQueue(label: "Aster.storage-optimization", qos: .utility)
        self.worker = worker ?? { action in queue.async(execute: action) }
        self.scanner = scanner ?? { StorageOptimizationScanner.scan(environment: $0, cancellation: $1, inspecting: $2) }
        self.applicationInventory = applicationInventory ?? {
            StorageOptimizationApps.read(roots: environment.applicationRoots, cancellation: StorageOptimizationCancellation())
        }
        self.liveApps = liveApps ?? { Set(NSWorkspace.shared.runningApplications.compactMap { $0.bundleIdentifier?.lowercased() }) }
    }

    var selectedEntries: [StorageOptimizationEntry] { report.entries.filter { selected.contains($0.id) } }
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
        let scan = scanner, environment = environment
        worker { [weak self] in
            let value = scan(environment, cancellation, inspecting)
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
        guard !busy, entry.removalAllowed, report.entries.contains(entry) else { return false }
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
        guard !busy, !isFixture else { return }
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
        let environment = environment, recycler = recycler, readApps = applicationInventory
        worker { [weak self] in
            var apps = readApps(); apps.identifiers.formUnion(registered)
            let value = StorageOptimizationTrash.remove(entries, environment: environment, apps: apps, recycler: recycler)
            Self.onMain {
                guard let self else { return }
                self.isRemoving = false; self.selected.removeAll()
                self.receipts.append(contentsOf: value.receipts)
                self.recoveryLocations.append(contentsOf: value.recoveryLocations)
                let removed = Set(value.receipts.map { $0.entry.id })
                self.report.entries.removeAll { removed.contains($0.id) }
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
