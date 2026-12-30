import Foundation

@main
struct ScalingVerification {
    static func main() {
        let sizes = [CGSize(width: 800, height: 600), CGSize(width: 1470, height: 956),
                     CGSize(width: 1920, height: 1080), CGSize(width: 2560, height: 1440),
                     CGSize(width: 3840, height: 2160), CGSize(width: 5120, height: 2880),
                     CGSize(width: 3440, height: 1440), CGSize(width: 7680, height: 2160)]
        for size in sizes {
            let scale = HUDDisplayScaling.scale(for: size)
            precondition(scale.isFinite && scale > 0)
            precondition(1100 * scale <= size.width + 0.001, "HUD exceeds available width")
            precondition(740 * scale <= size.height + 0.001, "HUD exceeds available height")
        }
        let hd = HUDDisplayScaling.scale(for: CGSize(width: 1920, height: 1080))
        let uhd = HUDDisplayScaling.scale(for: CGSize(width: 3840, height: 2160))
        precondition(abs(uhd - 2 * hd) < 0.00001, "Larger logical displays must scale proportionally")
        precondition(HUDDisplayScaling.scale(for: CGSize(width: 0, height: 0)) == 0.1)
        precondition(HUDDisplayScaling.scale(for: CGSize(width: .infinity, height: 1000)) == 0.1)
        print("Display scaling passed: compact, HD, QHD, 4K, 5K, ultrawide and invalid geometry.")
    }
}
