import Foundation
import TDLibKit

// MARK: - Удалённое сообщение (архив SkyGram)

/// Снимок сообщения, которое было загружено в SkyGram, а затем удалено в Telegram.
/// SkyGram сохраняет его локально и показывает в чате с пометкой «Удалено».
struct SkyDeletedMessage: Codable, Equatable, Identifiable {
    let messageId: Int64
    let chatId: Int64
    let chatTitle: String
    let date: Int
    let deletedAt: Foundation.Date
    let isOutgoing: Bool
    let text: String
    let kind: String

    var id: String { "\(chatId):\(messageId)" }
}

extension SkyTDLib {
    /// Полный текст и тип сообщения для архива удалённых.
    static func archiveContent(_ message: Message) -> (text: String, kind: String) {
        switch message.content {
        case .messageText(let text):
            let value = text.text.text
            return (value.isEmpty ? "Сообщение" : value, "Текст")

        case .messagePhoto(let photo):
            let caption = photo.caption.text.trimmingCharacters(in: .whitespacesAndNewlines)
            return (caption.isEmpty ? "Фото" : "Фото\n\(caption)", "Фото")

        case .messageSticker(let sticker):
            return (sticker.sticker.emoji.isEmpty ? "Стикер" : "Стикер \(sticker.sticker.emoji)", "Стикер")

        case .messageDocument(let document):
            let name = document.document.fileName
            let caption = document.caption.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let base = name.isEmpty ? "Документ" : "Документ: \(name)"
            return (caption.isEmpty ? base : "\(base)\n\(caption)", "Документ")

        case .messageVoiceNote(let voice):
            let caption = voice.caption.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let base = "Голосовое сообщение · \(SkyFormat.duration(voice.voiceNote.duration))"
            return (caption.isEmpty ? base : "\(base)\n\(caption)", "Голосовое")

        case .messageVideo(let video):
            let caption = video.caption.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let base = "Видео · \(SkyFormat.duration(video.video.duration))"
            return (caption.isEmpty ? base : "\(base)\n\(caption)", "Видео")

        case .messageVideoNote:
            return ("Видеосообщение", "Видеосообщение")

        case .messageAnimation:
            return ("GIF-анимация", "GIF")

        case .messageAudio(let audio):
            let subtitle = [audio.audio.performer, audio.audio.title]
                .filter { !$0.isEmpty }
                .joined(separator: " — ")
            let caption = audio.caption.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let base = subtitle.isEmpty ? "Аудио" : "Аудио: \(subtitle)"
            return (caption.isEmpty ? base : "\(base)\n\(caption)", "Аудио")

        case .messagePoll(let poll):
            let question = poll.poll.question.text
            return (question.isEmpty ? "Опрос" : "Опрос: \(question)", "Опрос")

        case .messageLocation:
            return ("Геолокация", "Геолокация")

        case .messageVenue:
            return ("Место", "Место")

        case .messageContact:
            return ("Контакт", "Контакт")

        case .messageDice:
            return ("Кубик", "Кубик")

        case .messageCall:
            return ("Звонок", "Звонок")

        case .messageStory:
            return ("История", "История")

        case .messageGame:
            return ("Игра", "Игра")

        default:
            return (previewText(message), "Сообщение")
        }
    }
}

// MARK: - Локальное хранилище архива удалённых

final class SkyDeletedStore {
    static let shared = SkyDeletedStore()

    private(set) var items: [SkyDeletedMessage] = []
    private let fileURL: URL
    private let maxItems = 3000

    private init() {
        let fileManager = FileManager.default
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let base = support.appendingPathComponent("SkyGram", isDirectory: true)
        try? fileManager.createDirectory(at: base, withIntermediateDirectories: true)
        fileURL = base.appendingPathComponent("deleted-messages.json")
        load()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else {
            items = []
            return
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        if let decoded = try? decoder.decode([SkyDeletedMessage].self, from: data) {
            items = decoded.sorted { first, second in
                if first.date != second.date { return first.date < second.date }
                return first.messageId < second.messageId
            }
        }
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        if let data = try? encoder.encode(items) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    /// Добавляет удалённые сообщения (без дублей). Возвращает true, если архив изменился.
    @discardableResult
    func add(_ newItems: [SkyDeletedMessage]) -> Bool {
        guard !newItems.isEmpty else { return false }
        var changed = false
        for item in newItems {
            if let index = items.firstIndex(where: { $0.chatId == item.chatId && $0.messageId == item.messageId }) {
                // Сообщение уже в архиве — обновляем дату удаления и текст, если они изменились.
                if items[index].deletedAt != item.deletedAt || items[index].text != item.text {
                    items[index] = item
                    changed = true
                }
                continue
            }
            items.append(item)
            changed = true
        }
        if changed {
            items.sort { first, second in
                if first.date != second.date { return first.date < second.date }
                return first.messageId < second.messageId
            }
            if items.count > maxItems {
                items.removeFirst(items.count - maxItems)
            }
            save()
        }
        return changed
    }

    func remove(chatId: Int64, messageId: Int64) {
        let before = items.count
        items.removeAll { $0.chatId == chatId && $0.messageId == messageId }
        if items.count != before {
            save()
        }
    }

    func removeAll(chatId: Int64?) {
        if let chatId {
            items.removeAll { $0.chatId == chatId }
        } else {
            items.removeAll()
        }
        save()
    }
}
