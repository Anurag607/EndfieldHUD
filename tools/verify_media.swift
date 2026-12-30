import AVFoundation
import Foundation

// Compile this harness with MediaAssetAccess, not the full Notes feature.
enum NotesMediaError: Error { case unsupportedFormat, decodingFailed }

@main
struct MediaVerification {
    static func main() throws {
        LocalOnlyPolicy.enforce()
        guard CommandLine.arguments.count == 2 else { fatalError("Supply a local video fixture") }
        let url = URL(fileURLWithPath: CommandLine.arguments[1])
        let asset = AVURLAsset(url: url)
        let metadata = try MediaAssetAccess.metadata(asset)
        precondition(metadata.playable && metadata.size.width > 0 && metadata.size.height > 0)
        precondition(CMTimeGetSeconds(metadata.duration) > 0)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.maximumSize = CGSize(width: 64, height: 64)
        let image = try MediaAssetAccess.image(generator, at: .zero)
        precondition(image.width > 0 && image.height > 0 && image.width <= 64 && image.height <= 64)
        print("Local video metadata and bounded frame decoding passed under the network-deny policy.")
    }
}
