import AppKit
import ServiceManagement

/// These routes are owned by the existing optimization view, never by the
/// desktop module registry. All actions reuse its Recording/lifecycle guard.
extension StorageOptimizationView {
    func buildTools(_ page: HUDDesignPage) {
        text("Manual tools / on-device analysis / no automatic cleanup", y: 81, height: 22, in: page)
        let width = (HUDMetric.box.width - 12) / 2
        for (index, tool) in StorageOptimizationTool.allCases.enumerated() {
            let row = HUDRowPlate(id: "optimization:tool:" + tool.rawValue, title: tool.title,
                sublabel: tool == .keepList ? "Private path exclusions" : "Analyze and review", variant: .nav(chevron: "›"), width: width, height: 60, env: env)
            row.layer.frame.origin = CGPoint(x: CGFloat(index % 2) * (width + 12), y: 110 + CGFloat(index / 2) * 68)
            row.onActivate = { [weak self] in
                guard let self, self.canAct else { return }
                if tool == .leftovers { self.bucket = .leftovers }
                else if tool == .caches { self.bucket = .caches }
                else { self.toolPage = tool; self.toolFolder = nil }
                self.navigate()
            }
            page.layer.addSublayer(row.layer); page.add(row)
        }
        footer(page)
    }

    func buildTool(_ tool: StorageOptimizationTool, page: HUDDesignPage) {
        text(tool.explanation, y: 81, height: 50, size: 11, in: page)
        if tool == .keepList { buildKeepList(page); return }
        button(controller.isAnalyzing ? "Cancel scan" : "Analyze", id: "scanTool", x: 0, y: 137, page: page, enabled: !controller.isRemoving) { [weak self] in
            guard let self, self.canAct else { return }
            if self.controller.isAnalyzing { self.controller.cancelAnalysis() }
            else { self.controller.analyzeTool(tool, folder: self.toolFolder) }
        }
        if tool == .largeFiles || tool == .duplicates || tool == .oldDownloads || tool == .diskBreakdown {
            button("Choose folder", id: "chooseToolFolder", x: 108, y: 137, page: page, enabled: !controller.busy && controller.allowsFileActions) { [weak self] in self?.chooseFolder(for: tool) }
            if toolFolder != nil {
                button("Defaults", id: "defaultToolFolders", x: 240, y: 137, page: page, enabled: !controller.busy) { [weak self] in
                    guard let self, self.canAct else { return }; self.toolFolder = nil; self.controller.analyzeTool(tool)
                }
            }
            if tool != .diskBreakdown { reviewButton(page, y: 137) }
        }
        let report = controller.toolsReport.flatMap { $0.tool == tool ? $0 : nil }
        let defaultRoot: String
        switch tool {
        case .footprints: defaultRoot = "Installed apps + fresh related-data scan"
        case .diskBreakdown: defaultRoot = controller.environment.home.path
        case .trashReview: defaultRoot = "Home Trash / read-only"
        case .startupItems: defaultRoot = "User and machine LaunchAgents / LaunchDaemons"
        case .oldDownloads: defaultRoot = "Downloads / installers or modified ≥90 days ago"
        default: defaultRoot = "Downloads + Documents"
        }
        if tool == .startupItems {
            button("Login Item settings", id: "startupSettings", x: 140, y: 137, page: page, enabled: controller.allowsFileActions) { [weak self] in
                guard self?.canAct == true else { return }
                if #available(macOS 13.0, *) { SMAppService.openSystemSettingsLoginItems() }
                else { NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Library/PreferencePanes/Accounts.prefPane")) }
            }
        } else if tool == .trashReview {
            button("Open Trash in Finder", id: "openTrash", x: 140, y: 137, page: page, enabled: controller.allowsFileActions) { [weak self] in
                guard let self, self.canAct else { return }
                let url = self.controller.environment.home.appendingPathComponent(".Trash")
                guard StorageOptimizationFileSystem.isLocalPath(url.path) else { return }
                NSWorkspace.shared.activateFileViewerSelecting([url])
            }
        }
        text(Self.safe(toolFolder?.path ?? defaultRoot), y: 178, height: 24, size: 10.5, width: 420, in: page)
        if tool != .duplicates {
            button("Sort: " + toolSort.rawValue, id: "toolSort", x: 440, y: 176, page: page) { [weak self] in
                guard let self, self.canAct else { return }; self.toolSort = self.toolSort.next; self.onNeedsRender?()
            }
        }
        text((report?.partial == true ? "Partial / " : "") + (report?.note ?? "Press Analyze to generate a real report. Nothing runs automatically."), y: 205, height: 42, size: 10, in: page)
        let entries = report?.entries ?? []
        list(tool == .duplicates ? entries : toolSort.sorted(entries), page: page, y: 256, height: 188)
        if let report, report.entries.isEmpty { text("No matching readable files within the scan limits.", y: 278, height: 32, size: 11, in: page) }
        footer(page)
    }

    func buildAppData(_ owner: StorageOptimizationEntry, page: HUDDesignPage) {
        text("Exact app identifier: " + Self.safe(owner.bundleIdentifier ?? "Unavailable"), y: 82, height: 30, size: 11, in: page)
        text("Related data from the latest footprint scan. Protected data stays read-only. A missing match does not prove the app has no data.", y: 116, height: 48, size: 11, in: page)
        reviewButton(page, y: 170)
        let entries = controller.toolsReport?.appData[owner.id] ?? []
        if entries.isEmpty { text("No exact-identifier data matches within the scan limits.", y: 236, height: 48, in: page) }
        list(entries, page: page, y: 218, height: 224); footer(page)
    }

    func buildKeepList(_ page: HUDDesignPage) {
        button("Add kept path", id: "addKeptPath", x: 0, y: 140, page: page,
               enabled: !controller.busy && controller.allowsFileActions && controller.keepError == nil) { [weak self] in self?.chooseFolder(for: .keepList) }
        if let error = controller.keepError { text(error, y: 188, height: 60, in: page) }
        else if controller.keptPaths.isEmpty { text("No exclusions yet. Keep a file or folder here or from Item Details.", y: 188, height: 50, in: page) }
        let scroll = page.scrollArea(id: "optimization.kept", frame: CGRect(x: 0, y: 250, width: HUDMetric.box.width, height: 194))
        scroll.setContentHeight(CGFloat(controller.keptPaths.count) * 66)
        for (index, path) in controller.keptPaths.enumerated() {
            let row = HUDRowPlate(id: "optimization:unkeep:\(index)", title: Self.safe(path), sublabel: "Click to remove this exclusion; no files are deleted",
                variant: .nav(chevron: "×"), width: HUDMetric.box.width - 12, height: 58, env: env)
            row.layer.frame.origin = CGPoint(x: 0, y: CGFloat(index) * 66)
            row.onActivate = { [weak self] in guard let self, self.canAct else { return }; self.controller.unkeep(path) }
            scroll.content.addSublayer(row.layer); page.add(row)
        }
        page.restoreOffset(of: scroll); footer(page)
    }

    func chooseFolder(for tool: StorageOptimizationTool) {
        guard canAct, !controller.busy, controller.allowsFileActions, chooser == nil,
              let window = NSApp.windows.first(where: { $0.isVisible && $0.contentView is SystemHUDView }) else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true; panel.canChooseFiles = tool == .keepList
        panel.allowsMultipleSelection = false; panel.resolvesAliases = false
        panel.message = tool == .diskBreakdown ? "Choose a local folder or volume for read-only storage inspection." : (tool == .keepList ? "Exclude a path and its descendants from Storage Optimization." : "Choose a local personal folder. App libraries, packages and system folders are excluded.")
        chooser = panel
        panel.beginSheetModal(for: window) { [weak self, weak panel] response in
            guard let self, let panel, self.chooser === panel else { return }
            self.chooser = nil
            guard self.canAct, response == .OK, let url = panel.url else { return }
            if tool == .keepList { self.controller.keep(url) }
            else { self.toolFolder = url; self.controller.analyzeTool(tool, folder: url) }
        }
    }
}

/// Stable ordering with unavailable sizes last; duplicate groups keep their
/// retained-copy order and therefore do not use this sorter.
enum StorageToolSort: String, CaseIterable {
    case size, name, modified
    var next: Self { Self.allCases[(Self.allCases.firstIndex(of: self)! + 1) % Self.allCases.count] }
    func sorted(_ entries: [StorageOptimizationEntry]) -> [StorageOptimizationEntry] {
        entries.sorted { a, b in
            switch self {
            case .size:
                if a.allocatedBytes != b.allocatedBytes { return (a.allocatedBytes ?? -1) > (b.allocatedBytes ?? -1) }
            case .modified:
                if a.identity?.modifiedSeconds != b.identity?.modifiedSeconds { return (a.identity?.modifiedSeconds ?? 0) > (b.identity?.modifiedSeconds ?? 0) }
            case .name: break
            }
            return a.displayPath.localizedStandardCompare(b.displayPath) == .orderedAscending
        }
    }
}
