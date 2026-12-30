import AppKit
import QuartzCore

struct HypergryphAccountLoginResult {
    let region: HypergryphAccountRegion
    let cred: String
    var signingToken: String? = nil
    var deviceID: String? = nil
}

enum HypergryphAccountLoginError: Error, Equatable {
    case cancelled, expired, alreadyPresenting, unsupportedNavigation, pageUnavailable
}

/// Explicit diagnostic sessions can observe fixed lifecycle tags, never web
/// content, URLs, account identifiers or credentials. Normal HUD has no sink.
enum HypergryphAccountLoginDiagnostic {
    case consented, pageStarted, pageLoaded, pageRetried, pageTimeout
    case pageFailed(Int), webProcessTerminated, navigationBlocked
    case popupOpened, popupClosed, credentialAccepted, credentialRejected
    case loginFormRequested, loginFormUnavailable, credentialContextMissing
    case completed, cancelled, expired
    var tag: String {
        switch self {
        case .consented: return "consented"
        case .pageStarted: return "page-started"
        case .pageLoaded: return "page-loaded"
        case .pageRetried: return "page-retried"
        case .pageTimeout: return "page-timeout"
        case .pageFailed(let code): return "page-error:\(code)"
        case .webProcessTerminated: return "web-process-terminated"
        case .navigationBlocked: return "navigation-blocked"
        case .popupOpened: return "popup-opened"
        case .popupClosed: return "popup-closed"
        case .credentialAccepted: return "credential-accepted"
        case .credentialRejected: return "credential-rejected"
        case .loginFormRequested: return "login-form-requested"
        case .loginFormUnavailable: return "login-form-unavailable"
        case .credentialContextMissing: return "credential-context-missing"
        case .completed: return "completed"
        case .cancelled: return "cancelled"
        case .expired: return "expired"
        }
    }
}

/// These URLs and the three scoped community-session storage keys are observed first-party web behavior,
/// not a registered Aster OAuth client or a guaranteed public API.
enum HypergryphAccountLoginPolicy {
    static func acceptsCredential(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.count <= 4096 && value.utf8.allSatisfy { $0 >= 33 && $0 <= 126 }
    }
}

/// Account sign-in is unavailable in the local-only build. No browser is created.
final class HypergryphAccountLogin {
    var onDiagnostic: ((HypergryphAccountLoginDiagnostic) -> Void)?
    let isPresenting = false
    let hasConsented = false
    func present(region: HypergryphAccountRegion, relativeTo parent: NSWindow? = nil,
                 completion: @escaping (Result<HypergryphAccountLoginResult, HypergryphAccountLoginError>) -> Void) {
        completion(.failure(.pageUnavailable))
    }
    func cancel() {}
}

final class HypergryphAccountAuthButton: NSButton {
    private let plate = CAShapeLayer()
    private let label = HUDStandardTextLayer(size: 13, weight: .bold)
    private var feedback: HUDControlHighlightLayer?
    private var tracking: NSTrackingArea?
    private let primary: Bool
    private var hovered = false
    private var trackingPress = false
    private var focused = false
    override var isFlipped: Bool { true }

    init(title: String, primary: Bool, target: AnyObject?, action: Selector) {
        self.primary = primary
        super.init(frame: .zero)
        self.title = title; self.target = target; self.action = action
        setButtonType(.momentaryPushIn); isBordered = false; focusRingType = .none
        font = HUDFontResolver.nsFont(size: 13, weight: .bold)
        wantsLayer = true; layer?.masksToBounds = false
        layer?.addSublayer(plate); layer?.addSublayer(label)
        setAccessibilityLabel(title)
    }
    required init?(coder: NSCoder) { nil }
    override var intrinsicContentSize: NSSize {
        NSSize(width: max(primary ? 240 : 110, (title as NSString).size(withAttributes: [.font: font!]).width + 34), height: 42)
    }
    override func layout() {
        super.layout()
        guard let layer else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let face = bounds.insetBy(dx: 4, dy: 4)
        plate.frame = bounds; plate.path = Self.cutCorner(face)
        let accent = HUDRuntimeAppearance.accent
        plate.fillColor = (primary ? accent : NSColor(white: 0.84, alpha: 1)).cgColor
        feedback?.removeFromSuperlayer()
        feedback = HUDControlHighlightLayer.add(to: layer, rect: face, shape: .cutCorner, framed: true)
        // The text remains above the finite highlight tint.
        label.removeFromSuperlayer(); layer.addSublayer(label)
        label.frame = CGRect(x: 10, y: (bounds.height - 18) / 2, width: max(0, bounds.width - 20), height: 18)
        label.string = title; label.alignmentMode = .center
        label.contentsScale = window?.backingScaleFactor ?? 2
        let rgb = accent.usingColorSpace(.deviceRGB)
        let darkAccent = rgb.map { $0.redComponent * 0.2126 + $0.greenComponent * 0.7152 + $0.blueComponent * 0.0722 < 0.36 } ?? false
        label.foregroundColor = (primary && darkAccent ? NSColor.white : NSColor.black).cgColor
        CATransaction.commit(); refreshFeedback()
    }
    override func draw(_ dirtyRect: NSRect) { refreshFeedback() }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let tracking = NSTrackingArea(rect: bounds, options: [.activeInKeyWindow, .mouseEnteredAndExited, .inVisibleRect], owner: self)
        self.tracking = tracking; addTrackingArea(tracking)
    }
    override func mouseEntered(with event: NSEvent) { hovered = true; refreshFeedback() }
    override func mouseExited(with event: NSEvent) { hovered = false; refreshFeedback() }
    override func mouseDown(with event: NSEvent) {
        trackingPress = true; refreshFeedback(); super.mouseDown(with: event)
        trackingPress = false; refreshFeedback()
    }
    override func becomeFirstResponder() -> Bool {
        let result = super.becomeFirstResponder(); focused = result; refreshFeedback(); return result
    }
    override func resignFirstResponder() -> Bool {
        let result = super.resignFirstResponder(); if result { focused = false }; refreshFeedback(); return result
    }
    private func refreshFeedback() {
        guard let layer else { return }
        feedback?.setEnabled(isEnabled)
        let active = isEnabled && (hovered || trackingPress || focused)
        HUDControlHighlightLayer.update(in: layer, point: active ? CGPoint(x: bounds.midX, y: bounds.midY) : nil,
                                        pressed: trackingPress || cell?.isHighlighted == true)
    }
    private static func cutCorner(_ rect: CGRect) -> CGPath {
        let c: CGFloat = min(4, min(rect.width, rect.height) / 3), path = CGMutablePath()
        path.move(to: CGPoint(x: rect.minX + c, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - c))
        path.addLine(to: CGPoint(x: rect.maxX - c, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + c)); path.closeSubpath(); return path
    }
}
