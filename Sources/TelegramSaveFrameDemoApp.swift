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
final class DemoChatController: UIViewController {
    private let node = ASDisplayNode()

    override func loadView() {
        node.backgroundColor = .black
        view = node.view
        let title = makeTextNode("Дудь", size: 17, weight: .semibold)
        let preview = ASDisplayNode()
        preview.setViewBlock {
            let button = GlassControl(symbol: "play.fill", symbolSize: 24, style: .clear)
            button.accessibilityLabel = "Open video"
            button.addAction(UIAction { [weak self] _ in
                self?.navigationController?.pushViewController(TelegramVideoPlayerController(), animated: true)
            }, for: .touchUpInside)
            return button
        }
        let image = ASImageNode()
        image.image = UIImage(named: "DemoPreview.jpg")
        if image.image == nil, let url = Bundle.main.url(forResource: "DemoPreview", withExtension: "jpg") {
            image.image = UIImage(contentsOfFile: url.path)
        }
        image.contentMode = .scaleAspectFill
        image.clipsToBounds = true
        image.cornerRadius = 16
        node.addSubnode(title)
        node.addSubnode(image)
        node.addSubnode(preview)
        chatTitle = title
        previewNode = image
        playNode = preview
    }

    private var chatTitle: PlayerTextNode?
    private var previewNode: ASImageNode?
    private var playNode: ASDisplayNode?

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let top = view.safeAreaInsets.top
        chatTitle?.frame = CGRect(x: 16, y: top + 12, width: view.bounds.width - 32, height: 24)
        previewNode?.frame = CGRect(x: 16, y: top + 76, width: 200, height: 300)
        playNode?.frame = CGRect(x: 90, y: top + 200, width: 52, height: 52)
    }
}
