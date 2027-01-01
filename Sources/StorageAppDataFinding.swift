import AppKit
import Darwin

/// Reporting evidence only. Names and metadata cannot establish that downloaded
/// content is disposable, and this model never authorizes a Trash transaction.
struct StorageAppDataFinding: Equatable {
    enum Kind { case gameDownloads, largeAppData }
    enum Ownership: Equatable {
        case matchingApp, registeredApp, relatedVendor, notFound, unknown

        var title: String {
            switch self {
            case .matchingApp: return "Matching app installed"
            case .registeredApp: return "App registered with macOS"
            case .relatedVendor: return "Related vendor app found"
            case .notFound: return "Possible leftover"
            case .unknown: return "App ownership unverified"
            }
        }

        var explanation: String {
            switch self {
            case .matchingApp: return "A matching app identifier was found locally."
            case .registeredApp: return "macOS registered a local app for this identifier; verify its exact owner."
            case .relatedVendor: return "A related vendor app was found; the exact owner is uncertain."
            case .notFound: return "No matching app was found in the scanned application locations; this may be a leftover."
            case .unknown: return "The app’s presence could not be verified locally."
            }
        }
    }

    let kind: Kind
    let ownership: Ownership
    let evidence: [String]

    func recheckingRegistration(_ status: StorageAppRegistrationStatus) -> Self {
        switch status {
        case .found: return Self(kind: kind, ownership: .registeredApp, evidence: evidence)
        case .unavailable: return Self(kind: kind, ownership: .unknown, evidence: evidence + ["registered app path unavailable; check other disks"])
        case .unchecked: return Self(kind: kind, ownership: .unknown, evidence: evidence + ["app registration check limited"])
        case .absent: return self
        }
    }

    var explanation: String {
        let description = kind == .gameDownloads ? "Possible downloaded game content" : "Large app data (at least 1 GiB logical or allocated)"
        return description + ". " + ownership.explanation + " Evidence: " + evidence.joined(separator: ", ")
            + ". Report only; may contain downloads or saves. Inspect in Finder."
    }
}

enum StorageAppDataDetection {
    static let largeBytes: Int64 = 1_073_741_824
    static let largePayloadBytes: Int64 = 134_217_728

    /// Fixed evidence labels only: no file contents, manifests, vendor service
    /// or guessed bundle-ID catalog is needed to recognize possible payloads.
    static func indicators(name: String, isDirectory: Bool, logicalBytes: Int64) -> Set<String> {
        let lower = name.lowercased()
        if isDirectory {
            if ["paks", "assetbundles", "streamingassets", "persistentdownloaddir"].contains(lower) {
                return ["game asset directory"]
            }
        } else {
            if lower.hasSuffix(".ucas") || lower.hasSuffix(".utoc") { return ["Unreal asset container"] }
            if logicalBytes >= largePayloadBytes,
               [".pak", ".obb", ".bundle"].contains(where: lower.hasSuffix) {
                return ["large game-style asset package"]
            }
        }
        return []
    }

    static func hasGameName(_ components: [String]) -> Bool {
        components.contains { component in
            let lower = component.lowercased()
            let compact = lower.filter { $0.isLetter || $0.isNumber }
            return compact.contains("wutheringwaves")
                || lower.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).contains("nte")
        }
    }

    static func finding(scope: StorageOptimizationScope, components: [String], allocated: Int64, logical: Int64,
                        indicators: Set<String>, apps: StorageOptimizationApps) -> StorageAppDataFinding? {
        guard [.caches, .leftovers, .libraryApps].contains(scope.rule),
              !["darwin", "preferences", "saved"].contains(scope.id) else { return nil }
        let identifier = components.compactMap(StorageOptimizationScanner.bundleIdentifier).first
        var evidence = indicators
        if hasGameName(components) { evidence.insert("game name in folder path") }
        if let identifier, apps.gameIdentifiers.contains(where: { identifier == $0 || identifier.hasPrefix($0 + ".") }) {
            evidence.insert("installed app declares a game category")
        }
        let kind: StorageAppDataFinding.Kind
        if !evidence.isEmpty { kind = .gameDownloads }
        else {
            guard scope.rule != .caches, identifier != nil, max(allocated, logical) >= largeBytes else { return nil }
            kind = .largeAppData; evidence.insert("large reverse-domain app folder")
        }
        let ownership: StorageAppDataFinding.Ownership
        if let identifier {
            if apps.identifiers.contains(where: { identifier == $0.lowercased() || identifier.hasPrefix($0.lowercased() + ".") }) {
                ownership = .matchingApp
            } else if apps.mayOwn(identifier) { ownership = .relatedVendor }
            else { ownership = apps.complete ? .notFound : .unknown }
        } else { ownership = .unknown }
        if ownership == .unknown {
            evidence.insert(identifier == nil ? "app identifier not established" : "incomplete app inventory")
        }
        return StorageAppDataFinding(kind: kind, ownership: ownership, evidence: evidence.sorted())
    }
}


enum StorageAppRegistrationStatus { case found, unavailable, absent, unchecked }

/// Public LaunchServices lookup only; never launches an app or searches a
/// remote/removable volume recursively. Cached registrations are corroboration,
/// not proof that an unavailable application has been uninstalled.
final class StorageAppRegistrationLookup {
    private var cache: [String: StorageAppRegistrationStatus] = [:]
    private let deadline: TimeInterval
    private let cancellation: StorageOptimizationCancellation
    private var remaining = 32

    init(deadline: TimeInterval, cancellation: StorageOptimizationCancellation) {
        self.deadline = deadline
        self.cancellation = cancellation
    }

    func lookup(_ identifier: String) -> StorageAppRegistrationStatus {
        if let cached = cache[identifier] { return cached }
        guard remaining > 0, !cancellation.isCancelled, ProcessInfo.processInfo.systemUptime < deadline else { return .unchecked }
        remaining -= 1
        // Apple documents this lookup as safe from any thread.
        let status: StorageAppRegistrationStatus
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) {
            if let descriptor = try? StorageOptimizationFileSystem.openDirectory(url) {
                close(descriptor); status = .found
            } else { status = .unavailable }
        } else { status = .absent }
        cache[identifier] = status
        return status
    }
}
