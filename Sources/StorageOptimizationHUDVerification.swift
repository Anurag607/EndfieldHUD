import AppKit

/// Explicit fixture-only diagnostics: never analyze or remove host files.
enum StorageOptimizationHUDVerification {
    static func run(overlay: OverlayController) {
        var assertions = 0
        func check(_ value: Bool, _ message: String) {
            assertions += 1
            if !value { fputs("FAIL: " + message + "\n", stderr) }
            precondition(value, message)
        }
        func ids() -> [String] { overlay.designControlIDsForVerification(.storage) }
        func press(_ id: String) { overlay.performDesignActionForVerification(.storage, id) }
        func canvas() -> HUDDesignCanvas {
            NSApp.windows.compactMap { $0.contentView as? SystemHUDView }.first!.designCanvasForVerification(.storage)!
        }
        func wait(_ label: String, until condition: @escaping () -> Bool, then action: @escaping () -> Void) {
            let deadline = ProcessInfo.processInfo.systemUptime + 10
            func poll() {
                if condition() { action(); return }
                precondition(ProcessInfo.processInfo.systemUptime < deadline, "Timed out: " + label)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: poll)
            }
            poll()
        }
        var configuration = AppConfiguration.defaults
        configuration.reduceMotion = true; configuration.ambientAnimation = false
        check(overlay.toggleSystemOverlay(snapshot: .unavailable, configuration: configuration), "Fixture HUD opens")
        wait("initial HUD", until: { overlay.systemPhase == .open }) {
            overlay.selectSystemModule(.storage, animated: false)
            check(ids().contains("optimize"), "Storage exposes Optimize Storage")
            press("optimize")
            wait("optimization overview", until: { ids().contains("optimization:analyze") }) {
                let shell = overlay.systemShellIdentity
                check(StorageOptimizationBucket.allCases.allSatisfy { ids().contains("optimization:bucket:" + $0.rawValue) }, "All eight categories are accessible")
                check(canvas().accessibilityItems.first { $0.id == "optimization:review" }?.enabled == false, "Nothing is preselected")
                verifyTools(overlay: overlay) { count in
                    assertions += count
                press("optimization:analyze")
                check(canvas().accessibilityItems.contains { if case .text(let value) = $0.role { return value.contains("Analysis finished") }; return false }, "Fixture analysis completes without host scanning")
                press("optimization:bucket:caches")
                wait("cache bucket", until: { ids().contains("optimization:select:fixture-0") }) {
                    verifyInspection(overlay: overlay) {
                        press("optimization:select:fixture-0")
                        check(canvas().accessibilityItems.first { $0.id == "optimization:review" }?.enabled == true, "Explicit selection enables review")
                        press("optimization:review")
                        wait("review selection", until: { ids().contains("optimization:trash") }) {
                            check(canvas().context.overlay.confirmState.request == nil, "Review does not start removal")
                            press("optimization:trash")
                            check(canvas().context.overlay.confirmState.request?.confirmTitle == "Move to Trash", "Trash needs a separate explicit confirmation")
                            canvas().context.setRecordingMode(true)
                            check(canvas().context.overlay.confirmState.request == nil, "Recording mode dismisses pending removal")
                            check(!ids().contains("optimization:trash") && !ids().contains("optimization:select:fixture-0"), "Recording mode hides actions and private entries")
                            check(!canvas().accessibilityItems.contains { if case .text(let value) = $0.role { return value.contains("~/Library/Sample") }; return false }, "Recording mode redacts private paths from accessibility")
                            canvas().context.setRecordingMode(false)
                            check(ids().contains("optimization:trash"), "Leaving Recording mode restores the review page")
                            press("back")
                            wait("cache list restored", until: { ids().contains("optimization:select:fixture-0") }) {
                                check(overlay.systemShellIdentity == shell, "Subpages retain the same HUD shell")
                                press("back")
                                wait("overview restored", until: { ids().contains("optimization:analyze") }) {
                                    press("back")
                                    wait("storage restored", until: { ids().contains("optimize") }) {
                                        check(Set(["volume", "refresh", "settings"]).isSubset(of: ids()), "Existing storage controls remain intact")
                                        overlay.forceCloseSystemOverlay()
                                        check(!overlay.storage.isActive && overlay.lastClosedAnimationCount == 0, "Close ends readers and hidden animations")
                                        print("PASS: \(assertions) storage optimization HUD assertions; categories, explicit selection/review, confirmation, Recording privacy and clean exit; no host files scanned or moved")
                                        NSApp.terminate(nil)
                                    }
                                }
                            }
                        }
                    }
                }
                }
            }
        }
    }


    private static func verifyTools(overlay: OverlayController, then action: @escaping (Int) -> Void) {
        func ids() -> [String] { overlay.designControlIDsForVerification(.storage) }
        func press(_ id: String) { overlay.performDesignActionForVerification(.storage, id) }
        func wait(_ condition: @escaping () -> Bool, _ next: @escaping () -> Void) {
            let deadline = ProcessInfo.processInfo.systemUptime + 10
            func poll() {
                if condition() { next(); return }
                precondition(ProcessInfo.processInfo.systemUptime < deadline, "Storage tools route timed out")
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: poll)
            }
            poll()
        }
        var checked = 0
        press("optimization:tools")
        wait({ ids().contains("optimization:tool:footprints") }) {
            precondition(StorageOptimizationTool.allCases.allSatisfy { ids().contains("optimization:tool:" + $0.rawValue) }, "All ten tools live within optimization")
            checked += 1
            func route(_ index: Int) {
                guard index < StorageOptimizationTool.allCases.count else {
                    press("back")
                    wait({ ids().contains("optimization:tools") }) { action(checked) }
                    return
                }
                let tool = StorageOptimizationTool.allCases[index]
                press("optimization:tool:" + tool.rawValue)
                let target = tool == .caches || tool == .leftovers ? "optimization:analyzeBucket"
                    : (tool == .keepList ? "optimization:addKeptPath" : "optimization:scanTool")
                wait({ ids().contains(target) }) {
                    checked += 1
                    if target == "optimization:scanTool" {
                        press(target)
                        precondition(!overlay.storage.optimization.busy, "Fixture scan completes without host reads")
                        checked += 1
                    }
                    func returnToTools() {
                        press("back")
                        wait({ ids().contains("optimization:tool:footprints") }) { route(index + 1) }
                    }
                    if tool == .footprints {
                        press("optimization:item:fixture-app")
                        wait({ ids().contains("optimization:appData") }) {
                            checked += 1; press("optimization:appData")
                            wait({ ids().contains("optimization:item:fixture-related") }) {
                                checked += 1; press("back")
                                wait({ ids().contains("optimization:scanTool") }) { returnToTools() }
                            }
                        }
                    } else { returnToTools() }
                }
            }
            route(0)
        }
    }

    private static func verifyInspection(overlay: OverlayController, then action: @escaping () -> Void) {
        func ids() -> [String] { overlay.designControlIDsForVerification(.storage) }
        func press(_ id: String) { overlay.performDesignActionForVerification(.storage, id) }
        let deadline = ProcessInfo.processInfo.systemUptime + 10
        func wait(until condition: @escaping () -> Bool, then next: @escaping () -> Void) {
            func poll() {
                if condition() { next(); return }
                precondition(ProcessInfo.processInfo.systemUptime < deadline, "Folder inspection timed out")
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: poll)
            }
            poll()
        }
        press("optimization:item:fixture-0")
        wait(until: { ids().contains("optimization:inspect") }) {
            press("optimization:inspect")
            wait(until: { ids().contains("optimization:item:fixture-child") }) {
                precondition(!ids().contains("optimization:bucket:caches"), "Inspect shows direct children, not category buckets")
                press("back")
                wait(until: { ids().contains("optimization:select:fixture-0") }, then: action)
            }
        }
    }
}
