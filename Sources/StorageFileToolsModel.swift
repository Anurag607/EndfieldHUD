import Foundation
import Darwin

enum StorageOptimizationTool: String, CaseIterable {
    case footprints, leftovers, caches, largeFiles, duplicates, keepList, diskBreakdown, oldDownloads, trashReview, startupItems
    var title: String {
        switch self {
        case .footprints: return "App footprints"
        case .leftovers: return "App leftovers"
        case .caches: return "Cache review"
        case .largeFiles: return "Large files"
        case .duplicates: return "Exact duplicates"
        case .diskBreakdown: return "Disk breakdown"
        case .oldDownloads: return "Downloads / installers"
        case .trashReview: return "Trash review"
        case .startupItems: return "Login / startup review"
        case .keepList: return "Keep / ignore list"
        }
    }
    var explanation: String {
        switch self {
        case .footprints: return "Installed app bundles and detected data, grouped by exact app identifier. Bundle removal remains a Finder action."
        case .leftovers: return "Review possible retained app data. A missing app is a clue, not proof that its data is disposable."
        case .caches: return "Review cache candidates individually. Games, protected data and your kept paths remain excluded."
        case .largeFiles: return "Find files of at least 100 MiB in Downloads, Documents or a folder you choose. Nothing is preselected."
        case .duplicates: return "Compare file bytes locally. One copy per group is retained; matching content does not mean a file is unnecessary."
        case .diskBreakdown: return "Explore measured folder sizes on a local volume or folder. This breakdown is read-only; partial estimates are not total disk usage."
        case .oldDownloads: return "Review installers and files modified at least 90 days ago. Age does not mean unwanted. Active download files are skipped."
        case .trashReview: return "Review the local home Trash without emptying it. macOS may deny access; Finder remains available for manual review."
        case .startupItems: return "Review classic launch configurations locally. Configuration does not prove a service is running. Manage login/background items in macOS Settings."
        case .keepList: return "Kept paths and their descendants are excluded from scans and removal. This private list stays on this Mac."
        }
    }
}

struct StorageFileReference: Equatable {
    let scopeID: String
    let components: [String]
    let identity: StorageOptimizationIdentity
    init?(_ entry: StorageOptimizationEntry) {
        guard let identity = entry.identity else { return nil }
        scopeID = entry.scopeID; components = entry.components; self.identity = identity
    }
    func entry() -> StorageOptimizationEntry {
        StorageOptimizationEntry(id: scopeID + ":" + components.joined(separator: "/"), scopeID: scopeID, components: components,
            title: components.last ?? "File", displayPath: "", bucket: .personal, reason: "Retained duplicate copy",
            allocatedBytes: nil, logicalBytes: Int64(identity.size), isPartial: false, identity: identity,
            removalAllowed: false, bundleIdentifier: nil)
    }
}

struct StorageFileReview: Equatable {
    enum Purpose { case largeFile, duplicate, download }
    let purpose: Purpose
    var group: String? = nil
    var keeper: StorageFileReference? = nil
}

struct StorageInstalledApp {
    let identifier: String
    let name: String
    let url: URL
    let identity: StorageOptimizationIdentity
}

struct StorageToolsReport {
    var tool: StorageOptimizationTool
    var entries: [StorageOptimizationEntry] = []
    var scopes: [StorageOptimizationScope] = []
    var date = Date()
    var partial = false
    var note = ""
    var appData: [String: [StorageOptimizationEntry]] = [:]
}

/// Shared policy for scans and independently rechecked removal. A selected root
/// grants file review only; it never grants authority over OS or app data.
enum StorageFilePolicy {
    static let largeMinimum: Int64 = 104_857_600
    static let duplicateMinimum: Int64 = 1_048_576
    static let duplicateMaximum: Int64 = 1_073_741_824
    static let packageExtensions: Set<String> = ["app", "bundle", "framework", "photoslibrary", "photolibrary", "musiclibrary",
        "pvm", "vmwarevm", "sparsebundle", "band", "logicx", "pages", "numbers", "key", "playground", "xcodeproj", "xcworkspace"]

    // Conservative case folding also protects exclusions through alternate
    // capitalization on the default case-insensitive macOS filesystem.
    static func contains(_ ancestor: String, _ path: String) -> Bool {
        let root = ancestor.lowercased(), candidate = path.lowercased()
        return candidate == root || (root == "/" ? candidate.hasPrefix("/") : candidate.hasPrefix(root + "/"))
    }
    static func kept(_ path: String, paths: [String]) -> Bool { paths.contains { contains($0, path) } }
    static func excludedName(_ name: String) -> Bool {
        name.hasPrefix(".") || ["library", "applications", "system", "node_modules"].contains(name.lowercased())
            || ["download", "crdownload", "part", "partial", "tmp"].contains(URL(fileURLWithPath: name).pathExtension.lowercased())
            || packageExtensions.contains(URL(fileURLWithPath: name).pathExtension.lowercased())
            || StorageOptimizationFileSystem.displayText(name) != name
    }
    static func reviewRootAllowed(_ url: URL, home: URL) -> Bool {
        guard url.isFileURL, url.path != "/", url.path.caseInsensitiveCompare(home.path) != .orderedSame else { return false }
        let protected = ["/System", "/Library", "/Applications", "/private", "/usr", "/bin", "/sbin", "/dev", "/etc", "/var",
                         home.appendingPathComponent("Library").path]
        return !protected.contains { contains($0, url.path) }
            && !url.pathComponents.dropFirst().contains(where: excludedName)
    }
    static func downloadCandidate(_ entry: StorageOptimizationEntry) -> Bool {
        guard let identity = entry.identity, identity.kind == S_IFREG, identity.size >= 0 else { return false }
        let ext = URL(fileURLWithPath: entry.title).pathExtension.lowercased()
        let age = Date().timeIntervalSince1970 - Double(identity.modifiedSeconds)
        return ["dmg", "pkg", "iso", "ipsw", "xip"].contains(ext) || age >= 90 * 86_400
    }
    static func reviewable(_ entry: StorageOptimizationEntry, environment: StorageOptimizationEnvironment, kept: [String]) -> Bool {
        guard let scope = environment.scope(entry.scopeID), scope.rule == .personal || scope.rule == .reviewFiles,
              reviewRootAllowed(scope.url, home: environment.home), !entry.components.isEmpty,
              !entry.components.contains(where: excludedName), let identity = entry.identity, identity.kind == S_IFREG,
              identity.owner == getuid(), !entry.isPartial, entry.appDataFinding == nil,
              let url = try? StorageOptimizationFileSystem.url(for: entry, in: environment), !self.kept(url.path, paths: kept),
              let review = entry.fileReview else { return false }
        switch review.purpose {
        case .largeFile: return identity.size >= largeMinimum
        case .download: return downloadCandidate(entry)
        case .duplicate:
            guard let keeper = review.keeper, keeper.identity.kind == S_IFREG,
                  identity.size >= duplicateMinimum, identity.size <= duplicateMaximum,
                  !(identity.device == keeper.identity.device && identity.inode == keeper.identity.inode),
                  let other = try? StorageOptimizationFileSystem.url(for: keeper.entry(), in: environment), other.path != url.path, !self.kept(other.path, paths: kept) else { return false }
            return true
        }
    }
}
