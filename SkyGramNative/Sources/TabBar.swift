import SwiftUI

// MARK: - Вкладки нижней панели (как в оригинальном Telegram)

enum SkyTab: String, CaseIterable, Identifiable {
    case contacts
    case calls
    case chats
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .contacts: return "Контакты"
        case .calls: return "Звонки"
        case .chats: return "Чаты"
        case .settings: return "Настройки"
        }
    }

    var icon: String {
        switch self {
        case .contacts: return "person.2.fill"
        case .calls: return "phone.fill"
        case .chats: return "bubble.left.and.bubble.right.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

/// Классическая нижняя панель вкладок Telegram: на всю ширину экрана,
/// полупрозрачный фон с блюром, четыре вкладки и красный счётчик на «Чатах».
struct SkyTabBar: View {
    @EnvironmentObject private var settings: SkySettings

    @Binding var selected: SkyTab
    let unread: Int
    let onSelect: (SkyTab) -> Void

    private var palette: SkyPalette { settings.palette }

    private var unreadLabel: String {
        unread > 99 ? "99+" : "\(unread)"
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach([SkyTab.chats, .calls, .contacts, .settings]) { tab in
                let active = selected == tab
                Button { withAnimation(.spring(response: 0.32)) { onSelect(tab) } } label: {
                    HStack(spacing: 5) {
                        Image(systemName: tab.icon).font(.system(size: 20, weight: .bold))
                        if active {
                            Text(tab.title).font(.system(size: 16, weight: .bold, design: .rounded))
                                .lineLimit(1).minimumScaleFactor(0.65)
                        }
                        if tab == .chats && unread > 0 {
                            Text(unreadLabel).font(.system(size: 11, weight: .heavy))
                                .padding(4).background(Color.white.opacity(0.22), in: Capsule())
                        }
                    }
                    .frame(maxWidth: active ? .infinity : 53).frame(height: 48)
                    .background(active ? Color.white.opacity(0.19) : Color.clear, in: Capsule())
                    .foregroundColor(palette.isLight ? Color(hex:"#44375f") : Color(hex:"#c1cee4"))
                }.accessibilityLabel(tab.title)
            }
        }
        .padding(6)
        .background(palette.isLight ? Color(hex:"#d1bdff") : Color(hex:"#1e252e"), in: Capsule())
        .shadow(color: .black.opacity(0.14), radius: 10, y: 3)
        .padding(.horizontal, 12).padding(.vertical, 4)
    }
}
