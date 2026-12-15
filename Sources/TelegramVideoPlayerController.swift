import UIKit
import Combine
import AVFoundation
@preconcurrency import AsyncDisplayKit
import Display

@MainActor
final class TelegramVideoPlayerController: UIViewController {
    private let model = VideoPlayerModel()
    private let root = ASDisplayNode()
    private let surface = ASDisplayNode()
    private let preview = ASImageNode()
    private let gradient = ASDisplayNode(viewBlock: { PlayerGradientView() })
    private let backgroundTap = ASDisplayNode()
    private let controls = ASDisplayNode(viewBlock: { PassthroughControlsView() })
    private let header = ASDisplayNode()
    private let bottom = ASDisplayNode()
    private let center = ASDisplayNode()
    private let titleGlass = ASDisplayNode(viewBlock: { makeGlassBackground() })
    private let titleNode = makeTextNode("Дудь", size: 17, weight: .semibold)
    private let dateNode = makeTextNode("11/30/26", size: 12, color: UIColor.white.withAlphaComponent(0.68))
    private let timeNode = makeTextNode("0:00", size: 16, alignment: .left)
    private let durationNode = makeTextNode("0:00", size: 16, alignment: .right)
    private let timelineGlass = ASDisplayNode(viewBlock: { makeGlassBackground() })
    private let bottomGlass = ASDisplayNode(viewBlock: { makeGlassBackground() })
    private var back: ASDisplayNode!
    private var more: ASDisplayNode!
    private var play: ASDisplayNode!
    private var backward: ASDisplayNode!
    private var forward: ASDisplayNode!
    private var share: ASDisplayNode!
    private var pip: ASDisplayNode!
    private var speed: ASDisplayNode!
    private var timeline: ASDisplayNode!
    private var menu: ASDisplayNode?
    private var menuKind: MenuKind?
    private var menuRows: [ASDisplayNode] = []
    private var menuPanel: ASDisplayNode?
    private var toastNode: ASDisplayNode?
    private var toastID: UUID?
    private var subscriptions = Set<AnyCancellable>()
    private var pendingFrame: UIImage?
    private enum MenuKind { case more, share, speed }

    override func loadView() {
        root.backgroundColor = .black
        view = root.view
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
        backgroundTap.setViewBlock { [weak self] in
            let tap = UIView()
            tap.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(self?.toggleControls)))
            return tap
        }
        back = makeGlassButton("chevron.left", label: "Back") { [weak self] in
            self?.model.pause()
            self?.navigationController?.popViewController(animated: true)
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
        timeline = ASDisplayNode(viewBlock: { [weak model] in
            let slider = TimelineControl()
            slider.onBegin = { model?.setSeeking(true) }
            slider.onChange = { [weak model] fraction in
                guard let model else { return }
                model.updateScrubValue(fraction * model.duration)
            }
            slider.onEnd = { model?.setSeeking(false) }
            return slider
        })
        for node in [surface, preview, backgroundTap, gradient, controls] { root.addSubnode(node) }
        for node in [header, center, bottom] { controls.addSubnode(node) }
        for node in [titleGlass, titleNode, dateNode, back!, more!] { header.addSubnode(node) }
        for node in [backward!, play!, forward!] { center.addSubnode(node) }
        for node in [timelineGlass, timeNode, durationNode, timeline!, share!, bottomGlass, pip!, speed!] { bottom.addSubnode(node) }
        view.accessibilityIdentifier = "videoPlayer"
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

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutNodes()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if isMovingFromParent || isBeingDismissed { model.pause() }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        model.setControlsHold(.inactive, active: false)
    }

    private func layoutNodes() {
        let bounds = view.bounds
        let w = bounds.width
        let h = bounds.height
        let safe = view.safeAreaInsets
        for node in [surface, preview, backgroundTap, gradient, controls] { node.frame = bounds }
        header.frame = CGRect(x: 16, y: safe.top + 2, width: w - 32, height: 44)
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
        bottom.frame = CGRect(x: 26, y: bottomY, width: w - 52, height: 99)
        let bw = w - 52
        timelineGlass.frame = CGRect(x: 0, y: 0, width: bw, height: 44)
        timeNode.frame = CGRect(x: 16, y: 12, width: 42, height: 22)
        durationNode.frame = CGRect(x: bw - 58, y: 12, width: 42, height: 22)
        timeline.frame = CGRect(x: 68, y: 6, width: max(1, bw - 136), height: 32)
        share.frame = CGRect(x: 0, y: 55, width: 44, height: 44)
        bottomGlass.frame = CGRect(x: bw - 88, y: 55, width: 88, height: 44)
        pip.frame = CGRect(x: bw - 84, y: 57, width: 40, height: 40)
        speed.frame = CGRect(x: bw - 44, y: 57, width: 40, height: 40)
        if let menuPanel, let menuKind {
            let width = min(264, w - 32)
            let height = CGFloat(menuRows.count) * 46 + 12
            let x: CGFloat = menuKind == .share ? 26 : w - 16 - width
            let y: CGFloat = menuKind == .more ? safe.top + 50 : max(safe.top + 50, bottomY + 55 - height - 8)
            menu?.frame = bounds
            menuPanel.frame = CGRect(x: x, y: y, width: width, height: height)
            for (index, row) in menuRows.enumerated() {
                row.frame = CGRect(x: 8, y: 6 + CGFloat(index) * 46, width: width - 16, height: 46)
            }
        }
        if let toastNode {
            toastNode.frame = CGRect(x: 12, y: h - safe.bottom - 54, width: w - 24, height: 50)
        }
    }

    @objc private func toggleControls() { model.toggleControls() }

    private func refresh() {
        guard isViewLoaded else { return }
        preview.isHidden = model.hasStarted
        let visible = model.controlsVisible
        if controls.alpha != (visible ? 1 : 0) {
            controls.isUserInteractionEnabled = visible
            UIView.animate(withDuration: 0.22) {
                self.controls.view.alpha = visible ? 1 : 0
                self.gradient.view.alpha = visible ? 1 : 0
            }
        }
        if let button = play.view as? GlassControl {
            button.setSymbol(model.isPlaying ? "pause.fill" : "play.fill")
            button.accessibilityLabel = model.isPlaying ? "Pause" : "Play"
        }
        let current = timeString(model.currentTime)
        let duration = timeString(model.duration)
        if timeNode.attributedText?.string != current {
            setNodeText(timeNode, current, size: 16, alignment: .left, monospaced: true)
        }
        if durationNode.attributedText?.string != duration {
            setNodeText(durationNode, duration, size: 16, alignment: .right, monospaced: true)
        }
        if let slider = timeline.view as? TimelineControl {
            slider.fraction = model.duration > 0 ? min(1, model.currentTime / model.duration) : 0
            slider.bufferedFraction = model.duration > 0 ? min(1, model.bufferedTime / model.duration) : 0
            slider.accessibilityValue = timeString(model.currentTime)
        }
        if model.toast?.id != toastID {
            toastNode?.removeFromSupernode()
            toastNode = nil
            toastID = model.toast?.id
            if let toast = model.toast {
                let node = ASDisplayNode(viewBlock: { makeGlassBackground() })
                let label = makeTextNode("✓   " + toast.message, size: 14, alignment: .left)
                node.addSubnode(label)
                node.isAccessibilityElement = true
                node.accessibilityLabel = toast.message
                node.accessibilityIdentifier = "saveConfirmation"
                node.accessibilityTraits = .staticText
                root.addSubnode(node)
                toastNode = node
                layoutNodes()
                label.frame = CGRect(x: 16, y: 15, width: view.bounds.width - 56, height: 22)
                node.view.alpha = 0
                UIView.animate(withDuration: 0.2) { node.view.alpha = 1 }
            }
        }
        if model.isShowingError, presentedViewController == nil {
            let alert = UIAlertController(title: "Couldn't complete action", message: model.errorMessage, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .cancel) { [weak model] _ in model?.isShowingError = false })
            present(alert, animated: true)
        }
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
        let overlay = ASDisplayNode(viewBlock: { [weak self] in
            let view = UIControl()
            view.addAction(UIAction { [weak self] _ in self?.closeMenu() }, for: .touchUpInside)
            return view
        })
        let panel = ASDisplayNode(viewBlock: { makeGlassBackground(capsule: false) })
        let options: [(String, String, @MainActor () -> Void)]
        switch kind {
        case .more:
            options = [
                ("Save to Photos", "square.and.arrow.down", { [weak self] in self?.model.saveVideoToPhotos() }),
                ("Save Frame to Photos", "photo.badge.plus", { [weak self] in self?.model.saveCurrentFrame() }),
                ("Show in Chat", "bubble.left", { [weak self] in
                    self?.model.pause()
                    self?.navigationController?.popViewController(animated: true)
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
            let row = ASDisplayNode(viewBlock: { [weak self] in
                let button = UIButton(type: .system)
                var configuration = UIButton.Configuration.plain()
                configuration.title = title
                configuration.image = UIImage(systemName: symbol)
                configuration.imagePadding = 12
                configuration.baseForegroundColor = .white
                configuration.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 0)
                button.configuration = configuration
                button.contentHorizontalAlignment = .leading
                button.addAction(UIAction { [weak self] _ in self?.closeMenu(); action() }, for: .touchUpInside)
                return button
            })
            panel.addSubnode(row)
            return row
        }
        overlay.addSubnode(panel)
        root.addSubnode(overlay)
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
        menuRows = []
        menuKind = nil
        model.setControlsHold(.menu, active: false)
    }

    private func prepareFrameShare() {
        Task { @MainActor in
            if let frame = await model.frameForSharing() { presentShare(frame: frame) }
        }
    }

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
                        if completed, frame != nil {
                            self?.model.confirmSharedFrame(savedToPhotos: activity == .saveToCameraRoll)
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
