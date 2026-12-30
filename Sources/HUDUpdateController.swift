import AppKit

/// Local-only compatibility surface for the existing About and menu UI.
/// There is no scheduler, downloader, installer or remote release check.
final class HUDUpdateController: NSObject {
    private(set) var state = HUDUpdateState()
    var onChange: ((HUDUpdateState) -> Void)?
    var onOpenAbout: (() -> Void)?
    var isSafeToRestart: () -> Bool = { false }
    var prepareForRestart: ((@escaping () -> Void) -> Void)?
    var presentUpdateUI: ((@escaping () -> Void) -> Void)?
    var onRestartCancelled: (() -> Void)?
    init(defaults: UserDefaults = .standard, bundle: Bundle = .main) {
        super.init()
        state.automaticallyInstalls = false
        state.installationSupported = false
        state.detail = "Updates are disabled in this local-only build"
    }
    func start() { onChange?(state) }
    func stop() {}
    func checkForUpdates() { onChange?(state) }
    func setAutomaticallyInstalls(_ enabled: Bool) { onChange?(state) }
    func environmentDidChange() {}
    static func canInstall(bundleURL: URL) -> Bool { false }
}
