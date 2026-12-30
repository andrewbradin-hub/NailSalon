import UIKit
import WebKit
import AVFoundation
import StoreKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // Game sounds respect the silent switch and can mix with other audio.
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        return true
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = GameViewController()
        self.window = window
        window.makeKeyAndVisible()
    }

    func sceneWillResignActive(_ scene: UIScene) {
        (window?.rootViewController as? GameViewController)?.pauseRun()
    }
}

enum InstallSource {
    /// False for TestFlight, Xcode and App Review installs, which all use Apple's sandbox.
    static func isAppStore() async -> Bool {
        if let result = try? await AppTransaction.shared {
            return result.unsafePayloadValue.environment == .production
        }
        // Unavailable, for example offline. Sandbox installs carry a receipt with this name.
        return Bundle.main.appStoreReceiptURL?.lastPathComponent != "sandboxReceipt"
    }
}

// WKUserContentController strongly retains handlers. Keep only a weak owner.
private final class GameBridge: NSObject, WKScriptMessageHandler {
    weak var owner: GameViewController?

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, message.name == "clawberry",
              let owner, message.webView === owner.game,
              let data = message.body as? [String: String],
              let action = data["action"] else { return }
        owner.receive(action, data)
    }
}

final class GameViewController: UIViewController, WKNavigationDelegate {
    fileprivate private(set) var game: WKWebView?
    private let bridge = GameBridge()
    private let ads = GameAds()
    private let saveKey = "Clawberry.GameData.v1"
    private let index = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Web")
    private var save = [String: String]()
    private var lastFeedback = -Double.infinity
    private var waitingForGame = false
    private let retry = UIButton(type: .system)
    private let loading = UIActivityIndicatorView(style: .large)
    private let backdrop = UIColor(red: 48/255, green: 36/255, blue: 61/255, alpha: 1)

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = backdrop
        save = UserDefaults.standard.dictionary(forKey: saveKey) as? [String: String] ?? [:]
        bridge.owner = self
        retry.configuration = .filled()
        retry.configuration?.baseBackgroundColor = UIColor(red: 1, green: 0.76, blue: 0.68, alpha: 1)
        retry.configuration?.baseForegroundColor = backdrop
        retry.configuration?.title = "Couldn’t open Clawberry. Try again"
        retry.addTarget(self, action: #selector(openGame), for: .touchUpInside)
        loading.color = .white
        for control in [retry, loading] as [UIView] {
            control.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(control)
            NSLayoutConstraint.activate([
                control.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                control.centerYAnchor.constraint(equalTo: view.centerYAnchor),
                control.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -30)
            ])
        }
        openGame()
    }

    @objc private func openGame() {
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(loadFailed), object: nil)
        game?.navigationDelegate = nil
        game?.removeFromSuperview()
        game = nil
        retry.isHidden = true
        waitingForGame = true
        loading.startAnimating()
        guard let index,
              let bytes = try? JSONSerialization.data(withJSONObject: save),
              let json = String(data: bytes, encoding: .utf8) else { loadFailed(); return }

        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.websiteDataStore = .nonPersistent()
        config.userContentController.add(bridge, name: "clawberry")
        config.userContentController.addUserScript(WKUserScript(
            source: "window.clawberrySave = \(json);", injectionTime: .atDocumentStart, forMainFrameOnly: true
        ))
        let web = WKWebView(frame: .zero, configuration: config)
        game = web
        web.navigationDelegate = self
        web.allowsBackForwardNavigationGestures = false
        web.allowsLinkPreview = false
        web.isOpaque = false
        web.backgroundColor = backdrop
        web.scrollView.backgroundColor = backdrop
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.scrollView.bounces = false
        web.scrollView.pinchGestureRecognizer?.isEnabled = false
        web.scrollView.keyboardDismissMode = .onDrag
        web.translatesAutoresizingMaskIntoConstraints = false
        web.alpha = 0
        view.insertSubview(web, at: 0)
        let layout = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            web.leadingAnchor.constraint(equalTo: layout.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: layout.trailingAnchor),
            web.topAnchor.constraint(equalTo: layout.topAnchor),
            web.bottomAnchor.constraint(equalTo: layout.bottomAnchor)
        ])
        perform(#selector(loadFailed), with: nil, afterDelay: 15)
        web.loadFileURL(index, allowingReadAccessTo: index.deletingLastPathComponent())
    }

    @objc private func loadFailed() {
        guard waitingForGame else { return }
        waitingForGame = false
        loading.stopAnimating()
        retry.isHidden = false
    }

    func pauseRun() {
        game?.evaluateJavaScript("window.clawberryPause?.()", completionHandler: nil)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard navigationAction.targetFrame?.isMainFrame == true,
              let url = navigationAction.request.url, url.isFileURL,
              let index, url.standardizedFileURL.path == index.standardizedFileURL.path
        else { decisionHandler(.cancel); return }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) { loadFailed() }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!,
                 withError error: Error) { loadFailed() }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        // Reinject the latest saved state into a fresh web process.
        if waitingForGame { loadFailed() } else { openGame() }
    }

    fileprivate func receive(_ action: String, _ data: [String: String]) {
        switch action {
        case "ready":
            NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(loadFailed), object: nil)
            waitingForGame = false
            loading.stopAnimating()
            retry.isHidden = true
            game?.alpha = 1
            prepareAds()
        case "save":
            guard let key = data["key"], let value = data["value"],
                  !key.isEmpty, key.utf8.count <= 64,
                  key.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" }),
                  value.utf8.count < 512 * 1024, save[key] != value else { return }
            save[key] = value
            UserDefaults.standard.set(save, forKey: saveKey)
        case "feedback":
            let now = Date.timeIntervalSinceReferenceDate
            guard now - lastFeedback > 0.045 else { return }
            lastFeedback = now
            switch data["style"] {
            case "error": UINotificationFeedbackGenerator().notificationOccurred(.error)
            case "warning": UINotificationFeedbackGenerator().notificationOccurred(.warning)
            default: UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
        case "share":
            let prefix = "data:image/png;base64,"
            guard presentedViewController == nil, let png = data["png"],
                  png.hasPrefix(prefix), png.utf8.count < 12 * 1024 * 1024,
                  let bytes = Data(base64Encoded: String(png.dropFirst(prefix.count))),
                  let image = UIImage(data: bytes) else { return }
            let sheet = UIActivityViewController(activityItems: [image], applicationActivities: nil)
            sheet.popoverPresentationController?.sourceView = view
            sheet.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY,
                                                                     width: 1, height: 1)
            present(sheet, animated: true)
        case "ad":
            guard let id = requestID(data) else { return }
            ads.show(from: self) { [weak self] outcome in
                self?.game?.evaluateJavaScript("window.clawberryAd?.('\(id)','\(outcome.rawValue)')",
                                               completionHandler: nil)
                self?.offerAdPrivacy()
            }
        case "between":
            guard let id = requestID(data) else { return }
            ads.showBetweenGames(from: self) { [weak self] shown in
                self?.game?.evaluateJavaScript("window.clawberryBetween?.('\(id)',\(shown))",
                                               completionHandler: nil)
            }
        case "adPrivacy":
            Task { await ads.showPrivacyOptions(from: self) }
        default: break
        }
    }

    // The page sends a plain counter. Digits only, so it is safe to echo back.
    private func requestID(_ data: [String: String]) -> String? {
        guard let id = data["id"], !id.isEmpty, id.count < 12,
              id.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return id
    }

    private func prepareAds() {
        Task {
            await ads.prepare(from: self)
            offerAdPrivacy()
        }
    }

    // Adds "Ad privacy choices" to the village settings where the law requires it.
    private func offerAdPrivacy() {
        guard ads.needsPrivacyOptions else { return }
        game?.evaluateJavaScript("window.clawberryAdPrivacy=true", completionHandler: nil)
    }
}
