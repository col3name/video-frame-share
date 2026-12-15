import UIKit
@preconcurrency import AsyncDisplayKit
import Display

@main
enum DemoApplication {
    static func main() {
        UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(TelegramSaveFrameDemoApp.self))
    }
}

@objc(DemoAppDelegate)
final class TelegramSaveFrameDemoApp: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Default", sessionRole: session.role)
        configuration.delegateClass = DemoSceneDelegate.self
        return configuration
    }
}

@objc(DemoSceneDelegate)
final class DemoSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        let navigation = UINavigationController(rootViewController: DemoChatController())
        navigation.setNavigationBarHidden(true, animated: false)
        navigation.pushViewController(TelegramVideoPlayerController(), animated: false)
        window.rootViewController = navigation
        self.window = window
        window.makeKeyAndVisible()
    }
}

@MainActor
private final class DemoChatPreviewNode: ASControlNode {
    private let image = ASImageNode()
    private lazy var play = GlassButtonNode(symbol: "play.fill", label: "Open video", size: 24, style: .clear)
    var onOpen: (() -> Void)?

    init(previewConfiguration: Void) {
        super.init()
        if let url = Bundle.main.url(forResource: "DemoPreview", withExtension: "jpg") {
            image.image = UIImage(contentsOfFile: url.path)
        }
        image.contentMode = .scaleAspectFill
        image.clipsToBounds = true
        image.cornerRadius = 16
        image.isUserInteractionEnabled = false
        play.isUserInteractionEnabled = false
        play.isAccessibilityElement = false
        addSubnode(image)
        addSubnode(play)
        isAccessibilityElement = true
        accessibilityLabel = "Open video"
        accessibilityTraits = .button
        addTarget(self, action: #selector(pressed), forControlEvents: .touchUpInside)
    }

    override func layout() {
        super.layout()
        MainActor.assumeIsolated {
            image.frame = bounds
            play.frame = CGRect(x: (bounds.width - 52) / 2, y: (bounds.height - 52) / 2, width: 52, height: 52)
        }
    }

    @objc private func pressed() { onOpen?() }
}

@MainActor
final class DemoChatNode: ASDisplayNode {
    private lazy var title = makeTextNode("Telegram", size: 17, weight: .semibold)
    private let preview = DemoChatPreviewNode(previewConfiguration: ())
    var onOpenVideo: (() -> Void)?

    init(chatConfiguration: Void) {
        super.init()
        backgroundColor = .black
        preview.onOpen = { [weak self] in self?.onOpenVideo?() }
        addSubnode(title)
        addSubnode(preview)
    }

    func updateContainerLayout(size: CGSize, safeTop: CGFloat) {
        title.frame = CGRect(x: 16, y: safeTop + 12, width: size.width - 32, height: 24)
        preview.frame = CGRect(x: 16, y: safeTop + 76, width: 200, height: 300)
    }
}

@MainActor
final class DemoChatController: UIViewController {
    private let node = DemoChatNode(chatConfiguration: ())

    override func loadView() {
        view = node.view
        node.onOpenVideo = { [weak self] in
            self?.navigationController?.pushViewController(TelegramVideoPlayerController(), animated: true)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        node.updateContainerLayout(size: view.bounds.size, safeTop: view.safeAreaInsets.top)
    }
}
