import Foundation
import WebKit

/// Настройки оформления SkyGram. Ключи JSON совпадают с полями, которые ждёт skygram.js.
struct SkyGramConfig: Codable, Equatable {
    var theme: String
    var accent: String
    var bubble: String
    var chatBackground: String
    var font: String
    var radius: Double
    var glow: Bool
    var squareAvatars: Bool
    var hideStories: Bool
    var noAnimations: Bool
    var glass: Bool
    var badge: Bool

    enum CodingKeys: String, CodingKey {
        case theme
        case accent
        case bubble
        case chatBackground = "chatBg"
        case font
        case radius
        case glow
        case squareAvatars
        case hideStories
        case noAnimations
        case glass
        case badge
    }

    init() {
        theme = "sky"
        accent = "auto"
        bubble = "glass"
        chatBackground = "sky"
        font = "rounded"
        radius = 20
        glow = false
        squareAvatars = false
        hideStories = false
        noAnimations = false
        glass = false
        badge = false
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        theme = try container.decodeIfPresent(String.self, forKey: .theme) ?? "sky"
        accent = try container.decodeIfPresent(String.self, forKey: .accent) ?? "auto"
        bubble = try container.decodeIfPresent(String.self, forKey: .bubble) ?? "glass"
        chatBackground = try container.decodeIfPresent(String.self, forKey: .chatBackground) ?? "sky"
        font = try container.decodeIfPresent(String.self, forKey: .font) ?? "rounded"
        radius = try container.decodeIfPresent(Double.self, forKey: .radius) ?? 20
        glow = try container.decodeIfPresent(Bool.self, forKey: .glow) ?? false
        squareAvatars = try container.decodeIfPresent(Bool.self, forKey: .squareAvatars) ?? false
        hideStories = try container.decodeIfPresent(Bool.self, forKey: .hideStories) ?? false
        noAnimations = try container.decodeIfPresent(Bool.self, forKey: .noAnimations) ?? false
        glass = try container.decodeIfPresent(Bool.self, forKey: .glass) ?? false
        badge = try container.decodeIfPresent(Bool.self, forKey: .badge) ?? false
    }
}

/// Хранилище настроек: живёт в памяти как ObservableObject и сохраняется в UserDefaults.
final class SkyGramSettings: ObservableObject {
    static let storageKey = "skygram.config.v1"
    static let legacyStorageKey = "sabikgram.config.v1"

    @Published var config: SkyGramConfig {
        didSet {
            guard oldValue != config else { return }
            if let data = try? JSONEncoder().encode(config) {
                UserDefaults.standard.set(data, forKey: Self.storageKey)
            }
        }
    }

    init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(SkyGramConfig.self, from: data) {
            config = decoded
        } else if let legacy = defaults.data(forKey: Self.legacyStorageKey),
                  let decoded = try? JSONDecoder().decode(SkyGramConfig.self, from: legacy) {
            // Мягкая миграция со старого «Сабик Грам»: оформление сохраняется,
            // но новая тема «Скай» применяется только к новым установкам.
            config = decoded
            if let data = try? JSONEncoder().encode(decoded) {
                defaults.set(data, forKey: Self.storageKey)
            }
        } else {
            config = SkyGramConfig()
        }
    }

    /// JSON-литерал для вызова window.SkyGram.apply(...) внутри страницы.
    var jsonLiteral: String {
        guard let data = try? JSONEncoder().encode(config),
              let string = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return string
    }

    /// Акцентный цвет для нативной панели (повторяет логику JS-тем).
    var effectiveAccentHex: String {
        if config.accent != "auto" {
            return config.accent
        }
        switch config.theme {
        case "sky": return "#8fa6ff"
        case "neon": return "#ff2d95"
        case "cyber": return "#00e5ff"
        case "sunset": return "#ff7a59"
        case "matrix": return "#39ff88"
        case "midnight": return "#6ea8ff"
        case "light": return "#6c5ce7"
        default: return "#8774e1"
        }
    }

    func reset() {
        config = SkyGramConfig()
    }
}

/// Лист, который показывает RootView поверх всего (Safari для внешних ссылок или «Поделиться» для скачанных файлов).
enum ActiveSheet: Identifiable {
    case safari(URL)
    case share(URL)

    var id: String {
        switch self {
        case .safari(let url):
            return "safari-\(url.absoluteString)"
        case .share(let url):
            return "share-\(url.path)"
        }
    }
}

/// Состояние загрузки Telegram Web и нативного окружения SkyGram.
final class WebViewModel: ObservableObject {
    @Published var isLoading = true
    @Published var progress = 0.0
    @Published var hasLoadedOnce = false
    @Published var errorMessage: String?
    @Published var activeSheet: ActiveSheet?

    /// Состояние, которое присылает внедрённый skygram.js.
    @Published var isChatOpen = false
    @Published var isAuthPage = false
    @Published var unreadCount = 0

    weak var webView: WKWebView?

    let homeURL = URL(string: "https://web.telegram.org/k/")!

    func updateWebState(chatOpen: Bool, auth: Bool, unread: Int) {
        if isChatOpen != chatOpen { isChatOpen = chatOpen }
        if isAuthPage != auth { isAuthPage = auth }
        if unreadCount != unread { unreadCount = unread }
    }

    func runJS(_ script: String) {
        webView?.evaluateJavaScript(script, completionHandler: nil)
    }

    func openSection(_ section: String) {
        runJS("try { if (window.SkyGram) { window.SkyGram.openSection('\(section)'); } } catch (e) {}")
    }

    func loadHome() {
        guard let webView = webView else { return }
        errorMessage = nil
        isLoading = true
        progress = 0
        isChatOpen = false
        // До первого отчёта из skygram.js считаем, что открыт экран входа: так панель вкладок
        // не мелькнёт поверх QR-кода/входа по номеру.
        isAuthPage = true
        let request = URLRequest(url: homeURL, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 45)
        webView.load(request)
    }

    func reload() {
        errorMessage = nil
        if let webView = webView, webView.url != nil {
            isLoading = true
            webView.reload()
        } else {
            loadHome()
        }
    }
}
