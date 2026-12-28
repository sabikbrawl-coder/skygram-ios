import SwiftUI

// MARK: - Поиск в стиле Telegram: локальный фильтр чатов + поиск публичного @username через TDLib

struct SearchView: View {
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings
    @Environment(\.dismiss) private var dismiss

    let onOpen: (Int64) -> Void

    @State private var query = ""
    @State private var lookupBusy = false
    @State private var lookupError: String?
    @FocusState private var searchFocused: Bool

    private var palette: SkyPalette { settings.palette }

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
            palette.listBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                searchField
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 10)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        creatorShortcut
                        globalLookupCard

                        if !localResults.isEmpty {
                            Text(trimmedQuery.isEmpty ? "Все чаты" : "Найдено в чатах")
                                .font(.system(size: 13, weight: .regular))
                                .foregroundColor(palette.secondaryText)
                                .textCase(.uppercase)
                                .padding(.horizontal, 4)

                            VStack(spacing: 0) {
                                ForEach(Array(localResults.enumerated()), id: \.element.id) { index, chat in
                                    Button {
                                        onOpen(chat.id)
                                    } label: {
                                        HStack(spacing: 12) {
                                            AvatarView(fileId: chat.photoFileId, title: chat.title, size: 46)
                                            VStack(alignment: .leading, spacing: 2) {
                                                HStack(spacing: 5) {
                                                    Text(chat.title)
                                                        .font(.system(size: 16, weight: .semibold))
                                                        .foregroundColor(palette.text)
                                                        .lineLimit(1)
                                                    if service.isCreator(chat: chat) {
                                                        VerifiedBadge(size: 14)
                                                    }
                                                }
                                                Text(service.username(for: chat).map { "@\($0)" } ?? chat.kind.label)
                                                    .font(.system(size: 13.5, weight: .regular))
                                                    .foregroundColor(palette.secondaryText)
                                                    .lineLimit(1)
                                            }
                                            Spacer(minLength: 0)
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundColor(palette.secondaryText.opacity(0.7))
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 9)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)

                                    if index < localResults.count - 1 {
                                        Rectangle()
                                            .fill(palette.separator)
                                            .frame(height: 0.5)
                                            .padding(.leading, 72)
                                    }
                                }
                            }
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        } else if !trimmedQuery.isEmpty {
                            Text("Среди ваших чатов ничего не найдено. Попробуйте глобальный поиск по @username выше.")
                                .font(.system(size: 13.5, weight: .regular))
                                .foregroundColor(palette.secondaryText)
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

    // MARK: Шапка и поле

    private var header: some View {
        HStack(spacing: 10) {
            Text("Поиск")
                .font(.system(size: 32, weight: .bold))
                .foregroundColor(palette.text)
            Spacer(minLength: 0)
            Button("Отмена") {
                dismiss()
            }
            .font(.system(size: 16, weight: .regular))
            .foregroundColor(palette.accent)
            .buttonStyle(.plain)
            .accessibilityLabel("Закрыть поиск")
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .regular))
                .foregroundColor(palette.secondaryText)
            TextField("Название чата или @username", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 16, weight: .regular))
                .foregroundColor(palette.text)
                .tint(palette.accent)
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
                        .font(.system(size: 16, weight: .regular))
                        .foregroundColor(palette.secondaryText.opacity(0.8))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Очистить")
            }
        }
        .padding(.horizontal, 11)
        .frame(height: 40)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(palette.searchFieldBackground)
        )
    }

    // MARK: Быстрый переход к создателю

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
                            .font(.system(size: 15.5, weight: .semibold))
                            .foregroundColor(palette.text)
                        VerifiedBadge(size: 13)
                    }
                    Text("Создатель SkyGram")
                        .font(.system(size: 13, weight: .regular))
                        .foregroundColor(palette.accent)
                }
                Spacer(minLength: 0)
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(palette.accent)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: Глобальный поиск

    private var globalLookupCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Image(systemName: "globe")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundColor(palette.accent)
                Text("Глобальный поиск Telegram")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(palette.text)
            }

            if isUsernameLike {
                Text("Найти пользователя, группу или канал с именем @\(normalizedUsername) через TDLib.")
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundColor(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    runLookup()
                } label: {
                    HStack(spacing: 7) {
                        if lookupBusy {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        Text(lookupBusy ? "Ищем…" : "Найти @\(normalizedUsername)")
                            .font(.system(size: 15, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(palette.accent))
                }
                .buttonStyle(.plain)
                .disabled(lookupBusy)

                if let lookupError {
                    Text(lookupError)
                        .font(.system(size: 13, weight: .regular))
                        .foregroundColor(palette.danger)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text("Введите имя пользователя латиницей (от 4 символов, можно с @), чтобы найти публичный чат или человека в Telegram.")
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundColor(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
    }

    // MARK: Действия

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
