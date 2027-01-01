import Foundation
import Darwin

/// One bounded, cancellable metadata walk for personal-file review and app
/// footprint estimates. Directories are opened relative to verified parents.
final class StorageFileWalker {
    struct Result {
        var entries: [StorageOptimizationEntry] = []
        var allocated: Int64 = 0
        var logical: Int64 = 0
        var partial = false
    }
    private let cancellation: StorageOptimizationCancellation
    private let kept: [String]
    private let deadline: TimeInterval
    private var visited = 0
    private var seen = Set<StorageObject>()
    private struct StorageObject: Hashable { let device: dev_t; let inode: ino_t }
    init(cancellation: StorageOptimizationCancellation, kept: [String], seconds: TimeInterval = 20) {
        self.cancellation = cancellation; self.kept = kept
        deadline = ProcessInfo.processInfo.systemUptime + seconds
    }
    var stopped: Bool { cancellation.isCancelled || visited >= 120_000 || ProcessInfo.processInfo.systemUptime >= deadline }

    func walk(scope: StorageOptimizationScope, personal: Bool, minimum: Int64 = 0) -> Result {
        var result = Result()
        guard !stopped, !StorageFilePolicy.kept(scope.url.path, paths: kept),
              let root = try? StorageOptimizationFileSystem.openDirectory(scope.url) else { result.partial = true; return result }
        defer { close(root) }
        var rootInfo = stat()
        guard fstat(root, &rootInfo) == 0 else { result.partial = true; return result }
        func walkDirectory(_ descriptor: Int32, components: [String], depth: Int) {
            guard depth < 24, !stopped else { result.partial = true; return }
            let copy = dup(descriptor)
            guard copy >= 0 else { result.partial = true; return }
            guard let directory = fdopendir(copy) else { close(copy); result.partial = true; return }
            defer { closedir(directory) }
            while true {
                guard !stopped else { result.partial = true; return }
                errno = 0
                guard let item = readdir(directory) else { if errno != 0 { result.partial = true }; return }
                let name = StorageOptimizationScanner.name(item)
                guard name != ".", name != ".." else { continue }
                visited += 1
                let parts = components + [name]
                let url = parts.reduce(scope.url) { $0.appendingPathComponent($1) }
                if StorageFilePolicy.kept(url.path, paths: kept) || (personal && StorageFilePolicy.excludedName(name)) { continue }
                var info = stat()
                guard fstatat(descriptor, name, &info, AT_SYMLINK_NOFOLLOW) == 0 else { result.partial = true; continue }
                guard info.st_dev == rootInfo.st_dev, info.st_flags & UInt32(SF_DATALESS) == 0 else { result.partial = true; continue }
                let kind = info.st_mode & S_IFMT
                guard kind == S_IFDIR || kind == S_IFREG else { continue }
                if kind == S_IFDIR {
                    let child = openat(descriptor, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
                    guard child >= 0 else { result.partial = true; continue }
                    var opened = stat(), filesystem = statfs()
                    if fstat(child, &opened) == 0, StorageOptimizationIdentity(info).matches(opened),
                       fstatfs(child, &filesystem) == 0, filesystem.f_flags & UInt32(MNT_LOCAL) != 0,
                       opened.st_flags & UInt32(SF_DATALESS) == 0 {
                        walkDirectory(child, components: parts, depth: depth + 1)
                    } else { result.partial = true }
                    close(child)
                } else {
                    guard seen.insert(StorageObject(device: info.st_dev, inode: info.st_ino)).inserted else { continue }
                    let bytes = max(0, Int64(info.st_blocks)).multipliedReportingOverflow(by: 512)
                    let total = result.allocated.addingReportingOverflow(bytes.partialValue)
                    let logical = result.logical.addingReportingOverflow(max(0, info.st_size))
                    guard !bytes.overflow, !total.overflow, !logical.overflow else { result.partial = true; continue }
                    result.allocated = total.partialValue; result.logical = logical.partialValue
                    guard personal, info.st_size >= minimum, info.st_uid == getuid(), info.st_nlink == 1,
                          info.st_flags & UInt32(UF_IMMUTABLE | SF_IMMUTABLE) == 0 else { continue }
                    if result.entries.count >= 20_000 { result.partial = true; return }
                    result.entries.append(StorageOptimizationEntry(id: scope.id + ":" + parts.joined(separator: "/"), scopeID: scope.id,
                        components: parts, title: name, displayPath: url.path, bucket: .personal,
                        reason: "Personal file; review the full path and contents before deciding to remove it.",
                        allocatedBytes: bytes.partialValue, logicalBytes: max(0, info.st_size), isPartial: false,
                        identity: StorageOptimizationIdentity(info), removalAllowed: true, bundleIdentifier: nil,
                        fileReview: StorageFileReview(purpose: .largeFile)))
                }
            }
        }
        walkDirectory(root, components: [], depth: 0)
        return result
    }
}
