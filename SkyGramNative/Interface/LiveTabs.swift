import SwiftUI
struct MainTabsView: View {
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings

    @EnvironmentObject private var library: Library
    @State private var tab: SkyTab = .chats
    @State private var path: [Int64] = []
    @State private var showMusic = false
    @State private var showSearch = false
    @State private var creatorError: String?

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                settings.palette.listBackground.ignoresSafeArea()
                tabContent
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if path.isEmpty {
                    VStack(spacing: 0) {
                    if library.selected != nil { MiniBar(open: { showMusic = true }) }
                    SkyTabBar(
                        selected: $tab,
                        unread: service.totalUnread,
                        onSelect: { tab = $0 }
                    ) }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Int64.self) { chatId in
                ChatView(chatId: chatId)
            }
        }
        .sheet(isPresented: $showSearch) {
            SearchView(onOpen: { chatId in
                openFromSearch(chatId)
            })
        }
        .fullScreenCover(isPresented: $showMusic) {
            SkyMusicPlayerView(onClose: { showMusic = false })
        }
        .alert(
            "Не удалось открыть профиль",
            isPresented: Binding(
                get: { creatorError != nil },
                set: { if !$0 { creatorError = nil } }
            )
        ) {
            Button("Понятно", role: .cancel) { creatorError = nil }
        } message: {
            Text(creatorError ?? "")
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        switch tab {
        case .chats:
            ChatsView(
                onOpen: openChat,
                onOpenCreator: openCreator,
                onSearch: { showSearch = true },
                onMusic: { showMusic = true }
            )
        case .calls:
            CallsView()
        case .contacts:
            ContactsView(onOpen: openChat, onOpenCreator: openCreator)
        case .settings:
            SettingsView(
                onOpenCreator: openCreator,
                onOpenMusic: { showMusic = true },
                onOpenChat: openChat
            )
        }
    }

    private func openChat(_ chatId: Int64) {
        if path.last != chatId {
            path.append(chatId)
        }
    }

    private func openFromSearch(_ chatId: Int64) {
        showSearch = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            openChat(chatId)
        }
    }

    private func openCreator() {
        if let chatId = service.creatorChatId {
            openChat(chatId)
            return
        }
        service.resolvePublicChat(username: "pachadurovtg") { chatId, error in
            if let chatId {
                openFromSearch(chatId)
            } else {
                creatorError = error ?? "Не удалось найти @pachadurovtg"
            }
        }
    }
}
