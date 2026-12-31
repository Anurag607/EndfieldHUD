import Foundation
import Darwin

/// Every descriptor has one owner. Component-relative operations never follow
/// symlinks; fstatfs rejects remote mounts before a directory is enumerated.
enum StorageOptimizationFileSystem {
    /// Canonicalize only OS-provided home/cache anchors. Foundation's URL
    /// normalization may leave /var aliases; candidate paths never use this.
    static func systemDirectory(_ url: URL) -> URL? {
        guard url.isFileURL, let pointer = realpath(url.path, nil) else { return nil }
        defer { free(pointer) }
        return URL(fileURLWithPath: String(cString: pointer), isDirectory: true)
    }

    static func displayText(_ value: String) -> String {
        String(value.unicodeScalars.map { scalar in
            CharacterSet.controlCharacters.contains(scalar) || (0x202A...0x202E).contains(scalar.value)
                || (0x2066...0x2069).contains(scalar.value) ? " " : String(scalar)
        }.joined().prefix(500))
    }

    static func validComponent(_ value: String) -> Bool {
        !value.isEmpty && value != "." && value != ".." && !value.contains("/")
            && !value.utf8.contains(0) && value.utf8.count <= Int(MAXNAMLEN)
    }

    static func openDirectory(_ url: URL) throws -> Int32 {
        guard url.isFileURL, url.path.hasPrefix("/"), isLocalPath(url.path) else { throw StorageOptimizationError.unsafePath }
        var descriptor = open("/", O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard descriptor >= 0 else { throw StorageOptimizationError.unavailable }
        for component in url.pathComponents.dropFirst() {
            guard validComponent(component) else { close(descriptor); throw StorageOptimizationError.unsafePath }
            var before = stat()
            guard fstatat(descriptor, component, &before, AT_SYMLINK_NOFOLLOW) == 0,
                  before.st_mode & S_IFMT == S_IFDIR, before.st_flags & UInt32(SF_DATALESS) == 0 else {
                close(descriptor); throw StorageOptimizationError.unsafePath
            }
            let next = openat(descriptor, component, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            close(descriptor)
            guard next >= 0 else { throw StorageOptimizationError.unsafePath }
            descriptor = next
            var info = stat(), filesystem = statfs()
            guard fstat(descriptor, &info) == 0, fstatfs(descriptor, &filesystem) == 0,
                  before.st_dev == info.st_dev, before.st_ino == info.st_ino,
                  filesystem.f_flags & UInt32(MNT_LOCAL) != 0,
                  info.st_flags & UInt32(SF_DATALESS) == 0 else {
                close(descriptor); throw StorageOptimizationError.unsafePath
            }
        }
        return descriptor
    }

    /// Cached kernel mount metadata, read without querying mounted filesystems.
    /// Reject shares/automounts before open/stat could wake a remote filesystem.
    static func isLocalPath(_ path: String) -> Bool {
        let count = getfsstat(nil, 0, MNT_NOWAIT)
        guard count > 0, count < 4096 else { return false }
        var values = Array(repeating: statfs(), count: Int(count) + 8)
        let read = values.withUnsafeMutableBufferPointer { buffer in
            getfsstat(buffer.baseAddress, Int32(buffer.count * MemoryLayout<statfs>.stride), MNT_NOWAIT)
        }
        guard read > 0 else { return false }
        var longest = -1, local = false
        for var mount in values.prefix(Int(read)) {
            let name = withUnsafeBytes(of: &mount.f_mntonname) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            if (name == "/" || path == name || path.hasPrefix(name + "/")), name.count > longest {
                longest = name.count; local = mount.f_flags & UInt32(MNT_LOCAL) != 0
            }
        }
        return local
    }

    static func url(for entry: StorageOptimizationEntry, in environment: StorageOptimizationEnvironment) throws -> URL {
        guard let scope = environment.scope(entry.scopeID), entry.components.allSatisfy(validComponent) else {
            throw StorageOptimizationError.unsafePath
        }
        return entry.components.reduce(scope.url) { $0.appendingPathComponent($1) }
    }

    /// Opens the parent, authenticates the exact selected inode and returns a
    /// borrowed child name beside the owned parent descriptor. Caller closes it.
    static func openParent(of entry: StorageOptimizationEntry, in environment: StorageOptimizationEnvironment) throws -> (Int32, String) {
        let url = try self.url(for: entry, in: environment)
        let name = url.lastPathComponent
        guard validComponent(name), let identity = entry.identity else { throw StorageOptimizationError.unsafePath }
        let descriptor = try openDirectory(url.deletingLastPathComponent())
        var current = stat()
        guard fstatat(descriptor, name, &current, AT_SYMLINK_NOFOLLOW) == 0,
              identity.matches(current), current.st_uid == getuid(),
              (current.st_mode & S_IFMT == S_IFDIR || current.st_mode & S_IFMT == S_IFREG),
              current.st_flags & UInt32(SF_DATALESS | UF_IMMUTABLE | SF_IMMUTABLE) == 0 else {
            close(descriptor); throw StorageOptimizationError.changed
        }
        return (descriptor, name)
    }

    /// EXCL prevents overwriting data recreated by an app during cleanup/undo.
    static func move(from sourceFD: Int32, name: String, to destinationFD: Int32, newName: String) throws {
        guard validComponent(name), validComponent(newName),
              renameatx_np(sourceFD, name, destinationFD, newName, UInt32(RENAME_EXCL)) == 0 else {
            throw errno == EEXIST ? StorageOptimizationError.occupied : StorageOptimizationError.unavailable
        }
    }

    /// Creates only missing app-owned recovery directories; existing ancestors
    /// must be ordinary local directories. Never chmod an existing user folder.
    static func ensureRecoveryRoot(environment: StorageOptimizationEnvironment) throws -> URL {
        var descriptor = try openDirectory(environment.home)
        defer { close(descriptor) }
        for name in ["Library", "Application Support", "EndfieldCharge", "StorageRecovery"] {
            if mkdirat(descriptor, name, 0o700) != 0 && errno != EEXIST { throw StorageOptimizationError.unavailable }
            let next = openat(descriptor, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            guard next >= 0 else { throw StorageOptimizationError.unsafePath }
            close(descriptor); descriptor = next
            var info = stat()
            guard fstat(descriptor, &info) == 0, info.st_uid == getuid(), info.st_flags & UInt32(SF_DATALESS) == 0 else {
                throw StorageOptimizationError.unsafePath
            }
            if name == "StorageRecovery", info.st_mode & 0o777 != 0o700 { throw StorageOptimizationError.unsafePath }
        }
        return environment.home.appendingPathComponent("Library/Application Support/EndfieldCharge/StorageRecovery", isDirectory: true)
    }

    static func writeRecoveryRecord(_ value: [String: Any], name: String, in descriptor: Int32) throws {
        let data = try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys])
        guard data.count <= 16 * 1024 else { throw StorageOptimizationError.unavailable }
        let file = openat(descriptor, name, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard file >= 0 else { throw StorageOptimizationError.unavailable }
        defer { close(file) }
        try data.withUnsafeBytes { buffer in
            var offset = 0
            while offset < buffer.count {
                let written = write(file, buffer.baseAddress!.advanced(by: offset), buffer.count - offset)
                if written < 0 && errno == EINTR { continue }
                guard written > 0 else { throw StorageOptimizationError.unavailable }
                offset += written
            }
        }
        guard fsync(file) == 0 else { throw StorageOptimizationError.unavailable }
    }
}
