import SwiftUI
import UIKit
import TDLibKit

// MARK: - Экран переписки

struct ChatView: View {
    let chatId: Int64

    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings
    @Environment(\.dismiss) private var dismiss

    @State private var draft = ""
    @State private var showProfile = false
    @FocusState private var composerFocused: Bool

    private var chat: SkyChat? { service.chat(for: chatId) }
    private var messages: [Message] { service.messages[chatId] ?? [] }
    private var isLoaded: Bool { service.historyLoaded.contains(chatId) }
    private var canSend: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        ZStack {
            SkyBackground()
            VStack(spacing: 0) {
                header
                messagesArea
                composer
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .onAppear {
            service.openChat(chatId)
        }
        .onDisappear {
            service.closeChat(chatId)
        }
        .sheet(isPresented: $showProfile) {
            ChatProfileSheet(chatId: chatId)
        }
        .alert(
            "Сообщение не отправлено",
            isPresented: Binding(
                get: { service.chatError != nil },
                set: { if !$0 { service.chatError = nil } }
            )
        ) {
            Button("Понятно", role: .cancel) { service.chatError = nil }
        } message: {
            Text(service.chatError ?? "")
        }
    }

    // MARK: Шапка

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundColor(.white)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color(hex: "#0B1025").opacity(0.55)))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Назад")

            Button {
                showProfile = true
            } label: {
                HStack(spacing: 10) {
                    AvatarView(fileId: chat?.photoFileId, title: chat?.title ?? "Чат", size: 38)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 5) {
                            Text(chat?.title ?? "Чат")
                                .font(.system(size: 16, weight: .heavy, design: .rounded))
                                .foregroundColor(.white)
                                .lineLimit(1)
                            if let chat, service.isCreator(chat: chat) {
                                VerifiedBadge(size: 14)
                            }
                        }
                        if let chat, service.isCreator(chat: chat) {
                            Text("Создатель SkyGram")
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .foregroundColor(settings.accent.color)
                        } else {
                            Text(chat?.kind.label ?? "Чат")
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundColor(.white.opacity(0.64))
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                showProfile = true
            } label: {
                Image(systemName: "info.circle")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color(hex: "#0B1025").opacity(0.55)))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Профиль")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(hex: "#070C22").opacity(0.42))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 1)
        }
    }

    // MARK: Сообщения

    private var messagesArea: some View {
        ScrollViewReader { proxy in
            ScrollView {
                if let error = service.historyErrors[chatId], messages.isEmpty {
                    errorState(error)
                } else if !isLoaded && messages.isEmpty {
                    loadingState
                } else if messages.isEmpty {
                    emptyState
                } else {
                    LazyVStack(spacing: 8) {
                        if service.hasMoreHistory[chatId] == true {
                            ProgressView()
                                .tint(.white.opacity(0.7))
                                .scaleEffect(0.8)
                                .frame(height: 26)
                        }
                        ForEach(Array(messages.enumerated()), id: \.element.id) { index, message in
                            VStack(spacing: 8) {
                                if needsDayHeader(index: index) {
                                    Text(SkyFormat.dayHeader(message.date))
                                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                        .foregroundColor(.white.opacity(0.78))
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 5)
                                        .background(Capsule().fill(Color(hex: "#0B1025").opacity(0.42)))
                                }
                                MessageRow(message: message)
                                    .id(message.id)
                            }
                            .onAppear {
                                if index == 0 && service.hasMoreHistory[chatId] == true {
                                    service.loadOlder(chatId)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 10)
                    .padding(.bottom, 8)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .onAppear {
                DispatchQueue.main.async {
                    scrollToBottom(proxy, animated: false)
                }
            }
            .onChange(of: messages.last?.id) { _ in
                scrollToBottom(proxy, animated: true)
            }
            .onChange(of: composerFocused) { focused in
                if focused {
                    scrollToBottom(proxy, animated: true)
                }
            }
        }
    }

    private var loadingState: some View {
        VStack(spacing: 10) {
            ProgressView()
                .tint(.white)
            Text("Загружаем сообщения…")
                .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.72))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 70)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 32, weight: .bold))
                .foregroundColor(.white.opacity(0.6))
            Text("Пока нет сообщений")
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
            Text("Напишите первое сообщение — оно уйдёт через MTProto (TDLib).")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 26)
        .padding(.top, 60)
    }

    private func errorState(_ message: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(Color(hex: "#FFD166"))
            Text("Не удалось загрузить историю")
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
            Text(message)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
            Button {
                service.reloadHistory(chatId)
            } label: {
                Text("Повторить")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundColor(Color(hex: "#10183A"))
                    .padding(.horizontal, 18)
                    .frame(height: 40)
                    .background(Capsule().fill(settings.accent.color))
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.top, 60)
    }

    private func needsDayHeader(index: Int) -> Bool {
        guard index > 0 else { return true }
        let calendar = Calendar.current
        let current = Date(timeIntervalSince1970: TimeInterval(messages[index].date))
        let previous = Date(timeIntervalSince1970: TimeInterval(messages[index - 1].date))
        return !calendar.isDate(current, inSameDayAs: previous)
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool) {
        guard let lastId = messages.last?.id else { return }
        if animated {
            withAnimation(.easeOut(duration: 0.22)) {
                proxy.scrollTo(lastId, anchor: .bottom)
            }
        } else {
            proxy.scrollTo(lastId, anchor: .bottom)
        }
    }

    // MARK: Поле ввода

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField("Сообщение…", text: $draft, axis: .vertical)
                .lineLimit(1...5)
                .textFieldStyle(.plain)
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(.white)
                .tint(settings.accent.color)
                .focused($composerFocused)
                .padding(.horizontal, 15)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 21, style: .continuous)
                        .fill(Color(hex: "#0B1025").opacity(0.86))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 21, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                )

            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 18, weight: .heavy))
                    .foregroundColor(canSend ? Color(hex: "#10183A") : Color.white.opacity(0.45))
                    .frame(width: 44, height: 44)
                    .background(sendButtonBackground)
                    .overlay(Circle().strokeBorder(Color.white.opacity(canSend ? 0.4 : 0.14), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .accessibilityLabel("Отправить")
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(
            Color(hex: "#070C22")
                .opacity(0.55)
                .ignoresSafeArea(edges: .bottom)
        )
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 1)
        }
    }

    private var sendButtonBackground: AnyShapeStyle {
        if canSend {
            return AnyShapeStyle(
                LinearGradient(
                    colors: [Color(hex: "#D6D1FF"), settings.accent.color],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        }
        return AnyShapeStyle(Color.white.opacity(0.14))
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        service.sendMessage(chatId: chatId, text: text)
        draft = ""
    }
}

// MARK: - Пузырь сообщения

struct MessageRow: View {
    @EnvironmentObject private var settings: SkySettings

    let message: Message

    private var fontSize: CGFloat { settings.largeText ? 18 : 15.5 }

    private var bubbleShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
    }

    private var bubbleFill: AnyShapeStyle {
        let palette = settings.palette
        switch settings.bubbleStyle {
        case .glass:
            return message.isOutgoing
                ? AnyShapeStyle(palette.outgoingGradient)
                : AnyShapeStyle(palette.incoming)
        case .solid:
            return message.isOutgoing
                ? AnyShapeStyle(palette.outgoingGradient)
                : AnyShapeStyle(Color(hex: "#1B2554").opacity(0.92))
        case .outline:
            return message.isOutgoing
                ? AnyShapeStyle(palette.accent.opacity(0.20))
                : AnyShapeStyle(Color.white.opacity(0.06))
        }
    }

    private var bubbleBorder: Color {
        switch settings.bubbleStyle {
        case .glass:
            return Color.white.opacity(0.14)
        case .solid:
            return Color.white.opacity(0.10)
        case .outline:
            return (message.isOutgoing ? settings.palette.accent : Color.white).opacity(0.55)
        }
    }

    private var isPending: Bool {
        if let state = message.sendingState, case .messageSendingStatePending = state { return true }
        return false
    }

    private var isFailed: Bool {
        if let state = message.sendingState, case .messageSendingStateFailed = state { return true }
        return false
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            if message.isOutgoing { Spacer(minLength: 46) }

            VStack(alignment: .leading, spacing: 5) {
                MessageContentView(message: message)
                    .font(.system(size: fontSize, weight: .regular))
                    .foregroundColor(.white)
                    .shadow(color: Color.black.opacity(message.isOutgoing ? 0.18 : 0.0), radius: 1.5, x: 0, y: 1)

                HStack(spacing: 5) {
                    if isPending {
                        Image(systemName: "clock")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white.opacity(0.62))
                    }
                    Text(isFailed ? "Не отправлено" : SkyFormat.time(message.date))
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundColor(isFailed ? Color(hex: "#FFB4B4") : Color.white.opacity(0.62))
                    if isFailed {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(Color(hex: "#FFB4B4"))
                    } else if message.isOutgoing && !isPending {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9.5, weight: .heavy))
                            .foregroundColor(.white.opacity(0.62))
                    }
                    if message.editDate > 0 {
                        Text("изм.")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.white.opacity(0.5))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(bubbleShape.fill(bubbleFill))
            .overlay(bubbleShape.strokeBorder(bubbleBorder, lineWidth: 1))

            if !message.isOutgoing { Spacer(minLength: 46) }
        }
        .frame(maxWidth: .infinity, alignment: message.isOutgoing ? .trailing : .leading)
    }
}

// MARK: - Содержимое сообщения

struct MessageContentView: View {
    let message: Message

    var body: some View {
        switch message.content {
        case .messageText(let text):
            Text(text.text.text)
                .textSelection(.enabled)

        case .messagePhoto(let photo):
            VStack(alignment: .leading, spacing: 6) {
                PhotoView(photo: photo.photo)
                if !photo.caption.text.isEmpty {
                    Text(photo.caption.text)
                }
            }

        case .messageSticker(let sticker):
            VStack(alignment: .leading, spacing: 2) {
                Text(sticker.sticker.emoji.isEmpty ? "🙂" : sticker.sticker.emoji)
                    .font(.system(size: 42))
                Text("Стикер")
                    .font(.system(size: 12, weight: .semibold))
                    .opacity(0.75)
            }

        case .messageDocument(let document):
            VStack(alignment: .leading, spacing: 5) {
                Label(document.document.fileName.isEmpty ? "Документ" : document.document.fileName, systemImage: "doc.fill")
                    .lineLimit(2)
                if !document.caption.text.isEmpty {
                    Text(document.caption.text)
                }
                Text("Файл · \(SkyFormat.fileSize(document.document.document.size))")
                    .font(.system(size: 11, weight: .semibold))
                    .opacity(0.7)
            }

        case .messageVoiceNote(let voice):
            VStack(alignment: .leading, spacing: 5) {
                Label("Голосовое сообщение · \(SkyFormat.duration(voice.voiceNote.duration))", systemImage: "waveform")
                if !voice.caption.text.isEmpty {
                    Text(voice.caption.text)
                }
            }

        case .messageVideo(let video):
            VStack(alignment: .leading, spacing: 5) {
                Label("Видео · \(SkyFormat.duration(video.video.duration))", systemImage: "video.fill")
                if video.video.width > 0 && video.video.height > 0 {
                    Text("\(video.video.width)×\(video.video.height)")
                        .font(.system(size: 11, weight: .semibold))
                        .opacity(0.7)
                }
                if !video.caption.text.isEmpty {
                    Text(video.caption.text)
                }
            }

        case .messageVideoNote:
            Label("Видеосообщение", systemImage: "video.circle.fill")

        case .messageAnimation:
            Label("GIF-анимация", systemImage: "photo.on.rectangle.angled")

        case .messageAudio(let audio):
            VStack(alignment: .leading, spacing: 4) {
                Label("Аудио", systemImage: "music.note")
                let subtitle = [audio.audio.performer, audio.audio.title]
                    .filter { !$0.isEmpty }
                    .joined(separator: " — ")
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 13, weight: .semibold))
                }
                if !audio.caption.text.isEmpty {
                    Text(audio.caption.text)
                }
            }

        case .messagePoll(let poll):
            VStack(alignment: .leading, spacing: 6) {
                Label("Опрос", systemImage: "chart.bar.fill")
                    .font(.system(size: 12, weight: .bold))
                    .opacity(0.8)
                Text(poll.poll.question.text)
                ForEach(Array(poll.poll.options.enumerated()), id: \.offset) { _, option in
                    HStack(alignment: .top, spacing: 5) {
                        Text("•").opacity(0.7)
                        Text(option.text.text)
                        Spacer(minLength: 4)
                        if option.votePercentage > 0 {
                            Text("\(option.votePercentage)%").opacity(0.7)
                        }
                    }
                    .font(.system(size: 13.5, weight: .medium))
                }
            }

        case .messageLocation:
            Label("Геолокация", systemImage: "location.fill")

        case .messageVenue:
            Label("Место", systemImage: "mappin.and.ellipse")

        case .messageContact:
            Label("Контакт", systemImage: "person.crop.circle.fill")

        case .messageDice:
            Text("🎲 Кубик")

        case .messageCall:
            Label("Звонок", systemImage: "phone.fill")

        case .messageStory:
            Label("История", systemImage: "circle.dashed")

        case .messageGame:
            Label("Игра", systemImage: "gamecontroller.fill")

        default:
            Label("Сообщение", systemImage: "text.bubble.fill")
                .opacity(0.85)
        }
    }
}

// MARK: - Фото в сообщении

struct PhotoView: View {
    @EnvironmentObject private var service: TelegramService
    let photo: Photo

    private var bestSize: PhotoSize? {
        let usable = photo.sizes.filter { $0.photo.id != 0 }
        let sorted = usable.sorted { ($0.width * $0.height) < ($1.width * $1.height) }
        if let candidate = sorted.last(where: { $0.width > 0 && $0.width <= 800 }) {
            return candidate
        }
        return sorted.last
    }

    var body: some View {
        let best = bestSize
        ZStack {
            if let best,
               let path = service.filePaths[best.photo.id],
               let image = UIImage(contentsOfFile: path) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 240, maxHeight: 280)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.black.opacity(0.18))
                    if best != nil {
                        VStack(spacing: 6) {
                            ProgressView()
                                .tint(.white)
                            Text("Фото")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white.opacity(0.75))
                        }
                    } else {
                        Image(systemName: "photo")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundColor(.white.opacity(0.7))
                    }
                }
                .frame(width: 220, height: 150)
            }
        }
        .task(id: best?.photo.id) {
            if let fileId = best?.photo.id {
                service.requestFile(fileId: fileId)
            }
        }
    }
}

// MARK: - Профиль чата / создателя

struct ChatProfileSheet: View {
    let chatId: Int64

    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings
    @Environment(\.dismiss) private var dismiss

    private var chat: SkyChat? { service.chat(for: chatId) }

    private var user: SkyUser? {
        if let userId = chat?.kind.userId {
            return service.users[userId]
        }
        return nil
    }

    private var isCreator: Bool {
        if user?.isCreator == true { return true }
        if let chat, service.isCreator(chat: chat) { return true }
        return false
    }

    private var displayTitle: String {
        if let user { return user.displayName }
        return chat?.title ?? "Чат"
    }

    private var subtitle: String {
        if user?.isBot == true { return "Бот · \(chat?.kind.label ?? "Чат")" }
        return chat?.kind.label ?? "Чат"
    }

    var body: some View {
        ZStack {
            SkyBackground()
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        Text("Профиль")
                            .font(.system(size: 20, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                        Spacer()
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .heavy))
                                .foregroundColor(.white)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(Color.white.opacity(0.14)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Закрыть")
                    }

                    profileCard

                    if let user, !user.phoneNumber.isEmpty {
                        infoCard(rows: [
                            ("Телефон", user.phoneNumber),
                            ("Telegram ID", String(user.id))
                        ])
                    } else if chat?.kind.userId == nil {
                        infoCard(rows: [
                            ("Тип", chat?.kind.label ?? "Чат"),
                            ("ID чата", String(chatId))
                        ])
                    }

                    if isCreator {
                        creatorCard
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
        }
        .task {
            if let userId = chat?.kind.userId {
                service.fetchUser(userId)
            }
        }
    }

    private var profileCard: some View {
        VStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                AvatarView(fileId: user?.photoFileId ?? chat?.photoFileId, title: displayTitle, size: 96)
                if isCreator {
                    VerifiedBadge(size: 27)
                        .offset(x: 4, y: 4)
                }
            }
            Text(displayTitle)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
            if let username = user?.username {
                Text("@\(username)")
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    .foregroundColor(Color(hex: "#BFD2FF"))
            }
            Text(isCreator ? "Создатель SkyGram" : subtitle)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(.white.opacity(0.62))
            if isCreator {
                CreatorPill()
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .padding(.horizontal, 16)
        .glassCard(radius: 26)
    }

    private var creatorCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                VerifiedBadge(size: 18)
                Text("Создатель SkyGram")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
            }
            Text("@pachadurovtg — автор и идейный вдохновитель SkyGram. Синий значок и плашка «Создатель SkyGram» — фирменные элементы SkyGram; они не являются официальной верификацией Telegram.")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 22)
    }

    private func infoCard(rows: [(String, String)]) -> some View {
        VStack(spacing: 10) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack {
                    Text(row.0)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.62))
                    Spacer()
                    Text(row.1)
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .textSelection(.enabled)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .glassCard(radius: 22)
    }
}
