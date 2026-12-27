import SwiftUI

// MARK: - Контакты: создатель SkyGram + личные чаты из Telegram (TDLib)

struct ContactsView: View {
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings

    let onOpen: (Int64) -> Void
    let onOpenCreator: () -> Void

    private var personalChats: [SkyChat] {
        service.chats.filter { chat in
            if case .personal = chat.kind { return true }
            return false
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                topBar
                creatorCard
                listHeader

                if personalChats.isEmpty {
                    emptyCard
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(personalChats) { chat in
                            PersonRow(chat: chat) {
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

    private var topBar: some View {
        HStack(spacing: 11) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Контакты")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                Text("люди, с которыми вы общаетесь")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.65))
            }
            Spacer(minLength: 0)
            RoundIconButton(icon: "arrow.clockwise", label: "Обновить", size: 38) {
                service.refreshChats()
            }
        }
    }

    private var creatorCard: some View {
        Button(action: onOpenCreator) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    ZStack(alignment: .bottomTrailing) {
                        AvatarView(fileId: service.creatorAvatarFileId, title: "Пача", size: 56)
                        VerifiedBadge(size: 19)
                            .offset(x: 4, y: 4)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 5) {
                            Text("Пача")
                                .font(.system(size: 17, weight: .heavy, design: .rounded))
                                .foregroundColor(.white)
                            VerifiedBadge(size: 15)
                        }
                        Text("@pachadurovtg")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundColor(Color(hex: "#BFD2FF"))
                        CreatorPill()
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundColor(.white.opacity(0.55))
                }

                Text("Автор и создатель SkyGram. Нажмите, чтобы открыть чат и профиль.")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .glassCard(radius: 24, strong: true)
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Создатель SkyGram — @pachadurovtg")
    }

    private var listHeader: some View {
        HStack {
            Text("Личные чаты")
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
            Spacer()
            if !personalChats.isEmpty {
                Text("\(personalChats.count)")
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundColor(.white.opacity(0.8))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.white.opacity(0.12)))
            }
        }
        .padding(.horizontal, 2)
    }

    private var emptyCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "person.2.fill")
                .font(.system(size: 30, weight: .bold))
                .foregroundColor(.white.opacity(0.6))
            Text("Пока нет личных чатов")
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
            Text("Здесь появляются люди, с которыми у вас есть личная переписка в Telegram. Начните чат через поиск по @username — например, с @pachadurovtg.")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onOpenCreator) {
                Text("Открыть чат с создателем")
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

// MARK: - Строка человека

struct PersonRow: View {
    @EnvironmentObject private var service: TelegramService

    let chat: SkyChat
    let action: () -> Void

    private var user: SkyUser? {
        if let userId = chat.kind.userId {
            return service.users[userId]
        }
        return nil
    }

    private var title: String {
        if let user, service.isCreator(chat: chat) {
            return user.displayName
        }
        return chat.title
    }

    private var subtitle: String {
        if service.isCreator(chat: chat) { return "@pachadurovtg · Создатель SkyGram" }
        if let username = user?.username, !username.isEmpty { return "@\(username)" }
        return chat.kind.label
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                AvatarView(fileId: chat.photoFileId, title: title, size: 50)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(title)
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        if service.isCreator(chat: chat) {
                            VerifiedBadge(size: 14)
                        }
                    }
                    Text(subtitle)
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundColor(service.isCreator(chat: chat) ? .white.opacity(0.8) : .white.opacity(0.62))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundColor(.white.opacity(0.5))
            }
            .padding(12)
            .glassCard(radius: 22)
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
