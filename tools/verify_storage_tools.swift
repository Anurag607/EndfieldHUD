import AppKit
import Darwin

@main
struct StorageToolsVerification {
    static var checks = 0
    static func check(_ value: Bool, _ message: String) { precondition(value, message); checks += 1 }
    static func rejects(_ action: () throws -> Void, _ message: String) {
        do { try action(); preconditionFailure(message) } catch { checks += 1 }
    }
    static func main() throws {
        LocalOnlyPolicy.enforce()
        let manager = FileManager.default
        let home = StorageOptimizationFileSystem.systemDirectory(manager.homeDirectoryForCurrentUser)!
        let root = home.appendingPathComponent("AsterStorageToolsFixture-" + UUID().uuidString)
        try manager.createDirectory(at: root, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? manager.removeItem(at: root) }
        func directory(_ path: String) throws -> URL {
            let url = root.appendingPathComponent(path)
            try manager.createDirectory(at: url, withIntermediateDirectories: true); return url
        }
        let docs = try directory("Documents"), trash = try directory("FixtureTrash"), appsRoot = try directory("Applications")
        let scope = StorageOptimizationScope(id: "docs", title: "Documents", url: docs, rule: .personal)
        let environment = StorageOptimizationEnvironment(home: root, scopes: [scope], applicationRoots: [appsRoot])
        let a = docs.appendingPathComponent("a.bin"), b = docs.appendingPathComponent("b.bin"), c = docs.appendingPathComponent("c.bin")
        let payload = Data(repeating: 65, count: 1_048_576)
        try payload.write(to: a); try payload.write(to: b); try Data(repeating: 66, count: payload.count).write(to: c)
        try payload.write(to: docs.appendingPathComponent(".hidden.bin"))
        let package = try directory("Documents/Photos.photoslibrary")
        try payload.write(to: package.appendingPathComponent("private.bin"))
        let linked = docs.appendingPathComponent("hard.bin")
        try payload.write(to: linked); try manager.linkItem(at: linked, to: docs.appendingPathComponent("hard2.bin"))
        try manager.createSymbolicLink(at: docs.appendingPathComponent("alias"), withDestinationURL: a)
        let big = docs.appendingPathComponent("large.bin")
        let fd = open(big.path, O_WRONLY | O_CREAT | O_EXCL, 0o600)
        check(fd >= 0 && ftruncate(fd, StorageFilePolicy.largeMinimum) == 0, "Create owned sparse large fixture")
        close(fd)
        func scan(_ tool: StorageOptimizationTool, kept: [String] = [], token: StorageOptimizationCancellation = StorageOptimizationCancellation()) -> StorageToolsReport {
            StorageOptimizationTools.scan(tool, environment: environment, roots: [scope], kept: kept, cancellation: token, overview: StorageOptimizationReport())
        }
        let large = scan(.largeFiles)
        check(large.entries.count == 1 && large.entries[0].title == "large.bin", "Large files use real metadata and threshold")
        let bigEntry = large.entries[0]
        check((bigEntry.allocatedBytes ?? .max) < (bigEntry.logicalBytes ?? 0), "Sparse bytes distinguished from logical capacity")
        check(StorageOptimizationTrash.eligible(bigEntry, environment: environment, apps: StorageOptimizationApps()), "Large file independently eligible")
        check(!StorageOptimizationTrash.eligible(bigEntry, environment: environment, apps: StorageOptimizationApps(), kept: [docs.path]), "Kept ancestor blocks removal")
        check(!StorageOptimizationTrash.eligible(bigEntry, environment: environment, apps: StorageOptimizationApps(), kept: ["/"]), "Root exclusion covers every descendant")
        check(!StorageOptimizationTrash.eligible(bigEntry, environment: environment, apps: StorageOptimizationApps(), kept: [docs.path.uppercased()]), "Capitalization cannot bypass a kept ancestor")
        check(!StorageFilePolicy.reviewRootAllowed(URL(fileURLWithPath: "/PRIVATE/var/tmp"), home: root), "Capitalization cannot bypass protected root policy")
        var forged = bigEntry; forged.fileReview = nil
        check(!StorageOptimizationTrash.eligible(forged, environment: environment, apps: StorageOptimizationApps()), "Generic personal scan cannot authorize removal")
        check(scan(.largeFiles, kept: [big.path]).entries.isEmpty, "Kept file omitted before inspection")
        let duplicate = scan(.duplicates)
        check(duplicate.entries.count == 2, "Exact duplicate group excludes different bytes, hard links, packages and hidden files")
        check(duplicate.entries.filter(\.removalAllowed).count == 1, "Exactly one fixed keeper remains")
        let copy = duplicate.entries.first { $0.removalAllowed }!, keeper = duplicate.entries.first { !$0.removalAllowed }!
        check(copy.fileReview?.keeper?.entry().components == keeper.components, "Duplicate copy records exact retained path")
        check(try StorageFileAccess.equal(copy, keeper, environment: environment, stopped: { false }), "Full local byte comparison passes")
        check(try !StorageFileAccess.equal(copy, StorageFileWalker(cancellation: StorageOptimizationCancellation(), kept: []).walk(scope: scope, personal: true, minimum: 1).entries.first { $0.title == "c.bin" }!, environment: environment, stopped: { false }), "Equal length different bytes rejected")
        check(!StorageOptimizationTrash.eligible(copy, environment: environment, apps: StorageOptimizationApps(), kept: [try StorageOptimizationFileSystem.url(for: keeper, in: environment).path]), "Kept keeper revokes stale duplicate review")
        let recycler: StorageOptimizationTrash.Recycler = { source in
            let target = trash.appendingPathComponent(UUID().uuidString + source.lastPathComponent)
            try manager.moveItem(at: source, to: target); return target
        }
        let removed = StorageOptimizationTrash.remove([copy], environment: environment, apps: StorageOptimizationApps(), recycler: recycler)
        check(removed.receipts.count == 1 && removed.failures.isEmpty, "Explicit duplicate copy moves to owned fixture Trash")
        check(manager.fileExists(atPath: try StorageOptimizationFileSystem.url(for: keeper, in: environment).path), "Retained copy still exists")
        try StorageOptimizationTrash.restore(removed.receipts[0], environment: environment)
        check(try Data(contentsOf: StorageOptimizationFileSystem.url(for: copy, in: environment)) == payload, "Duplicate Restore preserves bytes")
        let keptCopy = StorageOptimizationTrash.remove([copy], environment: environment, apps: StorageOptimizationApps(), kept: [docs.path], recycler: recycler)
        check(keptCopy.receipts.isEmpty && !keptCopy.failures.isEmpty, "Independent Trash boundary honors exclusions")
        let keeperURL = try StorageOptimizationFileSystem.url(for: keeper, in: environment)
        try Data(repeating: 67, count: payload.count).write(to: keeperURL)
        let changed = StorageOptimizationTrash.remove([copy], environment: environment, apps: StorageOptimizationApps(), recycler: recycler)
        check(changed.receipts.isEmpty && !changed.failures.isEmpty, "Changed keeper prevents removal")
        try payload.write(to: keeperURL)
        let cancel = StorageOptimizationCancellation(); cancel.cancel()
        check(scan(.duplicates, token: cancel).entries.isEmpty, "Cancelled tools do not scan")
        check(!StorageFilePolicy.reviewRootAllowed(root.appendingPathComponent("Library/Containers"), home: root), "App library root rejected")
        check(!StorageFilePolicy.reviewRootAllowed(package, home: root), "Package root rejected")
        check(!StorageFilePolicy.reviewRootAllowed(root, home: root), "Whole home root rejected")
        check(!StorageFilePolicy.reviewRootAllowed(URL(fileURLWithPath: "/System"), home: root), "OS root rejected")
        let store = StorageKeepListStore(home: root)
        check(try store.load().isEmpty, "Missing keep state is initially empty")
        try store.save([a.path, docs.path, a.path])
        check(try StorageKeepListStore(home: root).load() == [a.path, docs.path].sorted(), "Keep list is persistent and deduplicated")
        let state = root.appendingPathComponent("Library/Application Support/EndfieldCharge/StorageOptimization/keep-list.json")
        var info = stat(); check(lstat(state.path, &info) == 0 && info.st_mode & 0o777 == 0o600, "Keep state has private file permissions")
        try Data("malformed".utf8).write(to: state)
        rejects({ _ = try store.load() }, "Corrupt keep list must not become empty")
        try manager.removeItem(at: state); try manager.createSymbolicLink(at: state, withDestinationURL: a)
        rejects({ _ = try store.load() }, "Linked keep state rejected")
        rejects({ try store.save([b.path]) }, "Keep writer refuses linked state")
        check(try Data(contentsOf: a) == payload, "Linked state target untouched")
        try manager.removeItem(at: state); try store.save([])
        let cacheRoot = try directory("Library/Caches"), cache = try directory("Library/Caches/BuildCache")
        try payload.write(to: cache.appendingPathComponent("keep.bin"))
        let cacheScope = StorageOptimizationScope(id: "cache", title: "Caches", url: cacheRoot, rule: .caches)
        let cacheEnv = StorageOptimizationEnvironment(home: root, scopes: [cacheScope], applicationRoots: [])
        let cacheReport = StorageOptimizationScanner.scan(environment: cacheEnv, cancellation: StorageOptimizationCancellation(), inventory: StorageOptimizationApps(), keptPaths: [cache.appendingPathComponent("keep.bin").path])
        check(cacheReport.entries.first?.isPartial == true && cacheReport.entries.first?.removalAllowed == false, "Kept descendant prevents parent cache selection")
        let appContents = try directory("Applications/Example.app/Contents")
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": "com.example.Tool", "CFBundleName": "Example"], format: .xml, options: 0).write(to: appContents.appendingPathComponent("Info.plist"))
        try payload.write(to: appContents.appendingPathComponent("payload"))
        let inventory = StorageOptimizationApps.read(roots: [appsRoot], cancellation: StorageOptimizationCancellation())
        check(inventory.applications.first?.identity.kind == S_IFDIR, "Bounded app inventory retains authenticated directory identity for later inspection")
        let expired = StorageOptimizationTools.footprints(environment: environment, kept: [], cancellation: StorageOptimizationCancellation(), overview: StorageOptimizationReport(), seconds: 0)
        check(expired.entries.count == 1 && expired.partial && expired.entries[0].allocatedBytes == nil, "Expired footprint sizing retains app inventory without dummy zero sizes")
        let expiredEnv = StorageOptimizationEnvironment(home: root, scopes: expired.scopes, applicationRoots: [])
        check(StorageOptimizationTools.canReveal(expired.entries[0], environment: expiredEnv), "Unmeasured app still supports authenticated Finder inspection")
        let footprints = scan(.footprints)
        check(footprints.entries.count == 1 && footprints.entries[0].title == "Example", "App footprints use installed bundle metadata")
        check(footprints.entries[0].reason.contains("not analyzed"), "Unscanned associated data is not presented as a dummy zero")
        check(footprints.entries[0].logicalBytes! >= payload.count && !footprints.entries[0].removalAllowed, "App bundle footprint read-only and measured")
        let revealEnv = StorageOptimizationEnvironment(home: root, scopes: environment.scopes + footprints.scopes, applicationRoots: [])
        check(StorageOptimizationTools.canReveal(footprints.entries[0], environment: revealEnv), "App footprint Finder action authenticates actual bundle")
        let controller = StorageOptimizationController(environment: environment, worker: { $0() }, recycler: recycler, applicationInventory: { StorageOptimizationApps() }, liveApps: { [] })
        controller.analyze()
        controller.analyzeTool(.largeFiles)
        check(controller.toolsReport?.tool == .largeFiles && !controller.busy, "Tools reuse controller operation lifecycle")
        let reviewed = controller.toolsReport!.entries.first { $0.title == "large.bin" }!
        check(controller.select(reviewed), "File from a previously scanned overview can be selected through its tool")
        check(controller.selectedEntries.first?.fileReview?.purpose == .largeFile, "Reviewed tool proof takes precedence over metadata-only overview entry")
        controller.removeSelected()
        check(controller.receipts.count == 1 && !manager.fileExists(atPath: big.path), "Overview plus tool selection reaches recoverable fixture Trash")
        controller.restoreLastRemoval()
        check(manager.fileExists(atPath: big.path), "Tool removal restores to the original path")
        controller.keep(big)
        check(!controller.canSelect(bigEntry), "Keep change immediately revokes selection")
        print("PASS: \(checks) storage tools checks under kernel network denial; only owned disposable fixtures mutated")
    }
}
