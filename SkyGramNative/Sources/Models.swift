import Foundation
import TDLibKit

// MARK: - Учётные данные API Telegram

struct SkyCredentials: Equatable {
    let apiId: Int
    let apiHash: String
}

// MARK: - Состояние подключения

enum SkyConnection: Equatable {
    case waiting
    case connecting
    case updating
    case ready

    var label: String {
        switch self {
        case .waiting: return "Нет сети"
        case .connecting: return "Подключение…"
        case .updating: return "Обновление…"
        case .ready: return "На связи"
        }
    }
}

// MARK: - Этапы авторизации

struct SkyCodeInfo: Equatable {
    let phoneNumber: String
    let length: Int
    let sourceTitle: String
    let nextSourceTitle: String?
    let timeout: Int
}

struct SkyEmailCodeInfo: Equatable {
    let pattern: String
    let length: Int
}

enum SkyAuthStage: Equatable {
    case starting
    case configurationUnavailable
    case waitPhone
    case waitCode(SkyCodeInfo)
    case waitPassword(String)
    case waitRegistration(String)
    case waitEmailAddress
    case waitEmailCode(SkyEmailCodeInfo)
    case waitOtherDevice(String)
    case waitPremium
    case ready
    case loggingOut
    case closed
}

// MARK: - Модели чатов и пользователей

enum SkyChatKind: Equatable {
    case personal(Int64)
    case group
    case channel
    case secret
    case unknown

    var label: String {
        switch self {
        case .personal: return "Личный чат"
        case .group: return "Группа"
        case .channel: return "Канал"
        case .secret: return "Секретный чат"
        case .unknown: return "Чат"
        }
    }

    var userId: Int64? {
        if case .personal(let id) = self { return id }
        return nil
    }
}

struct SkyLastMessage: Equatable {
    let id: Int64
    let text: String
    let date: Int
    let isOutgoing: Bool
}

struct SkyChat: Identifiable, Equatable {
    let id: Int64
    var title: String
    var kind: SkyChatKind
    var photoFileId: Int?
    var lastMessage: SkyLastMessage?
    var unreadCount: Int
    var order: Int64
    var isPinned: Bool
    var hasMainPosition: Bool
}

struct SkyUser: Identifiable, Equatable {
    let id: Int64
    let firstName: String
    let lastName: String
    let displayName: String
    let username: String?
    let photoFileId: Int?
    let phoneNumber: String
    let isCreator: Bool
    let isPremium: Bool
    let isBot: Bool
}

// MARK: - Преобразования и подписи TDLib

enum SkyTDLib {
    static func chatKind(_ type: ChatType) -> SkyChatKind {
        switch type {
        case .chatTypePrivate(let info):
            return .personal(info.userId)
        case .chatTypeBasicGroup:
            return .group
        case .chatTypeSupergroup(let info):
            return info.isChannel ? .channel : .group
        case .chatTypeSecret:
            return .secret
        default:
            return .unknown
        }
    }

    static func isMainList(_ list: ChatList) -> Bool {
        if case .chatListMain = list { return true }
        return false
    }

    static func mainPosition(_ positions: [ChatPosition]) -> ChatPosition? {
        for position in positions where isMainList(position.list) {
            return position
        }
        return nil
    }

    static func fileId(_ file: File?) -> Int? {
        guard let file, file.id != 0 else { return nil }
        return file.id
    }

    static func photoFileId(_ photo: ChatPhotoInfo?) -> Int? {
        guard let photo else { return nil }
        return fileId(photo.big) ?? fileId(photo.small)
    }

    static func durationText(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    static func collapse(_ text: String) -> String {
        text.replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func previewText(_ message: Message) -> String {
        switch message.content {
        case .messageText(let text):
            let value = collapse(text.text.text)
            return value.isEmpty ? "Сообщение" : value

        case .messagePhoto(let photo):
            let caption = collapse(photo.caption.text)
            return caption.isEmpty ? "Фото" : "Фото: \(caption)"

        case .messageSticker(let sticker):
            return sticker.sticker.emoji.isEmpty ? "Стикер" : "Стикер \(sticker.sticker.emoji)"

        case .messageDocument(let document):
            let name = collapse(document.document.fileName)
            return name.isEmpty ? "Документ" : "Документ: \(name)"

        case .messageVoiceNote:
            return "Голосовое сообщение"

        case .messageVideo(let video):
            let caption = collapse(video.caption.text)
            return caption.isEmpty ? "Видео" : "Видео: \(caption)"

        case .messageVideoNote:
            return "Видеосообщение"

        case .messageAnimation:
            return "GIF-анимация"

        case .messageAudio(let audio):
            let title = collapse(audio.audio.title)
            let performer = collapse(audio.audio.performer)
            if title.isEmpty && performer.isEmpty { return "Аудио" }
            if performer.isEmpty { return "Аудио: \(title)" }
            if title.isEmpty { return "Аудио: \(performer)" }
            return "Аудио: \(performer) — \(title)"

        case .messagePoll(let poll):
            let question = collapse(poll.poll.question.text)
            return question.isEmpty ? "Опрос" : "Опрос: \(question)"

        case .messageLocation:
            return "Геолокация"

        case .messageVenue:
            return "Место"

        case .messageContact:
            return "Контакт"

        case .messageDice:
            return "Кубик"

        case .messageCall:
            return "Звонок"

        case .messageStory:
            return "История"

        case .messageGame:
            return "Игра"

        default:
            return "Сообщение"
        }
    }
}
