import UIKit
@preconcurrency import AsyncDisplayKit
import Display
import RLottieKit

enum TelegramTgs: String {
    case photos = "Photos"
    case shareProgress = "ShareProgress"
    case shareDone = "ShareDone"
    case saveMedia = "anim_savemedia"
}

/// A display node that renders bundled Telegram TGS animations with rlottie.
@MainActor
final class TelegramTgsNode: ASDisplayNode {
    private let imageNode = ASImageNode()
    private var animation: LottieAnimation?
    private var displayLink: CADisplayLink?
    private var startTime: CFTimeInterval = 0
    private var playbackDuration: TimeInterval = 1
    private var lastFrame = -1
    private var completion: (() -> Void)?

    init(icon: TelegramTgs) {
        super.init()
        isUserInteractionEnabled = false
        imageNode.contentMode = .scaleAspectFit
        imageNode.isUserInteractionEnabled = false
        addSubnode(imageNode)
        if let url = Bundle.main.url(forResource: icon.rawValue, withExtension: "tgs", subdirectory: "Animations") {
            animation = LottieAnimation(tgsFileURL: url)
        }
    }

    override func layout() {
        super.layout()
        MainActor.assumeIsolated {
            imageNode.frame = bounds
        }
    }

    func showFrame(fraction: Double) {
        guard let animation, animation.frameCount > 0, bounds.width > 0, bounds.height > 0 else { return }
        let frame = min(animation.frameCount - 1, max(0, Int(Double(animation.frameCount - 1) * fraction)))
        guard frame != lastFrame else { return }
        let scale = max(1, view.traitCollection.displayScale)
        if let image = animation.renderFrame(index: frame, size: bounds.size, scale: scale) {
            imageNode.image = UIImage(cgImage: image, scale: scale, orientation: .up)
                .withRenderingMode(.alwaysOriginal)
            lastFrame = frame
        }
    }

    func play(duration: TimeInterval = 1.2, completion: (() -> Void)? = nil) {
        stop()
        guard animation != nil, !UIAccessibility.isReduceMotionEnabled else {
            showFrame(fraction: 0.5)
            completion?()
            return
        }
        self.completion = completion
        playbackDuration = max(0.1, duration)
        startTime = 0
        lastFrame = -1
        let target = TelegramTgsDisplayLinkTarget(node: self)
        let link = CADisplayLink(target: target, selector: #selector(TelegramTgsDisplayLinkTarget.tick(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        displayLink = link
        link.add(to: .main, forMode: .common)
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        completion = nil
    }

    fileprivate func tick(_ link: CADisplayLink) {
        if startTime == 0 { startTime = link.timestamp }
        let progress = min(1, (link.timestamp - startTime) / playbackDuration)
        showFrame(fraction: progress)
        if progress >= 1 {
            let finished = completion
            stop()
            finished?()
        }
    }

}

@MainActor
private final class TelegramTgsDisplayLinkTarget: NSObject {
    weak var node: TelegramTgsNode?
    init(node: TelegramTgsNode) { self.node = node }
    @objc func tick(_ link: CADisplayLink) {
        guard let node else { link.invalidate(); return }
        node.tick(link)
    }
}
