import Foundation
import Darwin

/// Private, bounded path exclusions. Missing state means a new empty list;
/// unreadable/malformed state is an error and disables removal, never an empty fallback.
final class StorageKeepListStore {
    private let home: URL?
    private let leaf = "StorageOptimization"
    private let filename = "keep-list.json"
    private var memory: [String] = []
    private struct Payload: Codable { var version: Int; var paths: [String] }
    init(home: URL?) { self.home = home }

    func load() throws -> [String] {
        guard let home else { return memory }
        guard let directory = try stateDirectory(home: home, create: false) else { return [] }
        defer { close(directory) }
        let file = openat(directory, filename, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        if file < 0 && errno == ENOENT { return [] }
        guard file >= 0 else { throw StorageOptimizationError.unavailable }
        defer { close(file) }
        var info = stat()
        guard fstat(file, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_uid == getuid(),
              info.st_flags & UInt32(SF_DATALESS) == 0, info.st_mode & 0o077 == 0, info.st_nlink == 1, info.st_size > 0, info.st_size <= 65_536 else { throw StorageOptimizationError.unsafePath }
        var data = Data(count: Int(info.st_size))
        try data.withUnsafeMutableBytes { buffer in
            var offset = 0
            while offset < buffer.count {
                let value = read(file, buffer.baseAddress!.advanced(by: offset), buffer.count - offset)
                if value < 0 && errno == EINTR { continue }
                guard value > 0 else { throw StorageOptimizationError.unavailable }
                offset += value
            }
        }
        var after = stat()
        guard fstat(file, &after) == 0, StorageOptimizationIdentity(info).matches(after) else { throw StorageOptimizationError.changed }
        let payload = try JSONDecoder().decode(Payload.self, from: data)
        guard payload.version == 1, payload.paths.count <= 256, payload.paths.allSatisfy(Self.validPath) else { throw StorageOptimizationError.unsafePath }
        return Array(Set(payload.paths)).sorted()
    }

    func save(_ paths: [String]) throws {
        let unique = Array(Set(paths)).sorted()
        guard unique.count <= 256, unique.allSatisfy(Self.validPath) else { throw StorageOptimizationError.unsafePath }
        guard let home else { memory = unique; return }
        guard let directory = try stateDirectory(home: home, create: true) else { throw StorageOptimizationError.unavailable }
        defer { close(directory) }
        let data = try JSONEncoder().encode(Payload(version: 1, paths: unique))
        guard data.count <= 65_536 else { throw StorageOptimizationError.unavailable }
        let temporary = ".keep-" + UUID().uuidString
        let file = openat(directory, temporary, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard file >= 0 else { throw StorageOptimizationError.unavailable }
        defer { close(file); _ = unlinkat(directory, temporary, 0) }
        try data.withUnsafeBytes { buffer in
            var offset = 0
            while offset < buffer.count {
                let value = write(file, buffer.baseAddress!.advanced(by: offset), buffer.count - offset)
                if value < 0 && errno == EINTR { continue }
                guard value > 0 else { throw StorageOptimizationError.unavailable }; offset += value
            }
        }
        var previous = stat()
        let exists = fstatat(directory, filename, &previous, AT_SYMLINK_NOFOLLOW) == 0
        guard exists || errno == ENOENT else { throw StorageOptimizationError.unavailable }
        if exists {
            guard previous.st_mode & S_IFMT == S_IFREG, previous.st_uid == getuid(), previous.st_mode & 0o077 == 0,
                  previous.st_nlink == 1 else { throw StorageOptimizationError.unsafePath }
        }
        guard fsync(file) == 0, renameat(directory, temporary, directory, filename) == 0 else { throw StorageOptimizationError.unavailable }
        _ = fsync(directory)
    }

    private static func validPath(_ value: String) -> Bool {
        value.hasPrefix("/") && value.utf8.count < Int(PATH_MAX) && !value.utf8.contains(0)
            && URL(fileURLWithPath: value).standardizedFileURL.path == value
    }

    private func stateDirectory(home: URL, create: Bool) throws -> Int32? {
        var descriptor = try StorageOptimizationFileSystem.openDirectory(home)
        var transferred = false
        defer { if !transferred { close(descriptor) } }
        for name in ["Library", "Application Support", "EndfieldCharge", leaf] {
            var before = stat()
            if fstatat(descriptor, name, &before, AT_SYMLINK_NOFOLLOW) != 0 {
                guard errno == ENOENT else { throw StorageOptimizationError.unavailable }
                if !create { return nil }
                guard mkdirat(descriptor, name, 0o700) == 0,
                      fstatat(descriptor, name, &before, AT_SYMLINK_NOFOLLOW) == 0 else { throw StorageOptimizationError.unavailable }
            }
            let next = openat(descriptor, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            guard next >= 0 else { throw StorageOptimizationError.unsafePath }
            close(descriptor); descriptor = next
            var info = stat(), filesystem = statfs()
            guard fstat(descriptor, &info) == 0, fstatfs(descriptor, &filesystem) == 0, info.st_uid == getuid(),
                  StorageOptimizationIdentity(before).matches(info), info.st_mode & 0o022 == 0,
                  info.st_flags & UInt32(SF_DATALESS) == 0, filesystem.f_flags & UInt32(MNT_LOCAL) != 0,
                  name != leaf || info.st_mode & 0o777 == 0o700 else { throw StorageOptimizationError.unsafePath }
        }
        transferred = true; return descriptor
    }
}
