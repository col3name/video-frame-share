import UIKit
@preconcurrency import AsyncDisplayKit
import Display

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
final class VideoShareController: UIViewController, UITextFieldDelegate, UIAdaptivePresentationControllerDelegate {
    private let root = ASDisplayNode()
    private let scroll = ASDisplayNode(viewBlock: {
        let scroll = UIScrollView()
        scroll.showsVerticalScrollIndicator = false
        scroll.keyboardDismissMode = .interactive
        return scroll
    })
    private let search = ASDisplayNode(viewBlock: {
        let field = UITextField()
        field.placeholder = "Search"
        field.textColor = .white
        field.tintColor = .systemBlue
        field.font = .systemFont(ofSize: 17)
        field.clearButtonMode = .whileEditing
        field.returnKeyType = .search
        return field
    })
    private let searchBackground = ASDisplayNode(viewBlock: { makeGlassBackground() })
    private let titleNode = makeTextNode("Share with", size: 17, weight: .semibold)
    private let subtitle = makeTextNode("Select chats", size: 12, color: UIColor.white.withAlphaComponent(0.62))
    private let searchIcon = ASImageNode()
    private let send = ASDisplayNode(viewBlock: { UIButton(type: .system) })
    private var close: ASDisplayNode!
    private var system: ASDisplayNode!
    private var contacts: ASDisplayNode!
    private var items: [ASDisplayNode] = []
    private var selected = Set<String>()
    private var contactList = false
    private let isFrame: Bool
    private let onAction: (VideoShareAction?) -> Void
    var onDismiss: (() -> Void)?

    init(isFrame: Bool, onAction: @escaping (VideoShareAction?) -> Void) {
        self.isFrame = isFrame
        self.onAction = onAction
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func loadView() {
        root.backgroundColor = UIColor(red: 0.12, green: 0.125, blue: 0.125, alpha: 1)
        view = root.view
        close = makeGlassButton("xmark", label: "Close") { [weak self] in self?.onAction(nil) }
        system = makeGlassButton("square.and.arrow.up", label: "Share using iOS") { [weak self] in self?.onAction(.system) }
        contacts = makeGlassButton("person.crop.rectangle.stack", label: "Select chats") { [weak self] in
            guard let self else { return }
            self.view.endEditing(true)
            self.contactList.toggle()
            self.rebuildItems()
        }
        searchIcon.image = UIImage(systemName: "magnifyingglass")?.withTintColor(.lightGray, renderingMode: .alwaysOriginal)
        searchIcon.contentMode = .center
        for node in [titleNode, subtitle, close!, system!, searchBackground, searchIcon, search, contacts!, scroll, send] {
            root.addSubnode(node)
        }
        if let field = search.view as? UITextField {
            field.delegate = self
            field.addTarget(self, action: #selector(searchChanged), for: .editingChanged)
            field.addTarget(self, action: #selector(searchBegan), for: .editingDidBegin)
            field.addTarget(self, action: #selector(searchEnded), for: .editingDidEnd)
        }
        if let button = send.view as? UIButton {
            button.setTitle(isFrame ? "Send Image" : "Send Video", for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
            button.setTitleColor(.white, for: .normal)
            button.backgroundColor = .systemBlue
            button.layer.cornerRadius = 24
            button.addAction(UIAction { [weak self] _ in
                guard let self, !self.selected.isEmpty else { return }
                self.onAction(.chats(demoShareChats.filter { self.selected.contains($0.name) }.map(\.name)))
            }, for: .touchUpInside)
        }
        rebuildItems()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        presentationController?.delegate = self
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) { onDismiss?() }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let w = view.bounds.width
        let h = view.bounds.height
        close.frame = CGRect(x: 16, y: 16, width: 44, height: 44)
        system.frame = CGRect(x: w - 60, y: 16, width: 44, height: 44)
        titleNode.frame = CGRect(x: 65, y: 19, width: w - 130, height: 21)
        subtitle.frame = CGRect(x: 65, y: 40, width: w - 130, height: 16)
        searchBackground.frame = CGRect(x: 16, y: 74, width: w - 76, height: 44)
        searchIcon.frame = CGRect(x: 26, y: 74, width: 28, height: 44)
        search.frame = CGRect(x: 60, y: 74, width: w - 126, height: 44)
        contacts.frame = CGRect(x: w - 60, y: 74, width: 44, height: 44)
        let bottom = view.safeAreaInsets.bottom
        let keyboard = (search.view as? UITextField)?.isFirstResponder == true
        let buttonHeight: CGFloat = keyboard ? 0 : 48 + 20 + bottom
        scroll.frame = CGRect(x: 0, y: 134, width: w, height: max(0, h - 134 - buttonHeight))
        send.frame = CGRect(x: 29, y: h - bottom - 20 - 48, width: w - 58, height: 48)
        send.isHidden = keyboard
        layoutItems(width: w)
    }

    private func layoutItems(width: CGFloat) {
        let columns = contactList ? 1 : 5
        let itemWidth = (width - 16) / CGFloat(columns)
        let rowHeight: CGFloat = contactList ? 52 : 98
        for (index, item) in items.enumerated() {
            item.frame = CGRect(x: 8 + CGFloat(index % columns) * itemWidth, y: CGFloat(index / columns) * rowHeight, width: itemWidth, height: rowHeight)
            let avatar = item.subnodes?[0]
            let name = item.subnodes?[1]
            let check = item.subnodes?[2]
            if contactList {
                avatar?.frame = CGRect(x: 8, y: 8, width: 36, height: 36)
                name?.frame = CGRect(x: 58, y: 15, width: itemWidth - 100, height: 24)
                check?.frame = CGRect(x: itemWidth - 36, y: 14, width: 24, height: 24)
            } else {
                let diameter = min(58, itemWidth - 4)
                avatar?.frame = CGRect(x: (itemWidth - diameter) / 2, y: 0, width: diameter, height: diameter)
                name?.frame = CGRect(x: 1, y: diameter + 4, width: itemWidth - 2, height: 30)
                check?.frame = CGRect(x: (itemWidth + diameter) / 2 - 18, y: diameter - 18, width: 18, height: 18)
            }
        }
        (scroll.view as? UIScrollView)?.contentSize = CGSize(width: width, height: ceil(CGFloat(items.count) / CGFloat(columns)) * rowHeight)
    }

    private func rebuildItems() {
        for item in items { item.removeFromSupernode() }
        let query = ((search.view as? UITextField)?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let chats = demoShareChats.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }
        items = chats.map { chat in
            let item = ASDisplayNode(viewBlock: { [weak self] in
                let control = UIControl()
                control.isAccessibilityElement = true
                control.accessibilityLabel = chat.name
                control.accessibilityTraits = .button
                control.addAction(UIAction { [weak self] _ in self?.toggle(chat.name) }, for: .touchUpInside)
                return control
            })
            let avatar = ASImageNode()
            avatar.contentMode = .scaleAspectFill
            avatar.clipsToBounds = true
            avatar.cornerRadius = 100
            avatar.backgroundColor = chat.color
            if let portrait = chat.portrait, let url = Bundle.main.url(forResource: portrait, withExtension: "jpg", subdirectory: "ChatPortraits") {
                avatar.image = UIImage(contentsOfFile: url.path)?.preparingForDisplay()
            } else {
                avatar.image = UIImage(systemName: chat.symbol)?.withTintColor(.white, renderingMode: .alwaysOriginal)
                avatar.contentMode = .center
            }
            avatar.isUserInteractionEnabled = false
            let name = makeTextNode(chat.name, size: contactList ? 16 : 11, weight: .medium, alignment: contactList ? .left : .center)
            name.maximumNumberOfLines = 2
            name.isUserInteractionEnabled = false
            let check = ASImageNode()
            check.image = UIImage(systemName: "checkmark.circle.fill")?.withTintColor(.systemBlue, renderingMode: .alwaysOriginal)
            check.contentMode = .scaleAspectFit
            check.isHidden = !selected.contains(chat.name)
            check.isUserInteractionEnabled = false
            for node in [avatar, name, check] { item.addSubnode(node) }
            scroll.addSubnode(item)
            return item
        }
        updateSelection()
        if isViewLoaded { view.setNeedsLayout() }
    }

    private func toggle(_ name: String) {
        if selected.contains(name) { selected.remove(name) } else { selected.insert(name) }
        UISelectionFeedbackGenerator().selectionChanged()
        rebuildItems()
    }

    private func updateSelection() {
        (send.view as? UIButton)?.isEnabled = !selected.isEmpty
        send.alpha = selected.isEmpty ? 0.45 : 1
    }

    @objc private func searchChanged() {
        rebuildItems()
        (scroll.view as? UIScrollView)?.setContentOffset(.zero, animated: false)
    }

    @objc private func searchBegan() {
        sheetPresentationController?.selectedDetentIdentifier = .large
        view.setNeedsLayout()
    }

    @objc private func searchEnded() {
        sheetPresentationController?.selectedDetentIdentifier = .init("share")
        view.setNeedsLayout()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool { textField.resignFirstResponder() }
}
