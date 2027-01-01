import AppKit
import QuartzCore

/// Storage's on-demand analysis/review pages. All mutations still pass through
/// the controller and its independently checked removal policy.
final class StorageOptimizationView {
    let controller: StorageOptimizationController
    var onExit: (() -> Void)?
    var onNeedsRender: (() -> Void)?
    var isPresented = false { didSet { if !isPresented { chooser?.cancel(nil); chooser = nil } } }
    var toolsMenu = false
    var toolPage: StorageOptimizationTool?
    var toolFolder: URL?
    var appDataOwner: StorageOptimizationEntry?
    var toolSort = StorageToolSort.size
    var chooser: NSOpenPanel?
    var bucket: StorageOptimizationBucket?
    var item: StorageOptimizationEntry?
    var reviewing = false
    var folderTrail: [StorageOptimizationEntry] = []
    weak var canvas: HUDDesignCanvas?
    let env: HUDDesignEnvironment

    init(controller: StorageOptimizationController, env: HUDDesignEnvironment) {
        self.env = env
        self.controller = controller
        controller.prepareForPresentation()
        controller.onChange = { [weak self] in
            guard let self, self.isPresented else { return }
            self.onNeedsRender?()
        }
    }

    func build(_ page: HUDDesignPage, canvas: HUDDesignCanvas) {
        self.canvas = canvas
        let title = canvas.context.recordingMode ? "Storage Optimization" : (item != nil ? "Item Details"
            : (reviewing ? "Review Selection" : (folderTrail.isEmpty ? appDataOwner.map { "App Data: " + $0.title } ?? bucket?.title ?? toolPage?.title ?? (toolsMenu ? "Optimization Tools" : "Storage Optimization") : "Folder Contents")))
        canvas.header.configure(crumbs: ["STORAGE", "OPTIMIZE"], code: "SYS-10O",
            title: HUDModuleTitle(english: title, legacyText: title, localized: title), counter: controller.busy ? "BUSY" : "LOCAL", showsBack: true)
        canvas.wireBack(page) { [weak self] in self?.back() }
        if canvas.context.recordingMode {
            chooser?.cancel(nil); chooser = nil
            text("Storage details hidden while Recording mode is on", y: 100, height: 48, in: page)
            return
        }
        if let item { buildItem(item, page: page) }
        else if reviewing { buildReview(page) }
        else if let folder = folderTrail.last { buildFolder(folder, page: page) }
        else if let appDataOwner { buildAppData(appDataOwner, page: page) }
        else if let bucket { buildList(bucket, page: page) }
        else if let toolPage { buildTool(toolPage, page: page) }
        else if toolsMenu { buildTools(page) }
        else { buildHome(page) }
        canvas.env.applyScale(to: page.layer)
    }

    func buildHome(_ page: HUDDesignPage) {
        text("This Mac’s user folders / estimates may overlap / no automatic cleanup", y: 81, height: 14, size: 10, in: page)
        text(Self.safe(controller.status), y: 100, height: 25, size: 10.5, in: page)
        button(controller.isAnalyzing ? "Cancel analysis" : "Analyze storage", id: "analyze", x: 0, y: 126, page: page,
               enabled: !controller.isRemoving) { [weak self] in
            guard let self, self.canAct else { return }
            if self.controller.isAnalyzing { self.controller.cancelAnalysis() } else { self.controller.analyze() }
        }
        button("Tools", id: "tools", x: 180, y: 126, page: page) { [weak self] in
            guard let self, self.canAct else { return }; self.toolsMenu = true; self.navigate()
        }
        reviewButton(page, y: 126)
        let width = (HUDMetric.box.width - 12) / 2
        for (index, value) in StorageOptimizationBucket.allCases.enumerated() {
            let entries = controller.report.entries.filter { $0.bucket == value }
            let row = HUDRowPlate(id: "optimization:bucket:" + value.rawValue, title: value.title,
                sublabel: controller.report.date == nil ? "Not analyzed" : "\(entries.count) item(s) / " + Self.size(entries), variant: .nav(chevron: "›"), width: width, height: 62, env: env)
            row.layer.frame.origin = CGPoint(x: CGFloat(index % 2) * (width + 12), y: 176 + CGFloat(index / 2) * 70)
            row.onActivate = { [weak self] in
                guard let self, self.canAct else { return }; self.bucket = value; self.navigate()
            }
            page.layer.addSublayer(row.layer); page.add(row); page.stagger(row.layer)
        }
        footer(page)
    }

    func buildList(_ bucket: StorageOptimizationBucket, page: HUDDesignPage) {
        text(bucket.explanation, y: 81, height: 48, size: 11, in: page)
        button(controller.isAnalyzing ? "Cancel analysis" : "Analyze storage", id: "analyzeBucket", x: 0, y: 135, page: page, enabled: !controller.isRemoving) { [weak self] in
            guard let self, self.canAct else { return }
            if self.controller.isAnalyzing { self.controller.cancelAnalysis() } else { self.controller.analyze() }
        }
        reviewButton(page, y: 135)
        let entries = controller.report.entries.filter { $0.bucket == bucket }
        if entries.isEmpty { text("No items in this category. Run Analyze storage to refresh the report.", y: 190, height: 42, in: page) }
        list(entries, page: page, y: 180, height: 270)
        footer(page)
    }

    func buildFolder(_ folder: StorageOptimizationEntry, page: HUDDesignPage) {
        text(Self.safe(folder.displayPath), y: 82, height: 40, size: 12, in: page)
        text(controller.isAnalyzing ? "Reading this folder’s direct children…" : Self.safe(controller.status),
             y: 128, height: 20, size: 10.5, in: page)
        button("Back to overview", id: "overview", x: 0, y: 154, page: page, enabled: !controller.busy) { [weak self] in
            guard let self, self.canAct else { return }
            self.folderTrail.removeAll(); self.bucket = nil; self.item = nil; self.appDataOwner = nil
            self.controller.restoreOverview(); self.navigate(back: true)
        }
        reviewButton(page, y: 154)
        if controller.report.entries.isEmpty && !controller.busy {
            text("No readable children found. The folder may be empty or access may be unavailable.", y: 206, height: 42, in: page)
        }
        list(controller.report.entries, page: page, y: 196, height: 250)
        footer(page)
    }

    func list(_ entries: [StorageOptimizationEntry], page: HUDDesignPage, y: CGFloat, height: CGFloat) {
        let scroll = page.scrollArea(id: "optimization.list", frame: CGRect(x: 0, y: y, width: HUDMetric.box.width, height: height))
        scroll.setContentHeight(CGFloat(entries.count) * 66)
        for (index, entry) in entries.enumerated() {
            let partial = entry.isPartial && entry.allocatedBytes != nil ? "At least " : ""
            let ownership = entry.appDataFinding.map { " / " + $0.ownership.title } ?? ""
            let group = entry.fileReview?.group.map { "Group " + $0 + " / " } ?? ""
            let measurement = entry.allocatedBytes == nil && entry.logicalBytes == nil ? "Size not measured"
                : Self.bytes(entry.allocatedBytes) + " allocated / " + Self.bytes(entry.logicalBytes) + " logical"
            let detail = group + partial + measurement + ownership + (entry.fileReview != nil ? " / " + Self.safe(entry.displayPath) : "")
            let row = HUDRowPlate(id: "optimization:item:" + entry.id, title: Self.safe(entry.title), sublabel: detail,
                                 variant: .nav(chevron: "›"), width: HUDMetric.box.width - 12, height: 58, env: env)
            if let finding = entry.appDataFinding { row.label += ", " + finding.ownership.title }
            row.layer.frame.origin = CGPoint(x: 0, y: CGFloat(index) * 66)
            row.onActivate = { [weak self] in
                guard let self, self.canAct else { return }; self.item = entry; self.navigate()
            }
            if controller.canSelect(entry) {
                let toggle = HUDToggle(id: "optimization:select:" + entry.id, label: "Select " + Self.safe(entry.title),
                                       isOn: controller.selected.contains(entry.id), env: env)
                toggle.isEnabled = !controller.busy
                toggle.onChange = { [weak self] _ in guard self?.canAct == true else { return }; _ = self?.controller.select(entry) }
                row.setCluster([toggle.layer]); page.add(toggle)
            }
            scroll.content.addSublayer(row.layer); page.add(row)
        }
        page.restoreOffset(of: scroll)
    }

    func buildItem(_ entry: StorageOptimizationEntry, page: HUDDesignPage) {
        text(Self.safe(entry.displayPath), y: 82, height: 44, size: 12, in: page)
        text("Allocated: \(Self.bytes(entry.allocatedBytes))\nLogical: \(Self.bytes(entry.logicalBytes))\(entry.isPartial ? " / Partial measurement" : "")",
             y: 142, height: 50, in: page)
        text(Self.safe(entry.reason), y: 209, height: 88, size: 12, in: page)
        button("Show in Finder", id: "reveal", x: 0, y: 318, page: page, enabled: !controller.busy && controller.allowsFileActions) { [weak self] in self?.reveal(entry) }
        if entry.isDirectory {
            button("Inspect folder", id: "inspect", x: 196, y: 318, page: page, enabled: !controller.busy) { [weak self] in
                guard let self, self.canAct else { return }
                self.item = nil; self.bucket = nil; self.reviewing = false
                self.folderTrail.append(entry); self.controller.inspect(entry); self.navigate()
            }
        }
        if controller.canSelect(entry) {
            button(controller.selected.contains(entry.id) ? "Deselect item" : "Select for review", id: "selectItem", x: 0, y: 374,
                   page: page, enabled: !controller.busy) { [weak self] in
                guard let self, self.canAct else { return }; _ = self.controller.select(entry)
            }
        } else { text("Retained for manual review; removal is disabled for this item.", y: 382, height: 38, size: 11, in: page) }
        if controller.toolsReport?.appData[entry.id] != nil {
            button("Related app data", id: "appData", x: 196, y: 424, page: page, enabled: !controller.busy) { [weak self] in
                guard let self, self.canAct else { return }; self.appDataOwner = entry; self.item = nil; self.navigate()
            }
        }
        button("Keep / ignore path", id: "keepItem", x: 0, y: 424, page: page,
               enabled: !controller.busy && controller.allowsFileActions && controller.keepError == nil) { [weak self] in
            guard let self, self.canAct, let url = try? StorageOptimizationFileSystem.url(for: entry, in: self.controller.environment) else { return }
            self.controller.keep(url)
        }
        footer(page)
    }

    func buildReview(_ page: HUDDesignPage) {
        text("Review every selected path. App leftovers can contain personal data. Close related apps first.", y: 82, height: 40, size: 12, in: page)
        let entries = controller.selectedEntries
        text("\(entries.count) selected / \(Self.size(entries)) allocated estimate", y: 131, height: 22, size: 12, in: page)
        list(entries, page: page, y: 169, height: 217)
        button("Move selected to Trash", id: "trash", x: 0, y: 408, page: page,
               enabled: !controller.busy && !entries.isEmpty) { [weak self] in
            guard let self, self.canAct, !self.controller.selectedEntries.isEmpty else { return }
            let ids = self.controller.selected
            self.canvas?.confirm(HUDConfirmRequest(id: "storage.optimization.trash",
                title: "Move \(ids.count) reviewed item(s) to Trash?",
                message: "Nothing is permanently deleted. Use Restore here before quitting. Later, use Finder Trash and the Recovery folder records to restore the original location. Emptying Trash is separate.",
                confirmTitle: "Move to Trash", danger: true, icon: .trash)) { [weak self] in
                    guard let self, self.canAct, ids == self.controller.selected else { return }
                    self.controller.removeSelected()
                }
        }
        footer(page)
    }

    func footer(_ page: HUDDesignPage) {
        if !controller.receipts.isEmpty {
            button("Restore removed items", id: "restore", x: 0, y: 459, page: page, enabled: !controller.busy) { [weak self] in
                guard let self, self.canAct else { return }; self.controller.restoreLastRemoval()
            }
            button("Show removed items", id: "showTrash", x: 230, y: 459, page: page, enabled: !controller.busy) { [weak self] in
                guard let self, self.canAct, self.controller.allowsFileActions else { return }
                NSWorkspace.shared.activateFileViewerSelecting(self.controller.receipts.map(\.trashURL))
            }
            button("Recovery folder", id: "recovery", x: 450, y: 459, page: page, enabled: !controller.busy && controller.allowsFileActions) { [weak self] in self?.showRecovery() }
        } else {
            button("Recovery folder", id: "recovery", x: 0, y: 459, page: page, enabled: !controller.busy && controller.allowsFileActions) { [weak self] in
                self?.showRecovery()
            }
        }
        text(Self.safe(controller.status), y: 497, height: 12, size: 9, in: page)
    }

    func reviewButton(_ page: HUDDesignPage, y: CGFloat) {
        button("Review selected (\(controller.selected.count))", id: "review", x: 330, y: y, page: page,
               enabled: !controller.busy && !controller.selected.isEmpty) { [weak self] in
            guard let self, self.canAct else { return }; self.item = nil; self.reviewing = true; self.navigate()
        }
    }

    func text(_ value: String, y: CGFloat, height: CGFloat, size: CGFloat = 12, width: CGFloat = HUDMetric.box.width, in page: HUDDesignPage) {
        let label = HUDTextLayer(value, style: HUDTextStyle(size: size, weight: .regular, color: HUDColor.foreground(0.84), lineHeight: 1.3))
        label.maximumLines = max(1, Int(height / (size * 1.3)))
        label.lineFrame = CGRect(x: 0, y: y, width: width, height: height)
        page.layer.addSublayer(label)
        let readout = HUDReadout(id: "optimization:text:\(Int(y))", label: "Storage analysis", value: value,
                                 frame: label.lineFrame, env: env)
        page.layer.addSublayer(readout.layer)
        page.add(readout)
    }

    func button(_ title: String, id: String, x: CGFloat, y: CGFloat, page: HUDDesignPage,
                        enabled: Bool = true, action: @escaping () -> Void) {
        let button = HUDButton(id: "optimization:" + id, title: title, kind: .secondary, size: .small, env: env)
        button.place(at: CGPoint(x: x, y: y)); button.isEnabled = enabled
        button.onActivate = action; page.layer.addSublayer(button.layer); page.add(button)
    }

    var canAct: Bool { isPresented && canvas?.isActive == true && canvas?.context.recordingMode == false }
    func showRecovery() {
        guard canAct, controller.allowsFileActions, let url = try? StorageOptimizationFileSystem.ensureRecoveryRoot(environment: controller.environment) else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
    func reveal(_ entry: StorageOptimizationEntry) {
        guard canAct, controller.allowsFileActions, let url = try? StorageOptimizationFileSystem.url(for: entry, in: controller.environment),
              StorageOptimizationTools.canReveal(entry, environment: controller.environment) else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
    func navigate(back: Bool = false) { canvas?.navigate(dx: back ? -1 : 1) }
    func back() {
        guard !controller.isRemoving else { return }
        if item != nil { item = nil; navigate(back: true) }
        else if reviewing { reviewing = false; navigate(back: true) }
        else if let folder = folderTrail.last {
            guard !controller.busy else { return }
            folderTrail.removeLast()
            bucket = folderTrail.isEmpty && toolPage == nil && appDataOwner == nil ? folder.bucket : nil
            controller.restoreParent(); navigate(back: true)
        }
        else if appDataOwner != nil { appDataOwner = nil; navigate(back: true) }
        else if bucket != nil { bucket = nil; navigate(back: true) }
        else if toolPage != nil { controller.cancelAnalysis(); toolPage = nil; toolFolder = nil; navigate(back: true) }
        else if toolsMenu { toolsMenu = false; navigate(back: true) }
        else if !controller.history.isEmpty { controller.restoreOverview(); navigate(back: true) }
        else { controller.cancelAnalysis(); onExit?() }
    }
    static func safe(_ value: String) -> String { StorageOptimizationFileSystem.displayText(value) }
    static func bytes(_ value: Int64?) -> String { TelemetryFormat.bytes(value.map(Double.init)) }
    static func size(_ entries: [StorageOptimizationEntry]) -> String {
        guard !entries.isEmpty else { return "0 B" }
        var total: Int64 = 0
        for value in entries {
            guard let bytes = value.allocatedBytes else { continue }
            let sum = total.addingReportingOverflow(bytes)
            guard !sum.overflow else { return "Unavailable" }; total = sum.partialValue
        }
        guard entries.contains(where: { $0.allocatedBytes != nil }) else { return "Not measured" }
        return (entries.contains(where: \.isPartial) ? "At least " : "") + bytes(total)
    }
}
