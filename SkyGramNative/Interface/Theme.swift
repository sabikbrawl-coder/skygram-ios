import SwiftUI
import UIKit

// MARK: - Цвета

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r, g, b: Double
        if cleaned.count == 6 {
            r = Double((value & 0xFF0000) >> 16) / 255.0
            g = Double((value & 0x00FF00) >> 8) / 255.0
            b = Double(value & 0x0000FF) / 255.0
        } else {
            r = 0.5; g = 0.6; b = 0.95
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1.0)
    }
}

// MARK: - Темы в стиле оригинального Telegram

enum SkyThemePreset: String, CaseIterable, Identifiable {
    case night
    case day
    case black

    var id: String { rawValue }

    var title: String {
        switch self {
        case .night: return "Ночь"
        case .day: return "День"
        case .black: return "Чёрная"
        }
    }

    var subtitle: String {
        switch self {
        case .night: return "тёмно-синяя"
        case .day: return "светлая"
        case .black: return "AMOLED"
        }
    }

    var isLight: Bool { self == .day }

    var chatBackground: [Color] {
        switch self {
        case .night:
            return [Color(hex: "#141218"), Color(hex: "#151218"), Color(hex: "#2B2338")]
        case .day:
            return [Color(hex: "#F1E8FF"), Color(hex: "#F9F4FF"), Color(hex: "#FFFBFE")]
        case .black:
            return [Color(hex: "#000000"), Color(hex: "#0A0D12"), Color(hex: "#121A24")]
        }
    }
}

struct SkyPalette {
    let theme: SkyThemePreset

    var isLight: Bool { theme.isLight }

    // Акцент
    var accent: Color {
        switch theme {
        case .day: return Color(hex: "#6750A4")
        case .night, .black: return Color(hex: "#CFBCFF")
        }
    }

    var link: Color {
        switch theme {
        case .day: return Color(hex: "#6750A4")
        case .night, .black: return Color(hex: "#78EAD6")
        }
    }

    // Фоны
    var listBackground: Color {
        switch theme {
        case .night: return Color(hex: "#151218")
        case .black: return Color(hex: "#0F0F0F")
        case .day: return Color(hex: "#FFFBFE")
        }
    }

    var groupedBackground: Color {
        switch theme {
        case .night: return Color(hex: "#141218")
        case .black: return Color.black
        case .day: return Color(hex: "#F6F2FA")
        }
    }

    var cellBackground: Color {
        switch theme {
        case .night: return Color(hex: "#241F2B")
        case .black: return Color(hex: "#1C1C1E")
        case .day: return Color(hex: "#FFFBFE")
        }
    }

    var barBackground: Color {
        switch theme {
        case .night: return Color(hex: "#241F2B")
        case .black: return Color(hex: "#151515")
        case .day: return Color(hex: "#F7F7F7")
        }
    }

    var tabBarBackground: Color {
        switch theme {
        case .night: return Color(hex: "#151218")
        case .black: return Color(hex: "#0F0F0F")
        case .day: return Color(hex: "#F7F7F7")
        }
    }

    var fieldBackground: Color {
        switch theme {
        case .night, .black: return Color.white.opacity(0.10)
        case .day: return Color.black.opacity(0.06)
        }
    }

    var searchFieldBackground: Color {
        switch theme {
        case .night, .black: return Color(hex: "#141218").opacity(0.85)
        case .day: return Color(hex: "#E9E9EE")
        }
    }

    // Текст
    var text: Color { isLight ? Color.black : Color.white }

    var secondaryText: Color {
        switch theme {
        case .night: return Color(hex: "#8A9AA9")
        case .black: return Color(hex: "#8E8E93")
        case .day: return Color(hex: "#8E8E93")
        }
    }

    var separator: Color { isLight ? Color.black.opacity(0.12) : Color.white.opacity(0.10) }

    // Пузыри сообщений
    var incomingBubble: Color {
        switch theme {
        case .night: return Color(hex: "#302D38")
        case .black: return Color(hex: "#26262A")
        case .day: return Color(hex: "#FFFBFE")
        }
    }

    var outgoingBubble: Color {
        switch theme {
        case .night, .black: return Color(hex: "#514079")
        case .day: return Color(hex: "#EADDFF")
        }
    }

    var incomingText: Color { isLight ? Color.black : Color.white }
    var outgoingText: Color { isLight ? Color.black : Color.white }
    var incomingMeta: Color { isLight ? Color(hex: "#8E8E93") : Color.white.opacity(0.55) }
    var outgoingMeta: Color { isLight ? Color(hex: "#4FAE4E") : Color.white.opacity(0.62) }

    // Служебные
    var danger: Color {
        switch theme {
        case .day: return Color(hex: "#FF3B30")
        case .night, .black: return Color(hex: "#FF6961")
        }
    }

    var success: Color {
        switch theme {
        case .day: return Color(hex: "#34C759")
        case .night, .black: return Color(hex: "#3FE0C5")
        }
    }

    var warning: Color { Color(hex: "#FFCC00") }

    var unreadBadge: Color { accent }
    var tabSelected: Color { accent }
    var tabUnselected: Color { secondaryText }

    var dayHeaderBackground: Color {
        switch theme {
        case .day: return Color.black.opacity(0.08)
        case .night, .black: return Color.black.opacity(0.38)
        }
    }

    var dayHeaderText: Color {
        switch theme {
        case .day: return Color(hex: "#3A3A3C")
        case .night, .black: return Color.white.opacity(0.92)
        }
    }
}

// MARK: - Настройки приложения

final class SkySettings: ObservableObject {
    @Published var theme: SkyThemePreset { didSet { save() } }
    @Published var largeText: Bool { didSet { save() } }
    /// Просмотр удалённых сообщений: хранить уже загруженные сообщения, удалённые в Telegram, и показывать их в чате с пометкой «Удалено».
    @Published var ghostMode: Bool { didSet { save() } }

    private let defaults = UserDefaults.standard

    init() {
        theme = SkyThemePreset(rawValue: defaults.string(forKey: "skygram.native.tg.theme") ?? "") ?? .night
        largeText = defaults.object(forKey: "skygram.native.largeText") as? Bool ?? false
        if defaults.object(forKey: "skygram.native.ghostMode") == nil {
            ghostMode = true
        } else {
            ghostMode = defaults.bool(forKey: "skygram.native.ghostMode")
        }
    }

    private func save() {
        defaults.set(theme.rawValue, forKey: "skygram.native.tg.theme")
        defaults.set(largeText, forKey: "skygram.native.largeText")
        defaults.set(ghostMode, forKey: "skygram.native.ghostMode")
    }

    var palette: SkyPalette { SkyPalette(theme: theme) }
}


