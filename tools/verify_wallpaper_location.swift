import AppKit
import ImageIO

@main
struct WallpaperLocationVerification {
    static func main() throws {
        LocalOnlyPolicy.enforce()
        let table = "# fixture\nIN\t+2232+08822\tAsia/Kolkata\nUS\t+340308-1181434\tAmerica/Los_Angeles\n"
        let india = OfflineMapLocation.resolve(timeZone: "Asia/Kolkata", region: "US", table: table)
        precondition(india?.countryCode == "IN", "Time zone takes priority over formatting region")
        precondition(abs((india?.latitude ?? 0) - (22 + 32.0 / 60)) < 0.00001)
        precondition(OfflineMapLocation.resolve(timeZone: "Asia/Calcutta", region: "US", table: table)?.countryCode == "IN",
            "An older time-zone alias must beat an unrelated formatting region")
        precondition(OfflineMapLocation.resolve(timeZone: "Local/Alias", region: "US", table: table,
            canonicalTimeZone: "Asia/Kolkata")?.countryCode == "IN")
        precondition(OfflineMapLocation.resolve(timeZone: "Asia/Kolkata", region: "US",
            table: table.replacingOccurrences(of: "Asia/Kolkata", with: "Asia/Calcutta"))?.countryCode == "IN",
            "Older OS tables and current zone identifiers must resolve in both directions")
        let us = OfflineMapLocation.resolve(timeZone: "Unknown", region: "US", table: table)
        precondition(us?.longitude ?? 0 < -118, "Seconds and negative coordinates survive region fallback")
        precondition(OfflineMapLocation.resolve(timeZone: "Unknown", region: nil, table: table) == nil)
        precondition(OfflineMapLocation.resolve(timeZone: "Bad", region: nil, table: "XX\t+9999+99999\tBad") == nil)

        try verifyMapPersistence()

        let context = CGContext(data: nil, width: 256, height: 128, bitsPerComponent: 8,
            bytesPerRow: 256 * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        for x in 0..<256 {
            context.setFillColor(NSColor(white: x % 8 < 4 ? 1 : 0, alpha: 1).cgColor)
            context.fill(CGRect(x: x, y: 0, width: 1, height: 128))
        }
        let image = context.makeImage()!
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Aster-wallpaper-test-\(UUID()).png")
        defer { try? FileManager.default.removeItem(at: url) }
        let output = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(output, image, nil)
        precondition(CGImageDestinationFinalize(output))
        let sharp = HUDWallpaperBackdrop.render(url: url, radius: 0, displaySize: CGSize(width: 256, height: 128))!
        let blurred = HUDWallpaperBackdrop.render(url: url, radius: 20, displaySize: CGSize(width: 256, height: 128))!
        precondition(blurred.width <= 3072 && blurred.height <= 3072)
        precondition(contrast(blurred) < contrast(sharp) * 0.1,
            "20-point Gaussian blur must suppress sharp detail, not blend in an unblurred background")
        let fallback = HUDWallpaperBackdrop.render(url: URL(fileURLWithPath: "/nonexistent/aster.png"), radius: 20, displaySize: CGSize(width: 256, height: 128))
        precondition(fallback == nil, "An unavailable original must never be replaced by an opaque generated image")
        precondition(HUDWallpaperBackdrop.render(url: nil, radius: 20, displaySize: CGSize(width: 7680, height: 2160)) == nil)
        precondition(HUDWallpaperBackdrop.render(url: url, radius: 20, displaySize: .zero) == nil)
        precondition(HUDWallpaperBackdrop.render(url: URL(string: "https://example.invalid/wallpaper.png"), radius: 20, displaySize: CGSize(width: 256, height: 128)) == nil, "Wallpaper rendering must remain local-file-only")
        print("Wallpaper blur and offline region passed under network denial: radius, bounds, fallback, coordinate parsing.")
        print("Approximate local country: \(OfflineMapLocation.current?.countryCode ?? "unavailable")")
    }

    private static func verifyMapPersistence() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("Aster-map-test-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("map.json")
        let legacy = ["centerX": (114.0579 + 180) / 360, "centerY": (90 - 22.5431) / 180, "zoom": 3.0]
        for version in 2...4 {
            for zoom in [3.0, 24.0, 72.0] {
                var camera = legacy; camera["zoom"] = zoom
                let record: [String: Any] = ["version": version, "pins": [], "viewport": camera]
                try JSONSerialization.data(withJSONObject: record).write(to: file)
                let migrated = try WorldMapStore(directory: directory)
                precondition(migrated.viewport == WorldMapViewport(), "Every former starter zoom migrates")
            }
        }
        let migrated = try WorldMapStore(directory: directory)
        let pin = try migrated.addPin(x: 0.45, y: 0.30)
        let custom = WorldMapViewport(centerX: 0.65, centerY: 0.4, zoom: 7)
        try migrated.setViewport(custom)
        let reopened = try WorldMapStore(directory: directory)
        precondition(reopened.viewport == custom && reopened.pins == [pin], "Custom camera and pins survive reopen")
    }

    private static func contrast(_ image: CGImage) -> Double {
        let context = CGContext(data: nil, width: 256, height: 128, bitsPerComponent: 8,
            bytesPerRow: 256 * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: 256, height: 128))
        let pixels = context.data!.assumingMemoryBound(to: UInt8.self)
        let values = (32..<224).map { Double(pixels[64 * 1024 + $0 * 4]) }
        return (values.max() ?? 0) - (values.min() ?? 0)
    }
}
