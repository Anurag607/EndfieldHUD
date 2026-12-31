import AppKit
import Darwin

@main
struct StorageOptimizationVerification {
    static var checks = 0
    static func check(_ value: Bool, _ message: String) {
        precondition(value, message); checks += 1
    }
    static func rejects(_ action: () throws -> Void, _ message: String) {
        do { try action(); preconditionFailure(message) } catch { checks += 1 }
    }

    static func main() throws {
        LocalOnlyPolicy.enforce()
        let manager = FileManager.default
        let root = StorageOptimizationFileSystem.systemDirectory(manager.temporaryDirectory)!.appendingPathComponent("Aster-storage-fixture-" + UUID().uuidString)
        try manager.createDirectory(at: root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        defer { try? manager.removeItem(at: root) }
        func directory(_ path: String) throws -> URL {
            let url = root.appendingPathComponent(path)
            try manager.createDirectory(at: url, withIntermediateDirectories: true); return url
        }
        let caches = try directory("Library/Caches"), support = try directory("Library/Application Support")
        let shared = try directory("Library/Group Containers"), appsRoot = try directory("Applications")
        let personal = try directory("Documents"), fakeTrash = try directory("FixtureTrash"), outside = try directory("Outside")
        let environment = StorageOptimizationEnvironment(home: root, scopes: [
            StorageOptimizationScope(id: "caches", title: "Caches", url: caches, rule: .caches),
            StorageOptimizationScope(id: "support", title: "Application Support", url: support, rule: .leftovers),
            StorageOptimizationScope(id: "shared", title: "Shared data", url: shared, rule: .shared),
            StorageOptimizationScope(id: "personal", title: "Documents", url: personal, rule: .personal)
        ], applicationRoots: [appsRoot])
        let live = try directory("Applications/Live.app/Contents")
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": "com.presentvendor.Live"], format: .xml, options: 0)
            .write(to: live.appendingPathComponent("Info.plist"))
        let cache = try directory("Library/Caches/BuildCache")
        let payload = Data(repeating: 71, count: 64 * 1024)
        try payload.write(to: cache.appendingPathComponent("artifact"))
        try manager.linkItem(at: cache.appendingPathComponent("artifact"), to: cache.appendingPathComponent("same-artifact"))
        try Data("keep outside".utf8).write(to: outside.appendingPathComponent("secret"))
        try manager.createSymbolicLink(at: caches.appendingPathComponent("ExternalLink"), withDestinationURL: outside)
        _ = try directory("Library/Application Support/com.removedvendor.OldApp")
        _ = try directory("Library/Application Support/com.presentvendor.Live.helper")
        _ = try directory("Library/Application Support/com.apple.Keep")
        _ = try directory("Library/Application Support/Steam")
        _ = try directory("Library/Group Containers/group.example.Shared")
        _ = try directory("Documents/com.removedvendor.Personal")
        let sparse = caches.appendingPathComponent("Docker.raw")
        let sparseFD = open(sparse.path, O_WRONLY | O_CREAT | O_EXCL, 0o600)
        check(sparseFD >= 0 && ftruncate(sparseFD, 32 * 1024 * 1024) == 0, "Create sparse fixture only")
        close(sparseFD)
        var limits = StorageOptimizationLimits()
        limits.maximumSeconds = 30; limits.secondsPerScope = 5
        let apps = StorageOptimizationApps.read(roots: [appsRoot], cancellation: StorageOptimizationCancellation())
        check(apps.complete && apps.identifiers.contains("com.presentvendor.live"), "Installed apps read from bounded local bundle metadata")
        func scan(_ inventory: StorageOptimizationApps = apps) -> StorageOptimizationReport {
            StorageOptimizationScanner.scan(environment: environment, cancellation: StorageOptimizationCancellation(), limits: limits, inventory: inventory)
        }
        // An untrusted Info.plist must not block the inventory on a FIFO.
        let malformed = try directory("Applications/Malformed.app/Contents")
        let fifo = malformed.appendingPathComponent("Info.plist")
        check(mkfifo(fifo.path, 0o600) == 0, "Create disposable FIFO metadata fixture")
        check(!StorageOptimizationApps.read(roots: [appsRoot], cancellation: StorageOptimizationCancellation()).complete,
              "Special-file bundle metadata fails closed without blocking")
        try manager.removeItem(at: malformed.deletingLastPathComponent())
        let report = scan()
        func entry(_ name: String) -> StorageOptimizationEntry { report.entries.first { $0.title == name }! }
        check(entry("BuildCache").bucket == .caches && entry("BuildCache").removalAllowed, "Known scoped cache is reviewable")
        check(entry("BuildCache").logicalBytes == Int64(payload.count), "Hard links are not counted twice within the scan")
        check(entry("com.removedvendor.OldApp").bucket == .leftovers, "Missing app is only a possible leftover")
        check(entry("com.presentvendor.Live.helper").bucket == .applications && !entry("com.presentvendor.Live.helper").removalAllowed,
              "Installed app/vendor helper data is retained")
        check(entry("com.apple.Keep").bucket == .protected && !entry("com.apple.Keep").removalAllowed, "Apple data protected")
        check(entry("group.example.Shared").bucket == .protected, "Group containers protected")
        check(entry("com.removedvendor.Personal").bucket == .personal && !entry("com.removedvendor.Personal").removalAllowed,
              "Reverse-domain names outside Library do not make personal files junk")
        check(entry("Steam").bucket == .games && !entry("Steam").removalAllowed, "Games retained")
        check(entry("Docker.raw").bucket == .games && entry("Docker.raw").allocatedBytes! < entry("Docker.raw").logicalBytes!,
              "Sparse disk logical capacity is not claimed as physical recovery")
        check(entry("ExternalLink").bucket == .protected && !entry("ExternalLink").removalAllowed, "No symlink target enumeration")
        check(try Data(contentsOf: outside.appendingPathComponent("secret")) == Data("keep outside".utf8), "Outside data untouched")
        let incomplete = scan(StorageOptimizationApps(identifiers: [], complete: false))
        check(incomplete.entries.first { $0.title == "com.removedvendor.OldApp" }?.removalAllowed == false, "Incomplete inventory never authorizes orphan removal")
        var zero = limits; zero.maximumEntries = 0
        let bounded = StorageOptimizationScanner.scan(environment: environment, cancellation: StorageOptimizationCancellation(), limits: zero, inventory: apps)
        check(!bounded.entries.contains(where: \.removalAllowed) && bounded.isPartial, "Budget exhaustion never becomes an empty/reclaimable result")
        var fair = limits; fair.maximumResults = 12
        let distributed = StorageOptimizationScanner.scan(environment: environment, cancellation: StorageOptimizationCancellation(), limits: fair, inventory: apps)
        check(distributed.entries.contains { $0.scopeID == "personal" && $0.title == "com.removedvendor.Personal" },
              "Large earlier categories cannot consume the result budget reserved for later scopes")
        let cancelled = StorageOptimizationCancellation(); cancelled.cancel()
        check(!StorageOptimizationScanner.scan(environment: environment, cancellation: cancelled, inventory: apps).entries.contains(where: \.removalAllowed), "Cancellation prevents enumeration/removal recommendations")
        check(StorageOptimizationScanner.classification(scope: environment.scopes[0], name: "bad\nname", components: ["bad\nname"], apps: apps).0 == .protected,
              "Control-character filenames cannot spoof a removal selection")
        let recycle: StorageOptimizationTrash.Recycler = { source in
            let destination = fakeTrash.appendingPathComponent(UUID().uuidString + "-" + source.lastPathComponent)
            try manager.moveItem(at: source, to: destination); return destination
        }
        let selected = entry("BuildCache")
        let removed = StorageOptimizationTrash.remove([selected], environment: environment, apps: apps, recycler: recycle)
        check(removed.failures.isEmpty && removed.receipts.count == 1 && !manager.fileExists(atPath: cache.path), "Reviewed item moves to injected fixture Trash")
        check(try Data(contentsOf: removed.receipts[0].trashURL.appendingPathComponent("artifact")) == payload, "Move preserves content")
        try StorageOptimizationTrash.restore(removed.receipts[0], environment: environment)
        check(try Data(contentsOf: cache.appendingPathComponent("artifact")) == payload, "Restore preserves original content")
        let duplicate = StorageOptimizationTrash.remove([selected, selected], environment: environment, apps: apps, recycler: recycle)
        check(!duplicate.failures.isEmpty && manager.fileExists(atPath: cache.path), "Duplicate selection rejected before mutation")
        let failed = StorageOptimizationTrash.remove([selected], environment: environment, apps: apps, recycler: { _ in throw StorageOptimizationError.unavailable })
        check(!failed.failures.isEmpty && failed.recoveryLocations.isEmpty && manager.fileExists(atPath: cache.path), "Failed Trash operation rolls back")
        let collision = StorageOptimizationTrash.remove([selected], environment: environment, apps: apps, recycler: { _ in
            try manager.createDirectory(at: cache, withIntermediateDirectories: true)
            try Data("new cache".utf8).write(to: cache.appendingPathComponent("new"))
            throw StorageOptimizationError.unavailable
        })
        check(collision.recoveryLocations.count == 1, "Recreated path never overwritten during rollback")
        check(try Data(contentsOf: cache.appendingPathComponent("new")) == Data("new cache".utf8), "Recreated data retained")
        check(try Data(contentsOf: collision.recoveryLocations[0].appendingPathComponent("artifact")) == payload, "Original data stays in durable recovery")
        var permissions = stat(); check(lstat(collision.recoveryLocations[0].deletingLastPathComponent().path, &permissions) == 0 && permissions.st_mode & 0o777 == 0o700, "Recovery directory is owner-only")
        try manager.removeItem(at: cache) // disposable fixture, never a real cache
        try manager.moveItem(at: collision.recoveryLocations[0], to: cache)
        let replacement = try directory("Replacement")
        let originalCaches = root.appendingPathComponent("OriginalCaches")
        try manager.moveItem(at: caches, to: originalCaches)
        try manager.createSymbolicLink(at: caches, withDestinationURL: replacement)
        let redirected = StorageOptimizationTrash.remove([selected], environment: environment, apps: apps, recycler: recycle)
        check(redirected.receipts.isEmpty && !redirected.failures.isEmpty, "Changed parent symlink cannot redirect a Trash move")
        try manager.removeItem(at: caches); try manager.moveItem(at: originalCaches, to: caches)
        try manager.moveItem(at: cache, to: root.appendingPathComponent("OldCache"))
        _ = try directory("Library/Caches/BuildCache")
        let stale = StorageOptimizationTrash.remove([selected], environment: environment, apps: apps, recycler: recycle)
        check(stale.receipts.isEmpty && !stale.failures.isEmpty, "Replaced inode invalidates old analysis")
        let orphan = entry("com.removedvendor.OldApp")
        let protectedAfterInstall = StorageOptimizationTrash.remove([orphan], environment: environment,
            apps: StorageOptimizationApps(identifiers: ["com.removedvendor.OldApp"]), recycler: recycle)
        check(protectedAfterInstall.receipts.isEmpty && !protectedAfterInstall.failures.isEmpty, "Fresh inventory blocks removal if the app was installed after analysis")
        let blockedPartial = StorageOptimizationTrash.remove([orphan], environment: environment,
            apps: StorageOptimizationApps(identifiers: [], complete: false), recycler: recycle)
        check(blockedPartial.receipts.isEmpty, "Fresh incomplete inventory fails closed for leftovers")
        if CommandLine.arguments.contains("--native-trash") {
            let native = StorageOptimizationTrash.remove([orphan], environment: environment, apps: apps)
            check(native.receipts.count == 1 && native.failures.isEmpty, "Native macOS Trash handles only this disposable fixture")
            try StorageOptimizationTrash.restore(native.receipts[0], environment: environment)
            check(manager.fileExists(atPath: support.appendingPathComponent("com.removedvendor.OldApp").path), "Native Trash restore returns the fixture")
        }
        let fixture = StorageOptimizationController.fixture()
        fixture.analyze()
        check(!fixture.allowsFileActions && fixture.receipts.isEmpty, "UI fixture cannot reveal or mutate host files")
        try verifyController(environment: environment, report: report)
        print("PASS: \(checks) storage optimization checks; synthetic files only, networking denied")
    }

    private static func verifyController(environment: StorageOptimizationEnvironment, report: StorageOptimizationReport) throws {
        var work: [() -> Void] = []
        let controller = StorageOptimizationController(environment: environment, worker: { work.append($0) },
            recycler: { _ in preconditionFailure("Controller tests must not move files") }, scanner: { _, _, _ in report },
            applicationInventory: { StorageOptimizationApps() }, liveApps: { [] })
        controller.analyze(); check(controller.isAnalyzing && work.count == 1, "User initiates one worker")
        controller.cancelAnalysis(); controller.analyze()
        check(work.count == 1, "Cancelled worker owns its slot until completion")
        work.removeFirst()()
        check(!controller.isAnalyzing && controller.report.entries.isEmpty, "Cancelled results never publish")
        controller.analyze(); work.removeFirst()()
        check(controller.selected.isEmpty && controller.report.entries == report.entries, "Completed report selects nothing automatically")
        let protected = report.entries.first { !$0.removalAllowed }!
        check(!controller.select(protected), "Controller refuses non-recommended selection")
        let eligible = report.entries.first { $0.removalAllowed }!
        check(controller.select(eligible) && controller.selected.count == 1, "Explicit selection")
        controller.analyze()
        check(controller.selected.isEmpty, "Fresh analysis invalidates the previous selection")
        work.removeFirst()()
        controller.inspect(eligible)
        check(controller.report.entries.isEmpty && controller.isAnalyzing && controller.history.count == 1,
              "Folder inspection clears stale parent rows while direct children are read")
        work.removeFirst()()
        controller.restoreParent()
        check(controller.history.isEmpty && controller.report.entries == report.entries,
              "Back from inspection restores the actual previous folder report")
        controller.inspect(eligible)
        controller.prepareForPresentation()
        check(controller.isAnalyzing && controller.history.isEmpty && controller.report.entries == report.entries,
              "A recreated HUD cancels inspection and restores the real overview")
        work.removeFirst()()
        check(!controller.isAnalyzing && controller.report.entries == report.entries,
              "Late cancelled inspection cannot replace the reopened overview")
    }
}
