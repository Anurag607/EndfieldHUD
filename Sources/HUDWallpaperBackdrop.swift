import AppKit
import CoreImage
import ImageIO

/// A passive, bounded rendering of the wallpaper configured for this display.
/// No screen capture or location service is used. Images never leave memory.
/// Blur is a radius (0...100 logical points), never an opacity crossfade.
final class HUDWallpaperBackdrop: NSView {
    private let fallback = HUDBackgroundBlurView(frame: .zero)
    private let wallpaper = CALayer()
    private let queue = DispatchQueue(label: "Aster.wallpaper", qos: .userInitiated)
    private var requestKey: String?
    private var generation = 0

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        fallback.material = .underWindowBackground
        fallback.blendingMode = .behindWindow
        fallback.state = .active
        addSubview(fallback)
        wallpaper.contentsGravity = .resizeAspectFill
        wallpaper.masksToBounds = true
        layer?.addSublayer(wallpaper)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is unsupported") }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        fallback.frame = bounds
        CATransaction.begin(); CATransaction.setDisableActions(true)
        wallpaper.frame = bounds
        CATransaction.commit()
    }

    func configure(blurAmount: Double) {
        guard bounds.width > 0, bounds.height > 0 else { return }
        let screen = window?.screen ?? NSScreen.main
        let url = screen.flatMap { NSWorkspace.shared.desktopImageURL(for: $0) }
        let radius = min(1, max(0, blurAmount)) * 100
        let nativeBlurAllowed = radius > 0 && !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        let displaySize = bounds.size
        let modified = url.flatMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }
        let key = "\(url?.path ?? "native")|\(modified?.timeIntervalSince1970 ?? 0)|\(radius)|\(displaySize.width)x\(displaySize.height)|\(nativeBlurAllowed)"
        guard requestKey != key else { return }
        requestKey = key; generation += 1
        let token = generation
        // Keep the live desktop visible when the configured original is unavailable.
        // Reduce Transparency can make native materials opaque; use dimming only then.
        fallback.isHidden = !nativeBlurAllowed
        wallpaper.contents = nil
        queue.async { [weak self] in
            let result = autoreleasepool { Self.render(url: url, radius: radius, displaySize: displaySize) }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.generation == token else { return }
                CATransaction.begin(); CATransaction.setDisableActions(true)
                self.wallpaper.contents = result
                CATransaction.commit()
                self.fallback.isHidden = result != nil || !nativeBlurAllowed
            }
        }
    }

    static func render(url: URL?, radius: Double, displaySize: CGSize) -> CGImage? {
        guard displaySize.width.isFinite, displaySize.height.isFinite,
              displaySize.width > 0, displaySize.height > 0, radius.isFinite, radius >= 0,
              let url, url.isFileURL,
              let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 3072
              ] as CFDictionary) else { return nil }
        let input = CIImage(cgImage: image)
        let blurred = input.clampedToExtent().applyingFilter("CIGaussianBlur", parameters: [
            kCIInputRadiusKey: radius * min(Double(image.width) / max(1, Double(displaySize.width)),
                                         Double(image.height) / max(1, Double(displaySize.height)))
        ]).cropped(to: input.extent)
        return CIContext(options: [.cacheIntermediates: false]).createCGImage(blurred, from: input.extent)
    }

}
