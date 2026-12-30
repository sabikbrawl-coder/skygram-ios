import SwiftUI

// MARK: - Экран чатов в стиле Telegram

struct ChatsView: View {
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings

    let onOpen: (Int64) -> Void
    let onOpenCreator: () -> Void
    let onSearch: () -> Void
    let onMusic: () -> Void

    private var palette: SkyPalette { settings.palette }

    var body: some View {
        ZStack {
            palette.listBackground.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    topBar
                    creatorRow
                    Rectangle()
                        .fill(palette.separator)
                        .frame(height: 0.5)
                        .padding(.leading, 82)

                    if !service.chatsLoaded && service.chats.isEmpty {
                        loadingState
                    } else if service.chats.isEmpty {
                        emptyState
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(service.chats) { chat in
                                ChatRow(chat: chat) {
                                    onOpen(chat.id)
                                }
                                Rectangle()
                                    .fill(palette.separator)
                                    .frame(height: 0.5)
                                    .padding(.leading, 82)
                            }
                        }
                    }
                }
                .padding(.bottom, 26)
            }
            .refreshable {
                service.refreshChats()
            }
        }
    }

    private var statusColor: Color {
        switch service.connection {
        case .ready: return palette.success
        case .connecting, .updating: return palette.warning
        case .waiting: return palette.danger
        }
    }

    // MARK: Шапка

    private var topBar: some View {
        HStack(alignment: .center, spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                Label("SkyGram", systemImage: "wind")
                    .font(.system(size: 27, weight: .heavy, design: .rounded))
                    .foregroundColor(palette.text)
                HStack(spacing: 5) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 7, height: 7)
                    Text("СкайГрам · \(service.connection.label)")
                        .font(.system(size: 12.5, weight: .regular))
                        .foregroundColor(palette.secondaryText)
                }
            }
            Spacer(minLength: 0)
            Button { service.ghostMode.toggle() } label: {
                Image(systemName: service.ghostMode ? "eye.slash.fill" : "eye")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(service.ghostMode ? palette.accent : palette.secondaryText)
                    .frame(width: 38, height: 42)
            }.accessibilityLabel("Режим призрака")
             .accessibilityValue(service.ghostMode ? "Включён" : "Выключен")
            Button(action: onMusic) {
                Image(systemName: "music.note")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(palette.accent)
                    .frame(width: 38, height: 38)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Музыка SkyGram")
            Button(action: onSearch) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(palette.accent)
                    .frame(width: 38, height: 38)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Поиск")
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 6)
    }

    // MARK: Создатель SkyGram (как закреплённый чат)

    private var creatorRow: some View {
        Button(action: onOpenCreator) {
            HStack(spacing: 12) {
                ZStack(alignment: .bottomTrailing) {
                    AvatarView(fileId: service.creatorAvatarFileId, title: "Пача", size: 54)
                    VerifiedBadge(size: 17)
                        .offset(x: 3, y: 3)
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Text("@pachadurovtg")
                            .font(.system(size: 16.5, weight: .semibold))
                            .foregroundColor(palette.text)
                            .lineLimit(1)
                        VerifiedBadge(size: 14)
                        Spacer(minLength: 4)
                        CreatorPill()
                    }
                    Text("Автор и создатель SkyGram — нажмите, чтобы открыть профиль")
                        .font(.system(size: 14, weight: .regular))
                        .foregroundColor(palette.secondaryText)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(palette.listBackground)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Создатель SkyGram — открыть профиль @pachadurovtg")
    }

    // MARK: Состояния

    private var loadingState: some View {
        HStack(spacing: 10) {
            ProgressView()
                .tint(palette.secondaryText)
            Text("Загружаем чаты…")
                .font(.system(size: 15, weight: .regular))
                .foregroundColor(palette.secondaryText)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
    }

    private var emptyState: some View {
        VStack(spacing: 9) {
            Image(systemName: "message")
                .font(.system(size: 40, weight: .regular))
                .foregroundColor(palette.secondaryText)
            Text("Чатов пока нет")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(palette.text)
            Text("Начните переписку с создателем SkyGram или найдите собеседника через поиск (лупа внизу справа).")
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onOpenCreator) {
                Text("Открыть @pachadurovtg")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .frame(height: 40)
                    .background(Capsule().fill(palette.accent))
            }
            .buttonStyle(.plain)
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 28)
        .padding(.top, 56)
    }
}

// MARK: - Строка чата в стиле Telegram

struct ChatRow: View {
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings

    let chat: SkyChat
    let action: () -> Void

    private var palette: SkyPalette { settings.palette }

    private var previewText: String {
        guard let last = chat.lastMessage else { return "Нет сообщений" }
        return (last.isOutgoing ? "Вы: " : "") + last.text
    }

    private var dateText: String {
        SkyFormat.listDate(chat.lastMessage?.date ?? 0)
    }

    private var unreadText: String {
        chat.unreadCount > 99 ? "99+" : "\(chat.unreadCount)"
    }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 12) {
                AvatarView(fileId: chat.photoFileId, title: chat.title, size: 54)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(chat.title)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(palette.text)
                            .lineLimit(1)
                        if service.isCreator(chat: chat) {
                            VerifiedBadge(size: 14)
                        }
                        Spacer(minLength: 4)
                        if chat.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(palette.secondaryText)
                                .rotationEffect(.degrees(45))
                        }
                        Text(dateText)
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundColor(palette.secondaryText)
                    }

                    HStack(alignment: .top, spacing: 6) {
                        Text(previewText)
                            .font(.system(size: 15, weight: .regular))
                            .foregroundColor(palette.secondaryText)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 4)
                        if chat.unreadCount > 0 {
                            Text(unreadText)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 6)
                                .frame(minWidth: 22, minHeight: 22)
                                .background(Capsule().fill(palette.unreadBadge))
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(palette.listBackground)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
