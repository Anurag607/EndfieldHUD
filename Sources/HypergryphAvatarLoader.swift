import Foundation
import ImageIO

enum HypergryphAvatarError: Error, Equatable {
    case invalidURL, transport, responseTooLarge, invalidImage, redirect
    case http(Int)
}

/// Public avatar images only; credentials, cookies and authorization headers are
/// never sent to image hosts. One transient request, no cache or background poll.
final class HypergryphAvatarLoader {
    static let maximumBytes = 4 * 1_024 * 1_024
    static let maximumPixels = 16_000_000
    static let thumbnailSize = 512
    private var job: HypergryphAccountRequest?
    private var generation = 0
    private let configuration: () -> URLSessionConfiguration

    init(configuration: @escaping () -> URLSessionConfiguration = { .ephemeral }) {
        self.configuration = configuration
    }

    func load(url: URL, completion: @escaping (Result<Data, Error>) -> Void) {
        cancel()
        completion(.failure(HypergryphAvatarError.transport))
    }

    func cancel() {
        precondition(Thread.isMainThread)
        generation &+= 1; job?.cancel(); job = nil
    }
    deinit { job?.cancel() }

    static func isAllowedURL(_ url: URL) -> Bool {
        // Hosts referenced by current official CN/global game-tools frontend;
        // unknown future avatar hosts deliberately remain unavailable.
        let hosts: Set<String> = ["bbs.hycdn.cn", "assets.skland.com", "assets.skport.com", "static.skport.com", "web-static.hg-cdn.com"]
        return url.scheme?.lowercased() == "https" && url.user == nil && url.password == nil &&
            (url.port == nil || url.port == 443) && hosts.contains(url.host?.lowercased() ?? "")
    }

    static func downsample(_ data: Data) throws -> Data {
        guard !data.isEmpty, data.count <= maximumBytes,
              let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue,
              let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue,
              width > 0, height > 0, width <= 8_192, height <= 8_192,
              width <= maximumPixels / height,
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: thumbnailSize,
                kCGImageSourceShouldCacheImmediately: true
              ] as CFDictionary) else { throw HypergryphAvatarError.invalidImage }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil) else {
            throw HypergryphAvatarError.invalidImage
        }
        // No source metadata or additional animation frames enter the profile.
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination), output.length <= maximumBytes else {
            throw HypergryphAvatarError.invalidImage
        }
        return output as Data
    }
}
