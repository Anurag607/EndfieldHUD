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
        fallback.material = .hudWindow
        fallback.blendingMode = .behindWindow
        fallback.state = .active
        fallback.appearance = NSAppearance(named: .darkAqua)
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
        let displaySize = bounds.size
        let modified = url.flatMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }
        let key = "\(url?.path ?? "native")|\(modified?.timeIntervalSince1970 ?? 0)|\(radius)|\(displaySize.width)x\(displaySize.height)"
        guard requestKey != key else { return }
        requestKey = key; generation += 1
        let token = generation
        // Full native material while a local wallpaper is unavailable/loading.
        fallback.isHidden = radius == 0
        wallpaper.contents = nil
        queue.async { [weak self] in
            let result = autoreleasepool { Self.render(url: url, radius: radius, displaySize: displaySize) }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.generation == token else { return }
                CATransaction.begin(); CATransaction.setDisableActions(true)
                self.wallpaper.contents = result
                CATransaction.commit()
                self.fallback.isHidden = result != nil || radius == 0
            }
        }
    }

    static func render(url: URL?, radius: Double, displaySize: CGSize) -> CGImage? {
        let image: CGImage
        if let url, url.isFileURL,
           let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
           let decoded = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 3072
           ] as CFDictionary) {
            image = decoded
        } else if let pattern = geometricFallback(size: displaySize) {
            image = pattern
        } else { return nil }
        let input = CIImage(cgImage: image)
        let blurred = input.clampedToExtent().applyingFilter("CIGaussianBlur", parameters: [
            kCIInputRadiusKey: radius * min(Double(image.width) / max(1, Double(displaySize.width)),
                                         Double(image.height) / max(1, Double(displaySize.height)))
        ]).cropped(to: input.extent)
        return CIContext(options: [.cacheIntermediates: false]).createCGImage(blurred, from: input.extent)
    }

    private static func geometricFallback(size: CGSize) -> CGImage? {
        guard size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0 else { return nil }
        let density = min(2, 2048 / max(size.width, size.height))
        let width = max(1, Int(size.width * density)), height = max(1, Int(size.height * density))
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let bounds = CGRect(x: 0, y: 0, width: width, height: height)
        let colors = [CGColor(gray: 0.13, alpha: 1), CGColor(gray: 0.035, alpha: 1)] as CFArray
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) else { return nil }
        context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: width, y: height), options: [])
        context.setStrokeColor(CGColor(gray: 0.26, alpha: 0.7)); context.setLineWidth(2 * density)
        // Broad diagonal contour bands remain legible after the configured blur.
        for index in -3...8 {
            let x = CGFloat(index) * CGFloat(width) / 6
            context.move(to: CGPoint(x: x, y: 0))
            context.addCurve(to: CGPoint(x: x + CGFloat(width) * 0.6, y: CGFloat(height)),
                control1: CGPoint(x: x - CGFloat(width) * 0.2, y: CGFloat(height) * 0.35),
                control2: CGPoint(x: x + CGFloat(width) * 0.85, y: CGFloat(height) * 0.62))
            context.strokePath()
        }
        context.setFillColor(CGColor(srgbRed: 0.35, green: 0.29, blue: 0.06, alpha: 0.22))
        context.fill(CGRect(x: bounds.width * 0.80, y: 0, width: bounds.width * 0.12, height: bounds.height))
        return context.makeImage()
    }

}
