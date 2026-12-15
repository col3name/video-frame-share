import UIKit
@preconcurrency import AsyncDisplayKit
import Display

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

/// A native glass control hosted by a display node.
@MainActor
final class GlassControl: UIControl {
    private let effect = UIVisualEffectView()
    private let icon = UIImageView()
    private let stroke = CAShapeLayer()
    private let symbolSize: CGFloat
    private let glassStyle: UIGlassEffect.Style
    private let outlined: Bool

    init(symbol: String, symbolSize: CGFloat = 21, style: UIGlassEffect.Style = .regular, outlined: Bool = false, plain: Bool = false) {
        self.symbolSize = symbolSize
        self.glassStyle = style
        self.outlined = outlined
        super.init(frame: .zero)
        let glass = UIGlassEffect(style: style)
        glass.tintColor = UIColor.black.withAlphaComponent(outlined ? 0.18 : 0.38)
        glass.isInteractive = true
        effect.effect = glass
        effect.isUserInteractionEnabled = false
        if !plain { addSubview(effect) }
        icon.contentMode = .center
        icon.tintColor = .white
        icon.isUserInteractionEnabled = false
        addSubview(icon)
        if outlined {
            stroke.fillColor = UIColor.clear.cgColor
            stroke.strokeColor = UIColor.white.withAlphaComponent(0.8).cgColor
            stroke.lineWidth = 1
            layer.addSublayer(stroke)
        }
        isAccessibilityElement = true
        accessibilityTraits = .button
        setSymbol(symbol)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setSymbol(_ symbol: String) {
        icon.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: symbolSize, weight: .medium))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        effect.frame = bounds
        effect.cornerConfiguration = .capsule()
        icon.frame = bounds
        if outlined {
            stroke.frame = bounds
            stroke.path = UIBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), cornerRadius: min(bounds.width, bounds.height) / 2).cgPath
        }
    }

    override var isHighlighted: Bool {
        didSet { icon.alpha = isHighlighted ? 0.65 : 1 }
    }
}

@MainActor
func makeGlassButton(_ symbol: String, label: String, size: CGFloat = 21, style: UIGlassEffect.Style = .regular, outlined: Bool = false, plain: Bool = false, action: @escaping @MainActor () -> Void) -> ASDisplayNode {
    let node = ASDisplayNode(viewBlock: {
        let button = GlassControl(symbol: symbol, symbolSize: size, style: style, outlined: outlined, plain: plain)
        button.accessibilityLabel = label
        button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return button
    })
    return node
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
final class TimelineControl: UIControl {
    private let track = CALayer()
    private let buffer = CALayer()
    private let progress = CALayer()
    var onBegin: (() -> Void)?
    var onChange: ((Double) -> Void)?
    var onEnd: (() -> Void)?
    var fraction: Double = 0 { didSet { setNeedsLayout() } }
    var bufferedFraction: Double = 0 { didSet { setNeedsLayout() } }
    private var isScrubbingTouch = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        track.backgroundColor = UIColor(white: 0.52, alpha: 1).cgColor
        buffer.backgroundColor = UIColor(white: 0.76, alpha: 1).cgColor
        progress.backgroundColor = UIColor.white.cgColor
        for item in [track, buffer, progress] {
            item.cornerRadius = 4
            layer.addSublayer(item)
        }
        isAccessibilityElement = true
        accessibilityLabel = "Video position"
        accessibilityTraits = .adjustable
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let y = (bounds.height - 8) / 2
        track.frame = CGRect(x: 0, y: y, width: bounds.width, height: 8)
        buffer.frame = CGRect(x: 0, y: y, width: bounds.width * max(fraction, bufferedFraction), height: 8)
        progress.frame = CGRect(x: 0, y: y, width: bounds.width * fraction, height: 8)
        CATransaction.commit()
    }

    private func update(_ touch: UITouch) {
        onChange?(Double(min(1, max(0, touch.location(in: self).x / max(1, bounds.width)))))
    }

    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        isScrubbingTouch = true
        onBegin?()
        update(touch)
        return true
    }

    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        update(touch)
        return true
    }

    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        if let touch { update(touch) }
        finishTracking()
    }

    override func cancelTracking(with event: UIEvent?) { finishTracking() }

    private func finishTracking() {
        guard isScrubbingTouch else { return }
        isScrubbingTouch = false
        onEnd?()
    }

    override func accessibilityIncrement() { onBegin?(); onChange?(min(1, fraction + 0.05)); onEnd?() }
    override func accessibilityDecrement() { onBegin?(); onChange?(max(0, fraction - 0.05)); onEnd?() }
}

/// Ignore taps on the empty space between controls.
@MainActor
final class PassthroughControlsView: UIView {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let result = super.hitTest(point, with: event)
        return result === self ? nil : result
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
