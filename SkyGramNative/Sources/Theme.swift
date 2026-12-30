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
            return [Color(hex: "#0B121A"), Color(hex: "#101C25"), Color(hex: "#1F3042")]
        case .day:
            return [Color(hex: "#DCE7F1"), Color(hex: "#EAF1F7"), Color(hex: "#F4F8FB")]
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
        case .day: return Color(hex: "#00766F")
        case .night, .black: return Color(hex: "#52EBC9")
        }
    }

    var link: Color {
        switch theme {
        case .day: return Color(hex: "#00766F")
        case .night, .black: return Color(hex: "#78EAD6")
        }
    }

    // Фоны
    var listBackground: Color {
        switch theme {
        case .night: return Color(hex: "#101C25")
        case .black: return Color(hex: "#0F0F0F")
        case .day: return Color.white
        }
    }

    var groupedBackground: Color {
        switch theme {
        case .night: return Color(hex: "#0B121A")
        case .black: return Color.black
        case .day: return Color(hex: "#EFEFF4")
        }
    }

    var cellBackground: Color {
        switch theme {
        case .night: return Color(hex: "#182831")
        case .black: return Color(hex: "#1C1C1E")
        case .day: return Color.white
        }
    }

    var barBackground: Color {
        switch theme {
        case .night: return Color(hex: "#182831")
        case .black: return Color(hex: "#151515")
        case .day: return Color(hex: "#F7F7F7")
        }
    }

    var tabBarBackground: Color {
        switch theme {
        case .night: return Color(hex: "#101C25")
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
        case .night, .black: return Color(hex: "#0B121A").opacity(0.85)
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
        case .night: return Color(hex: "#182533")
        case .black: return Color(hex: "#26262A")
        case .day: return Color.white
        }
    }

    var outgoingBubble: Color {
        switch theme {
        case .night, .black: return Color(hex: "#155A59")
        case .day: return Color(hex: "#E1FFC7")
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

// MARK: - Фон чата (обои в стиле Telegram)

struct SkyBackground: View {
    @EnvironmentObject private var settings: SkySettings

    var body: some View {
        let palette = settings.palette
        GeometryReader { geo in
            ZStack {
                LinearGradient(
                    colors: settings.theme.chatBackground,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                Circle()
                    .fill(palette.accent.opacity(palette.isLight ? 0.10 : 0.16))
                    .frame(width: geo.size.width * 1.10, height: geo.size.width * 1.10)
                    .blur(radius: 95)
                    .offset(x: -geo.size.width * 0.28, y: -geo.size.height * 0.30)

                Circle()
                    .fill(Color.white.opacity(palette.isLight ? 0.35 : 0.06))
                    .frame(width: geo.size.width * 0.95, height: geo.size.width * 0.95)
                    .blur(radius: 90)
                    .offset(x: geo.size.width * 0.32, y: geo.size.height * 0.22)
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - Логотип и фирменные элементы

/// Логотип SkyGram в стиле бумажного самолётика Telegram.
struct BrandMark: View {
    var size: CGFloat = 72

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#37BBFE"), Color(hex: "#1D93D2"), Color(hex: "#007DBB")],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            Image(systemName: "paperplane.fill")
                .font(.system(size: size * 0.46, weight: .bold))
                .foregroundColor(.white)
                .rotationEffect(.degrees(-10))
                .offset(x: -size * 0.02, y: size * 0.01)
                .shadow(color: Color.black.opacity(0.18), radius: size * 0.03, x: 0, y: size * 0.02)
        }
        .frame(width: size, height: size)
        .shadow(color: Color(hex: "#007DBB").opacity(0.28), radius: size * 0.12, x: 0, y: size * 0.06)
    }
}

struct VerifiedBadge: View {
    var size: CGFloat = 16

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#59B8FF"), Color(hex: "#1E88E5")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Image(systemName: "checkmark")
                .font(.system(size: size * 0.50, weight: .black))
                .foregroundColor(.white)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Подтверждён")
    }
}

struct CreatorPill: View {
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 10, weight: .bold))
            Text("Создатель SkyGram")
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundColor(.white)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            LinearGradient(
                colors: [Color(hex: "#3EA6FF"), Color(hex: "#1F7AE0")],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
        .clipShape(Capsule())
    }
}

/// Круглая иконка-кнопка в стиле навигационных кнопок Telegram.
struct SkyIconButton: View {
    @EnvironmentObject private var settings: SkySettings

    let icon: String
    let label: String
    var size: CGFloat = 36
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(settings.palette.accent)
                .frame(width: size, height: size)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - Аватар

struct AvatarView: View {
    @EnvironmentObject private var service: TelegramService

    let fileId: Int?
    let title: String
    var size: CGFloat = 52

    private let gradients: [[Color]] = [
        [Color(hex: "#78EAD6"), Color(hex: "#2A7FD4")],
        [Color(hex: "#FFB56B"), Color(hex: "#E8792B")],
        [Color(hex: "#7FD98A"), Color(hex: "#3FA152")],
        [Color(hex: "#C79BFF"), Color(hex: "#8B5CD6")],
        [Color(hex: "#FF9AA8"), Color(hex: "#E05A72")],
        [Color(hex: "#6BD5D0"), Color(hex: "#2E9E9A")],
        [Color(hex: "#F7C948"), Color(hex: "#D69A1B")]
    ]

    private var initials: String {
        SkyFormat.initials(title)
    }

    private var gradient: LinearGradient {
        let sum = title.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        let colors = gradients[abs(sum) % gradients.count]
        return LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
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
                    .font(.system(size: size * 0.40, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Color.black.opacity(0.06), lineWidth: 0.5))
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

    private static let weekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "EE"
        return f
    }()

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "d MMMM"
        return f
    }()

    private static let dayYearFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "d MMMM yyyy"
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
        if calendar.isDateInYesterday(date) { return "вчера" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: Date())).day ?? 99
        if days >= 0 && days < 7 {
            return weekdayFormatter.string(from: date)
        }
        return listDateFormatter.string(from: date)
    }

    static func dayHeader(_ timestamp: Int) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Сегодня" }
        if calendar.isDateInYesterday(date) { return "Вчера" }
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: Date())
        return sameYear ? dayFormatter.string(from: date) : dayYearFormatter.string(from: date)
    }

    /// Дата удаления сообщения для архива: «Сегодня, 12:30», «Вчера, 12:30» или «27.12.26, 12:30».
    static func deletedStamp(_ date: Date) -> String {
        let timestamp = Int(date.timeIntervalSince1970)
        let calendar = Calendar.current
        let clock = time(timestamp)
        if calendar.isDateInToday(date) { return "Сегодня, \(clock)" }
        if calendar.isDateInYesterday(date) { return "Вчера, \(clock)" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "dd.MM.yy, HH:mm"
        return formatter.string(from: date)
    }

    static func fullDate(_ timestamp: Int) -> String {
        guard timestamp > 0 else { return "" }
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "d MMMM yyyy, HH:mm"
        return formatter.string(from: date)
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
        return formatter.string(fromByteCount: bytes)
    }
}
