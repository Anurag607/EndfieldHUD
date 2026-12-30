import Foundation

/// Fits the 1000 x 640 logical HUD canvas with its authored navigation margins.
/// Logical points control layout; the display's backing scale controls raster density.
enum HUDDisplayScaling {
    static func scale(for viewport: CGSize) -> CGFloat {
        guard viewport.width.isFinite, viewport.height.isFinite,
              viewport.width > 0, viewport.height > 0 else { return 0.1 }
        return max(0.1, min(viewport.width / 1100, viewport.height / 740))
    }
}
