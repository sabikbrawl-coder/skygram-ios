import SwiftUI

// MARK: - Экран чатов

struct ChatsView: View {
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings

    let onOpen: (Int64) -> Void
    let onOpenCreator: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                topBar
                creatorBanner
                listHeader

                if !service.chatsLoaded && service.chats.isEmpty {
                    loadingCard
                } else if service.chats.isEmpty {
                    emptyCard
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(service.chats) { chat in
                            ChatRow(chat: chat) {
                                onOpen(chat.id)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 122)
        }
        .refreshable {
            service.refreshChats()
        }
    }

    private var statusColor: Color {
        switch service.connection {
        case .ready: return Color(hex: "#3FE0C5")
        case .connecting, .updating: return Color(hex: "#FFD166")
        case .waiting: return Color(hex: "#FF8C9E")
        }
    }

    private var topBar: some View {
        HStack(spacing: 11) {
            BrandMark(size: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text("СкайГрам")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                HStack(spacing: 5) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 7, height: 7)
                    Text(service.connection.label)
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.68))
                }
            }
            Spacer(minLength: 0)
            RoundIconButton(icon: "arrow.clockwise", label: "Обновить чаты", size: 38) {
                service.refreshChats()
            }
        }
    }

    private var creatorBanner: some View {
        Button(action: onOpenCreator) {
            HStack(spacing: 12) {
                ZStack(alignment: .bottomTrailing) {
                    AvatarView(fileId: service.creatorAvatarFileId, title: "Пача", size: 48)
                    VerifiedBadge(size: 18)
                        .offset(x: 4, y: 4)
                }
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 5) {
                        Text("@pachadurovtg")
                            .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                        VerifiedBadge(size: 14)
                    }
                    CreatorPill()
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(.white.opacity(0.55))
            }
            .padding(14)
            .glassCard(radius: 24, strong: true)
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Создатель SkyGram — открыть профиль @pachadurovtg")
    }

    private var listHeader: some View {
        HStack {
            Text("Чаты")
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
            Spacer()
            if !service.chats.isEmpty {
                Text("\(service.chats.count)")
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundColor(.white.opacity(0.8))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.white.opacity(0.12)))
            }
        }
        .padding(.horizontal, 2)
    }

    private var loadingCard: some View {
        HStack(spacing: 10) {
            ProgressView()
                .tint(.white)
            Text("Загружаем чаты…")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.8))
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .glassCard(radius: 22)
    }

    private var emptyCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 32, weight: .bold))
                .foregroundColor(.white.opacity(0.6))
            Text("Чатов пока нет")
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
            Text("Начните переписку с создателем SkyGram или найдите собеседника через поиск.")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
            Button(action: onOpenCreator) {
                Text("Открыть @pachadurovtg")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundColor(Color(hex: "#10183A"))
                    .padding(.horizontal, 16)
                    .frame(height: 40)
                    .background(Capsule().fill(settings.accent.color))
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .glassCard(radius: 24)
    }
}

// MARK: - Строка чата

struct ChatRow: View {
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings

    let chat: SkyChat
    let action: () -> Void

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

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Text(chat.title)
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        if service.isCreator(chat: chat) {
                            VerifiedBadge(size: 15)
                        }
                        Spacer(minLength: 4)
                        Text(dateText)
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.62))
                    }

                    HStack(alignment: .top, spacing: 6) {
                        Text(previewText)
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.72))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 4)
                        if chat.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white.opacity(0.5))
                                .padding(.top, 2)
                        }
                        if chat.unreadCount > 0 {
                            Text(unreadText)
                                .font(.system(size: 11, weight: .heavy, design: .rounded))
                                .foregroundColor(Color(hex: "#10183A"))
                                .padding(.horizontal, 7)
                                .frame(minWidth: 23, minHeight: 23)
                                .background(Capsule().fill(settings.accent.color))
                        }
                    }
                }
            }
            .padding(12)
            .glassCard(radius: 22)
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
