import SwiftUI

@main
struct SkyGramNativeApp: App {
    @StateObject private var settings = SkySettings()
    @StateObject private var service = TelegramService()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                .environmentObject(service)
                .preferredColorScheme(settings.theme == .day ? .light : .dark)
                .tint(settings.palette.accent)
        }
    }
}

// MARK: - Корневой экран

struct RootView: View {
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        content
            .task {
                service.start()
            }
            .onChange(of: scenePhase) { phase in
                if phase == .active {
                    service.handleBecameActive()
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        switch service.authStage {
        case .ready:
            MainTabsView()
        case .starting, .closed:
            LaunchLoadingView()
        case .loggingOut:
            LaunchLoadingView(text: "Выходим из аккаунта…")
        default:
            AuthFlowView()
        }
    }
}

struct LaunchLoadingView: View {
    @EnvironmentObject private var settings: SkySettings
    var text: String = "Подключаем TDLib…"

    var body: some View {
        let palette = settings.palette
        ZStack {
            SkyBackground()
            VStack(spacing: 16) {
                BrandMark(size: 96)
                Text("СкайГрам")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(palette.text)
                Text("нативный клиент Telegram")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundColor(palette.secondaryText)
                HStack(spacing: 9) {
                    ProgressView()
                        .tint(palette.secondaryText)
                    Text(text)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundColor(palette.secondaryText)
                }
                .padding(.top, 10)
            }
            .padding(24)
        }
    }
}

// MARK: - Основные вкладки

struct MainTabsView: View {
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings

    @State private var tab: SkyTab = .chats
    @State private var path: [Int64] = []
    @State private var showMusic = false
    @State private var showSearch = false
    @State private var creatorError: String?

    var body: some View {
        NavigationStack(path: $path) {
            ZStack(alignment: .bottom) {
                settings.palette.listBackground.ignoresSafeArea()
                tabContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                if path.isEmpty {
                    SkyTabBar(
                        selected: $tab,
                        unread: service.totalUnread,
                        onSelect: { tab = $0 },
                        onSearch: { showSearch = true },
                        onMusic: { showMusic = true }
                    )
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
            ChatsView(onOpen: openChat, onOpenCreator: openCreator)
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
