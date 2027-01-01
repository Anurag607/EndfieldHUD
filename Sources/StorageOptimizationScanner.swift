import Foundation
import Darwin

struct StorageOptimizationLimits {
    var maximumEntries = 120_000
    var maximumSeconds: TimeInterval = 15
    var secondsPerScope: TimeInterval = 1
    var maximumChildren = 256
    var maximumDepth = 24
    var maximumResults = 700
}

struct StorageOptimizationApps {
    var identifiers = Set<String>()
    var complete = true
    var gameIdentifiers = Set<String>()
    var applications: [StorageInstalledApp] = []

    func mayOwn(_ identifier: String) -> Bool {
        let value = identifier.lowercased()
        return identifiers.contains { installed in
            let installed = installed.lowercased()
            // Helpers and shared vendor data are deliberately conservative.
            return value == installed || value.hasPrefix(installed + ".")
                || value.split(separator: ".").prefix(2) == installed.split(separator: ".").prefix(2)
        }
    }

    private static func bundleInfo(at url: URL) -> (identifier: String, isGame: Bool, name: String)? {
        guard let bundle = try? StorageOptimizationFileSystem.openDirectory(url.appendingPathComponent("Contents")) else { return nil }
        defer { close(bundle) }
        let file = openat(bundle, "Info.plist", O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard file >= 0 else { return nil }
        defer { close(file) }
        var info = stat()
        guard fstat(file, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
              info.st_flags & UInt32(SF_DATALESS) == 0, info.st_size > 0, info.st_size <= 1_048_576 else { return nil }
        var data = Data(count: Int(info.st_size))
        let complete = data.withUnsafeMutableBytes { buffer -> Bool in
            var offset = 0
            while offset < buffer.count {
                let count = Darwin.read(file, buffer.baseAddress!.advanced(by: offset), buffer.count - offset)
                if count < 0 && errno == EINTR { continue }
                guard count > 0 else { return false }
                offset += count
            }
            return true
        }
        guard complete, let value = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let identifier = value["CFBundleIdentifier"] as? String, !identifier.isEmpty, identifier.utf8.count <= 1024 else { return nil }
        let category = value["LSApplicationCategoryType"] as? String ?? ""
        let isGame = category == "public.app-category.games"
            || (category.hasPrefix("public.app-category.") && category.hasSuffix("-games"))
        let name = value["CFBundleDisplayName"] as? String ?? value["CFBundleName"] as? String ?? url.deletingPathExtension().lastPathComponent
        return (identifier, isGame, String(name.prefix(200)))
    }

    static func read(roots: [URL], cancellation: StorageOptimizationCancellation) -> Self {
        var result = Self(), visited = 0
        let deadline = ProcessInfo.processInfo.systemUptime + 3
        func walk(_ url: URL, depth: Int) {
            guard !cancellation.isCancelled, visited < 5_000, ProcessInfo.processInfo.systemUptime < deadline else {
                result.complete = false; return
            }
            guard StorageOptimizationFileSystem.isLocalPath(url.path) else { result.complete = false; return }
            guard let descriptor = try? StorageOptimizationFileSystem.openDirectory(url) else {
                var metadata = stat()
                if lstat(url.path, &metadata) == 0 || errno != ENOENT { result.complete = false }
                return
            }
            guard let directory = fdopendir(descriptor) else { close(descriptor); result.complete = false; return }
            defer { closedir(directory) }
            while true {
                errno = 0
                guard let item = readdir(directory) else { if errno != 0 { result.complete = false }; break }
                let name = StorageOptimizationScanner.name(item)
                guard name != ".", name != ".." else { continue }
                visited += 1
                guard visited < 5_000, !cancellation.isCancelled, ProcessInfo.processInfo.systemUptime < deadline else {
                    result.complete = false; return
                }
                var info = stat()
                guard fstatat(descriptor, name, &info, AT_SYMLINK_NOFOLLOW) == 0 else { result.complete = false; continue }
                guard info.st_mode & S_IFMT == S_IFDIR, info.st_flags & UInt32(SF_DATALESS) == 0 else { continue }
                let child = url.appendingPathComponent(name)
                if child.pathExtension.lowercased() == "app" {
                    if let bundle = bundleInfo(at: child) {
                        result.identifiers.insert(bundle.identifier.lowercased())
                        if bundle.isGame { result.gameIdentifiers.insert(bundle.identifier.lowercased()) }
                        result.applications.append(StorageInstalledApp(identifier: bundle.identifier.lowercased(), name: bundle.name, url: child, identity: StorageOptimizationIdentity(info)))
                    } else { result.complete = false }
                } else if depth < 2 { walk(child, depth: depth + 1) }
            }
        }
        roots.forEach { walk($0, depth: 0) }
        return result
    }
}

enum StorageOptimizationScanner {
    private struct Object: Hashable { let device: dev_t; let inode: ino_t }
    private struct Measurement {
        var allocated: Int64 = 0
        var logical: Int64 = 0
        var partial = false
        var gameIndicators = Set<String>()
    }

    static func name(_ item: UnsafeMutablePointer<dirent>) -> String {
        withUnsafePointer(to: &item.pointee.d_name) {
            $0.withMemoryRebound(to: CChar.self, capacity: Int(MAXNAMLEN) + 1) { String(cString: $0) }
        }
    }

    static func bundleIdentifier(_ name: String) -> String? {
        var value = name
        for suffix in [".savedState", ".plist"] where value.hasSuffix(suffix) { value.removeLast(suffix.count) }
        let components = value.split(separator: ".", omittingEmptySubsequences: false)
        guard components.count >= 3, ["com", "org", "net", "io", "dev", "app", "edu"].contains(components[0]),
              components.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) || (65...90).contains($0)
                || (97...122).contains($0) || $0 == 45 || $0 == 95 } }) else { return nil }
        return value.lowercased()
    }

    static func classification(scope: StorageOptimizationScope, name: String, components: [String], apps: StorageOptimizationApps)
        -> (StorageOptimizationBucket, String, Bool, String?) {
        let lower = name.lowercased(), identifier = bundleIdentifier(name)
        if StorageOptimizationFileSystem.displayText(name) != name {
            return (.protected, "An unusual filename requires manual review in Finder.", false, identifier)
        }
        if lower.hasPrefix("com.apple") || lower.hasPrefix(".com.apple") || lower.hasPrefix("org.webkit") || lower.hasPrefix("group.")
            || ["cloudkit", "webkit", "family", "mds", "mds_stores", "mdworker", "mdworker_shared", "temporaryitems"].contains(lower)
            || ["com.dropbox", "com.google.drive", "com.microsoft.onedrive", "com.box", "com.nextcloud", "org.nextcloud", "com.owncloud", "org.owncloud"].contains(where: lower.hasPrefix)
            || ["cloudstorage", "mobile documents", "clouddocs"].contains(lower)
            || name.hasPrefix(".") || lower == "local.asterhud.desktop" || lower == "endfieldcharge" || scope.rule == .shared {
            return (.protected, "Apple-managed, shared or hidden data is retained.", false, identifier)
        }
        let gameNames = ["steam", "crossover", "whisky", "heroic", "epic", "docker", "parallels", "vmware", "utm"]
        if gameNames.contains(where: { lower.contains($0) }) || ["raw", "qcow2", "vmdk", "pvm"].contains(URL(fileURLWithPath: name).pathExtension.lowercased()) {
            return (.games, "Use the owning game's or virtual machine's storage controls. Logical size may exceed allocated space.", false, identifier)
        }
        let isTopLevel = components.count == 1
        switch scope.rule {
        case .shared: return (.protected, "Shared data is retained.", false, identifier)
        case .inspection: return (.personal, "Read-only usage/configuration inspection. No removal authority is granted by this scan.", false, identifier)
        case .appBundles: return (.applications, "Application bundle; manage in Finder or its official uninstaller.", false, identifier)
        case .reviewFiles, .personal: return (.personal, "Personal data; inspect in Finder before deciding what to keep.", false, identifier)
        case .developer: return (.developer, "Toolchains, archives and SDKs are retained. Manage them in the owning tool.", false, identifier)
        case .wholeCache:
            return (.caches, "Known generated cache. Close build tools first; rebuilding may take time or require the owning tool to download dependencies again.", components.isEmpty, identifier)
        case .caches:
            if scope.id == "darwin", identifier == nil, !["d3dm", "clang"].contains(lower) {
                return (.protected, "Unrecognized system cache entry; retained for manual review.", false, nil)
            }
            return (.caches, "Cached data may rebuild or download again. Review its contents and close related apps first.", isTopLevel, identifier)
        case .libraryApps:
            if let identifier, !apps.mayOwn(identifier) {
                return (.leftovers, "Direct Library app folder; its owner was not found. It may contain downloaded content or saves. Report only; inspect in Finder.", false, identifier)
            }
            return (.applications, "Direct Library app data. Owner may still be installed; inspect in Finder. Removal is disabled.", false, identifier)
        case .leftovers:
            if let identifier, !apps.mayOwn(identifier) {
                return (.leftovers, apps.complete ? "App not found in scanned application locations. Review contents: this may still be useful app or helper data."
                    : "The app inventory is incomplete. Review this item manually in Finder.", isTopLevel && apps.complete, identifier)
            }
            return (.applications, "An installed app may own this item, or its owner could not be established. Retained for manual review.", false, identifier)
        }
    }

    /// Metadata-only, bounded scan. No file contents are opened, no symlinks or
    /// mount points are followed, and dataless cloud entries are not hydrated.
    static func scan(environment: StorageOptimizationEnvironment, cancellation: StorageOptimizationCancellation,
                     limits: StorageOptimizationLimits = StorageOptimizationLimits(),
                     inventory: StorageOptimizationApps? = nil, keptPaths: [String] = [], inspecting: (scope: String, components: [String])? = nil) -> StorageOptimizationReport {
        let apps = inventory ?? StorageOptimizationApps.read(roots: environment.applicationRoots, cancellation: cancellation)
        let start = ProcessInfo.processInfo.systemUptime
        // Injected inventories stay isolated: tests never query host registrations.
        let registrations = inventory == nil ? StorageAppRegistrationLookup(deadline: start + max(0, limits.maximumSeconds), cancellation: cancellation) : nil
        var count = 0, result = StorageOptimizationReport()
        result.inventoryComplete = apps.complete
        func exhausted() -> Bool {
            cancellation.isCancelled || count >= max(0, limits.maximumEntries)
                || ProcessInfo.processInfo.systemUptime - start >= max(0, limits.maximumSeconds)
        }
        let scopes = environment.scopes.filter { inspecting == nil || inspecting?.scope == $0.id }
        for (scopeIndex, scope) in scopes.enumerated() {
            // Reserve a fair share for every remaining scope. A large Library
            // directory must not silently starve Documents or Downloads.
            let slots = max(1, (limits.maximumResults - result.entries.count) / max(1, scopes.count - scopeIndex))
            let scopeResultLimit = result.entries.count + max(0, slots - 1)
            let components = inspecting?.components ?? []
            guard components.allSatisfy(StorageOptimizationFileSystem.validComponent) else { continue }
            let root = components.reduce(scope.url) { $0.appendingPathComponent($1) }
            let scopeStart = ProcessInfo.processInfo.systemUptime
            var scopePartial = false
            func scopeExpired() -> Bool { exhausted() || ProcessInfo.processInfo.systemUptime - scopeStart >= max(0, limits.secondsPerScope) }
            func entry(_ name: String, relative: [String], info: stat?, size: Measurement?, forced: String? = nil,
                       forcedBucket: StorageOptimizationBucket = .unavailable) -> StorageOptimizationEntry {
                let url = relative.reduce(scope.url) { $0.appendingPathComponent($1) }
                let shortPath = url.path.hasPrefix(environment.home.path + "/") ? "~" + url.path.dropFirst(environment.home.path.count) : url.path
                let classification = Self.classification(scope: scope, name: name, components: relative, apps: apps)
                let available = forced == nil && info != nil
                let isDirectory = info.map { $0.st_mode & S_IFMT == S_IFDIR } == true
                var finding = available && isDirectory && classification.0 != .games ? size.flatMap {
                    StorageAppDataDetection.finding(scope: scope, components: relative, allocated: $0.allocated,
                        logical: $0.logical, indicators: $0.gameIndicators, apps: apps)
                } : nil
                if let value = finding, value.ownership != .matchingApp,
                   let identifier = relative.compactMap(Self.bundleIdentifier).first, let registrations {
                    finding = value.recheckingRegistration(registrations.lookup(identifier))
                }
                let bucket: StorageOptimizationBucket
                if finding?.kind == .gameDownloads { bucket = .games }
                else { bucket = forced == nil ? classification.0 : forcedBucket }
                return StorageOptimizationEntry(id: scope.id + ":" + relative.joined(separator: "/"), scopeID: scope.id,
                    components: relative, title: name, displayPath: String(shortPath), bucket: bucket,
                    reason: forced ?? finding?.explanation ?? classification.1, allocatedBytes: available ? size?.allocated : nil,
                    logicalBytes: available ? size?.logical : nil, isPartial: size?.partial ?? true,
                    identity: info.map(StorageOptimizationIdentity.init), removalAllowed: finding == nil && available && classification.2 && info?.st_uid == getuid()
                        && size?.partial == false, bundleIdentifier: classification.3, appDataFinding: finding)
            }
            if StorageFilePolicy.kept(root.path, paths: keptPaths) {
                result.entries.append(entry(scope.title, relative: components, info: nil, size: nil,
                    forced: "Kept by you; this path and its descendants were not scanned.", forcedBucket: .protected))
                continue
            }
            guard !exhausted(), let descriptor = try? StorageOptimizationFileSystem.openDirectory(root) else {
                result.entries.append(entry(scope.title, relative: components, info: nil, size: nil,
                    forced: "Missing, inaccessible, linked, remote or outside the scan budget. No permissions were bypassed."))
                continue
            }
            var rootInfo = stat()
            guard fstat(descriptor, &rootInfo) == 0 else { close(descriptor); continue }
            var seen = Set<Object>()
            func measure(_ parent: Int32, _ name: String, info: stat, depth: Int, path: URL) -> Measurement {
                var value = Measurement()
                if StorageFilePolicy.kept(path.path, paths: keptPaths) { value.partial = true; return value }
                guard !scopeExpired(), info.st_dev == rootInfo.st_dev, info.st_flags & UInt32(SF_DATALESS) == 0 else { value.partial = true; return value }
                let kind = info.st_mode & S_IFMT
                guard kind == S_IFREG || kind == S_IFDIR else { value.partial = true; return value }
                guard seen.insert(Object(device: info.st_dev, inode: info.st_ino)).inserted else { return value }
                let allocated = max(0, Int64(info.st_blocks)).multipliedReportingOverflow(by: 512)
                guard !allocated.overflow else { value.partial = true; return value }
                value.allocated = allocated.partialValue
                value.gameIndicators = StorageAppDataDetection.indicators(name: name, isDirectory: kind == S_IFDIR,
                    logicalBytes: max(0, info.st_size))
                if kind == S_IFREG { value.logical = max(0, info.st_size); return value }
                guard depth < max(0, limits.maximumDepth) else { value.partial = true; return value }
                let child = openat(parent, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
                guard child >= 0 else { value.partial = true; return value }
                var opened = stat(), filesystem = statfs()
                guard fstat(child, &opened) == 0, opened.st_dev == info.st_dev, opened.st_ino == info.st_ino,
                      fstatfs(child, &filesystem) == 0, filesystem.f_flags & UInt32(MNT_LOCAL) != 0,
                      opened.st_flags & UInt32(SF_DATALESS) == 0 else { close(child); value.partial = true; return value }
                guard let directory = fdopendir(child) else { close(child); value.partial = true; return value }
                defer { closedir(directory) }
                while true {
                    if scopeExpired() { value.partial = true; break }
                    errno = 0
                    guard let item = readdir(directory) else { if errno != 0 { value.partial = true }; break }
                    let name = Self.name(item)
                    guard name != ".", name != ".." else { continue }
                    count += 1
                    if StorageFilePolicy.kept(path.appendingPathComponent(name).path, paths: keptPaths) { value.partial = true; continue }
                    var next = stat()
                    guard fstatat(child, name, &next, AT_SYMLINK_NOFOLLOW) == 0 else { value.partial = true; continue }
                    let part = measure(child, name, info: next, depth: depth + 1, path: path.appendingPathComponent(name))
                    let bytes = value.allocated.addingReportingOverflow(part.allocated)
                    let logical = value.logical.addingReportingOverflow(part.logical)
                    if bytes.overflow || logical.overflow { value.partial = true }
                    else { value.allocated = bytes.partialValue; value.logical = logical.partialValue }
                    value.partial = value.partial || part.partial
                    value.gameIndicators.formUnion(part.gameIndicators)
                }
                return value
            }
            if scope.rule == .wholeCache && inspecting == nil {
                // A selected cache root is one reviewable item, not hundreds
                // of independently removable implementation files.
                let parent = try? StorageOptimizationFileSystem.openDirectory(root.deletingLastPathComponent())
                if let parent {
                    let size = measure(parent, root.lastPathComponent, info: rootInfo, depth: 0, path: root)
                    result.entries.append(entry(scope.title, relative: [], info: rootInfo, size: size))
                    close(parent)
                }
                close(descriptor); continue
            }
            guard let directory = fdopendir(descriptor) else { close(descriptor); continue }
            var children = 0
            while true {
                if scopeExpired() || children >= max(0, limits.maximumChildren) || result.entries.count >= scopeResultLimit { scopePartial = true; break }
                errno = 0
                guard let item = readdir(directory) else { if errno != 0 { scopePartial = true }; break }
                let name = Self.name(item)
                guard name != ".", name != ".." else { continue }
                count += 1
                if StorageFilePolicy.kept(root.appendingPathComponent(name).path, paths: keptPaths) { continue }
                var info = stat()
                guard fstatat(descriptor, name, &info, AT_SYMLINK_NOFOLLOW) == 0 else { scopePartial = true; continue }
                // This scope examines only direct reverse-domain app folders;
                // unrelated Library directories are not recursively scanned.
                if scope.rule == .libraryApps && components.isEmpty {
                    guard bundleIdentifier(name) != nil,
                          info.st_mode & S_IFMT == S_IFDIR || info.st_mode & S_IFMT == S_IFLNK else { continue }
                }
                children += 1
                let relative = components + [name]
                let classification = Self.classification(scope: scope, name: name, components: relative, apps: apps)
                if classification.0 == .protected || info.st_mode & S_IFMT == S_IFLNK || info.st_flags & UInt32(SF_DATALESS) != 0 {
                    result.entries.append(entry(name, relative: relative, info: info, size: nil,
                        forced: "Protected, shared, linked or cloud-only item; not opened or eligible for removal.", forcedBucket: .protected))
                } else {
                    let size = measure(descriptor, name, info: info, depth: 0, path: root.appendingPathComponent(name))
                    result.entries.append(entry(name, relative: relative, info: info, size: size))
                }
            }
            closedir(directory)
            if scopePartial { result.entries.append(entry(scope.title + " (partial)", relative: components, info: nil, size: nil,
                forced: "The scan reached a time, entry or access limit. Inspect a specific folder for a deeper breakdown.")) }
        }
        result.entries.sort { ($0.allocatedBytes ?? -1) > ($1.allocatedBytes ?? -1) }
        result.isPartial = result.entries.contains { $0.isPartial }
        result.date = Date()
        result.note = "Allocated estimates can overlap across scopes. APFS clones, snapshots and permissions prevent exact reconciliation with System Data."
        return result
    }
}
