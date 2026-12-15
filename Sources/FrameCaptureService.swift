import AVFoundation
import UIKit

enum FrameCaptureService {
    /// Decode the source frame at the paused media time, with the track's display transform.
    static func capture(url: URL, at time: CMTime) async throws -> UIImage {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let (image, _) = try await generator.image(at: time)
        return UIImage(cgImage: image)
    }
}
