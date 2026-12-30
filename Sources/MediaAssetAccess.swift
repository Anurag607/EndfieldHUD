import AVFoundation
import CoreGraphics
import Foundation

/// AVFoundation's asynchronous metadata APIs, adapted for the existing serial
/// import/preview queues. Never call these blocking adapters from a Swift task.
enum MediaAssetAccess {
    struct VideoMetadata {
        let playable: Bool
        let trackID: CMPersistentTrackID
        let size: CGSize
        let transform: CGAffineTransform
        let duration: CMTime
        let frameRate: Float
    }

    static func metadata(_ asset: AVAsset) throws -> VideoMetadata {
        if #available(macOS 12.0, *) {
            return try wait {
                guard let track = try await asset.loadTracks(withMediaType: .video).first else {
                    throw NotesMediaError.unsupportedFormat
                }
                return VideoMetadata(playable: try await asset.load(.isPlayable),
                    trackID: track.trackID, size: try await track.load(.naturalSize),
                    transform: try await track.load(.preferredTransform),
                    duration: try await asset.load(.duration),
                    frameRate: try await track.load(.nominalFrameRate))
            }
        }
        return try legacyMetadata(asset)
    }

    static func image(_ generator: AVAssetImageGenerator, at time: CMTime) throws -> CGImage {
        if #available(macOS 13.0, *) {
            return try wait { try await generator.image(at: time).image }
        }
        return try legacyImage(generator, at: time)
    }

    // The detached task cannot inherit the caller's queue/actor. The lock and
    // semaphore publish one result; the generic value never escapes unsynchronized.
    private final class ResultBox<Value>: @unchecked Sendable {
        private let lock = NSLock()
        private var result: Result<Value, Error>?
        func set(_ value: Result<Value, Error>) { lock.lock(); result = value; lock.unlock() }
        func get() throws -> Value {
            lock.lock(); defer { lock.unlock() }
            guard let result else { throw NotesMediaError.decodingFailed }
            return try result.get()
        }
    }

    private static func wait<Value>(_ operation: @escaping @Sendable () async throws -> Value) throws -> Value {
        let result = ResultBox<Value>()
        let ready = DispatchSemaphore(value: 0)
        Task.detached(priority: .userInitiated) {
            do { result.set(.success(try await operation())) }
            catch { result.set(.failure(error)) }
            ready.signal()
        }
        ready.wait()
        return try result.get()
    }

    @available(macOS, introduced: 10.15, deprecated: 12.0)
    private static func legacyMetadata(_ asset: AVAsset) throws -> VideoMetadata {
        guard let track = asset.tracks(withMediaType: .video).first else {
            throw NotesMediaError.unsupportedFormat
        }
        return VideoMetadata(playable: asset.isPlayable, trackID: track.trackID,
            size: track.naturalSize, transform: track.preferredTransform,
            duration: asset.duration, frameRate: track.nominalFrameRate)
    }

    @available(macOS, introduced: 10.15, deprecated: 13.0)
    private static func legacyImage(_ generator: AVAssetImageGenerator, at time: CMTime) throws -> CGImage {
        try generator.copyCGImage(at: time, actualTime: nil)
    }
}
