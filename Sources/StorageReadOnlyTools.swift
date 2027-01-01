import Foundation
import Darwin

/// Metadata-only views. Their inspection scopes never grant cleanup authority.
enum StorageReadOnlyTools {
    static func scan(_ tool: StorageOptimizationTool, environment: StorageOptimizationEnvironment,
                     roots: [StorageOptimizationScope], kept: [String], cancellation: StorageOptimizationCancellation) -> StorageToolsReport {
        let scoped = StorageOptimizationEnvironment(home: environment.home, scopes: roots, applicationRoots: [])
        var limits = StorageOptimizationLimits()
        limits.maximumSeconds = 12; limits.secondsPerScope = 4; limits.maximumResults = 200
        let report = StorageOptimizationScanner.scan(environment: scoped, cancellation: cancellation,
            limits: limits, inventory: StorageOptimizationApps(), keptPaths: kept)
        var result = StorageToolsReport(tool: tool, entries: report.entries, scopes: roots, partial: report.isPartial)
        if tool == .startupItems {
            var unavailable = false, bytes: Int64 = 0
            let deadline = ProcessInfo.processInfo.systemUptime + 3
            result.entries = report.entries.filter { $0.title.lowercased().hasSuffix(".plist") || $0.identity == nil }.map { entry in
                let size = max(0, entry.identity?.size ?? 0)
                let allowed = !cancellation.isCancelled && ProcessInfo.processInfo.systemUptime < deadline && size <= 1_048_576 && bytes <= 8_388_608 - size
                bytes += allowed ? size : 0
                let value = allowed ? try? propertyList(entry, environment: scoped) : nil
                unavailable = unavailable || value == nil
                let metadata = value.map(describe)
                    ?? "Configuration unavailable, malformed or outside the read budget. Nothing was executed or changed."
                return StorageOptimizationEntry(id: entry.id, scopeID: entry.scopeID, components: entry.components,
                    title: entry.title, displayPath: entry.displayPath, bucket: .applications, reason: metadata,
                    allocatedBytes: entry.allocatedBytes, logicalBytes: entry.logicalBytes, isPartial: entry.isPartial || value == nil,
                    identity: entry.identity, removalAllowed: false, bundleIdentifier: nil)
            }
            result.partial = result.partial || unavailable
            result.note = "Classic LaunchAgents/LaunchDaemons only. Other login/background items appear in macOS Settings. Review only; no disabling or execution."
        } else if tool == .trashReview {
            result.note = "Home Trash only / read-only / no emptying or permanent deletion. Denied access stays unavailable; use Finder."
        } else {
            result.note = "Direct children / allocated estimates, not promised recovery / inspect a folder for a narrower breakdown. Snapshots and shared blocks are not reconciled."
        }
        return result
    }

    /// Read one small plist through authenticated descriptors. Machine-owned
    /// launch configurations are readable but never mutable through this path.
    private static func propertyList(_ entry: StorageOptimizationEntry, environment: StorageOptimizationEnvironment) throws -> [String: Any] {
        let url = try StorageOptimizationFileSystem.url(for: entry, in: environment)
        guard let expected = entry.identity, expected.kind == S_IFREG, expected.size > 0, expected.size <= 1_048_576 else {
            throw StorageOptimizationError.unsafePath
        }
        let parent = try StorageOptimizationFileSystem.openDirectory(url.deletingLastPathComponent())
        defer { close(parent) }
        var before = stat()
        guard fstatat(parent, url.lastPathComponent, &before, AT_SYMLINK_NOFOLLOW) == 0, expected.matches(before),
              before.st_flags & UInt32(SF_DATALESS) == 0 else { throw StorageOptimizationError.changed }
        let file = openat(parent, url.lastPathComponent, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard file >= 0 else { throw StorageOptimizationError.unavailable }
        defer { close(file) }
        var opened = stat()
        guard fstat(file, &opened) == 0, expected.matches(opened) else { throw StorageOptimizationError.changed }
        var data = Data(count: Int(expected.size))
        try data.withUnsafeMutableBytes { buffer in
            var offset = 0
            while offset < buffer.count {
                let count = read(file, buffer.baseAddress!.advanced(by: offset), buffer.count - offset)
                if count < 0 && errno == EINTR { continue }
                guard count > 0 else { throw StorageOptimizationError.changed }; offset += count
            }
        }
        guard fstat(file, &opened) == 0, expected.matches(opened),
              let value = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
            throw StorageOptimizationError.changed
        }
        return value
    }

    private static func describe(_ value: [String: Any]) -> String {
        let label = value["Label"] as? String ?? "Unspecified label"
        // Arguments after the executable and environment variables can contain
        // secrets; do not present them or persist any of this metadata.
        let program = value["Program"] as? String ?? (value["ProgramArguments"] as? [String])?.first ?? "Unspecified executable"
        return "Label: \(label). Program: \(program). RunAtLoad: \(value["RunAtLoad"] as? Bool == true ? "yes" : "no"). KeepAlive configured: \(value["KeepAlive"] != nil ? "yes" : "no"). Configuration is not proof of a running service; manage in macOS Settings."
    }
}
