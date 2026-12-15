import UIKit
@preconcurrency import AsyncDisplayKit
import Display

/// Outline artwork for the share sheet controls.
@MainActor
private func shareSheetIcon(_ kind: ShareSheetIcon) -> UIImage {
    let size = CGSize(width: 26, height: 26)
    let format = UIGraphicsImageRendererFormat()
    format.scale = max(1, UITraitCollection.current.displayScale)
    format.opaque = false
    return UIGraphicsImageRenderer(size: size, format: format).image { _ in
        UIColor.white.setStroke()
        func stroke(_ points: [CGPoint], width: CGFloat = 2) {
            let path = UIBezierPath()
            path.lineWidth = width
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.move(to: points[0])
            for point in points.dropFirst() { path.addLine(to: point) }
            path.stroke()
        }
        func circle(_ rect: CGRect, width: CGFloat = 2) {
            let path = UIBezierPath(ovalIn: rect)
            path.lineWidth = width
            path.stroke()
        }
        switch kind {
        case .close:
            stroke([CGPoint(x: 5, y: 5), CGPoint(x: 21, y: 21)], width: 2.2)
            stroke([CGPoint(x: 21, y: 5), CGPoint(x: 5, y: 21)], width: 2.2)
        case .share:
            let box = UIBezierPath()
            box.lineWidth = 2
            box.lineCapStyle = .round
            box.move(to: CGPoint(x: 8, y: 8))
            box.addLine(to: CGPoint(x: 6, y: 8))
            box.addQuadCurve(to: CGPoint(x: 3, y: 11), controlPoint: CGPoint(x: 3, y: 8))
            box.addLine(to: CGPoint(x: 3, y: 21))
            box.addQuadCurve(to: CGPoint(x: 6, y: 24), controlPoint: CGPoint(x: 3, y: 24))
            box.addLine(to: CGPoint(x: 20, y: 24))
            box.addQuadCurve(to: CGPoint(x: 23, y: 21), controlPoint: CGPoint(x: 23, y: 24))
            box.addLine(to: CGPoint(x: 23, y: 11))
            box.addQuadCurve(to: CGPoint(x: 20, y: 8), controlPoint: CGPoint(x: 23, y: 8))
            box.addLine(to: CGPoint(x: 18, y: 8))
            box.stroke()
            stroke([CGPoint(x: 13, y: 16), CGPoint(x: 13, y: 2)])
            stroke([CGPoint(x: 8.5, y: 6.5), CGPoint(x: 13, y: 2), CGPoint(x: 17.5, y: 6.5)])
        case .contacts:
            circle(CGRect(x: 7, y: 2, width: 8, height: 8), width: 1.8)
            circle(CGRect(x: 17, y: 4, width: 6, height: 6), width: 1.8)
            let shoulders = UIBezierPath()
            shoulders.lineWidth = 1.8
            shoulders.lineCapStyle = .round
            shoulders.move(to: CGPoint(x: 8, y: 15))
            shoulders.addQuadCurve(to: CGPoint(x: 19, y: 15), controlPoint: CGPoint(x: 13.5, y: 9))
            shoulders.move(to: CGPoint(x: 18, y: 12))
            shoulders.addQuadCurve(to: CGPoint(x: 25, y: 17), controlPoint: CGPoint(x: 24, y: 12))
            shoulders.move(to: CGPoint(x: 11, y: 20))
            shoulders.addQuadCurve(to: CGPoint(x: 22, y: 20), controlPoint: CGPoint(x: 16, y: 13))
            shoulders.stroke()
            stroke([CGPoint(x: 2, y: 20), CGPoint(x: 9, y: 20)], width: 1.8)
            stroke([CGPoint(x: 5.5, y: 16.5), CGPoint(x: 5.5, y: 23.5)], width: 1.8)
        case .search:
            circle(CGRect(x: 4, y: 4, width: 14, height: 14))
            stroke([CGPoint(x: 16, y: 16), CGPoint(x: 22, y: 22)])
        }
    }.withRenderingMode(.alwaysOriginal)
}

private enum ShareSheetIcon {
    case close, share, contacts, search
}

enum VideoShareAction {
    case system
    case save
    case chats([String])
}

private struct DemoShareChat {
    let name: String
    let symbol: String
    let color: UIColor
    var portrait: String? = nil
}

private let demoShareChats: [DemoShareChat] = [
    .init(name: "Saved Messages", symbol: "bookmark.fill", color: .systemBlue),
    .init(name: "Studio Notes", symbol: "scribble.variable", color: .systemPurple),
    .init(name: "Daily Signal", symbol: "paperplane.fill", color: .systemCyan),
    .init(name: "Outdoor Club", symbol: "mountain.2.fill", color: .systemGreen),
    .init(name: "Maya", symbol: "", color: .systemPink, portrait: "women-44"),
    .init(name: "Tech Room", symbol: "t.square.fill", color: .systemTeal),
    .init(name: "Design Lab", symbol: "square.stack.3d.up.fill", color: .systemOrange),
    .init(name: "Art Space", symbol: "paintpalette.fill", color: .systemMint),
    .init(name: "Alex", symbol: "", color: .systemBlue, portrait: "men-32"),
    .init(name: "Coffee Chat", symbol: "cup.and.saucer.fill", color: .systemBrown),
    .init(name: "Nina", symbol: "", color: .systemPink, portrait: "women-68"),
    .init(name: "Sound Club", symbol: "waveform", color: .systemPink),
    .init(name: "Science Notes", symbol: "atom", color: .systemGray),
    .init(name: "ML Circle", symbol: "network", color: .systemIndigo),
    .init(name: "Travel Desk", symbol: "globe.europe.africa.fill", color: .systemBlue),
    .init(name: "Leo", symbol: "", color: .systemBlue, portrait: "men-46"),
    .init(name: "Ella", symbol: "", color: .systemPink, portrait: "women-65"),
    .init(name: "Sam", symbol: "", color: .systemBlue, portrait: "men-75"),
    .init(name: "Lena", symbol: "", color: .systemPink, portrait: "women-47"),
    .init(name: "Max", symbol: "", color: .systemBlue, portrait: "men-52")
]


@MainActor
private final class ShareChatNode: ASControlNode {
    private let avatar = ASImageNode()
    private let name: PlayerTextNode
    private let check = ASImageNode()
    private let listMode: Bool
    var onTap: (() -> Void)?

    init(chat: DemoShareChat, listMode: Bool, selected: Bool) {
        self.listMode = listMode
        name = makeTextNode(chat.name, size: listMode ? 16 : 11, weight: .medium, alignment: listMode ? .left : .center)
        super.init()
        avatar.contentMode = .scaleAspectFill
        avatar.clipsToBounds = true
        avatar.backgroundColor = chat.color
        if let portrait = chat.portrait, let url = Bundle.main.url(forResource: portrait, withExtension: "jpg", subdirectory: "ChatPortraits") {
            avatar.image = UIImage(contentsOfFile: url.path)?.preparingForDisplay()
        } else {
            avatar.image = playerSymbolImage(chat.symbol, size: 22, weight: .medium)
            avatar.contentMode = .center
        }
        name.maximumNumberOfLines = 2
        check.image = playerSymbolImage("checkmark", size: 10, weight: .bold)
        check.backgroundColor = .systemBlue
        check.contentMode = .center
        check.clipsToBounds = true
        check.isHidden = !selected
        for node in [avatar, name, check] {
            node.isUserInteractionEnabled = false
            addSubnode(node)
        }
        isAccessibilityElement = true
        accessibilityLabel = chat.name
        accessibilityTraits = selected ? [.button, .selected] : .button
        addTarget(self, action: #selector(pressed), forControlEvents: .touchUpInside)
    }

    func setSelected(_ selected: Bool) {
        check.isHidden = !selected
        accessibilityTraits = selected ? [.button, .selected] : .button
    }

    override func layout() {
        super.layout()
        MainActor.assumeIsolated {
            if listMode {
                check.cornerRadius = 12
                avatar.frame = CGRect(x: 8, y: 8, width: 36, height: 36)
                avatar.cornerRadius = 18
                name.frame = CGRect(x: 58, y: 14, width: max(0, bounds.width - 100), height: 24)
                check.frame = CGRect(x: bounds.width - 36, y: 14, width: 24, height: 24)
            } else {
                check.cornerRadius = 9
                let diameter = min(58, max(1, bounds.width - 4))
                avatar.frame = CGRect(x: (bounds.width - diameter) / 2, y: 0, width: diameter, height: diameter)
                avatar.cornerRadius = diameter / 2
                name.frame = CGRect(x: 1, y: diameter + 4, width: bounds.width - 2, height: 30)
                check.frame = CGRect(x: (bounds.width + diameter) / 2 - 18, y: diameter - 18, width: 18, height: 18)
            }
        }
    }

    @objc private func pressed() { onTap?() }
}

@MainActor
private final class ShareSendNode: ASControlNode {
    private let title: PlayerTextNode
    var onTap: (() -> Void)?

    init(title: String) {
        self.title = makeTextNode(title, size: 17, weight: .semibold)
        super.init()
        backgroundColor = .systemBlue
        self.title.isUserInteractionEnabled = false
        addSubnode(self.title)
        isAccessibilityElement = true
        accessibilityLabel = title
        accessibilityTraits = .button
        addTarget(self, action: #selector(pressed), forControlEvents: .touchUpInside)
    }

    override func layout() {
        super.layout()
        MainActor.assumeIsolated {
            cornerRadius = bounds.height / 2
            title.frame = bounds
        }
    }

    func setAvailable(_ available: Bool) {
        isEnabled = available
        alpha = available ? 1 : 0.45
    }

    @objc private func pressed() { onTap?() }
}

@MainActor
final class VideoShareNode: ASDisplayNode, @preconcurrency ASEditableTextNodeDelegate {
    private let scroll = ASScrollNode()
    private let search = ASEditableTextNode()
    private let searchBackground = ASDisplayNode(viewBlock: { makeGlassBackground() })
    private let titleNode = makeTextNode("Share with", size: 17, weight: .semibold)
    private let subtitle = makeTextNode("Select chats", size: 12, color: UIColor.white.withAlphaComponent(0.62))
    private let searchIcon = ASImageNode()
    private let send: ShareSendNode
    private var close: GlassButtonNode!
    private var system: GlassButtonNode!
    private var contacts: GlassButtonNode!
    private var items: [(String, ShareChatNode)] = []
    private var selected = Set<String>()
    private var contactList = false
    private var keyboard = false
    private var layoutSize = CGSize.zero
    private var safeBottom: CGFloat = 0
    var onAction: ((VideoShareAction?) -> Void)?
    var onSearchFocus: ((Bool) -> Void)?

    init(isFrame: Bool) {
        send = ShareSendNode(title: isFrame ? "Send Image" : "Send Video")
        super.init()
        backgroundColor = UIColor(red: 0.12, green: 0.125, blue: 0.125, alpha: 1)
        close = makeGlassButton("xmark", label: "Close") { [weak self] in self?.onAction?(nil) }
        system = makeGlassButton("square.and.arrow.up", label: "Share using iOS") { [weak self] in self?.onAction?(.system) }
        contacts = makeGlassButton("person.2", label: "Select chats") { [weak self] in
            guard let self else { return }
            self.search.resignFirstResponder()
            self.contactList.toggle()
            self.rebuildItems()
        }
        close.setIcon(shareSheetIcon(.close))
        system.setIcon(shareSheetIcon(.share))
        contacts.setIcon(shareSheetIcon(.contacts))
        searchIcon.image = shareSheetIcon(.search)
        searchIcon.contentMode = .center
        search.baseFont = .systemFont(ofSize: 17)
        search.attributedPlaceholderText = NSAttributedString(string: "Search", attributes: [.font: UIFont.systemFont(ofSize: 17), .foregroundColor: UIColor.lightGray])
        search.typingAttributes = [NSAttributedString.Key.font.rawValue: UIFont.systemFont(ofSize: 17), NSAttributedString.Key.foregroundColor.rawValue: UIColor.white]
        search.textContainerInset = .zero
        search.maximumLinesToDisplay = 1
        search.returnKeyType = .search
        search.keyboardAppearance = .dark
        search.autocapitalizationType = .none
        search.delegate = self
        search.accessibilityLabel = "Search"
        search.accessibilityIdentifier = "shareSearch"
        scroll.view.showsVerticalScrollIndicator = false
        scroll.view.keyboardDismissMode = .interactive
        send.onTap = { [weak self] in
            guard let self, !self.selected.isEmpty else { return }
            self.onAction?(.chats(demoShareChats.filter { self.selected.contains($0.name) }.map(\.name)))
        }
        for node in [titleNode, subtitle, close!, system!, searchBackground, searchIcon, search, contacts!, scroll, send] {
            addSubnode(node)
        }
        rebuildItems()
    }

    func updateContainerLayout(size: CGSize, safeBottom: CGFloat) {
        layoutSize = size
        self.safeBottom = safeBottom
        layoutNodes()
    }

    private func layoutNodes() {
        let w = layoutSize.width
        let h = layoutSize.height
        guard w > 0, h > 0 else { return }
        close.frame = CGRect(x: 16, y: 16, width: 44, height: 44)
        system.frame = CGRect(x: w - 60, y: 16, width: 44, height: 44)
        titleNode.frame = CGRect(x: 65, y: 19, width: w - 130, height: 21)
        subtitle.frame = CGRect(x: 65, y: 40, width: w - 130, height: 16)
        searchBackground.frame = CGRect(x: 16, y: 74, width: w - 76, height: 44)
        searchIcon.frame = CGRect(x: 26, y: 74, width: 28, height: 44)
        search.frame = CGRect(x: 60, y: 84, width: w - 126, height: 26)
        contacts.frame = CGRect(x: w - 60, y: 74, width: 44, height: 44)
        let buttonHeight: CGFloat = keyboard ? 0 : 48 + 20 + safeBottom
        scroll.frame = CGRect(x: 0, y: 134, width: w, height: max(0, h - 134 - buttonHeight))
        send.frame = CGRect(x: 29, y: h - safeBottom - 20 - 48, width: w - 58, height: 48)
        send.isHidden = keyboard
        let columns = contactList ? 1 : 5
        let itemWidth = (w - 16) / CGFloat(columns)
        let rowHeight: CGFloat = contactList ? 52 : 98
        for (index, item) in items.enumerated() {
            item.1.frame = CGRect(x: 8 + CGFloat(index % columns) * itemWidth, y: CGFloat(index / columns) * rowHeight, width: itemWidth, height: rowHeight)
        }
        scroll.view.contentSize = CGSize(width: w, height: ceil(CGFloat(items.count) / CGFloat(columns)) * rowHeight)
    }

    private func rebuildItems() {
        for (_, item) in items { item.removeFromSupernode() }
        let query = (search.attributedText?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        items = demoShareChats.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }.map { chat in
            let item = ShareChatNode(chat: chat, listMode: contactList, selected: selected.contains(chat.name))
            item.onTap = { [weak self] in self?.toggle(chat.name) }
            scroll.addSubnode(item)
            return (chat.name, item)
        }
        send.setAvailable(!selected.isEmpty)
        layoutNodes()
    }

    private func toggle(_ name: String) {
        if keyboard {
            search.resignFirstResponder()
            view.endEditing(true)
            keyboard = false
            onSearchFocus?(false)
        }
        if selected.contains(name) { selected.remove(name) } else { selected.insert(name) }
        UISelectionFeedbackGenerator().selectionChanged()
        for (name, item) in items { item.setSelected(selected.contains(name)) }
        send.setAvailable(!selected.isEmpty)
        layoutNodes()
    }

    func editableTextNodeDidUpdateText(_ editableTextNode: ASEditableTextNode) {
        rebuildItems()
        scroll.view.setContentOffset(.zero, animated: false)
    }

    func editableTextNodeDidBeginEditing(_ editableTextNode: ASEditableTextNode) {
        keyboard = true
        onSearchFocus?(true)
        layoutNodes()
    }

    func editableTextNodeDidFinishEditing(_ editableTextNode: ASEditableTextNode) {
        keyboard = false
        onSearchFocus?(false)
        layoutNodes()
    }

    func editableTextNodeShouldReturn(_ editableTextNode: ASEditableTextNode) -> Bool {
        editableTextNode.resignFirstResponder()
        return false
    }
}

@MainActor
final class VideoShareController: UIViewController, UIAdaptivePresentationControllerDelegate {
    private let node: VideoShareNode
    var onDismiss: (() -> Void)?

    init(isFrame: Bool, onAction: @escaping (VideoShareAction?) -> Void) {
        node = VideoShareNode(isFrame: isFrame)
        super.init(nibName: nil, bundle: nil)
        node.onAction = onAction
        node.onSearchFocus = { [weak self] focused in
            self?.sheetPresentationController?.selectedDetentIdentifier = focused ? .large : .init("share")
            self?.view.setNeedsLayout()
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func loadView() { view = node.view }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        node.updateContainerLayout(size: view.bounds.size, safeBottom: view.safeAreaInsets.bottom)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        presentationController?.delegate = self
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) { onDismiss?() }
}
