import SwiftUI

// MARK: - Вкладки нижней панели

enum SkyTab: String, CaseIterable, Identifiable {
    case chats
    case calls
    case contacts
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .chats: return "Чаты"
        case .calls: return "Звонки"
        case .contacts: return "Контакты"
        case .settings: return "Настройки"
        }
    }

    var icon: String {
        switch self {
        case .chats: return "message.fill"
        case .calls: return "phone.fill"
        case .contacts: return "person.2.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

/// Нижняя панель в стиле Telegram: вкладки в капсуле + круглые кнопки музыки и поиска.
struct SkyTabBar: View {
    @EnvironmentObject private var settings: SkySettings

    @Binding var selected: SkyTab
    let unread: Int
    let onSelect: (SkyTab) -> Void
    let onSearch: () -> Void
    let onMusic: () -> Void

    private var palette: SkyPalette { settings.palette }

    private var unreadLabel: String {
        unread > 99 ? "99+" : "\(unread)"
    }

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 2) {
                ForEach(SkyTab.allCases) { tab in
                    tabButton(tab)
                }
            }
            .padding(4)
            .background(Capsule().fill(palette.barBackground))
            .overlay(Capsule().strokeBorder(palette.separator, lineWidth: 0.5))
            .shadow(color: Color.black.opacity(palette.isLight ? 0.14 : 0.38), radius: 16, x: 0, y: 6)

            circleButton(icon: "music.note", label: "Музыка SkyGram", action: onMusic)
            circleButton(icon: "magnifyingglass", label: "Поиск", action: onSearch)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }

    private func tabButton(_ tab: SkyTab) -> some View {
        let isSelected = selected == tab
        return Button {
            onSelect(tab)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: tab.icon)
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 20, height: 20)

                if isSelected {
                    Text(tab.title)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                        .fixedSize(horizontal: true, vertical: false)
                }

                if tab == .chats && unread > 0 {
                    Text(unreadLabel)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, unread > 9 ? 4 : 0)
                        .frame(minWidth: 18, minHeight: 18)
                        .background(Capsule().fill(Color(hex: "#FF3B30")))
                }
            }
            .foregroundColor(isSelected ? palette.accent : palette.tabUnselected)
            .padding(.horizontal, isSelected ? 9 : 8)
            .frame(height: 38)
            .background(
                Capsule().fill(isSelected ? palette.accent.opacity(palette.isLight ? 0.12 : 0.18) : Color.clear)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
    }

    private func circleButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .background(Circle().fill(palette.accent))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.5))
                .shadow(color: palette.accent.opacity(0.32), radius: 10, x: 0, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
