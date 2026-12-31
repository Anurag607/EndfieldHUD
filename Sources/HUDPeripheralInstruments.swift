import AppKit
import QuartzCore

/// Screen-space instruments occupy wide-display margins without competing
/// with the tilted module controls. No timers, polling, or input interception.
final class HUDPeripheralInstruments {
    let layer = CALayer()
    private var battery: Int?
    private var accent = NSColor.systemYellow
    private var scale: CGFloat = 2
    private var size = CGSize.zero

    func update(size: CGSize, battery: Int?, accent: NSColor, contentsScale: CGFloat) {
        guard self.size != size || self.battery != battery || self.accent != accent || scale != contentsScale else { return }
        self.size = size; self.battery = battery; self.accent = accent; scale = contentsScale
        CATransaction.begin(); CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        layer.sublayers = nil
        layer.frame = CGRect(origin: .zero, size: size)
        // Keep the compact layout clear; margins grow naturally on wide screens.
        let width = min(240, size.width * 0.12 - 30)
        guard width >= 150, size.height >= 700 else { return }
        let gap: CGFloat = 22
        let region = OfflineMapLocation.current?.countryCode ?? "UNSET"
        let country = Locale(identifier: "en_US").localizedString(forRegionCode: region)?.uppercased() ?? region
        let memory = ProcessInfo.processInfo.physicalMemory / (1024 * 1024 * 1024)
        panel(number: "01", title: "WORKSTATION", lines: [
            "\(ProcessInfo.processInfo.processorCount) LOGICAL CORES", "\(memory) GB SYSTEM MEMORY",
            battery.map { "\($0)% BATTERY RESERVE" } ?? "EXTERNAL POWER"
        ], at: CGPoint(x: gap, y: size.height * 0.30), width: width)
        panel(number: "02", title: "REGION REFERENCE", lines: [country,
            TimeZone.current.identifier, "TIME ZONE / APPROXIMATE"
        ], at: CGPoint(x: size.width - width - gap, y: size.height * 0.30), width: width)
        panel(number: "03", title: "LOCAL WORKSPACE", lines: ["NOTES / ARCHIVE / SHELF",
            "ON-DEVICE STORAGE", "NO CLOUD CONNECTION"
        ], at: CGPoint(x: gap, y: size.height * 0.69), width: width)
        panel(number: "04", title: "SESSION BOUNDARY", lines: ["NETWORK ACCESS DENIED",
            "LOCAL INPUTS ONLY", "ASTER // DESKTOP HUD"
        ], at: CGPoint(x: size.width - width - gap, y: size.height * 0.69), width: width)
    }

    private func panel(number: String, title: String, lines: [String], at point: CGPoint, width: CGFloat) {
        let host = CALayer(); host.frame = CGRect(origin: point, size: CGSize(width: width, height: 135))
        host.backgroundColor = NSColor(white: 0.035, alpha: 0.80).cgColor
        layer.addSublayer(host)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 10)); path.addLine(to: .zero); path.addLine(to: CGPoint(x: width, y: 0))
        path.move(to: CGPoint(x: width, y: 125)); path.addLine(to: CGPoint(x: width, y: 135)); path.addLine(to: CGPoint(x: width - 36, y: 135))
        let border = CAShapeLayer(); border.path = path; border.fillColor = nil
        border.strokeColor = accent.withAlphaComponent(0.70).cgColor; border.lineWidth = 1
        host.addSublayer(border)
        text("\(number) / \(title)", y: 12, size: 10, color: accent, host: host, width: width)
        for (index, line) in lines.enumerated() {
            text(line, y: CGFloat(38 + index * 20), size: index == 0 ? 12 : 10,
                 color: NSColor(white: index == 0 ? 0.94 : 0.65, alpha: 1), host: host, width: width)
        }
        // A static routing motif adds density without inventing live telemetry.
        for index in 0..<12 {
            let segment = CALayer(); segment.frame = CGRect(x: 12 + CGFloat(index) * (width - 24) / 12,
                y: 114, width: (width - 24) / 12 - 3, height: index % 4 == 0 ? 6 : 2)
            segment.backgroundColor = accent.withAlphaComponent(index < 3 ? 0.85 : 0.18).cgColor
            host.addSublayer(segment)
        }
    }

    private func text(_ value: String, y: CGFloat, size: CGFloat, color: NSColor, host: CALayer, width: CGFloat) {
        let text = HUDStandardTextLayer(size: size, weight: .medium)
        text.frame = CGRect(x: 12, y: y, width: width - 24, height: 18)
        text.string = value; text.foregroundColor = color.cgColor
        text.contentsScale = scale; text.truncationMode = .end
        host.addSublayer(text)
    }
}
