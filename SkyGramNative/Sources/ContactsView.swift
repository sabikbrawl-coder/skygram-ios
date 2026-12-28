import SwiftUI

// MARK: - Контакты в оригинальном стиле Telegram: создатель SkyGram + личные чаты из TDLib

struct ContactsView: View {
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings

    let onOpen: (Int64) -> Void
    let onOpenCreator: () -> Void

    @State private var query = ""

    private var palette: SkyPalette { settings.palette }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var personalChats: [SkyChat] {
        let all = service.chats.filter { chat in
            if case .personal = chat.kind { return true }
            return false
        }
        let needle = trimmedQuery.lowercased()
        guard !needle.isEmpty else { return all }
        let clean = needle.replacingOccurrences(of: "@", with: "")
        return all.filter { chat in
            if chat.title.lowercased().contains(needle) { return true }
            if let username = service.username(for: chat)?.lowercased(), username.contains(clean) { return true }
            return false
        }
    }

    var body: some View {
        ZStack {
            palette.listBackground.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    topBar
                    searchField
                    creatorRow
                    separator(inset: 82)
                    sectionTitle

                    if personalChats.isEmpty {
                        emptyState
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(personalChats) { chat in
                                PersonRow(chat: chat) {
                                    onOpen(chat.id)
                                }
                                separator(inset: 78)
                            }
                        }
                    }
                }
                .padding(.bottom, 26)
            }
            .refreshable {
                service.refreshChats()
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private var topBar: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Контакты")
                .font(.system(size: 34, weight: .bold))
                .foregroundColor(palette.text)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 8)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .regular))
                .foregroundColor(palette.secondaryText)
            TextField("Поиск", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 16, weight: .regular))
                .foregroundColor(palette.text)
                .tint(palette.accent)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundColor(palette.secondaryText.opacity(0.8))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Очистить")
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 38)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(palette.searchFieldBackground)
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private var sectionTitle: some View {
        HStack {
            Text(trimmedQuery.isEmpty ? "Личные чаты" : "Найдено")
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .textCase(.uppercase)
            Spacer()
            if !personalChats.isEmpty {
                Text("\(personalChats.count)")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(palette.secondaryText)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 6)
    }

    private func separator(inset: CGFloat) -> some View {
        Rectangle()
            .fill(palette.separator)
            .frame(height: 0.5)
            .padding(.leading, inset)
    }

    private var creatorRow: some View {
        Button(action: onOpenCreator) {
            HStack(spacing: 12) {
                ZStack(alignment: .bottomTrailing) {
                    AvatarView(fileId: service.creatorAvatarFileId, title: "Пача", size: 54)
                    VerifiedBadge(size: 17)
                        .offset(x: 3, y: 3)
                }
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text("Пача")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(palette.text)
                        VerifiedBadge(size: 14)
                        CreatorPill()
                    }
                    Text("@pachadurovtg · создатель SkyGram")
                        .font(.system(size: 14.5, weight: .regular))
                        .foregroundColor(palette.secondaryText)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(palette.secondaryText.opacity(0.7))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(palette.listBackground)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Создатель SkyGram — @pachadurovtg")
    }

    private var emptyState: some View {
        VStack(spacing: 9) {
            Image(systemName: trimmedQuery.isEmpty ? "person.2" : "magnifyingglass")
                .font(.system(size: 38, weight: .regular))
                .foregroundColor(palette.secondaryText)
            Text(trimmedQuery.isEmpty ? "Пока нет личных чатов" : "Никого не нашли")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(palette.text)
            Text(trimmedQuery.isEmpty
                 ? "Здесь появляются люди, с которыми у вас есть личная переписка в Telegram. Начните чат через поиск по @username — например, с @pachadurovtg."
                 : "Попробуйте изменить имя или @username. Найти нового собеседника можно через поиск (лупа в шапке вкладки «Чаты»).")
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if trimmedQuery.isEmpty {
                Button(action: onOpenCreator) {
                    Text("Открыть чат с создателем")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .frame(height: 40)
                        .background(Capsule().fill(palette.accent))
                }
                .buttonStyle(.plain)
                .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 28)
        .padding(.top, 46)
    }
}

// MARK: - Строка человека в стиле Telegram

struct PersonRow: View {
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings

    let chat: SkyChat
    let action: () -> Void

    private var palette: SkyPalette { settings.palette }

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
                AvatarView(fileId: chat.photoFileId, title: title, size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(title)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(palette.text)
                            .lineLimit(1)
                        if service.isCreator(chat: chat) {
                            VerifiedBadge(size: 14)
                        }
                    }
                    Text(subtitle)
                        .font(.system(size: 14.5, weight: .regular))
                        .foregroundColor(service.isCreator(chat: chat) ? palette.accent : palette.secondaryText)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(palette.secondaryText.opacity(0.7))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(palette.listBackground)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
