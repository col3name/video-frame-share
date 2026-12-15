import AVFoundation
import AVKit
import UIKit

final class PlayerSurfaceView: UIView {
    let playerLayer = AVPlayerLayer()
    private var pictureInPicture: AVPictureInPictureController?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        playerLayer.videoGravity = .resizeAspect
        layer.addSublayer(playerLayer)
    }

    func startPictureInPicture() async -> Bool {
        guard AVPictureInPictureController.isPictureInPictureSupported() else { return false }
        if pictureInPicture == nil {
            pictureInPicture = AVPictureInPictureController(playerLayer: playerLayer)
        }
        guard let pictureInPicture else { return false }
        for _ in 0..<20 {
            if pictureInPicture.isPictureInPicturePossible {
                pictureInPicture.startPictureInPicture()
                return true
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        playerLayer.frame = bounds
        CATransaction.commit()
    }
}
