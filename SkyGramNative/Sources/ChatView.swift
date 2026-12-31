import SwiftUI
import UIKit
import TDLibKit

// MARK: - Элемент ленты чата (живое или удалённое сообщение)

private enum ChatTimelineItem: Identifiable {
    case live(Message)
    case deleted(SkyDeletedMessage)

    var id: String {
        switch self {
        case .live(let message): return "live-\(message.id)"
        case .deleted(let item): return "deleted-\(item.chatId)-\(item.messageId)"
        }
    }

    var timestamp: Int {
        switch self {
        case .live(let message): return message.date
        case .deleted(let item): return item.date
        }
    }

    var messageId: Int64 {
        switch self {
        case .live(let message): return message.id
        case .deleted(let item): return item.messageId
        }
    }

    var isDeleted: Bool {
        if case .deleted = self { return true }
        return false
    }
}

// MARK: - Экран переписки в стиле Telegram

struct ChatView: View {
    let chatId: Int64

    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings
    @Environment(\.dismiss) private var dismiss

    @State private var draft = ""
    @State private var showProfile = false
    @State private var showArchive = false
    @FocusState private var composerFocused: Bool

    private var palette: SkyPalette { settings.palette }

    private var chat: SkyChat? { service.chat(for: chatId) }
    private var messages: [Message] { service.messages[chatId] ?? [] }
    private var isLoaded: Bool { service.historyLoaded.contains(chatId) }
    private var canSend: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var deletedCount: Int { service.deletedCount(chatId: chatId) }

    /// Лента: живые сообщения + (если включён просмотр удалённых) снимки удалённых на своих местах.
    private var timeline: [ChatTimelineItem] {
        var items: [ChatTimelineItem] = messages.map { .live($0) }
        if settings.ghostMode {
            items.append(contentsOf: service.deletedForChat(chatId).map { .deleted($0) })
        }
        return items.sorted { first, second in
            if first.timestamp != second.timestamp { return first.timestamp < second.timestamp }
            if first.messageId != second.messageId { return first.messageId < second.messageId }
            return !first.isDeleted && second.isDeleted
        }
    }

    var body: some View {
        ZStack {
            SkyBackground()
            VStack(spacing: 0) {
                header
                ghostStrip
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
        .sheet(isPresented: $showArchive) {
            DeletedArchiveView(chatId: chatId)
        }
        .alert(
            "Не удалось выполнить",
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

    // MARK: Шапка в стиле Telegram

    private var header: some View {
        HStack(spacing: 8) {
            Button {
                dismiss()
            } label: {
                HStack(spacing: 2) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Чаты")
                        .font(.system(size: 16, weight: .regular))
                }
                .foregroundColor(palette.accent)
                .frame(height: 36)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Назад")

            Spacer(minLength: 0)

            Button {
                showProfile = true
            } label: {
                HStack(spacing: 8) {
                    AvatarView(fileId: chat?.photoFileId, title: chat?.title ?? "Чат", size: 32)
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 4) {
                            Text(chat?.title ?? "Чат")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(palette.text)
                                .lineLimit(1)
                            if let chat, service.isCreator(chat: chat) {
                                VerifiedBadge(size: 13)
                            }
                        }
                        Text(headerSubtitle)
                            .font(.system(size: 11.5, weight: .regular))
                            .foregroundColor(palette.secondaryText)
                            .lineLimit(1)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)

            Button {
                showArchive = true
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "eye.slash")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(palette.accent)
                        .frame(width: 32, height: 34)
                    if deletedCount > 0 {
                        Text(deletedCount > 99 ? "99+" : "\(deletedCount)")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 4)
                            .frame(minWidth: 16, minHeight: 16)
                            .background(Capsule().fill(Color(hex: "#FF3B30")))
                            .offset(x: 5, y: -2)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Удалённые сообщения этого чата")

            Button {
                showProfile = true
            } label: {
                Image(systemName: "info.circle")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(palette.accent)
                    .frame(width: 30, height: 34)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Профиль")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(palette.barBackground.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) {
            Rectangle().fill(palette.separator).frame(height: 0.5)
        }
    }

    private var headerSubtitle: String {
        if let chat, service.isCreator(chat: chat) { return "Создатель SkyGram" }
        return chat?.kind.label ?? "Чат"
    }

    // MARK: Полоса удалённых сообщений

    @ViewBuilder
    private var ghostStrip: some View {
        if deletedCount > 0 {
            HStack(spacing: 7) {
                Image(systemName: "eye.slash.fill")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(palette.danger)
                Text(settings.ghostMode ? "Показаны удалённые: \(deletedCount)" : "Удалённых в архиве: \(deletedCount)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(palette.secondaryText)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Button(settings.ghostMode ? "Скрыть" : "Показать") {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        settings.ghostMode.toggle()
                    }
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(palette.accent)
                Button("Архив") {
                    showArchive = true
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(palette.accent)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(palette.barBackground)
            .overlay(alignment: .bottom) {
                Rectangle().fill(palette.separator).frame(height: 0.5)
            }
        }
    }

    // MARK: Сообщения

    private var messagesArea: some View {
        ScrollViewReader { proxy in
            ScrollView {
                let items = timeline
                if let error = service.historyErrors[chatId], items.isEmpty {
                    errorState(error)
                } else if !isLoaded && items.isEmpty {
                    loadingState
                } else if items.isEmpty {
                    emptyState
                } else {
                    LazyVStack(spacing: 6) {
                        if service.hasMoreHistory[chatId] == true {
                            ProgressView()
                                .tint(palette.secondaryText)
                                .scaleEffect(0.8)
                                .frame(height: 26)
                        }
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                            VStack(spacing: 6) {
                                if needsDayHeader(index: index, items: items) {
                                    dayHeader(item.timestamp)
                                }
                                messageView(for: item, items: items, index: index)
                                    .id(item.id)
                            }
                            .onAppear {
                                if index == 0 && service.hasMoreHistory[chatId] == true {
                                    service.loadOlder(chatId)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 8)
                    .padding(.bottom, 8)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .onAppear {
                DispatchQueue.main.async {
                    scrollToBottom(proxy, animated: false)
                }
            }
            .onChange(of: timeline.last?.id) { _ in
                scrollToBottom(proxy, animated: true)
            }
            .onChange(of: composerFocused) { focused in
                if focused {
                    scrollToBottom(proxy, animated: true)
                }
            }
        }
    }

    @ViewBuilder
    private func messageView(for item: ChatTimelineItem, items: [ChatTimelineItem], index: Int) -> some View {
        switch item {
        case .live(let message):
            let next: ChatTimelineItem? = index + 1 < items.count ? items[index + 1] : nil
            let showTail = shouldShowTail(message: message, next: next)
            MessageRow(message: message, showTail: showTail, nextIsSameSender: nextSameSender(message: message, next: next))
                .contextMenu {
                    Button {
                        UIPasteboard.general.string = SkyTDLib.archiveContent(message).text
                    } label: {
                        Label("Копировать", systemImage: "doc.on.doc")
                    }
                    Button(role: .destructive) {
                        service.deleteMessage(chatId: chatId, messageId: message.id, revoke: true)
                    } label: {
                        Label("Удалить у всех", systemImage: "trash")
                    }
                    Button(role: .destructive) {
                        service.deleteMessage(chatId: chatId, messageId: message.id, revoke: false)
                    } label: {
                        Label("Удалить у меня", systemImage: "trash.slash")
                    }
                }

        case .deleted(let deleted):
            DeletedMessageRow(item: deleted)
                .contextMenu {
                    Button {
                        UIPasteboard.general.string = deleted.text
                    } label: {
                        Label("Копировать текст", systemImage: "doc.on.doc")
                    }
                    Button(role: .destructive) {
                        service.removeDeletedItem(chatId: deleted.chatId, messageId: deleted.messageId)
                    } label: {
                        Label("Убрать из архива", systemImage: "trash.slash")
                    }
                }
        }
    }

    private func shouldShowTail(message: Message, next: ChatTimelineItem?) -> Bool {
        guard let next else { return true }
        switch next {
        case .deleted:
            return true
        case .live(let nextMessage):
            if nextMessage.isOutgoing != message.isOutgoing { return true }
            // Хвостик у последнего сообщения серии (разница во времени меньше 5 минут).
            return abs(nextMessage.date - message.date) > 300
        }
    }

    private func nextSameSender(message: Message, next: ChatTimelineItem?) -> Bool {
        guard let next, case .live(let nextMessage) = next else { return false }
        return nextMessage.isOutgoing == message.isOutgoing && abs(nextMessage.date - message.date) <= 300
    }

    private func dayHeader(_ timestamp: Int) -> some View {
        Text(SkyFormat.dayHeader(timestamp))
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(palette.dayHeaderText)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(palette.dayHeaderBackground))
            .padding(.top, 4)
    }

    private func needsDayHeader(index: Int, items: [ChatTimelineItem]) -> Bool {
        guard index > 0 else { return true }
        let calendar = Calendar.current
        let current = Foundation.Date(timeIntervalSince1970: TimeInterval(items[index].timestamp))
        let previous = Foundation.Date(timeIntervalSince1970: TimeInterval(items[index - 1].timestamp))
        return !calendar.isDate(current, inSameDayAs: previous)
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool) {
        guard let lastId = timeline.last?.id else { return }
        if animated {
            withAnimation(.easeOut(duration: 0.22)) {
                proxy.scrollTo(lastId, anchor: .bottom)
            }
        } else {
            proxy.scrollTo(lastId, anchor: .bottom)
        }
    }

    private var loadingState: some View {
        VStack(spacing: 10) {
            ProgressView()
                .tint(palette.secondaryText)
            Text("Загружаем сообщения…")
                .font(.system(size: 13.5, weight: .regular))
                .foregroundColor(palette.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 70)
    }

    private var emptyState: some View {
        VStack(spacing: 9) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 34, weight: .regular))
                .foregroundColor(palette.secondaryText.opacity(0.8))
            Text("Пока нет сообщений")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(palette.text)
            Text("Напишите первое сообщение — оно уйдёт через MTProto (TDLib).")
                .font(.system(size: 13.5, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 26)
        .padding(.top, 60)
    }

    private func errorState(_ message: String) -> some View {
        VStack(spacing: 9) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 30, weight: .regular))
                .foregroundColor(palette.warning)
            Text("Не удалось загрузить историю")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(palette.text)
            Text(message)
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .multilineTextAlignment(.center)
            Button {
                service.reloadHistory(chatId)
            } label: {
                Text("Повторить")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 20)
                    .frame(height: 40)
                    .background(Capsule().fill(palette.accent))
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.top, 60)
    }

    // MARK: Поле ввода в стиле Telegram

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField("Сообщение", text: $draft, axis: .vertical)
                .lineLimit(1...5)
                .textFieldStyle(.plain)
                .font(.system(size: 16, weight: .regular))
                .foregroundColor(palette.text)
                .tint(palette.accent)
                .focused($composerFocused)
                .padding(.horizontal, 13)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(palette.fieldBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(palette.separator, lineWidth: 0.5)
                )

            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(canSend ? palette.accent : palette.secondaryText.opacity(0.35)))
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .accessibilityLabel("Отправить")
        }
        .padding(.horizontal, 10)
        .padding(.top, 7)
        .padding(.bottom, 7)
        .background(
            palette.barBackground
                .ignoresSafeArea(edges: .bottom)
        )
        .overlay(alignment: .top) {
            Rectangle().fill(palette.separator).frame(height: 0.5)
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        service.sendMessage(chatId: chatId, text: text)
        draft = ""
    }
}

// MARK: - Пузырь сообщения в стиле Telegram

struct TelegramBubbleShape: Shape {
    var isOutgoing: Bool
    var hasTail: Bool = true

    func path(in rect: CGRect) -> Path {
        let radius: CGFloat = 18
        guard hasTail else {
            return Path(roundedRect: rect, cornerRadius: radius)
        }
        let tail: CGFloat = 7
        let body = CGRect(
            x: isOutgoing ? rect.minX : rect.minX + tail,
            y: rect.minY,
            width: max(0, rect.width - tail),
            height: rect.height
        )
        var path = Path(roundedRect: body, cornerRadius: radius)
        var tailPath = Path()
        if isOutgoing {
            tailPath.move(to: CGPoint(x: body.maxX - 2, y: rect.maxY - 15))
            tailPath.addQuadCurve(
                to: CGPoint(x: rect.maxX, y: rect.maxY),
                control: CGPoint(x: body.maxX - 1, y: rect.maxY - 4)
            )
            tailPath.addQuadCurve(
                to: CGPoint(x: body.maxX - 16, y: rect.maxY),
                control: CGPoint(x: rect.maxX - 5, y: rect.maxY - 1)
            )
            tailPath.closeSubpath()
        } else {
            tailPath.move(to: CGPoint(x: body.minX + 2, y: rect.maxY - 15))
            tailPath.addQuadCurve(
                to: CGPoint(x: rect.minX, y: rect.maxY),
                control: CGPoint(x: body.minX + 1, y: rect.maxY - 4)
            )
            tailPath.addQuadCurve(
                to: CGPoint(x: body.minX + 16, y: rect.maxY),
                control: CGPoint(x: rect.minX + 5, y: rect.maxY - 1)
            )
            tailPath.closeSubpath()
        }
        path.addPath(tailPath)
        return path
    }
}

struct MessageRow: View {
    @EnvironmentObject private var settings: SkySettings

    let message: Message
    var showTail: Bool = true
    var nextIsSameSender: Bool = false

    private var palette: SkyPalette { settings.palette }
    private var fontSize: CGFloat { settings.largeText ? 18 : 16.5 }

    private var isPending: Bool {
        if let state = message.sendingState, case .messageSendingStatePending = state { return true }
        return false
    }

    private var isFailed: Bool {
        if let state = message.sendingState, case .messageSendingStateFailed = state { return true }
        return false
    }

    private var bubbleColor: Color {
        message.isOutgoing ? palette.outgoingBubble : palette.incomingBubble
    }

    private var textColor: Color {
        message.isOutgoing ? palette.outgoingText : palette.incomingText
    }

    private var metaColor: Color {
        isFailed ? palette.danger : (message.isOutgoing ? palette.outgoingMeta : palette.incomingMeta)
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            if message.isOutgoing { Spacer(minLength: 44) }

            VStack(alignment: .leading, spacing: 3) {
                MessageContentView(message: message)
                    .font(.system(size: fontSize, weight: .regular))
                    .foregroundColor(textColor)

                HStack(spacing: 3) {
                    if message.editDate > 0 {
                        Text("изм.")
                            .font(.system(size: 11, weight: .regular))
                            .foregroundColor(metaColor)
                    }
                    if isPending {
                        Image(systemName: "clock")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(metaColor)
                    }
                    Text(isFailed ? "Не отправлено" : SkyFormat.time(message.date))
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(metaColor)
                    if isFailed {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(palette.danger)
                    } else if message.isOutgoing && !isPending {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(metaColor)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.leading, message.isOutgoing ? 11 : 11 + (showTail ? 7 : 0))
            .padding(.trailing, message.isOutgoing ? 11 + (showTail ? 7 : 0) : 11)
            .padding(.top, 7)
            .padding(.bottom, 6)
            .background(
                TelegramBubbleShape(isOutgoing: message.isOutgoing, hasTail: showTail)
                    .fill(bubbleColor)
            )
            .shadow(color: Color.black.opacity(palette.isLight ? 0.07 : 0), radius: 1, x: 0, y: 0.5)

            if !message.isOutgoing { Spacer(minLength: 44) }
        }
        .frame(maxWidth: .infinity, alignment: message.isOutgoing ? .trailing : .leading)
        .padding(.bottom, nextIsSameSender ? 0 : 2)
    }
}

// MARK: - Удалённое сообщение в ленте

struct DeletedMessageRow: View {
    @EnvironmentObject private var settings: SkySettings

    let item: SkyDeletedMessage

    private var palette: SkyPalette { settings.palette }

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            if item.isOutgoing { Spacer(minLength: 44) }

            VStack(alignment: .leading, spacing: 4) {
                Text(item.text)
                    .font(.system(size: settings.largeText ? 17 : 15.5, weight: .regular))
                    .foregroundColor(palette.secondaryText)
                    .textSelection(.enabled)

                HStack(spacing: 4) {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 9.5, weight: .semibold))
                    Text("Удалено")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text("· \(SkyFormat.deletedStamp(item.deletedAt))")
                        .font(.system(size: 10.5, weight: .regular))
                    Spacer(minLength: 6)
                    Text(SkyFormat.time(item.date))
                        .font(.system(size: 10.5, weight: .regular))
                }
                .foregroundColor(palette.danger.opacity(0.9))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill((item.isOutgoing ? palette.outgoingBubble : palette.incomingBubble).opacity(palette.isLight ? 0.6 : 0.55))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(palette.danger.opacity(0.45), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
            )

            if !item.isOutgoing { Spacer(minLength: 44) }
        }
        .frame(maxWidth: .infinity, alignment: item.isOutgoing ? .trailing : .leading)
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
                #if SKY_NATIVE
                TrackButton(fileID:audio.audio.audio.id)
                #else
                Label("Аудио", systemImage: "music.note")
                #endif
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
    @EnvironmentObject private var settings: SkySettings

    let photo: Photo

    private var palette: SkyPalette { settings.palette }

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
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(palette.fieldBackground)
                    if best != nil {
                        VStack(spacing: 6) {
                            ProgressView()
                                .tint(palette.secondaryText)
                            Text("Фото")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(palette.secondaryText)
                        }
                    } else {
                        Image(systemName: "photo")
                            .font(.system(size: 26, weight: .regular))
                            .foregroundColor(palette.secondaryText)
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

// MARK: - Профиль чата / создателя в стиле Telegram

struct ChatProfileSheet: View {
    let chatId: Int64

    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings
    @Environment(\.dismiss) private var dismiss

    private var palette: SkyPalette { settings.palette }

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
            palette.groupedBackground.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    HStack {
                        Spacer()
                        Button("Готово") {
                            dismiss()
                        }
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(palette.accent)
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                    profileBlock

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
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
        }
        .task {
            if let userId = chat?.kind.userId {
                service.fetchUser(userId)
            }
        }
    }

    private var profileBlock: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .bottomTrailing) {
                AvatarView(fileId: user?.photoFileId ?? chat?.photoFileId, title: displayTitle, size: 96)
                if isCreator {
                    VerifiedBadge(size: 26)
                        .offset(x: 3, y: 3)
                }
            }
            .padding(.bottom, 4)

            Text(displayTitle)
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(palette.text)
                .multilineTextAlignment(.center)

            if let username = user?.username {
                Text("@\(username)")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundColor(palette.accent)
            }

            Text(isCreator ? "Создатель SkyGram" : subtitle)
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(palette.secondaryText)

            if isCreator {
                CreatorPill()
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .padding(.horizontal, 16)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
    }

    private var creatorCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                VerifiedBadge(size: 18)
                Text("Создатель SkyGram")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(palette.text)
            }
            Text("@pachadurovtg — автор и идейный вдохновитель SkyGram. Синий значок и плашка «Создатель SkyGram» — фирменные элементы SkyGram; они не являются официальной верификацией Telegram.")
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
    }

    private func infoCard(rows: [(String, String)]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack {
                    Text(row.0)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundColor(palette.text)
                    Spacer()
                    Text(row.1)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundColor(palette.secondaryText)
                        .textSelection(.enabled)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                if index < rows.count - 1 {
                    Rectangle()
                        .fill(palette.separator)
                        .frame(height: 0.5)
                        .padding(.leading, 16)
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
