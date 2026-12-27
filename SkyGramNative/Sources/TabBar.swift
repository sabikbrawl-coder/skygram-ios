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
        case .chats: return "bubble.left.and.bubble.right.fill"
        case .calls: return "phone.fill"
        case .contacts: return "person.2.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

/// Плавающая нижняя панель в стиле референса: капсула с вкладками + круглые кнопки музыки и поиска.
struct SkyTabBar: View {
    @Binding var selected: SkyTab
    let unread: Int
    let onSelect: (SkyTab) -> Void
    let onSearch: () -> Void
    let onMusic: () -> Void

    private var unreadLabel: String {
        unread > 99 ? "99+" : "\(unread)"
    }

    var body: some View {
        HStack(spacing: 6) {
            HStack(spacing: 2) {
                ForEach(SkyTab.allCases) { tab in
                    tabButton(tab)
                }
            }
            .padding(5)
            .background(Capsule().fill(Color(hex: "#0b1025").opacity(0.94)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.10), lineWidth: 1))
            .shadow(color: Color.black.opacity(0.42), radius: 20, x: 0, y: 9)

            circleButton(icon: "music.note", label: "Музыка SkyGram", action: onMusic)
            circleButton(icon: "magnifyingglass", label: "Поиск", action: onSearch)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
    }

    private func tabButton(_ tab: SkyTab) -> some View {
        let isSelected = selected == tab
        return Button {
            onSelect(tab)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: tab.icon)
                    .font(.system(size: 15, weight: .bold))
                    .frame(width: 20, height: 20)

                if isSelected {
                    Text(tab.title)
                        .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                        .fixedSize(horizontal: true, vertical: false)
                }

                if tab == .chats && isSelected && unread > 0 {
                    Text(unreadLabel)
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, unread > 9 ? 5 : 0)
                        .frame(minWidth: 21, minHeight: 21)
                        .background(Capsule().fill(Color(hex: "#2b2b7c")))
                }
            }
            .foregroundColor(isSelected ? Color(hex: "#1a1645") : Color(hex: "#c9c6ee"))
            .padding(.horizontal, isSelected ? 9 : 8)
            .frame(height: 38)
            .background(
                Capsule()
                    .fill(
                        isSelected
                            ? LinearGradient(
                                colors: [Color(hex: "#d6d1ff"), Color(hex: "#b2abff")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            : LinearGradient(colors: [Color.clear, Color.clear], startPoint: .top, endPoint: .bottom)
                    )
            )
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(isSelected ? 0.40 : 0.0), lineWidth: 1)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
    }

    private func circleButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 42, height: 42)
                .background(
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#9c97f2"), Color(hex: "#6c67d6")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                .shadow(color: Color(hex: "#5a55c8").opacity(0.5), radius: 12, x: 0, y: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
