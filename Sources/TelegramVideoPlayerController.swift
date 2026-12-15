import UIKit
import Combine
import AVFoundation
@preconcurrency import AsyncDisplayKit
import Display

@MainActor
final class TelegramVideoPlayerNode: ASDisplayNode {
    private(set) lazy var model = VideoPlayerModel()
    var onClose: (() -> Void)?
    var onPresentShare: ((UIImage?) -> Void)?
    private var layoutSize = CGSize.zero
    private var safeInsets = UIEdgeInsets.zero
    private var errorOverlay: ASDisplayNode?
    private var errorPanel: ASDisplayNode?
    private var errorTitle: PlayerTextNode?
    private var errorMessage: PlayerTextNode?
    private var errorButton: GlassButtonNode?
    private lazy var surface = ASDisplayNode()
    private lazy var preview = ASImageNode()
    private let gradient: ASDisplayNode = ASDisplayNode(viewBlock: { PlayerGradientView() })
    private lazy var backgroundTap = DismissAreaNode()
    private lazy var header = ASDisplayNode()
    private lazy var bottom = ASDisplayNode()
    private lazy var center = ASDisplayNode()
    private let titleGlass: ASDisplayNode = ASDisplayNode(viewBlock: { makeGlassBackground() })
    private lazy var titleNode = makeTextNode("Telegram", size: 17, weight: .semibold)
    private lazy var dateNode = makeTextNode("11/30/26", size: 12, color: UIColor.white.withAlphaComponent(0.68))
    private lazy var timeNode = makeTextNode("0:00", size: 16, alignment: .left)
    private lazy var durationNode = makeTextNode("0:00", size: 16, alignment: .right)
    private let timelineGlass: ASDisplayNode = ASDisplayNode(viewBlock: { makeGlassBackground() })
    private let bottomGlass: ASDisplayNode = ASDisplayNode(viewBlock: { makeGlassBackground() })
    private let compactProgress = ASDisplayNode(viewBlock: { CompactPlaybackProgressView() })
    private var renderedControlsVisible = true
    private var back: GlassButtonNode!
    private var more: GlassButtonNode!
    private var play: GlassButtonNode!
    private var backward: GlassButtonNode!
    private var forward: GlassButtonNode!
    private var share: GlassButtonNode!
    private var pip: GlassButtonNode!
    private var speed: GlassButtonNode!
    private var timeline: TimelineNode!
    private var menu: ASDisplayNode?
    private var menuKind: MenuKind?
    private var menuRows: [ASDisplayNode] = []
    private var menuPanel: ASDisplayNode?
    private var menuSeparator: ASDisplayNode?
    private var toastNode: ASDisplayNode?
    private var toastID: UUID?
    private var subscriptions = Set<AnyCancellable>()
    private enum MenuKind { case more, share, speed }

    init(playerConfiguration: Void) {
        super.init()
        backgroundColor = .black
        gradient.isUserInteractionEnabled = false
        backgroundTap.onTap = { [weak self] in self?.model.toggleControls() }
        surface.setViewBlock { [weak model] in
            let view = PlayerSurfaceView()
            view.playerLayer.player = model?.player
            model?.surface = view
            return view
        }
        if let url = Bundle.main.url(forResource: "DemoPreview", withExtension: "jpg") {
            preview.image = UIImage(contentsOfFile: url.path)
        }
        preview.contentMode = .scaleAspectFit
        preview.isUserInteractionEnabled = false
        back = makeGlassButton("chevron.left", label: "Back") { [weak self] in
            self?.model.pause()
            self?.onClose?()
        }
        more = makeGlassButton("ellipsis", label: "More") { [weak self] in self?.toggleMenu(.more) }
        backward = makeGlassButton("gobackward.15", label: "Back 15 seconds", size: 28, style: .clear, outlined: true) { [weak self] in
            self?.model.skip(seconds: -15)
        }
        forward = makeGlassButton("goforward.15", label: "Forward 15 seconds", size: 28, style: .clear, outlined: true) { [weak self] in
            self?.model.skip(seconds: 15)
        }
        play = makeGlassButton("play.fill", label: "Play", size: 40, style: .clear, outlined: true) { [weak self] in
            self?.model.togglePlayback()
        }
        share = makeGlassButton("arrowshape.turn.up.right", label: "Share") { [weak self] in self?.toggleMenu(.share) }
        pip = makeGlassButton("pip.enter", label: "Picture in Picture", plain: true) { [weak self] in self?.model.startPictureInPicture() }
        speed = makeGlassButton("gearshape", label: "Playback speed", plain: true) { [weak self] in self?.toggleMenu(.speed) }
        timeline = TimelineNode(timelineConfiguration: ())
        timeline.onBegin = { [weak model] in model?.setSeeking(true) }
        timeline.onChange = { [weak model] fraction in
            guard let model else { return }
            model.updateScrubValue(fraction * model.duration)
        }
        timeline.onEnd = { [weak model] in model?.setSeeking(false) }
        for node in [surface, preview, backgroundTap, gradient, header, center, bottom, compactProgress] { addSubnode(node) }
        compactProgress.isUserInteractionEnabled = false
        compactProgress.alpha = 0
        for node in [titleGlass, titleNode, dateNode, back!, more!] { header.addSubnode(node) }
        for node in [backward!, play!, forward!] { center.addSubnode(node) }
        for node in [timelineGlass, timeNode, durationNode, timeline!, share!, bottomGlass, pip!, speed!] { bottom.addSubnode(node) }
        accessibilityIdentifier = "videoPlayer"
        model.objectWillChange.sink { [weak self] _ in
            DispatchQueue.main.async { [weak self] in self?.refresh() }
        }.store(in: &subscriptions)
        NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)
            .sink { [weak self] _ in self?.model.setControlsHold(.inactive, active: true) }
            .store(in: &subscriptions)
        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in self?.model.setControlsHold(.inactive, active: false) }
            .store(in: &subscriptions)
        refresh()
    }

    override func didLoad() {
        super.didLoad()
        MainActor.assumeIsolated { refresh() }
    }

    func updateContainerLayout(size: CGSize, safeInsets: UIEdgeInsets) {
        layoutSize = size
        self.safeInsets = safeInsets
        layoutNodes()
    }

    private func layoutNodes() {
        let bounds = CGRect(origin: .zero, size: layoutSize)
        let w = layoutSize.width
        let h = layoutSize.height
        let safe = safeInsets
        for node in [surface, preview, backgroundTap, gradient] { node.frame = bounds }
        header.bounds = CGRect(x: 0, y: 0, width: w - 32, height: 44)
        header.position = CGPoint(x: w / 2, y: safe.top + 24)
        back.frame = CGRect(x: 0, y: 0, width: 44, height: 44)
        more.frame = CGRect(x: w - 32 - 44, y: 0, width: 44, height: 44)
        titleGlass.frame = CGRect(x: (w - 32 - 178) / 2, y: 0, width: 178, height: 44)
        titleNode.frame = CGRect(x: 70, y: 3, width: w - 32 - 140, height: 22)
        dateNode.frame = CGRect(x: 70, y: 24, width: w - 32 - 140, height: 16)
        center.frame = CGRect(x: (w - 280) / 2, y: (h - 92) / 2, width: 280, height: 92)
        backward.frame = CGRect(x: 0, y: 14, width: 64, height: 64)
        play.frame = CGRect(x: 94, y: 0, width: 92, height: 92)
        forward.frame = CGRect(x: 216, y: 14, width: 64, height: 64)
        let bottomY = h - safe.bottom - 93
        bottom.bounds = CGRect(x: 0, y: 0, width: w - 52, height: 99)
        bottom.position = CGPoint(x: w / 2, y: bottomY + 49.5)
        let bw = w - 52
        timelineGlass.frame = CGRect(x: 0, y: 0, width: bw, height: 44)
        timeNode.frame = CGRect(x: 16, y: 12, width: 42, height: 22)
        durationNode.frame = CGRect(x: bw - 58, y: 12, width: 42, height: 22)
        timeline.frame = CGRect(x: 68, y: 6, width: max(1, bw - 136), height: 32)
        share.frame = CGRect(x: 0, y: 55, width: 44, height: 44)
        bottomGlass.frame = CGRect(x: bw - 88, y: 55, width: 88, height: 44)
        pip.frame = CGRect(x: bw - 84, y: 57, width: 40, height: 40)
        speed.frame = CGRect(x: bw - 44, y: 57, width: 40, height: 40)
        compactProgress.frame = progressFrame(visible: renderedControlsVisible)
        if let menuPanel, let menuKind {
            let width = min(264, w - 32)
            let height = CGFloat(menuRows.count) * 46 + 12
            let x: CGFloat = menuKind == .share ? 26 : w - 16 - width
            let y: CGFloat = menuKind == .more ? safe.top + 50 : max(safe.top + 50, bottomY + 55 - height - 8)
            menu?.frame = bounds
            menuPanel.frame = CGRect(x: x, y: y, width: width, height: height)
            menuSeparator?.frame = CGRect(x: 16, y: 98, width: max(0, width - 32), height: 1 / UIScreen.main.scale)
            for (index, row) in menuRows.enumerated() {
                row.frame = CGRect(x: 8, y: 6 + CGFloat(index) * 46, width: width - 16, height: 46)
            }
        }
        if let errorOverlay, let errorPanel {
            errorOverlay.frame = bounds
            errorPanel.frame = CGRect(x: 24, y: (h - 180) / 2, width: w - 48, height: 180)
            errorTitle?.frame = CGRect(x: 12, y: 16, width: w - 72, height: 24)
            errorMessage?.frame = CGRect(x: 16, y: 44, width: w - 80, height: 76)
            errorButton?.frame = CGRect(x: (w - 96) / 2, y: 124, width: 48, height: 44)
        }
        if let toastNode {
            toastNode.frame = CGRect(x: 12, y: h - safe.bottom - 54, width: w - 24, height: 50)
        }
    }

    private func progressFrame(visible: Bool) -> CGRect {
        let w = layoutSize.width
        let h = layoutSize.height
        if visible {
            return CGRect(x: 26 + 68, y: h - safeInsets.bottom - 93 + 18,
                          width: max(1, w - 52 - 136), height: 8)
        }
        return CGRect(x: 26, y: h - safeInsets.bottom - 20,
                      width: max(1, w - 52), height: 6)
    }

    private func animateControls(visible: Bool) {
        guard renderedControlsVisible != visible else { return }
        renderedControlsVisible = visible
        let headerOffset = -(safeInsets.top + 54)
        let bottomOffset: CGFloat = 54
        for node in [header, center, bottom] {
            node.isUserInteractionEnabled = visible
            node.view.accessibilityElementsHidden = !visible
        }
        gradient.isUserInteractionEnabled = false
        let reducedMotion = UIAccessibility.isReduceMotionEnabled
        let changes = {
            self.header.view.transform = visible ? .identity : CGAffineTransform(translationX: 0, y: headerOffset)
            self.bottom.view.transform = visible ? .identity : CGAffineTransform(translationX: 0, y: bottomOffset)
            for node in [self.header, self.center, self.bottom, self.gradient] {
                node.view.alpha = visible ? 1 : 0
            }
            self.compactProgress.view.frame = self.progressFrame(visible: visible)
            self.compactProgress.view.alpha = visible ? 0 : 1
            self.compactProgress.view.layoutIfNeeded()
        }
        UIView.animate(withDuration: reducedMotion ? 0.12 : 0.30, delay: 0,
                       options: [.beginFromCurrentState, .allowUserInteraction, .curveEaseInOut],
                       animations: changes)
    }

    private func refresh() {
        guard isNodeLoaded else { return }
        preview.isHidden = model.hasStarted
        animateControls(visible: model.controlsVisible)
        if let progress = compactProgress.view as? CompactPlaybackProgressView {
            progress.fraction = model.duration > 0 ? min(1, max(0, model.currentTime / model.duration)) : 0
        }
        play.setSymbol(model.isPlaying ? "pause.fill" : "play.fill")
        play.accessibilityLabel = model.isPlaying ? "Pause" : "Play"
        let current = timeString(model.currentTime)
        let duration = timeString(model.duration)
        if timeNode.attributedText?.string != current {
            setNodeText(timeNode, current, size: 16, alignment: .left, monospaced: true)
        }
        if durationNode.attributedText?.string != duration {
            setNodeText(durationNode, duration, size: 16, alignment: .right, monospaced: true)
        }
        timeline.fraction = model.duration > 0 ? min(1, model.currentTime / model.duration) : 0
        timeline.bufferedFraction = model.duration > 0 ? min(1, model.bufferedTime / model.duration) : 0
        timeline.accessibilityValue = timeString(model.currentTime)
        if model.toast?.id != toastID {
            toastNode?.removeFromSupernode()
            toastNode = nil
            toastID = model.toast?.id
            if let toast = model.toast {
                let node = ASDisplayNode(viewBlock: { makeGlassBackground() })
                let icon = TelegramTgsNode(icon: toast.kind == .photo ? .saveMedia : .shareDone)
                icon.isUserInteractionEnabled = false
                let label = makeTextNode(toast.message, size: 14, alignment: .left)
                node.addSubnode(icon)
                node.addSubnode(label)
                node.isAccessibilityElement = true
                node.accessibilityLabel = toast.message
                node.accessibilityIdentifier = "saveConfirmation"
                node.accessibilityTraits = .staticText
                addSubnode(node)
                toastNode = node
                layoutNodes()
                icon.frame = CGRect(x: 12, y: 7, width: 36, height: 36)
                label.frame = CGRect(x: 56, y: 15, width: max(0, layoutSize.width - 80), height: 22)
                icon.play()
                node.view.alpha = 0
                UIView.animate(withDuration: 0.2) { node.view.alpha = 1 }
            }
        }
        if model.isShowingError && errorOverlay == nil {
            showError()
        } else if !model.isShowingError {
            errorOverlay?.removeFromSupernode()
            errorOverlay = nil
            errorPanel = nil
        }
    }

    private func showError() {
        let overlay = ASDisplayNode()
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        let panel = ASDisplayNode(viewBlock: { makeGlassBackground(capsule: false) })
        let title = makeTextNode("Couldn't complete action", size: 17, weight: .semibold)
        let message = makeTextNode(model.errorMessage, size: 14)
        message.maximumNumberOfLines = 0
        let button = GlassButtonNode(symbol: "checkmark", label: "OK", plain: true)
        button.onTap = { [weak self] in self?.model.isShowingError = false }
        for node in [title, message, button] { panel.addSubnode(node) }
        overlay.addSubnode(panel)
        addSubnode(overlay)
        errorOverlay = overlay
        errorPanel = panel
        errorTitle = title
        errorMessage = message
        errorButton = button
        layoutNodes()
    }

    private func timeString(_ value: Double) -> String {
        guard value.isFinite else { return "0:00" }
        let seconds = max(0, Int(value.rounded(.down)))
        return "\(seconds / 60):\(String(format: "%02d", seconds % 60))"
    }

    private func toggleMenu(_ kind: MenuKind) {
        if menuKind == kind { closeMenu(); return }
        closeMenu()
        model.setControlsHold(.menu, active: true)
        menuKind = kind
        let overlay = ASDisplayNode()
        let dismissArea = DismissAreaNode()
        dismissArea.isAccessibilityElement = false
        dismissArea.onTap = { [weak self] in self?.closeMenu() }
        overlay.addSubnode(dismissArea)
        dismissArea.frame = CGRect(origin: .zero, size: layoutSize)
        let panel = ASDisplayNode(viewBlock: { makeGlassBackground(capsule: false) })
        let options: [(String, String, @MainActor () -> Void)]
        switch kind {
        case .more:
            options = [
                ("Save to Photos", "square.and.arrow.down", { [weak self] in self?.model.saveVideoToPhotos() }),
                ("Save Frame to Photos", "photo.badge.plus", { [weak self] in self?.model.saveCurrentFrame() }),
                ("Show in Chat", "bubble.left", { [weak self] in
                    self?.model.pause()
                    self?.onClose?()
                })
            ]
        case .share:
            options = [
                ("This Frame", "arrowshape.turn.up.right", { [weak self] in self?.prepareFrameShare() }),
                ("This Video", "arrowshape.turn.up.right", { [weak self] in
                    self?.model.pause()
                    self?.presentShare(frame: nil)
                })
            ]
        case .speed:
            options = [Float(0.5), 1, 1.25, 1.5, 2].map { rate in
                ("\(rate.formatted())×", model.playbackRate == rate ? "checkmark" : "speedometer", { [weak self] in self?.model.setPlaybackRate(rate) })
            }
        }
        menuRows = options.map { title, symbol, action in
            let row = PlayerActionNode(title: title, symbol: symbol) { [weak self] in
                self?.closeMenu()
                action()
            }
            panel.addSubnode(row)
            return row
        }
        if kind == .more {
            let separator = ASDisplayNode()
            separator.backgroundColor = UIColor.white.withAlphaComponent(0.14)
            separator.isUserInteractionEnabled = false
            panel.addSubnode(separator)
            menuSeparator = separator
        }
        overlay.addSubnode(panel)
        addSubnode(overlay)
        menu = overlay
        menuPanel = panel
        layoutNodes()
        panel.view.alpha = 0
        UIView.animate(withDuration: 0.18) { panel.view.alpha = 1 }
    }

    private func closeMenu() {
        menu?.removeFromSupernode()
        menu = nil
        menuPanel = nil
        menuSeparator = nil
        menuRows = []
        menuKind = nil
        model.setControlsHold(.menu, active: false)
    }


    private func prepareFrameShare() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            if let frame = await model.frameForSharing() { onPresentShare?(frame) }
        }
    }

    private func presentShare(frame: UIImage?) { onPresentShare?(frame) }
}

@MainActor
final class TelegramVideoPlayerController: UIViewController {
    private let playerNode = TelegramVideoPlayerNode(playerConfiguration: ())

    override func loadView() {
        view = playerNode.view
        playerNode.onClose = { [weak self] in self?.navigationController?.popViewController(animated: true) }
        playerNode.onPresentShare = { [weak self] frame in self?.presentShare(frame: frame) }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        playerNode.updateContainerLayout(size: view.bounds.size, safeInsets: view.safeAreaInsets)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if isMovingFromParent || isBeingDismissed { playerNode.model.pause() }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        playerNode.model.setControlsHold(.inactive, active: false)
    }

    private var model: VideoPlayerModel { playerNode.model }
    private var pendingFrame: UIImage?

    private func presentShare(frame: UIImage?) {
        pendingFrame = frame
        model.setControlsHold(.sharing, active: true)
        let panel = VideoShareController(isFrame: frame != nil) { [weak self] action in
            self?.finishShare(action)
        }
        panel.modalPresentationStyle = .pageSheet
        if let sheet = panel.sheetPresentationController {
            sheet.detents = [.custom(identifier: .init("share")) { context in context.maximumDetentValue * 0.6 }, .large()]
            sheet.prefersGrabberVisible = false
            sheet.preferredCornerRadius = 40
        }
        panel.onDismiss = { [weak self] in
            self?.pendingFrame = nil
            self?.model.setControlsHold(.sharing, active: false)
        }
        present(panel, animated: true)
    }

    private func finishShare(_ action: VideoShareAction?) {
        let frame = pendingFrame
        dismiss(animated: true) { [weak self] in
            guard let self else { return }
            self.pendingFrame = nil
            self.model.setControlsHold(.sharing, active: false)
            switch action {
            case .system:
                let items: [Any] = frame.map { [$0] } ?? [self.model.videoURL]
                let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
                sheet.completionWithItemsHandler = { [weak self] activity, completed, _, _ in
                    Task { @MainActor [weak self] in
                        self?.model.setControlsHold(.sharing, active: false)
                        if completed {
                            if frame != nil {
                                self?.model.confirmSharedFrame(savedToPhotos: activity == .saveToCameraRoll)
                            } else {
                                self?.model.confirmSharedVideo(savedToPhotos: activity == .saveToCameraRoll)
                            }
                        }
                    }
                }
                self.model.setControlsHold(.sharing, active: true)
                sheet.presentationController?.delegate = self
                sheet.popoverPresentationController?.sourceView = self.view
                sheet.popoverPresentationController?.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 1, height: 1)
                self.present(sheet, animated: true)
            case .save:
                if let frame { self.model.saveSharedFrameToPhotos(frame) } else { self.model.saveVideoToPhotos() }
            case .chats(let chats):
                if let frame { self.model.shareFrameToDemoChats(frame, chats: chats) } else { self.model.shareVideoToDemoChats(chats) }
            case nil: break
            }
        }
    }
}

extension TelegramVideoPlayerController: UIAdaptivePresentationControllerDelegate {
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        model.setControlsHold(.sharing, active: false)
    }
}

@MainActor
func makeGlassBackground(capsule: Bool = true) -> UIView {
    let effect = UIGlassEffect(style: .regular)
    effect.tintColor = UIColor.black.withAlphaComponent(0.42)
    let wrapper = GlassBackgroundView(effect: effect, capsule: capsule)
    return wrapper
}

@MainActor
private final class GlassBackgroundView: UIView {
    private let effectView: UIVisualEffectView

    init(effect: UIGlassEffect, capsule: Bool) {
        effectView = UIVisualEffectView(effect: effect)
        super.init(frame: .zero)
        effectView.cornerConfiguration = capsule ? .capsule() : .uniformCorners(radius: .fixed(32))
        effectView.isUserInteractionEnabled = false
        addSubview(effectView)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func layoutSubviews() {
        super.layoutSubviews()
        effectView.frame = bounds
    }
}
