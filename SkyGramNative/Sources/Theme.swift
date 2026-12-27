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

// MARK: - Настройки оформления

enum SkyThemePreset: String, CaseIterable, Identifiable {
    case sky
    case midnight
    case ice

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sky: return "Скай"
        case .midnight: return "Полночь"
        case .ice: return "Лёд"
        }
    }

    var background: [Color] {
        switch self {
        case .sky:
            return [Color(hex: "#4E67E3"), Color(hex: "#5C78F0"), Color(hex: "#91A8FF")]
        case .midnight:
            return [Color(hex: "#0A0F2B"), Color(hex: "#1A2260"), Color(hex: "#354096")]
        case .ice:
            return [Color(hex: "#254B7C"), Color(hex: "#3C78B4"), Color(hex: "#84C3E4")]
        }
    }

    var outgoingEnd: Color {
        switch self {
        case .sky: return Color(hex: "#5A73E8")
        case .midnight: return Color(hex: "#3948B4")
        case .ice: return Color(hex: "#2E7AA6")
        }
    }

    var backgroundGlow: Color {
        switch self {
        case .sky: return Color(hex: "#B6C6FF")
        case .midnight: return Color(hex: "#6B7DFF")
        case .ice: return Color(hex: "#C9EFFF")
        }
    }
}

enum SkyAccentOption: String, CaseIterable, Identifiable {
    case mint
    case sky
    case lavender
    case coral
    case gold

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mint: return "Мята"
        case .sky: return "Небо"
        case .lavender: return "Лаванда"
        case .coral: return "Коралл"
        case .gold: return "Золото"
        }
    }

    var hex: String {
        switch self {
        case .mint: return "#3FE0C5"
        case .sky: return "#74AEFF"
        case .lavender: return "#B5A2FF"
        case .coral: return "#FF8C9E"
        case .gold: return "#FFD166"
        }
    }

    var color: Color { Color(hex: hex) }
}

enum SkyBubbleStyle: String, CaseIterable, Identifiable {
    case glass
    case solid
    case outline

    var id: String { rawValue }

    var title: String {
        switch self {
        case .glass: return "Стекло"
        case .solid: return "Плотные"
        case .outline: return "Контур"
        }
    }
}

struct SkyPalette {
    let theme: SkyThemePreset
    let accent: Color

    var outgoingGradient: LinearGradient {
        LinearGradient(
            colors: [Color(hex: "#2E43BE"), theme.outgoingEnd, accent.opacity(0.90)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var card: Color { theme == .ice ? Color.white.opacity(0.18) : Color.white.opacity(0.12) }
    var cardStrong: Color { Color(hex: "#0B1230").opacity(0.86) }
    var tabBar: Color { Color(hex: "#080E2A").opacity(0.95) }
    var incoming: Color { theme == .ice ? Color.white.opacity(0.24) : Color.white.opacity(0.15) }
    var field: Color { Color.black.opacity(0.22) }
}

final class SkySettings: ObservableObject {
    @Published var theme: SkyThemePreset { didSet { save() } }
    @Published var accent: SkyAccentOption { didSet { save() } }
    @Published var bubbleStyle: SkyBubbleStyle { didSet { save() } }
    @Published var squareAvatars: Bool { didSet { save() } }
    @Published var largeText: Bool { didSet { save() } }

    private let defaults = UserDefaults.standard

    init() {
        theme = SkyThemePreset(rawValue: defaults.string(forKey: "skygram.native.theme") ?? "") ?? .sky
        accent = SkyAccentOption(rawValue: defaults.string(forKey: "skygram.native.accent") ?? "") ?? .mint
        bubbleStyle = SkyBubbleStyle(rawValue: defaults.string(forKey: "skygram.native.bubble") ?? "") ?? .glass
        squareAvatars = defaults.object(forKey: "skygram.native.squareAvatars") as? Bool ?? false
        largeText = defaults.object(forKey: "skygram.native.largeText") as? Bool ?? false
    }

    private func save() {
        defaults.set(theme.rawValue, forKey: "skygram.native.theme")
        defaults.set(accent.rawValue, forKey: "skygram.native.accent")
        defaults.set(bubbleStyle.rawValue, forKey: "skygram.native.bubble")
        defaults.set(squareAvatars, forKey: "skygram.native.squareAvatars")
        defaults.set(largeText, forKey: "skygram.native.largeText")
    }

    var palette: SkyPalette { SkyPalette(theme: theme, accent: accent.color) }
}

// MARK: - Фон и фирменные элементы

struct SkyBackground: View {
    @EnvironmentObject private var settings: SkySettings

    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(
                    colors: settings.theme.background,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                Circle()
                    .fill(settings.theme.backgroundGlow.opacity(0.30))
                    .frame(width: geo.size.width * 1.15, height: geo.size.width * 1.15)
                    .blur(radius: 90)
                    .offset(x: -geo.size.width * 0.30, y: -geo.size.height * 0.30)

                Circle()
                    .fill(Color.white.opacity(0.10))
                    .frame(width: geo.size.width * 0.95, height: geo.size.width * 0.95)
                    .blur(radius: 85)
                    .offset(x: geo.size.width * 0.34, y: geo.size.height * 0.20)

                Circle()
                    .fill(Color(hex: "#131E63").opacity(0.42))
                    .frame(width: geo.size.width * 1.05, height: geo.size.width * 1.05)
                    .blur(radius: 105)
                    .offset(x: geo.size.width * 0.10, y: geo.size.height * 0.46)
            }
        }
        .ignoresSafeArea()
    }
}

struct BrandMark: View {
    var size: CGFloat = 72

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#B1C7FF"), Color(hex: "#6F8EFF"), Color(hex: "#3A50D0")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .fill(Color.white.opacity(0.20))
                .frame(width: size * 0.56, height: size * 0.56)
                .offset(x: size * 0.22, y: -size * 0.26)
                .blur(radius: size * 0.08)

            Image(systemName: "paperplane.fill")
                .font(.system(size: size * 0.43, weight: .bold))
                .foregroundColor(.white)
                .rotationEffect(.degrees(-10))
                .shadow(color: Color(hex: "#1B2A82").opacity(0.55), radius: size * 0.06, x: 0, y: size * 0.04)
        }
        .frame(width: size, height: size)
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .strokeBorder(Color.white.opacity(0.32), lineWidth: max(1, size * 0.012))
        )
        .shadow(color: Color(hex: "#1B2A82").opacity(0.45), radius: size * 0.20, x: 0, y: size * 0.10)
    }
}

struct VerifiedBadge: View {
    var size: CGFloat = 16

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#A7DCFF"), Color(hex: "#4A88FF")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Image(systemName: "checkmark")
                .font(.system(size: size * 0.52, weight: .black))
                .foregroundColor(.white)
        }
        .frame(width: size, height: size)
        .overlay(Circle().strokeBorder(Color.white.opacity(0.38), lineWidth: max(0.7, size * 0.05)))
        .accessibilityLabel("Подтверждён")
    }
}

struct CreatorPill: View {
    @EnvironmentObject private var settings: SkySettings

    var body: some View {
        HStack(spacing: 6) {
            VerifiedBadge(size: 15)
            Text("Создатель SkyGram")
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [settings.accent.color.opacity(0.42), Color.white.opacity(0.13)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
        )
        .overlay(Capsule().strokeBorder(settings.accent.color.opacity(0.82), lineWidth: 1))
    }
}

struct GlassCardModifier: ViewModifier {
    @EnvironmentObject private var settings: SkySettings
    let radius: CGFloat
    let strong: Bool

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(strong ? settings.palette.cardStrong : settings.palette.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
            )
    }
}

extension View {
    func glassCard(radius: CGFloat = 24, strong: Bool = false) -> some View {
        modifier(GlassCardModifier(radius: radius, strong: strong))
    }
}

struct RoundIconButton: View {
    let icon: String
    let label: String
    var size: CGFloat = 42
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.40, weight: .bold))
                .foregroundColor(.white)
                .frame(width: size, height: size)
                .background(Circle().fill(Color.white.opacity(0.14)))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct AvatarView: View {
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings

    let fileId: Int?
    let title: String
    var size: CGFloat = 52

    private let gradients: [[Color]] = [
        [Color(hex: "#7D9BFF"), Color(hex: "#4A61D8")],
        [Color(hex: "#69D8D0"), Color(hex: "#2F8DA6")],
        [Color(hex: "#C0A5FF"), Color(hex: "#7558D6")],
        [Color(hex: "#FFB39E"), Color(hex: "#E66C82")],
        [Color(hex: "#FFD982"), Color(hex: "#D69A3D")],
        [Color(hex: "#9BE0B0"), Color(hex: "#3D9C74")]
    ]

    private var cornerRadius: CGFloat {
        settings.squareAvatars ? max(12, size * 0.28) : size / 2
    }

    private var initials: String {
        SkyFormat.initials(title)
    }

    private var gradient: LinearGradient {
        let sum = title.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        let colors = gradients[abs(sum) % gradients.count]
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var body: some View {
        ZStack {
            if let fileId,
               let path = service.filePaths[fileId],
               let image = UIImage(contentsOfFile: path) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
            } else {
                gradient
                Text(initials)
                    .font(.system(size: size * 0.36, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.20), lineWidth: 1)
        )
        .task(id: fileId) {
            if let fileId {
                service.requestFile(fileId: fileId)
            }
        }
    }
}

// MARK: - Форматирование

enum SkyFormat {
    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "HH:mm"
        return f
    }()

    private static let listDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "dd.MM.yy"
        return f
    }()

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "d MMMM"
        return f
    }()

    static func time(_ timestamp: Int) -> String {
        guard timestamp > 0 else { return "" }
        return timeFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(timestamp)))
    }

    static func listDate(_ timestamp: Int) -> String {
        guard timestamp > 0 else { return "" }
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return time(timestamp) }
        if calendar.isDateInYesterday(date) { return "Вчера" }
        return listDateFormatter.string(from: date)
    }

    static func dayHeader(_ timestamp: Int) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Сегодня" }
        if calendar.isDateInYesterday(date) { return "Вчера" }
        return dayFormatter.string(from: date)
    }

    static func duration(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    static func initials(_ title: String) -> String {
        let words = title
            .replacingOccurrences(of: "@", with: "")
            .split(whereSeparator: { $0 == " " || $0 == "_" || $0 == "." || $0 == "-" })
            .prefix(2)
        let letters = words.compactMap { $0.first }.map { String($0).uppercased() }.joined()
        return letters.isEmpty ? "S" : letters
    }

    static func fileSize(_ bytes: Int64) -> String {
        if bytes <= 0 { return "" }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        formatter.locale = Locale(identifier: "ru_RU")
        return formatter.string(fromByteCount: bytes)
    }
}
