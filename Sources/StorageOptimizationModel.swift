import Foundation
import Darwin

enum StorageOptimizationBucket: String, CaseIterable {
    case caches, leftovers, applications, developer, games, personal, protected, unavailable

    var title: String {
        switch self {
        case .caches: return "Rebuildable caches"
        case .leftovers: return "Possible app leftovers"
        case .applications: return "Application data"
        case .developer: return "Developer data"
        case .games: return "Games and virtual machines"
        case .personal: return "Personal files"
        case .protected: return "System and shared data"
        case .unavailable: return "Unscanned or unavailable"
        }
    }

    var explanation: String {
        switch self {
        case .caches: return "Review before removal. Apps may rebuild or download caches again. Close related apps first."
        case .leftovers: return "The app was not found in the local inventory. This is a clue, not proof: these folders may contain personal or shared data."
        case .applications: return "Active app data and unrecognized folders. Review in Finder or use the owning app's storage controls."
        case .developer: return "SDKs, archives, tools and project data. Use the owning tool to manage these; archives are not disposable caches."
        case .games: return "Possible game downloads, game libraries and virtual disks are reported for manual review. App-match status and detection evidence appear in item details; nothing here is removed by Aster."
        case .personal: return "Your documents and downloads are retained. Inspect them in Finder before deciding what you still need."
        case .protected: return "Apple-managed, shared, linked or cloud-only data is excluded from removal. No elevated access is requested."
        case .unavailable: return "Missing folders, denied access and scan limits are shown explicitly. Unavailable does not mean empty."
        }
    }
}

struct StorageOptimizationIdentity: Equatable, Hashable {
    let device: dev_t
    let inode: ino_t
    let kind: mode_t
    let owner: uid_t
    let size: off_t
    let modifiedSeconds: Int
    let modifiedNanos: Int

    init(_ value: stat) {
        device = value.st_dev; inode = value.st_ino; kind = value.st_mode & S_IFMT
        owner = value.st_uid; size = value.st_size
        modifiedSeconds = value.st_mtimespec.tv_sec; modifiedNanos = value.st_mtimespec.tv_nsec
    }

    func matches(_ value: stat) -> Bool {
        let other = Self(value)
        return device == other.device && inode == other.inode && kind == other.kind && owner == other.owner
            && (kind == S_IFDIR || (size == other.size && modifiedSeconds == other.modifiedSeconds && modifiedNanos == other.modifiedNanos))
    }
}

struct StorageOptimizationScope {
    enum Rule { case caches, leftovers, libraryApps, developer, personal, shared, wholeCache, reviewFiles, appBundles, inspection }
    let id: String
    let title: String
    let url: URL
    let rule: Rule
}

struct StorageOptimizationEnvironment {
    let home: URL
    let scopes: [StorageOptimizationScope]
    let applicationRoots: [URL]
    var startupRoots: [URL] = []

    static func current() -> Self {
        let reportedHome = FileManager.default.homeDirectoryForCurrentUser
        let home = StorageOptimizationFileSystem.systemDirectory(reportedHome) ?? reportedHome
        func scope(_ id: String, _ title: String, _ path: String, _ rule: StorageOptimizationScope.Rule) -> StorageOptimizationScope {
            StorageOptimizationScope(id: id, title: title, url: home.appendingPathComponent(path), rule: rule)
        }
        var scopes = [
            scope("caches", "User caches", "Library/Caches", .caches),
            scope("npm", "npm download cache", ".npm/_cacache", .wholeCache),
            scope("gradle", "Gradle caches", ".gradle/caches", .wholeCache),
            scope("derived", "Xcode Derived Data", "Library/Developer/Xcode/DerivedData", .wholeCache),
            scope("library-apps", "Direct Library app folders", "Library", .libraryApps),
            scope("support", "Application Support", "Library/Application Support", .leftovers),
            scope("containers", "App containers", "Library/Containers", .leftovers),
            scope("preferences", "Preferences", "Library/Preferences", .leftovers),
            scope("saved", "Saved application state", "Library/Saved Application State", .leftovers),
            scope("shared", "Group containers", "Library/Group Containers", .shared),
            scope("developer", "Developer tools", "Library/Developer", .developer),
            scope("downloads", "Downloads", "Downloads", .personal),
            scope("documents", "Documents", "Documents", .personal)
        ]
        // The OS supplies this user's cache directory. No shell/getconf process.
        let length = confstr(_CS_DARWIN_USER_CACHE_DIR, nil, 0)
        if length > 1 && length <= Int(PATH_MAX) {
            var buffer = [CChar](repeating: 0, count: length)
            if confstr(_CS_DARWIN_USER_CACHE_DIR, &buffer, length) == length {
                let reported = URL(fileURLWithPath: String(cString: buffer), isDirectory: true)
                let url = StorageOptimizationFileSystem.systemDirectory(reported) ?? reported
                scopes.insert(StorageOptimizationScope(id: "darwin", title: "macOS user caches", url: url, rule: .caches), at: 1)
            }
        }
        return Self(home: home, scopes: scopes, applicationRoots: [URL(fileURLWithPath: "/Applications"),
            URL(fileURLWithPath: "/System/Applications"), home.appendingPathComponent("Applications")], startupRoots: [home.appendingPathComponent("Library/LaunchAgents"),
                URL(fileURLWithPath: "/Library/LaunchAgents"), URL(fileURLWithPath: "/Library/LaunchDaemons")])
    }

    func scope(_ id: String) -> StorageOptimizationScope? { scopes.first { $0.id == id } }
}

struct StorageOptimizationEntry: Equatable {
    let id: String
    let scopeID: String
    let components: [String]
    let title: String
    let displayPath: String
    let bucket: StorageOptimizationBucket
    let reason: String
    let allocatedBytes: Int64?
    let logicalBytes: Int64?
    let isPartial: Bool
    let identity: StorageOptimizationIdentity?
    let removalAllowed: Bool
    let bundleIdentifier: String?
    var appDataFinding: StorageAppDataFinding? = nil
    var fileReview: StorageFileReview? = nil
    var isDirectory: Bool { identity?.kind == S_IFDIR }
}

struct StorageOptimizationReport {
    var entries: [StorageOptimizationEntry] = []
    var date: Date?
    var isPartial = false
    var inventoryComplete = false
    var note = "Analysis is manual and stays in memory on this Mac."
}

final class StorageOptimizationCancellation {
    private let lock = NSLock()
    private var cancelled = false
    var isCancelled: Bool { lock.lock(); defer { lock.unlock() }; return cancelled }
    func cancel() { lock.lock(); cancelled = true; lock.unlock() }
}

enum StorageOptimizationError: LocalizedError {
    case unsafePath, changed, protectedItem, occupied, unavailable, incompleteInventory
    var errorDescription: String? {
        switch self {
        case .unsafePath: return "The path is linked, remote, cloud-only or outside the approved scope."
        case .changed: return "This item changed after analysis. Analyze again before removing it."
        case .protectedItem: return "This item is protected or its application may still be installed."
        case .occupied: return "The original path already exists. Your item remains in Trash or the recovery folder."
        case .unavailable: return "The operation could not finish. No permanent deletion was attempted."
        case .incompleteInventory: return "The application inventory is incomplete. This item requires manual review in Finder."
        }
    }
}
