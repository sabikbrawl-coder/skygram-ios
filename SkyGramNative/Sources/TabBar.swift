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
        case .chats: return "message.fill"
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
        VStack(spacing: 0) {
            Rectangle()
                .fill(palette.separator)
                .frame(height: 0.5)

            HStack(spacing: 0) {
                ForEach(SkyTab.allCases) { tab in
                    tabButton(tab)
                }
            }
            .frame(height: 49)
        }
        .background(
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                palette.tabBarBackground.opacity(palette.isLight ? 0.86 : 0.84)
            }
            .ignoresSafeArea(edges: .bottom)
        )
    }

    private func tabButton(_ tab: SkyTab) -> some View {
        let isSelected = selected == tab
        return Button {
            onSelect(tab)
        } label: {
            VStack(spacing: 2) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: tab.icon)
                        .font(.system(size: 21, weight: .regular))
                        .frame(width: 30, height: 25)

                    if tab == .chats && unread > 0 {
                        Text(unreadLabel)
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, unread > 9 ? 3.5 : 0)
                            .frame(minWidth: 16, minHeight: 16)
                            .background(Capsule().fill(Color(hex: "#FF3B30")))
                            .offset(x: 13, y: -5)
                    }
                }

                Text(tab.title)
                    .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundColor(isSelected ? palette.accent : palette.tabUnselected)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
    }
}
