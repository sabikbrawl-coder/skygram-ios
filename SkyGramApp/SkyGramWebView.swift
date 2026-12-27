import SwiftUI
import UIKit
import WebKit

/// WKWebView с официальным Telegram Web K (https://web.telegram.org/k/), оформлением SkyGram
/// и обработкой состояния для нативной панели вкладок.
struct SkyGramWebView: UIViewRepresentable {
    @ObservedObject var settings: SkyGramSettings
    @ObservedObject var model: WebViewModel

    func makeCoordinator() -> WebCoordinator {
        WebCoordinator(settings: settings, model: model)
    }

    func makeUIView(context: Context) -> WKWebView {
        let coordinator = context.coordinator

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true

        // Канал состояния из страницы в нативную оболочку (открыт ли чат, сколько непрочитанных).
        configuration.userContentController.add(coordinator, name: "skygram")

        // Скрипт оформления + мгновенное применение текущих настроек в конце загрузки документа.
        let script = WebCoordinator.loadThemeScript()
        let bootstrap = """
        \(script)
        ;(function () {
          try {
            if (window.SkyGram) { window.SkyGram.apply(\(settings.jsonLiteral)); }
          } catch (e) {}
        })();
        """
        let userScript = WKUserScript(source: bootstrap, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        configuration.userContentController.addUserScript(userScript)

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.customUserAgent = WebCoordinator.mobileUserAgent
        webView.navigationDelegate = coordinator
        webView.uiDelegate = coordinator
        webView.allowsBackForwardNavigationGestures = false
        webView.allowsLinkPreview = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.keyboardDismissMode = .interactive
        webView.scrollView.bounces = false
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.scrollView.showsHorizontalScrollIndicator = false
        webView.isOpaque = false

        let background = UIColor(red: 0.29, green: 0.40, blue: 0.86, alpha: 1)
        webView.backgroundColor = background
        webView.scrollView.backgroundColor = background

        #if DEBUG
        if #available(iOS 16.4, *) {
            webView.isInspectable = true
        }
        #endif

        coordinator.attach(to: webView)
        coordinator.loadStart(in: webView)
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.applyIfNeeded(to: uiView)
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: WebCoordinator) {
        coordinator.detach()
    }
}

final class WebCoordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate, WKScriptMessageHandler {
    static let homeURL = URL(string: "https://web.telegram.org/k/")!

    /// Мобильный Safari: Telegram Web K открывает мобильную версию интерфейса.
    static let mobileUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"

    private let settings: SkyGramSettings
    private let model: WebViewModel
    private weak var webView: WKWebView?
    private var observations: [NSKeyValueObservation] = []
    private var lastAppliedJSON: String?
    private var downloadDestinations: [ObjectIdentifier: URL] = [:]
    private var hasStarted = false

    init(settings: SkyGramSettings, model: WebViewModel) {
        self.settings = settings
        self.model = model
        super.init()
    }

    static func loadThemeScript() -> String {
        guard let url = Bundle.main.url(forResource: "skygram", withExtension: "js", subdirectory: "SkyGramTheme"),
              let source = try? String(contentsOf: url, encoding: .utf8) else {
            return "/* skygram.js is missing from the app bundle */"
        }
        return source
    }

    func attach(to webView: WKWebView) {
        self.webView = webView
        model.webView = webView
        let token = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
            let value = view.estimatedProgress
            DispatchQueue.main.async {
                self?.model.progress = value
            }
        }
        observations.append(token)
    }

    func detach() {
        observations.forEach { $0.invalidate() }
        observations.removeAll()
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "skygram")
    }

    func loadStart(in webView: WKWebView) {
        guard !hasStarted else { return }
        hasStarted = true
        model.isLoading = true
        model.errorMessage = nil
        model.isAuthPage = true
        webView.load(URLRequest(url: WebCoordinator.homeURL))
    }

    func applyIfNeeded(to webView: WKWebView) {
        let json = settings.jsonLiteral
        guard json != lastAppliedJSON else { return }
        lastAppliedJSON = json
        evaluateTheme(json, in: webView)
    }

    private func applyForced(to webView: WKWebView) {
        let json = settings.jsonLiteral
        lastAppliedJSON = json
        evaluateTheme(json, in: webView)
    }

    private func evaluateTheme(_ json: String, in webView: WKWebView) {
        let js = "try { if (window.SkyGram) { window.SkyGram.apply(\(json)); } } catch (e) {}"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    // MARK: - WKScriptMessageHandler

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "skygram",
              let body = message.body as? [String: Any],
              (body["type"] as? String) == "state" else { return }

        let chatOpen = (body["chatOpen"] as? Bool) ?? ((body["chatOpen"] as? NSNumber)?.boolValue ?? false)
        let auth = (body["auth"] as? Bool) ?? ((body["auth"] as? NSNumber)?.boolValue ?? false)
        let unread = (body["unread"] as? NSNumber)?.intValue ?? (body["unread"] as? Int) ?? 0

        DispatchQueue.main.async { [weak self] in
            self?.model.updateWebState(chatOpen: chatOpen, auth: auth, unread: unread)
        }
    }

    // MARK: - Вспомогательные проверки

    private func isTelegramURL(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return host == "telegram.org" || host.hasSuffix(".telegram.org")
    }

    private func isWebScheme(_ scheme: String) -> Bool {
        return scheme == "http" || scheme == "https"
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        let scheme = url.scheme?.lowercased() ?? ""

        // Внутренние схемы страницы (about:blank в iframe, blob для медиа, data:).
        if scheme == "about" || scheme == "blob" || scheme == "data" || scheme == "javascript" {
            decisionHandler(.allow)
            return
        }

        // tg://, mailto:, tel: и прочие системные схемы — отдаём iOS.
        if !isWebScheme(scheme) {
            if UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            }
            decisionHandler(.cancel)
            return
        }

        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true

        // Скачивание файлов (документы, архивы и т.п.).
        if navigationAction.shouldPerformDownload {
            if isMainFrame {
                decisionHandler(.download)
            } else {
                decisionHandler(.allow)
            }
            return
        }

        // iframe, мини-приложения и виджеты внутри страницы не трогаем.
        if !isMainFrame {
            decisionHandler(.allow)
            return
        }

        // Всё, что относится к Telegram (включая web.telegram.org), открываем внутри приложения.
        if isTelegramURL(url) {
            decisionHandler(.allow)
            return
        }

        // Внешние ссылки из переписок — в отдельном Safari-листе, чтобы не терять сессию Telegram.
        model.activeSheet = .safari(url)
        decisionHandler(.cancel)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if navigationResponse.isForMainFrame && !navigationResponse.canShowMIMEType {
            decisionHandler(.download)
        } else {
            decisionHandler(.allow)
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        model.isLoading = true
        model.errorMessage = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        model.isLoading = false
        model.progress = 1
        model.hasLoadedOnce = true
        model.errorMessage = nil
        applyForced(to: webView)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        handleFailure(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handleFailure(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        // iOS выгрузил процесс WebKit (нехватка памяти) — перезагружаем страницу.
        model.isLoading = true
        webView.reload()
    }

    private func handleFailure(_ error: Error) {
        let nsError = error as NSError

        // Отменённые переходы (внешние ссылки, новые окна) — не ошибка.
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return
        }
        // WebKit: 102 — frame load interrupted (например, при скачивании), 101 — cannot show URL.
        if nsError.domain == "WebKitErrorDomain" && (nsError.code == 102 || nsError.code == 101) {
            return
        }

        model.isLoading = false
        model.errorMessage = friendlyMessage(for: nsError)
    }

    private func friendlyMessage(for error: NSError) -> String {
        if error.domain == NSURLErrorDomain {
            switch error.code {
            case NSURLErrorNotConnectedToInternet, NSURLErrorDataNotAllowed, NSURLErrorNetworkConnectionLost:
                return "Нет подключения к интернету. Проверьте сеть и попробуйте снова."
            case NSURLErrorTimedOut:
                return "Сервер Telegram не ответил вовремя. Попробуйте ещё раз."
            case NSURLErrorCannotFindHost, NSURLErrorCannotConnectToHost, NSURLErrorDNSLookupFailed:
                return "Не удалось связаться с web.telegram.org. Проверьте интернет или включите VPN."
            case NSURLErrorSecureConnectionFailed, NSURLErrorServerCertificateUntrusted, NSURLErrorServerCertificateHasBadDate, NSURLErrorServerCertificateNotYetValid:
                return "Не удалось установить защищённое соединение с Telegram."
            default:
                break
            }
        }
        return "Не удалось загрузить Telegram. \(error.localizedDescription)"
    }

    // MARK: - WKUIDelegate

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let url = navigationAction.request.url else { return nil }
        let scheme = url.scheme?.lowercased() ?? ""

        if scheme == "about" || scheme == "blob" {
            // Служебные окна (about:blank, blob) не открываем поверх Telegram.
            return nil
        }
        if isWebScheme(scheme) {
            if isTelegramURL(url) {
                webView.load(navigationAction.request)
            } else {
                model.activeSheet = .safari(url)
            }
        } else if UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
        return nil
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        presentJSAlert(title: "СкайГрам", message: message, cancelTitle: nil, confirmTitle: "ОК") { _ in
            completionHandler()
        }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        presentJSAlert(title: "СкайГрам", message: message, cancelTitle: "Отмена", confirmTitle: "ОК") { accepted in
            completionHandler(accepted)
        }
    }

    /// Камера и микрофон для Telegram (QR-вход, фото, голосовые, звонки). Разрешение сайту выдаём только для telegram.org.
    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        if origin.host.lowercased().hasSuffix("telegram.org") {
            decisionHandler(.grant)
        } else {
            decisionHandler(.deny)
        }
    }

    private func presentJSAlert(title: String, message: String, cancelTitle: String?, confirmTitle: String?, completion: @escaping (Bool) -> Void) {
        guard model.activeSheet == nil, let host = topViewController(), !(host is UIAlertController) else {
            completion(false)
            return
        }
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        if let cancelTitle = cancelTitle {
            alert.addAction(UIAlertAction(title: cancelTitle, style: .cancel) { _ in completion(false) })
        }
        alert.addAction(UIAlertAction(title: confirmTitle ?? "ОК", style: .default) { _ in completion(true) })
        host.present(alert, animated: true)
    }

    private func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        guard let window = scene?.windows.first(where: { $0.isKeyWindow }) ?? scene?.windows.first else {
            return nil
        }
        var top = window.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }

    // MARK: - Скачивание файлов (WKDownloadDelegate)

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let fileManager = FileManager.default
        guard let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first else {
            completionHandler(nil)
            return
        }

        let downloadsDirectory = documents.appendingPathComponent("Downloads", isDirectory: true)
        try? fileManager.createDirectory(at: downloadsDirectory, withIntermediateDirectories: true)

        var name = suggestedFilename.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty {
            name = "telegram-file"
        }
        let forbidden = CharacterSet(charactersIn: "/\\:*?\"<>|\n\r\t")
        name = name.components(separatedBy: forbidden).joined(separator: "_")
        if name == "." || name == ".." {
            name = "telegram-file"
        }

        var destination = downloadsDirectory.appendingPathComponent(name)
        if fileManager.fileExists(atPath: destination.path) {
            let base = destination.deletingPathExtension().lastPathComponent
            let ext = destination.pathExtension
            var index = 2
            while fileManager.fileExists(atPath: destination.path) {
                let candidateName = ext.isEmpty ? "\(base) (\(index))" : "\(base) (\(index)).\(ext)"
                destination = downloadsDirectory.appendingPathComponent(candidateName)
                index += 1
            }
        }

        downloadDestinations[ObjectIdentifier(download)] = destination
        completionHandler(destination)
    }

    func downloadDidFinish(_ download: WKDownload) {
        let key = ObjectIdentifier(download)
        if let url = downloadDestinations.removeValue(forKey: key) {
            model.activeSheet = .share(url)
        }
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloadDestinations.removeValue(forKey: ObjectIdentifier(download))
    }
}
