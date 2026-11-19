import AuthenticationServices
import Flutter
import SafariServices
import UIKit

/// Presents the hosted checkout and hands every return URL the app receives to Dart, which
/// decides whether it belongs to the pending checkout. The Dart side owns matching and parsing.
public class QasimhaCheckoutPlugin: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate,
    SFSafariViewControllerDelegate, ASWebAuthenticationPresentationContextProviding
{
    private static weak var current: QasimhaCheckoutPlugin?

    private let channel: FlutterMethodChannel
    private var session: Session?

    private final class Session {
        let result: FlutterResult
        var safari: SFSafariViewController?
        var auth: ASWebAuthenticationSession?
        var finished = false

        init(result: @escaping FlutterResult) {
            self.result = result
        }
    }

    init(channel: FlutterMethodChannel) {
        self.channel = channel
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "qasimha_checkout", binaryMessenger: registrar.messenger())
        let instance = QasimhaCheckoutPlugin(channel: channel)
        registrar.addMethodCallDelegate(instance, channel: channel)
        registrar.addApplicationDelegate(instance)
        registrar.addSceneDelegate(instance)
    }

    /// For apps whose AppDelegate or SceneDelegate does not derive from Flutter's and therefore
    /// receives return URLs itself. Returns whether a checkout was waiting for it; Dart decides
    /// whether the URL matches.
    @objc public static func handleReturn(_ url: URL) -> Bool {
        return current?.deliver(url) ?? false
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "open":
            open(call.arguments as? [String: Any], result: result)
        case "close":
            close()
            result(nil)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - UIApplicationDelegate

    public func application(
        _ application: UIApplication, open url: URL,
        options: [UIApplication.OpenURLOptionsKey: Any] = [:]
    ) -> Bool {
        return deliver(url)
    }

    public func application(
        _ application: UIApplication, continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([Any]) -> Void
    ) -> Bool {
        return deliver(webpageURL(of: userActivity))
    }

    // MARK: - UISceneDelegate

    public func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
        var handled = false
        for context in URLContexts where deliver(context.url) {
            handled = true
        }
        return handled
    }

    public func scene(_ scene: UIScene, continue userActivity: NSUserActivity) -> Bool {
        return deliver(webpageURL(of: userActivity))
    }

    private func webpageURL(of activity: NSUserActivity) -> URL? {
        guard activity.activityType == NSUserActivityTypeBrowsingWeb else { return nil }
        return activity.webpageURL
    }

    // MARK: - Presentation

    private func open(_ args: [String: Any]?, result: @escaping FlutterResult) {
        if session != nil {
            result(FlutterError(code: "busy", message: "A checkout is already in progress.", details: nil))
            return
        }
        guard let urlString = args?["url"] as? String, let url = URL(string: urlString) else {
            result(FlutterError(code: "invalid_url", message: "url is required.", details: nil))
            return
        }
        let presentation = args?["presentation"] as? String ?? "systemBrowser"
        if presentation == "webAuthenticationSession" {
            openAuthenticationSession(url, args: args, result: result)
        } else {
            openSafari(url, result: result)
        }
    }

    private func openSafari(_ url: URL, result: @escaping FlutterResult) {
        guard let presenter = Self.topViewController() else {
            result(FlutterError(code: "no_view_controller", message: "No view controller to present from.", details: nil))
            return
        }
        let configuration = SFSafariViewController.Configuration()
        configuration.entersReaderIfAvailable = false
        configuration.barCollapsingEnabled = false
        let controller = SFSafariViewController(url: url, configuration: configuration)
        controller.delegate = self
        controller.dismissButtonStyle = .cancel
        controller.modalPresentationStyle = .fullScreen

        let s = Session(result: result)
        s.safari = controller
        session = s
        Self.current = self
        presenter.present(controller, animated: true)
    }

    private func openAuthenticationSession(_ url: URL, args: [String: Any]?, result: @escaping FlutterResult) {
        let scheme = args?["callbackScheme"] as? String
        let host = args?["callbackHost"] as? String
        let path = args?["callbackPath"] as? String
        let s = Session(result: result)
        let completion: ASWebAuthenticationSession.CompletionHandler = { [weak self] callbackURL, _ in
            guard let self = self, self.session === s, !s.finished else { return }
            s.auth = nil
            guard let callbackURL = callbackURL, self.deliver(callbackURL) else {
                self.finish(s)
                return
            }
        }

        let auth: ASWebAuthenticationSession
        if let scheme = scheme, !scheme.isEmpty {
            auth = ASWebAuthenticationSession(url: url, callbackURLScheme: scheme, completionHandler: completion)
        } else if #available(iOS 17.4, *), let host = host, !host.isEmpty {
            auth = ASWebAuthenticationSession(
                url: url, callback: .https(host: host, path: path ?? "/"), completionHandler: completion)
        } else {
            result(FlutterError(
                code: "unsupported_presentation",
                message: "webAuthenticationSession needs a custom-scheme merchantUrl on iOS below 17.4.",
                details: nil))
            return
        }
        auth.presentationContextProvider = self
        auth.prefersEphemeralWebBrowserSession = false

        s.auth = auth
        session = s
        Self.current = self
        if !auth.start() {
            session = nil
            Self.current = nil
            result(FlutterError(code: "no_view_controller", message: "The authentication session could not start.", details: nil))
        }
    }

    /// Sends the URL to Dart; when Dart accepts it the presentation is closed.
    private func deliver(_ url: URL?) -> Bool {
        guard let url = url, let s = session, !s.finished else { return false }
        channel.invokeMethod("onReturn", arguments: url.absoluteString) { [weak self] reply in
            guard let self = self, self.session === s, !s.finished else { return }
            if reply as? Bool == true {
                self.close()
            } else if s.auth == nil && s.safari == nil {
                self.finish(s)
            }
        }
        return true
    }

    private func close() {
        guard let s = session, !s.finished else { return }
        if let controller = s.safari, controller.presentingViewController != nil {
            s.safari = nil
            controller.dismiss(animated: true) { [weak self] in self?.finish(s) }
        } else if let auth = s.auth {
            s.auth = nil
            auth.cancel()
            finish(s)
        } else {
            finish(s)
        }
    }

    private func finish(_ s: Session) {
        guard !s.finished else { return }
        s.finished = true
        if session === s { session = nil }
        if Self.current === self { Self.current = nil }
        s.result(nil)
    }

    // MARK: - SFSafariViewControllerDelegate

    public func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
        guard let s = session, s.safari === controller else { return }
        s.safari = nil
        finish(s)
    }

    // MARK: - ASWebAuthenticationPresentationContextProviding

    public func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        return Self.keyWindow() ?? ASPresentationAnchor()
    }

    private static func keyWindow() -> UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap { $0.windows }
        return windows.first { $0.isKeyWindow } ?? windows.first
    }

    private static func topViewController() -> UIViewController? {
        var top = keyWindow()?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}
