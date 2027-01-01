import AppKit

/// These routes are owned by the existing optimization view, never by the
/// desktop module registry. All actions reuse its Recording/lifecycle guard.
extension StorageOptimizationView {
    func buildTools(_ page: HUDDesignPage) {
        text("Manual tools / on-device analysis / no automatic cleanup", y: 82, height: 26, in: page)
        let width = (HUDMetric.box.width - 12) / 2
        for (index, tool) in StorageOptimizationTool.allCases.enumerated() {
            let row = HUDRowPlate(id: "optimization:tool:" + tool.rawValue, title: tool.title,
                sublabel: tool == .keepList ? "Private path exclusions" : "Analyze and review", variant: .nav(chevron: "›"), width: width, height: 88, env: env)
            row.layer.frame.origin = CGPoint(x: CGFloat(index % 2) * (width + 12), y: 132 + CGFloat(index / 2) * 102)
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
        if tool == .largeFiles || tool == .duplicates {
            button("Choose folder", id: "chooseToolFolder", x: 108, y: 137, page: page, enabled: !controller.busy && controller.allowsFileActions) { [weak self] in self?.chooseFolder(for: tool) }
            if toolFolder != nil {
                button("Defaults", id: "defaultToolFolders", x: 240, y: 137, page: page, enabled: !controller.busy) { [weak self] in
                    guard let self, self.canAct else { return }; self.toolFolder = nil; self.controller.analyzeTool(tool)
                }
            }
            reviewButton(page, y: 137)
        }
        let report = controller.toolsReport.flatMap { $0.tool == tool ? $0 : nil }
        text(Self.safe(toolFolder?.path ?? (tool == .footprints ? "Installed apps / read-only bundle estimates" : "Downloads + Documents")), y: 178, height: 24, size: 10.5, in: page)
        text((report?.partial == true ? "Partial / " : "") + (report?.note ?? "Press Analyze to generate a real report. Nothing runs automatically."), y: 205, height: 42, size: 10, in: page)
        list(report?.entries ?? [], page: page, y: 256, height: 188)
        if let report, report.entries.isEmpty { text("No matching readable files within the scan limits.", y: 278, height: 32, size: 11, in: page) }
        footer(page)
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
        panel.message = tool == .keepList ? "Exclude a path and its descendants from Storage Optimization." : "Choose a local personal folder. App libraries, packages and system folders are excluded."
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
