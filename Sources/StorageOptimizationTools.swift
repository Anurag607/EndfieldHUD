import Foundation
import Darwin

/// Tools belong to Storage Optimization and never run in the background.
enum StorageOptimizationTools {
    static func canReveal(_ entry: StorageOptimizationEntry, environment: StorageOptimizationEnvironment) -> Bool {
        guard let identity = entry.identity, let url = try? StorageOptimizationFileSystem.url(for: entry, in: environment),
              let parent = try? StorageOptimizationFileSystem.openDirectory(url.deletingLastPathComponent()) else { return false }
        defer { close(parent) }
        var info = stat()
        return fstatat(parent, url.lastPathComponent, &info, AT_SYMLINK_NOFOLLOW) == 0 && identity.matches(info)
            && info.st_flags & UInt32(SF_DATALESS) == 0 && (identity.kind == S_IFREG || identity.kind == S_IFDIR)
    }

    static func scan(_ tool: StorageOptimizationTool, environment: StorageOptimizationEnvironment,
                     roots: [StorageOptimizationScope], kept: [String], cancellation: StorageOptimizationCancellation,
                     overview: StorageOptimizationReport) -> StorageToolsReport {
        if tool == .footprints { return footprints(environment: environment, kept: kept, cancellation: cancellation, overview: overview) }
        if tool == .diskBreakdown || tool == .trashReview || tool == .startupItems {
            return StorageReadOnlyTools.scan(tool, environment: environment, roots: roots, kept: kept, cancellation: cancellation)
        }
        var result = StorageToolsReport(tool: tool, scopes: roots)
        let walker = StorageFileWalker(cancellation: cancellation, kept: kept)
        var files: [StorageOptimizationEntry] = []
        for scope in roots {
            guard StorageFilePolicy.reviewRootAllowed(scope.url, home: environment.home) else { result.partial = true; continue }
            let value = walker.walk(scope: scope, personal: true,
                minimum: tool == .oldDownloads ? 0 : (tool == .duplicates ? StorageFilePolicy.duplicateMinimum : StorageFilePolicy.largeMinimum))
            files.append(contentsOf: value.entries); result.partial = result.partial || value.partial
        }
        if tool == .oldDownloads {
            files = files.filter(StorageFilePolicy.downloadCandidate).map { entry in
                var value = explaining(entry, reason: "Installer or file modified at least 90 days ago. Review before removing; it may still be needed.")
                value.fileReview = StorageFileReview(purpose: .download); return value
            }
        }
        if tool == .duplicates {
            result.entries = duplicates(files, environment: environment, cancellation: cancellation, partial: &result.partial)
            result.note = "Exact byte matches / 1 MiB–1 GiB per file / 2 GiB read budget / one retained copy per group."
        } else {
            result.entries = Array(files.sorted { ($0.logicalBytes ?? 0) > ($1.logicalBytes ?? 0) }.prefix(700))
            result.partial = result.partial || files.count > 700
            result.note = tool == .oldDownloads ? "Installers or modified ≥90 days ago / up to 700 results / no automatic selection or deletion."
                : "Files ≥100 MiB / up to 700 results / links, packages, app data and cloud-only files skipped."
        }
        return result
    }

    private static func duplicates(_ files: [StorageOptimizationEntry], environment: StorageOptimizationEnvironment,
                                   cancellation: StorageOptimizationCancellation, partial: inout Bool) -> [StorageOptimizationEntry] {
        let groups = Dictionary(grouping: files.filter { ($0.logicalBytes ?? .max) <= StorageFilePolicy.duplicateMaximum }, by: \.logicalBytes)
        var result: [StorageOptimizationEntry] = [], consumed: Int64 = 0
        let deadline = ProcessInfo.processInfo.systemUptime + 30
        func stopped() -> Bool { cancellation.isCancelled || ProcessInfo.processInfo.systemUptime >= deadline }
        // Smallest groups first gives bounded scans useful results sooner.
        for size in groups.keys.sorted(by: { ($0 ?? 0) < ($1 ?? 0) }) {
            guard let members = groups[size], members.count > 1 else { continue }
            var hashes: [Data: [StorageOptimizationEntry]] = [:]
            for member in members.sorted(by: { $0.displayPath < $1.displayPath }) {
                let bytes = member.logicalBytes ?? 0
                guard !stopped(), consumed + bytes <= 2_147_483_648 else { partial = true; return result }
                consumed += bytes
                do { let hash = try StorageFileAccess.digest(member, environment: environment, stopped: stopped); hashes[hash, default: []].append(member) }
                catch { partial = true }
            }
            for candidates in hashes.values where candidates.count > 1 {
                var remaining = candidates
                while let keeper = remaining.first {
                    remaining.removeFirst()
                    guard let reference = StorageFileReference(keeper) else { partial = true; break }
                    let group = String(result.count / 2 + 1) + "-" + UUID().uuidString.prefix(8)
                    var copies: [StorageOptimizationEntry] = [], different: [StorageOptimizationEntry] = []
                    for var candidate in remaining {
                        let bytes = (candidate.logicalBytes ?? 0) * 2
                        guard !stopped(), consumed + bytes <= 2_147_483_648, result.count + copies.count < 699 else { partial = true; return result }
                        consumed += bytes
                        do {
                            if try StorageFileAccess.equal(keeper, candidate, environment: environment, stopped: stopped) {
                                candidate.fileReview = StorageFileReview(purpose: .duplicate, group: group, keeper: reference)
                                candidate = explaining(candidate, reason: "Duplicate copy. Retained copy: \(keeper.displayPath). Byte equality is rechecked before Trash.")
                                copies.append(candidate)
                            } else { different.append(candidate) }
                        } catch { partial = true }
                    }
                    if !copies.isEmpty {
                        var retained = explaining(keeper, reason: "Retained copy for this duplicate group. Other matching files may have a purpose; review their full paths.", removable: false)
                        retained.fileReview = StorageFileReview(purpose: .duplicate, group: group)
                        result.append(retained); result.append(contentsOf: copies)
                    }
                    remaining = different
                }
            }
        }
        return result
    }

    private static func explaining(_ entry: StorageOptimizationEntry, reason: String, removable: Bool = true) -> StorageOptimizationEntry {
        StorageOptimizationEntry(id: entry.id, scopeID: entry.scopeID, components: entry.components, title: entry.title,
            displayPath: entry.displayPath, bucket: entry.bucket, reason: reason, allocatedBytes: entry.allocatedBytes,
            logicalBytes: entry.logicalBytes, isPartial: entry.isPartial, identity: entry.identity, removalAllowed: removable,
            bundleIdentifier: entry.bundleIdentifier, fileReview: entry.fileReview)
    }

    static func footprints(environment: StorageOptimizationEnvironment, kept: [String], cancellation: StorageOptimizationCancellation,
                                   overview: StorageOptimizationReport, seconds: TimeInterval = 20) -> StorageToolsReport {
        let apps = StorageOptimizationApps.read(roots: environment.applicationRoots, cancellation: cancellation)
        var result = StorageToolsReport(tool: .footprints, partial: !apps.complete)
        let dataScopes = environment.scopes.filter { $0.rule == .caches || $0.rule == .leftovers || $0.rule == .libraryApps || $0.rule == .shared }
        let dataEnvironment = StorageOptimizationEnvironment(home: environment.home, scopes: dataScopes, applicationRoots: [])
        let dataReport = dataScopes.isEmpty ? overview : StorageOptimizationScanner.scan(environment: dataEnvironment,
            cancellation: cancellation, inventory: apps, keptPaths: kept)
        result.partial = result.partial || dataReport.isPartial
        let walker = StorageFileWalker(cancellation: cancellation, kept: kept, seconds: seconds)
        for app in apps.applications.sorted(by: { $0.name.localizedStandardCompare($1.name) == .orderedAscending }) {
            guard !cancellation.isCancelled, result.entries.count < 200 else { result.partial = true; break }
            if StorageFilePolicy.kept(app.url.path, paths: kept) { continue }
            let scope = StorageOptimizationScope(id: "app-" + UUID().uuidString, title: app.name, url: app.url, rule: .appBundles)
            // Preserve the inventory after sizing expires. Unknown is never zero;
            // the authenticated bundle can still be inspected individually.
            let value = walker.stopped ? nil : walker.walk(scope: scope, personal: false)
            result.scopes.append(scope); result.partial = result.partial || (value?.partial ?? true)
            let data = dataReport.entries.filter { $0.bundleIdentifier?.lowercased() == app.identifier }
            let paths = data.prefix(3).map(\.displayPath).joined(separator: "\n")
            let dataBytes = data.reduce(Int64(0)) { total, entry in
                let sum = total.addingReportingOverflow(entry.allocatedBytes ?? 0)
                return sum.overflow ? total : sum.partialValue
            }
            let measuredData = data.contains { $0.allocatedBytes != nil }
            let dataSize = measuredData ? "\(dataBytes) allocated bytes (estimates may overlap)" : "size not measured"
            let dataSummary = dataReport.date == nil ? "App data not analyzed. Run Analyze storage first."
                : "\(data.count) exact-identifier data item(s) in this data scan; \(dataSize).\n\(paths)"
            result.appData[scope.id + ":bundle"] = data
            result.entries.append(StorageOptimizationEntry(id: scope.id + ":bundle", scopeID: scope.id, components: [], title: app.name,
                displayPath: app.url.path, bucket: .applications,
                reason: "App bundle estimate; read-only. Exact identifier: \(app.identifier).\n\(dataSummary)\nUse the app’s uninstaller or Finder to remove its bundle.",
                allocatedBytes: value?.allocated, logicalBytes: value?.logical, isPartial: value?.partial ?? true,
                identity: app.identity, removalAllowed: false, bundleIdentifier: app.identifier))
        }
        result.note = "Unmeasured sizes stay visible; inspect a bundle for detail. App-data drill-down uses a fresh bounded scan; shared vendor data is not attributed."
        return result
    }
}
