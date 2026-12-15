import UIKit
@preconcurrency import AsyncDisplayKit
import Display

@MainActor
func playerSymbolImage(_ symbol: String, size: CGFloat, weight: UIImage.SymbolWeight = .regular) -> UIImage? {
    guard let image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: weight)) else { return nil }
    let format = UIGraphicsImageRendererFormat()
    format.scale = max(1, UITraitCollection.current.displayScale)
    format.opaque = false
    return UIGraphicsImageRenderer(size: image.size, format: format).image { context in
        let rect = CGRect(origin: .zero, size: image.size)
        image.draw(in: rect)
        context.cgContext.setBlendMode(.sourceIn)
        UIColor.white.setFill()
        context.cgContext.fill(rect)
    }.withRenderingMode(.alwaysOriginal)
}

/// Telegram's context-menu artwork, rendered in the same white as the row title.
@MainActor
func playerMenuIcon(_ symbol: String) -> UIImage? {
    let names = [
        "square.and.arrow.down": "TGMenuDownload",
        "photo.badge.plus": "TGMenuImage",
        "bubble.left": "TGMenuGoToMessage",
        "arrowshape.turn.up.right": "TGMenuForward",
        "checkmark": "TGMenuCheck",
        "speedometer": "TGMenuSpeed"
    ]
    guard let name = names[symbol], let image = UIImage(named: name) else {
        return playerSymbolImage(symbol, size: 19)
    }
    let size = CGSize(width: 22, height: 22)
    let format = UIGraphicsImageRendererFormat()
    format.scale = max(1, UITraitCollection.current.displayScale)
    format.opaque = false
    return UIGraphicsImageRenderer(size: size, format: format).image { context in
        image.withTintColor(.white, renderingMode: .alwaysOriginal)
            .draw(in: CGRect(x: 1, y: 1, width: 20, height: 20))
        if symbol == "photo.badge.plus", let plus = UIImage(named: "TGMenuAddCircle") {
            let badge = CGRect(x: 13, y: 13, width: 9, height: 9)
            context.cgContext.setBlendMode(.clear)
            context.cgContext.fillEllipse(in: badge.insetBy(dx: -1, dy: -1))
            context.cgContext.setBlendMode(.normal)
            plus.withTintColor(.white, renderingMode: .alwaysOriginal).draw(in: badge)
        }
    }.withRenderingMode(.alwaysOriginal)
}

@MainActor
func makeTextNode(_ text: String, size: CGFloat, weight: UIFont.Weight = .regular, color: UIColor = .white, alignment: NSTextAlignment = .center) -> PlayerTextNode {
    let node = PlayerTextNode()
    setNodeText(node, text, size: size, weight: weight, color: color, alignment: alignment)
    return node
}

@MainActor
func setNodeText(_ node: PlayerTextNode, _ text: String, size: CGFloat, weight: UIFont.Weight = .regular, color: UIColor = .white, alignment: NSTextAlignment = .center, monospaced: Bool = false) {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = alignment
    let font = monospaced ? UIFont.monospacedDigitSystemFont(ofSize: size, weight: weight) : UIFont.systemFont(ofSize: size, weight: weight)
    node.attributedText = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: paragraph])
    node.textAlignment = alignment
    node.verticalAlignment = .middle
    node.updateTextLayout()
}

/// A control node with an optional native glass surface and a symbol node.
@MainActor
final class GlassButtonNode: ASControlNode {
    private let icon = ASImageNode()
    private let glass: ASDisplayNode?
    private let outline: ASDisplayNode?
    private let symbolSize: CGFloat
    var onTap: (() -> Void)?

    init(symbol: String, label: String, size: CGFloat = 21, style: UIGlassEffect.Style = .regular, outlined: Bool = false, plain: Bool = false) {
        self.symbolSize = size
        if plain {
            glass = nil
        } else {
            glass = ASDisplayNode(viewBlock: {
                let effect = UIGlassEffect(style: style)
                effect.tintColor = UIColor.black.withAlphaComponent(outlined ? 0.18 : 0.38)
                effect.isInteractive = true
                let view = UIVisualEffectView(effect: effect)
                view.cornerConfiguration = .capsule()
                view.isUserInteractionEnabled = false
                return view
            })
        }
        if outlined {
            let node = ASDisplayNode()
            node.isUserInteractionEnabled = false
            node.borderWidth = 1
            node.borderColor = UIColor.white.withAlphaComponent(0.8).cgColor
            outline = node
        } else {
            outline = nil
        }
        super.init()
        if let glass { addSubnode(glass) }
        if let outline { addSubnode(outline) }
        icon.contentMode = .center
        icon.isUserInteractionEnabled = false
        addSubnode(icon)
        setSymbol(symbol)
        isAccessibilityElement = true
        accessibilityLabel = label
        accessibilityTraits = .button
        addTarget(self, action: #selector(pressed), forControlEvents: .touchUpInside)
        addTarget(self, action: #selector(touchDown), forControlEvents: .touchDown)
        addTarget(self, action: #selector(touchReleased), forControlEvents: [.touchUpInside, .touchUpOutside, .touchCancel])
    }

    func setSymbol(_ symbol: String) {
        icon.image = playerSymbolImage(symbol, size: symbolSize, weight: .medium)
    }

    func setIcon(_ image: UIImage) {
        icon.image = image
    }

    override func layout() {
        super.layout()
        MainActor.assumeIsolated {
            glass?.frame = bounds
            outline?.frame = bounds
            outline?.cornerRadius = min(bounds.width, bounds.height) / 2
            icon.frame = bounds
        }
    }

    @objc private func pressed() { onTap?() }
    @objc private func touchDown() {
        icon.alpha = 0.65
    }
    @objc private func touchReleased() { icon.alpha = 1 }
}

@MainActor
func makeGlassButton(_ symbol: String, label: String, size: CGFloat = 21, style: UIGlassEffect.Style = .regular, outlined: Bool = false, plain: Bool = false, action: @escaping @MainActor () -> Void) -> GlassButtonNode {
    let node = GlassButtonNode(symbol: symbol, label: label, size: size, style: style, outlined: outlined, plain: plain)
    node.onTap = action
    return node
}

/// A menu row whose text, icon and touch handling are all display nodes.
@MainActor
final class PlayerActionNode: ASControlNode {
    private let icon = ASImageNode()
    private let title: PlayerTextNode
    var onTap: (() -> Void)?

    init(title: String, symbol: String, action: @escaping () -> Void) {
        self.title = makeTextNode(title, size: 17, alignment: .left)
        self.onTap = action
        super.init()
        icon.image = playerMenuIcon(symbol)
        icon.contentMode = .center
        icon.isUserInteractionEnabled = false
        self.title.isUserInteractionEnabled = false
        addSubnode(icon)
        addSubnode(self.title)
        isAccessibilityElement = true
        accessibilityLabel = title
        accessibilityTraits = .button
        addTarget(self, action: #selector(pressed), forControlEvents: .touchUpInside)
    }

    override func layout() {
        super.layout()
        MainActor.assumeIsolated {
            icon.frame = CGRect(x: 12, y: 0, width: 24, height: bounds.height)
            title.frame = CGRect(x: 48, y: 0, width: max(0, bounds.width - 52), height: bounds.height)
        }
    }

    @objc private func pressed() { onTap?() }
}

@MainActor
final class PlayerGradientView: UIView {
    private let gradient = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        gradient.colors = [UIColor.black.withAlphaComponent(0.38).cgColor, UIColor.clear.cgColor, UIColor.clear.cgColor, UIColor.black.withAlphaComponent(0.62).cgColor, UIColor.black.withAlphaComponent(0.68).cgColor]
        gradient.locations = [0, 0.23, 0.68, 0.755, 1]
        layer.addSublayer(gradient)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.frame = bounds
        CATransaction.commit()
    }
}

@MainActor
final class TimelineNode: ASControlNode {
    private let track = ASDisplayNode()
    private let buffer = ASDisplayNode()
    private let progress = ASDisplayNode()
    private let thumb = ASDisplayNode()
    private var isScrubbing = false
    var onBegin: (() -> Void)?
    var onChange: ((Double) -> Void)?
    var onEnd: (() -> Void)?
    var fraction: Double = 0 { didSet { if fraction != oldValue { setNeedsLayout() } } }
    var bufferedFraction: Double = 0 { didSet { if bufferedFraction != oldValue { setNeedsLayout() } } }

    init(timelineConfiguration: Void) {
        super.init()
        track.backgroundColor = UIColor(white: 0.52, alpha: 1)
        buffer.backgroundColor = UIColor(white: 0.76, alpha: 1)
        progress.backgroundColor = .white
        for node in [track, buffer, progress] {
            node.cornerRadius = 4
            node.isUserInteractionEnabled = false
            addSubnode(node)
        }
        thumb.backgroundColor = .white
        thumb.isUserInteractionEnabled = false
        addSubnode(thumb)
        isUserInteractionEnabled = true
        hitTestSlop = UIEdgeInsets(top: -6, left: -4, bottom: -6, right: -4)
        isAccessibilityElement = true
        accessibilityLabel = "Video position"
        accessibilityTraits = .adjustable
    }

    override func layout() {
        super.layout()
        MainActor.assumeIsolated {
            let y = (bounds.height - 8) / 2
            track.frame = CGRect(x: 0, y: y, width: bounds.width, height: 8)
            buffer.frame = CGRect(x: 0, y: y, width: bounds.width * max(fraction, bufferedFraction), height: 8)
            progress.frame = CGRect(x: 0, y: y, width: bounds.width * fraction, height: 8)
            let diameter: CGFloat = isScrubbing ? 18 : 12
            let centerX = min(max(diameter / 2, bounds.width * fraction), max(diameter / 2, bounds.width - diameter / 2))
            thumb.frame = CGRect(x: centerX - diameter / 2, y: (bounds.height - diameter) / 2, width: diameter, height: diameter)
            thumb.cornerRadius = diameter / 2
        }
    }

    override func didLoad() {
        super.didLoad()
        MainActor.assumeIsolated {
            let drag = UILongPressGestureRecognizer(target: self, action: #selector(handleDrag(_:)))
            drag.minimumPressDuration = 0
            drag.allowableMovement = .greatestFiniteMagnitude
            view.addGestureRecognizer(drag)
        }
    }

    private func update(at point: CGPoint) {
        let value = Double(min(1, max(0, point.x / max(1, bounds.width))))
        fraction = value
        onChange?(value)
    }

    @objc private func handleDrag(_ gesture: UILongPressGestureRecognizer) {
        let point = gesture.location(in: view)
        switch gesture.state {
        case .began:
            isScrubbing = true
            setNeedsLayout()
            onBegin?()
            update(at: point)
        case .changed:
            update(at: point)
        case .ended, .cancelled, .failed:
            guard isScrubbing else { return }
            if gesture.state == .ended { update(at: point) }
            isScrubbing = false
            setNeedsLayout()
            onEnd?()
        default:
            break
        }
    }
    override func accessibilityIncrement() { MainActor.assumeIsolated { onBegin?(); onChange?(min(1, fraction + 0.05)); onEnd?() } }
    override func accessibilityDecrement() { MainActor.assumeIsolated { onBegin?(); onChange?(max(0, fraction - 0.05)); onEnd?() } }
}

@MainActor
final class DismissAreaNode: ASControlNode {
    var onTap: (() -> Void)?
    override init() {
        super.init()
        isAccessibilityElement = false
        addTarget(self, action: #selector(pressed), forControlEvents: .touchUpInside)
    }
    @objc private func pressed() { onTap?() }
}

@MainActor
final class CompactPlaybackProgressView: UIView {
    private let fill = UIView()
    var fraction: Double = 0 {
        didSet {
            guard fraction != oldValue else { return }
            setNeedsLayout()
            layoutIfNeeded()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor.white.withAlphaComponent(0.10)
        fill.backgroundColor = UIColor.white.withAlphaComponent(0.32)
        isUserInteractionEnabled = false
        clipsToBounds = true
        addSubview(fill)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height / 2
        fill.layer.cornerRadius = bounds.height / 2
        fill.frame = CGRect(x: 0, y: 0, width: bounds.width * fraction, height: bounds.height)
    }
}

/// Telegram's text layout and asynchronous drawing, sized to the node's bounds.
final class PlayerTextNode: ImmediateTextNode {
    private var lastSize = CGSize.zero

    override func layout() {
        super.layout()
        let size = bounds.size
        if size != .zero && size != lastSize {
            lastSize = size
            _ = updateLayout(size)
        }
    }

    func updateTextLayout() {
        if bounds.size != .zero { _ = updateLayout(bounds.size) }
    }
}
