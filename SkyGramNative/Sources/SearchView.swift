import SwiftUI

// MARK: - Поиск: локальный фильтр чатов + поиск публичного @username через TDLib

struct SearchView: View {
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings
    @Environment(\.dismiss) private var dismiss

    let onOpen: (Int64) -> Void

    @State private var query = ""
    @State private var lookupBusy = false
    @State private var lookupError: String?
    @FocusState private var searchFocused: Bool

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var normalizedUsername: String {
        trimmedQuery
            .replacingOccurrences(of: "@", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isUsernameLike: Bool {
        let value = normalizedUsername
        guard value.count >= 4, value.count <= 32 else { return false }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_")
        return value.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    private var localResults: [SkyChat] {
        let needle = trimmedQuery.lowercased()
        let all = service.chats
        guard !needle.isEmpty else { return all }
        let cleanNeedle = normalizedUsername.lowercased()
        return all.filter { chat in
            if chat.title.lowercased().contains(needle) { return true }
            if let username = service.username(for: chat)?.lowercased() {
                if username.contains(cleanNeedle) { return true }
            }
            if service.isCreator(chat: chat), "@pachadurovtg".contains(needle) || "pachadurovtg".contains(cleanNeedle) {
                return true
            }
            return false
        }
    }

    var body: some View {
        ZStack {
            SkyBackground()
            VStack(spacing: 12) {
                header
                searchField
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        creatorShortcut
                        globalLookupCard

                        if !localResults.isEmpty {
                            Text(trimmedQuery.isEmpty ? "Все чаты" : "Найдено в чатах")
                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                                .foregroundColor(.white.opacity(0.7))
                                .padding(.horizontal, 4)
                            LazyVStack(spacing: 10) {
                                ForEach(localResults) { chat in
                                    Button {
                                        onOpen(chat.id)
                                    } label: {
                                        HStack(spacing: 12) {
                                            AvatarView(fileId: chat.photoFileId, title: chat.title, size: 46)
                                            VStack(alignment: .leading, spacing: 3) {
                                                HStack(spacing: 5) {
                                                    Text(chat.title)
                                                        .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                                                        .foregroundColor(.white)
                                                        .lineLimit(1)
                                                    if service.isCreator(chat: chat) {
                                                        VerifiedBadge(size: 14)
                                                    }
                                                }
                                                Text(service.username(for: chat).map { "@\($0)" } ?? chat.kind.label)
                                                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                                    .foregroundColor(.white.opacity(0.64))
                                                    .lineLimit(1)
                                            }
                                            Spacer(minLength: 0)
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 12, weight: .heavy))
                                                .foregroundColor(.white.opacity(0.5))
                                        }
                                        .padding(12)
                                        .glassCard(radius: 20)
                                        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        } else if !trimmedQuery.isEmpty {
                            Text("Среди ваших чатов ничего не найдено. Попробуйте глобальный поиск по @username выше.")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.white.opacity(0.68))
                                .padding(.horizontal, 4)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 30)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                searchFocused = true
            }
        }
    }

    // MARK: - Шапка и поле

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Поиск")
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                Text("чаты, люди и @username")
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.65))
            }
            Spacer(minLength: 0)
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundColor(.white)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color.white.opacity(0.14)))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Закрыть поиск")
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
    }

    private var searchField: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white.opacity(0.65))
            TextField("Название чата или @username", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .tint(settings.accent.color)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .submitLabel(.search)
                .focused($searchFocused)
                .onSubmit {
                    if isUsernameLike {
                        runLookup()
                    }
                }
                .onChange(of: query) { _ in
                    lookupError = nil
                }
            if !query.isEmpty {
                Button {
                    query = ""
                    lookupError = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white.opacity(0.5))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Очистить")
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 48)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(hex: "#0B1025").opacity(0.62))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
        .padding(.horizontal, 16)
    }

    // MARK: - Быстрый переход к создателю

    private var creatorShortcut: some View {
        Button {
            onOpenCreatorChat()
        } label: {
            HStack(spacing: 11) {
                ZStack(alignment: .bottomTrailing) {
                    AvatarView(fileId: service.creatorAvatarFileId, title: "Пача", size: 42)
                    VerifiedBadge(size: 15)
                        .offset(x: 3, y: 3)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text("@pachadurovtg")
                            .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                        VerifiedBadge(size: 13)
                    }
                    Text("Создатель SkyGram")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundColor(settings.accent.color)
                }
                Spacer(minLength: 0)
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white.opacity(0.75))
            }
            .padding(12)
            .glassCard(radius: 20, strong: true)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Глобальный поиск

    private var globalLookupCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Image(systemName: "globe")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(settings.accent.color)
                Text("Глобальный поиск Telegram")
                    .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
            }

            if isUsernameLike {
                Text("Найти пользователя, группу или канал с именем @\(normalizedUsername) через TDLib.")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    runLookup()
                } label: {
                    HStack(spacing: 7) {
                        if lookupBusy {
                            ProgressView()
                                .tint(Color(hex: "#10183A"))
                        } else {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 13, weight: .heavy))
                        }
                        Text(lookupBusy ? "Ищем…" : "Найти @\(normalizedUsername)")
                            .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundColor(Color(hex: "#10183A"))
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "#D6D1FF"), settings.accent.color],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
                }
                .buttonStyle(.plain)
                .disabled(lookupBusy)

                if let lookupError {
                    Text(lookupError)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(Color(hex: "#FFB4B4"))
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text("Введите имя пользователя латиницей (от 4 символов, можно с @), чтобы найти публичный чат или человека в Telegram.")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 20)
    }

    // MARK: - Действия

    private func runLookup() {
        guard isUsernameLike, !lookupBusy else { return }
        lookupBusy = true
        lookupError = nil
        searchFocused = false
        service.resolvePublicChat(username: normalizedUsername) { chatId, error in
            lookupBusy = false
            if let chatId {
                onOpen(chatId)
            } else {
                lookupError = error ?? "Не удалось найти @\(normalizedUsername)"
            }
        }
    }

    private func onOpenCreatorChat() {
        if let chatId = service.creatorChatId {
            onOpen(chatId)
            return
        }
        lookupBusy = true
        lookupError = nil
        service.resolvePublicChat(username: "pachadurovtg") { chatId, error in
            lookupBusy = false
            if let chatId {
                onOpen(chatId)
            } else {
                lookupError = "Не удалось открыть @pachadurovtg: \(error ?? "username не найден")"
            }
        }
    }
}
