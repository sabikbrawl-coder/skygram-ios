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

    var body:some View {
        HStack(spacing:0) {
            ForEach([SkyTab.chats,.calls,.contacts,.settings]) { tab in
                let active = selected == tab
                Button { withAnimation(.easeInOut(duration:0.22)) { onSelect(tab) } } label:{
                    VStack(spacing:5) {
                        Image(systemName:tab.icon).font(.system(size:19))
                            .frame(width:64,height:32)
                            .background(active ? palette.accent.opacity(0.25):Color.clear,in:Capsule())
                            .overlay(alignment:.topTrailing) {
                                if tab == .chats && unread > 0 {
                                    Text(unreadLabel).font(.system(size:10,weight:.bold)).foregroundStyle(.white).padding(4).background(Color(hex:"#B3261E"),in:Capsule()).offset(x:2,y:-3)
                                }
                            }
                        Text(tab.title).font(.system(size:12,weight:active ? .bold:.medium)).lineLimit(1).minimumScaleFactor(0.78)
                    }.frame(maxWidth:.infinity).foregroundStyle(active ? palette.text:palette.secondaryText)
                }
            }
        }.padding(.vertical,11).background((palette.isLight ? Color(hex:"#F3EDF7"):Color(hex:"#211F26")).ignoresSafeArea(edges:.bottom))
    }
}
