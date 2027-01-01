import Foundation
import Darwin

struct StorageOptimizationReceipt {
    let entry: StorageOptimizationEntry
    let trashURL: URL
}

struct StorageOptimizationRemovalResult {
    var receipts: [StorageOptimizationReceipt] = []
    var failures: [String] = []
    /// A failed platform operation may leave an item in private staging if
    /// its original name was recreated. Keep that location visible to the user.
    var recoveryLocations: [URL] = []
}

enum StorageOptimizationTrash {
    typealias Recycler = (URL) throws -> URL

    static func recycle(_ url: URL) throws -> URL {
        var destination: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &destination)
        guard let destination, destination.isFileURL else { throw StorageOptimizationError.unavailable }
        return destination as URL
    }

    static func eligible(_ entry: StorageOptimizationEntry, environment: StorageOptimizationEnvironment,
                         apps: StorageOptimizationApps) -> Bool {
        guard entry.removalAllowed, entry.appDataFinding == nil, !entry.isPartial, entry.identity != nil,
              let scope = environment.scope(entry.scopeID) else { return false }
        let name = entry.components.last ?? scope.title
        let result = StorageOptimizationScanner.classification(scope: scope, name: name, components: entry.components, apps: apps)
        return result.2 && result.0 == entry.bucket && (entry.bucket == .caches || entry.bucket == .leftovers)
    }

    /// The original is first renamed between verified descriptors. The moved
    /// inode is checked again before the platform Trash API sees it. A renamed
    /// parent or replaced child therefore cannot redirect removal to other data.
    /// No recursive unlink, overwrite, cross-volume copy/delete or shell occurs.
    static func remove(_ entries: [StorageOptimizationEntry], environment: StorageOptimizationEnvironment,
                       apps: StorageOptimizationApps, recycler: Recycler = recycle) -> StorageOptimizationRemovalResult {
        var result = StorageOptimizationRemovalResult()
        guard !entries.isEmpty, entries.count <= 16, Set(entries.map(\.id)).count == entries.count else {
            result.failures = ["Select between 1 and 16 distinct items."]; return result
        }
        for entry in entries {
            guard eligible(entry, environment: environment, apps: apps) else {
                result.failures.append("Item is protected, changed or its app may still be installed."); continue
            }
            do {
                let (parent, name) = try StorageOptimizationFileSystem.openParent(of: entry, in: environment)
                defer { close(parent) }
                // Durable recovery, not an OS-purgeable temporary directory.
                let recovery = try StorageOptimizationFileSystem.ensureRecoveryRoot(environment: environment)
                var template = Array(recovery.appendingPathComponent("Removal-XXXXXX").path.utf8CString)
                guard let created = mkdtemp(&template) else { throw StorageOptimizationError.unavailable }
                let staging = URL(fileURLWithPath: String(cString: created), isDirectory: true)
                let stage = try StorageOptimizationFileSystem.openDirectory(staging)
                defer { close(stage) }
                var stageInfo = stat()
                guard fstat(stage, &stageInfo) == 0, stageInfo.st_uid == getuid(), stageInfo.st_mode & 0o777 == 0o700 else {
                    throw StorageOptimizationError.unsafePath
                }
                let original = try StorageOptimizationFileSystem.url(for: entry, in: environment)
                try StorageOptimizationFileSystem.writeRecoveryRecord(["originalPath": original.path, "item": name,
                    "scope": entry.scopeID, "created": Date().timeIntervalSince1970], name: ".aster-original.json", in: stage)
                try StorageOptimizationFileSystem.move(from: parent, name: name, to: stage, newName: name)
                let stagedURL = staging.appendingPathComponent(name)
                do {
                    var moved = stat()
                    guard fstatat(stage, name, &moved, AT_SYMLINK_NOFOLLOW) == 0, entry.identity?.matches(moved) == true else {
                        throw StorageOptimizationError.changed
                    }
                    let trashed = try recycler(stagedURL)
                    // A successful recycler must remove the staged entry.
                    var remaining = stat()
                    guard fstatat(stage, name, &remaining, AT_SYMLINK_NOFOLLOW) != 0, errno == ENOENT else {
                        throw StorageOptimizationError.unavailable
                    }
                    result.receipts.append(StorageOptimizationReceipt(entry: entry, trashURL: trashed))
                    // Keep a local receipt across an interrupted/closed HUD.
                    // Failure here does not undo a successful native Trash move.
                    try? StorageOptimizationFileSystem.writeRecoveryRecord(["trashPath": trashed.path], name: ".aster-trash.json", in: stage)
                } catch {
                    // Never overwrite a cache/app folder recreated in the meantime.
                    do { try StorageOptimizationFileSystem.move(from: stage, name: name, to: parent, newName: name) }
                    catch { result.recoveryLocations.append(stagedURL) }
                    throw error
                }
            } catch { result.failures.append(error.localizedDescription) }
        }
        return result
    }

    /// Restore is exclusive as well. If the original name exists, leave the
    /// recoverable item alone and report the conflict instead of merging data.
    static func restore(_ receipt: StorageOptimizationReceipt, environment: StorageOptimizationEnvironment) throws {
        guard let expected = receipt.entry.identity else { throw StorageOptimizationError.changed }
        let original = try StorageOptimizationFileSystem.url(for: receipt.entry, in: environment)
        let destination = try StorageOptimizationFileSystem.openDirectory(original.deletingLastPathComponent())
        defer { close(destination) }
        // The returned Trash URL grants access to this item, not permission to
        // enumerate the user's whole Trash directory. Address only that item.
        guard receipt.trashURL.isFileURL, StorageOptimizationFileSystem.isLocalPath(receipt.trashURL.path) else {
            throw StorageOptimizationError.unsafePath
        }
        let scoped = receipt.trashURL.startAccessingSecurityScopedResource()
        defer { if scoped { receipt.trashURL.stopAccessingSecurityScopedResource() } }
        let source = open(receipt.trashURL.path, O_EVTONLY | O_NOFOLLOW | O_CLOEXEC)
        guard source >= 0 else { throw StorageOptimizationError.unavailable }
        defer { close(source) }
        var info = stat()
        guard fstat(source, &info) == 0, expected.matches(info) else { throw StorageOptimizationError.changed }
        guard renameatx_np(AT_FDCWD, receipt.trashURL.path, destination, original.lastPathComponent, UInt32(RENAME_EXCL)) == 0 else {
            throw errno == EEXIST ? StorageOptimizationError.occupied : StorageOptimizationError.unavailable
        }
        var restored = stat()
        guard fstatat(destination, original.lastPathComponent, &restored, AT_SYMLINK_NOFOLLOW) == 0, expected.matches(restored) else {
            _ = renameatx_np(destination, original.lastPathComponent, AT_FDCWD, receipt.trashURL.path, UInt32(RENAME_EXCL))
            throw StorageOptimizationError.changed
        }
    }
}
