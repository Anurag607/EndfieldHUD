import Foundation
import Darwin
import CryptoKit

/// Bounded descriptor reads. No links, cloud hydration, remote mounts or hard
/// links; every successful read authenticates the same file again afterwards.
enum StorageFileAccess {
    static func openFile(_ entry: StorageOptimizationEntry, environment: StorageOptimizationEnvironment) throws -> Int32 {
        let (parent, name) = try StorageOptimizationFileSystem.openParent(of: entry, in: environment)
        defer { close(parent) }
        var before = stat()
        guard fstatat(parent, name, &before, AT_SYMLINK_NOFOLLOW) == 0,
              before.st_mode & S_IFMT == S_IFREG, before.st_nlink == 1 else { throw StorageOptimizationError.unsafePath }
        let file = openat(parent, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard file >= 0 else { throw StorageOptimizationError.unavailable }
        var info = stat(), filesystem = statfs()
        guard fstat(file, &info) == 0, entry.identity?.matches(info) == true, info.st_nlink == 1,
              info.st_flags & UInt32(SF_DATALESS | UF_IMMUTABLE | SF_IMMUTABLE) == 0,
              fstatfs(file, &filesystem) == 0, filesystem.f_flags & UInt32(MNT_LOCAL) != 0 else {
            close(file); throw StorageOptimizationError.changed
        }
        _ = fcntl(file, F_NOCACHE, 1)
        return file
    }

    static func unchanged(_ file: Int32, entry: StorageOptimizationEntry) throws {
        var info = stat()
        guard fstat(file, &info) == 0, info.st_nlink == 1, entry.identity?.matches(info) == true,
              info.st_flags & UInt32(SF_DATALESS | UF_IMMUTABLE | SF_IMMUTABLE) == 0 else { throw StorageOptimizationError.changed }
    }

    private static func chunk(_ file: Int32, count: Int) throws -> Data {
        var data = Data(count: count)
        let size = try data.withUnsafeMutableBytes { buffer -> Int in
            while true {
                let value = Darwin.read(file, buffer.baseAddress!, count)
                if value < 0 && errno == EINTR { continue }
                guard value >= 0 else { throw StorageOptimizationError.unavailable }; return value
            }
        }
        data.count = size; return data
    }

    static func digest(_ entry: StorageOptimizationEntry, environment: StorageOptimizationEnvironment,
                       stopped: () -> Bool) throws -> Data {
        let file = try openFile(entry, environment: environment)
        defer { close(file) }
        var hash = SHA256(), remaining = entry.identity?.size ?? 0
        while remaining > 0 {
            guard !stopped() else { throw StorageOptimizationError.unavailable }
            let data = try chunk(file, count: Int(min(262_144, remaining)))
            guard !data.isEmpty else { throw StorageOptimizationError.changed }
            hash.update(data: data); remaining -= Int64(data.count)
        }
        try unchanged(file, entry: entry)
        return Data(hash.finalize())
    }

    static func equal(_ a: StorageOptimizationEntry, _ b: StorageOptimizationEntry,
                      environment: StorageOptimizationEnvironment, stopped: () -> Bool) throws -> Bool {
        guard a.identity?.size == b.identity?.size else { return false }
        let first = try openFile(a, environment: environment)
        defer { close(first) }
        let second = try openFile(b, environment: environment)
        defer { close(second) }
        var remaining = a.identity?.size ?? 0
        while remaining > 0 {
            guard !stopped() else { throw StorageOptimizationError.unavailable }
            let count = Int(min(262_144, remaining))
            let left = try chunk(first, count: count), right = try chunk(second, count: count)
            guard left.count == count, right.count == count else { throw StorageOptimizationError.changed }
            if left != right { return false }; remaining -= Int64(count)
        }
        try unchanged(first, entry: a); try unchanged(second, entry: b)
        return true
    }
}
