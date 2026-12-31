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

    private let tabs: [SkyTab] = [.chats, .calls, .contacts, .settings]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var direction
    @GestureState private var finger: CGPoint?

    private var snap: Animation? {
        reduceMotion ? nil : .spring(response: 0.27, dampingFraction: 0.84)
    }

    private func position(_ point: CGPoint, width: CGFloat) -> CGFloat {
        let x = direction == .rightToLeft ? width - point.x : point.x
        return min(CGFloat(tabs.count - 1), max(0, x / max(1, width / CGFloat(tabs.count)) - 0.5))
    }

    private func commit(_ tab: SkyTab) {
        guard selected != tab else { return }
        onSelect(tab)
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                let active = selected == tab
                VStack(spacing: 5) {
                    Image(systemName: tab.icon).font(.system(size: 19))
                        .frame(width: 64, height: 32)
                        .overlay(alignment: .topTrailing) {
                            if tab == .chats && unread > 0 {
                                Text(unreadLabel).font(.system(size: 10, weight: .bold)).foregroundStyle(.white).padding(4).background(Color(hex: "#B3261E"), in: Capsule()).offset(x: 2, y: -3)
                            }
                        }
                    Text(tab.title).font(.system(size: 12, weight: active ? .bold : .medium)).lineLimit(1).minimumScaleFactor(0.78)
                }
                .frame(maxWidth: .infinity)
                .foregroundStyle(active ? palette.text : palette.secondaryText)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(tab.title)
                .accessibilityValue(tab == .chats && unread > 0 ? unreadLabel : "")
                .accessibilityAddTraits(active ? [.isButton, .isSelected] : [.isButton])
                .accessibilityAction { commit(tab) }
            }
        }
        .background {
            GeometryReader { geo in
                let width = geo.size.width
                let slot = width / CGFloat(tabs.count)
                let index = CGFloat(tabs.firstIndex(of: selected) ?? 0)
                let logical = finger.map { position($0, width: width) } ?? index
                let center = slot * (logical + 0.5)
                Capsule()
                    .fill(palette.accent.opacity(0.25))
                    .frame(width: 64, height: 32)
                    .position(x: direction == .rightToLeft ? width - center : center, y: 16)
                    .animation(finger == nil ? snap : nil, value: logical)
            }.allowsHitTesting(false)
        }
        .padding(.vertical, 11)
        .background((palette.isLight ? Color(hex:"#F3EDF7"):Color(hex:"#211F26")).ignoresSafeArea(edges:.bottom))
        .overlay {
            GeometryReader { geo in
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0, coordinateSpace: .local)
                            .updating($finger) { value, state, transaction in
                                transaction.animation = nil
                                state = value.location
                            }
                            .onEnded { value in
                                let size = geo.size
                                guard size.width > 0, value.location.y >= -40,
                                      value.location.y <= size.height + 40 else { return }
                                let target = Int(position(value.location, width: size.width).rounded())
                                commit(tabs[target])
                            }
                    )
            }.accessibilityHidden(true)
        }
    }
}