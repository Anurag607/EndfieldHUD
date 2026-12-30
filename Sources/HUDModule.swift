import Foundation

enum HUDModuleGroup: String { case left, right, bottom, power }

enum HUDModule: String, CaseIterable {
    case notes, fileShelf, clipboard, volume, workMode, eventLog, map, addApp
    case nowPlaying, account
    case projection, reader, archive, mediaAssembly, calendar, minigame
    case system, display, hotkeys, about, storage, activityMonitor, power, profile

    var title: String {
        switch self {
        case .notes: return L10n.text("Notes")
        case .fileShelf: return L10n.text("Temporary File Shelf", "File Shelf")
        case .clipboard: return L10n.text("Clipboard Cache")
        case .volume: return L10n.text("Volume")
        case .account: return L10n.text("Account Linking", "Account")
        case .nowPlaying: return L10n.text("Now Playing")
        case .projection: return L10n.text("Projection")
        case .reader: return L10n.text("E-Reader")
        case .archive: return L10n.text("Archive")
        case .mediaAssembly: return L10n.text("Media Assembly")
        case .calendar: return L10n.text("Calendar")
        case .minigame: return L10n.text("Closure's Minigame")
        case .workMode: return L10n.text("Work Mode")
        case .eventLog: return L10n.text("Event Log")
        case .map: return L10n.text("Map")
        case .addApp: return L10n.text("+ Add App")
        case .system: return L10n.text("System")
        case .display: return L10n.text("Display")
        case .hotkeys: return L10n.text("Hotkeys")
        case .about: return L10n.text("About")
        case .storage: return L10n.text("Storage")
        case .activityMonitor: return L10n.text("Activity Monitor", "Activity")
        case .power: return L10n.text("Power", "Source")
        case .profile: return L10n.text("Personal Profile", "PERSONAL PROFILE")
        }
    }

    var englishTitle: String {
        switch self {
        case .notes: return "Notes"
        case .fileShelf: return "Temporary File Shelf"
        case .clipboard: return "Clipboard Cache"
        case .volume: return "Volume"
        case .account: return "Account Linking"
        case .nowPlaying: return "Now Playing"
        case .projection: return "Projection"
        case .reader: return "E-Reader"
        case .archive: return "Archive"
        case .mediaAssembly: return "Media Assembly"
        case .calendar: return "Calendar"
        case .minigame: return "Closure's Minigame"
        case .workMode: return "Work Mode"
        case .eventLog: return "Event Log"
        case .map: return "Map"
        case .addApp: return "+ Add App"
        case .system: return "System"
        case .display: return "Display"
        case .hotkeys: return "Hotkeys"
        case .about: return "About"
        case .storage: return "Storage"
        case .activityMonitor: return "Activity Monitor"
        case .power: return "Power"
        case .profile: return "Personal Profile"
        }
    }

    var localizedTitle: String { title }
    /// Canvas geometry is independent of the retained shell. Large instruments
    /// can occupy the complete dial without stretching note/file coordinates.
    var contentFrame: CGRect {
        if self == .reader || self == .archive || self == .calendar { return CGRect(x: 300, y: 100, width: 400, height: 440) }
        if self == .nowPlaying || self == .mediaAssembly || self == .minigame { return CGRect(x: 280, y: 100, width: 440, height: 440) }
        return self == .workMode || self == .map ? CGRect(x: 280, y: 100, width: 440, height: 440)
            : CGRect(x: 300, y: 152, width: 400, height: 334)
    }
    var navigationTitle: String {
        self == .power ? L10n.text("Power / Device Battery") : title
    }

    var group: HUDModuleGroup {
        switch self {
        case .notes, .fileShelf, .clipboard, .volume, .workMode, .eventLog, .map, .nowPlaying, .projection, .reader, .archive, .mediaAssembly, .calendar, .minigame, .account, .addApp: return .right
        case .system, .display, .hotkeys, .about: return .left
        case .storage, .activityMonitor: return .bottom
        case .power, .profile: return .power
        }
    }
}

/// Only one swap runs at a time. Requests received during it replace the queued
/// destination; stale Core Animation completions cannot commit a newer request.
struct HUDModuleSelectionState {
    struct Transition: Equatable {
        let from: HUDModule
        let to: HUDModule
        let generation: Int
    }

    private(set) var selectedModule: HUDModule
    private(set) var transitioningTo: HUDModule?
    private(set) var pendingModule: HUDModule?
    private(set) var generation = 0
    var isTransitioning: Bool { transitioningTo != nil }
    var requestedModule: HUDModule { pendingModule ?? transitioningTo ?? selectedModule }

    init(selectedModule: HUDModule = .power) { self.selectedModule = selectedModule }

    mutating func request(_ module: HUDModule) -> Transition? {
        if let destination = transitioningTo {
            pendingModule = module == destination ? nil : module
            return nil
        }
        guard module != selectedModule else { return nil }
        generation += 1
        transitioningTo = module
        return Transition(from: selectedModule, to: module, generation: generation)
    }

    mutating func complete(generation token: Int) -> Transition? {
        guard token == generation, let destination = transitioningTo else { return nil }
        selectedModule = destination
        transitioningTo = nil
        let next = pendingModule
        pendingModule = nil
        return next.flatMap { request($0) }
    }

    /// Cancellation restores the last fully committed screen and drops requests.
    @discardableResult mutating func cancel() -> HUDModule {
        generation += 1
        transitioningTo = nil
        pendingModule = nil
        return selectedModule
    }

    mutating func settle(on module: HUDModule) {
        generation += 1
        selectedModule = module
        transitioningTo = nil
        pendingModule = nil
    }
}
