import Foundation
import Combine
import Security
import UIKit
import TDLibKit

/// Нативный слой работы с Telegram: TDLibKit (TDLib 1.8.71, MTProto).
/// Один экземпляр на приложение; все обновления UI публикуются в главном потоке.
final class TelegramService: ObservableObject {

    // MARK: - Опубликованное состояние

    @Published var authStage: SkyAuthStage = .starting
    @Published var connection: SkyConnection = .waiting

    @Published var chats: [SkyChat] = []
    @Published var chatsLoaded = false

    @Published var me: SkyUser?
    @Published var users: [Int64: SkyUser] = [:]

    @Published var filePaths: [Int: String] = [:]
    @Published var downloadingFiles: Set<Int> = []

    @Published var messages: [Int64: [Message]] = [:]
    @Published var historyLoaded: Set<Int64> = []
    @Published var historyErrors: [Int64: String] = [:]
    @Published var hasMoreHistory: [Int64: Bool] = [:]
    /// Архив удалённых сообщений: снимки сообщений, которые были загружены в SkyGram, а затем удалены.
    @Published private(set) var deletedMessages: [SkyDeletedMessage] = []

    @Published var creatorUserId: Int64?
    @Published var creatorChatId: Int64?

    @Published var isBusy = false
    @Published var authError: String?
    @Published var chatError: String?
    @Published var activeChatId: Int64?

    // MARK: - Приватное состояние

    private var manager: TDLibClientManager?
    @Published var wsEnabled = UserDefaults.standard.bool(forKey:"sky.ws")
    @Published var wsStatus = ""
    @Published var wsBusy = false
    private var localWS: ProxyServer?

    func setWS(_ enabled:Bool) {
        guard let client, !wsBusy else { return }
        wsBusy = true
        wsStatus = "Подключение…"
        if !enabled {
            Task { @MainActor in
                defer { self.wsBusy = false }
                do {
                    _ = try await client.disableProxy()
                    self.localWS?.stop()
                    self.localWS = nil
                    self.wsEnabled = false
                    UserDefaults.standard.set(false, forKey:"sky.ws")
                    self.wsStatus = "Прямое соединение"
                } catch { self.wsStatus = error.localizedDescription }
            }
            return
        }
        let prefs = UserDefaults.standard
        let key = prefs.string(forKey:"sky.localKey") ?? CryptoHelpers.randomHex(16)
        prefs.set(key, forKey:"sky.localKey")
        let config = ProxyConfig(secret:key)
        let server = ProxyServer(config:config)
        localWS = server
        server.onState = { [weak self, weak server] ready in
            Task { @MainActor in
                guard let self, let server, self.localWS === server else { return }
                defer { self.wsBusy = false }
                guard ready else {
                    self.wsStatus = "Порт недоступен. Отключите прокси и повторите."
                    return
                }
                do {
                    _ = try await client.addProxy(comment:"SkyGram WS",enable:true,proxy:.init(port:config.port,server:config.host,type:.proxyTypeMtproto(.init(secret:"dd"+key))))
                    self.wsEnabled = true
                    prefs.set(true,forKey:"sky.ws")
                    self.wsStatus = "Локальный прокси запущен"
                } catch {
                    server.stop()
                    self.localWS = nil
                    self.wsStatus = error.localizedDescription
                }
            }
        }
        do { try server.start() } catch {
            localWS = nil
            wsBusy = false
            wsStatus = error.localizedDescription
        }
    }

    private var client: TDLibClient?
    private var started = false

    private var chatItems: [Int64: SkyChat] = [:]
    private var rawChats: [Int64: Chat] = [:]
    private var historyLoading: Set<Int64> = []
    private var resolvingCreator = false

    private let creatorUsername = "pachadurovtg"

    @Published var ghostMode = UserDefaults.standard.bool(forKey:"sky.ghost") {
        didSet { UserDefaults.standard.set(ghostMode, forKey:"sky.ghost") }
    }

    private let databaseKeyKey = "skygram.databaseKey"

    /// Встроенные ключи SkyGram: публичные константы Telegram Desktop (api_id 2040).
    /// С ними сразу открывается вход по номеру телефона: номер → код → облачный пароль,
    /// без экрана «Подключить Telegram». Свои ключи, сохранённые в Связке ключей, имеют приоритет.
    private let builtInCredentials = SkyCredentials(apiId: 2040, apiHash: "b18441a1ff607e10a989891a5462e627")

    init() {
        deletedMessages = SkyDeletedStore.shared.items
    }

    // MARK: - Жизненный цикл клиента TDLib

    /// Запуск TDLib. Вызывается один раз при появлении корневого экрана.
    func start() {
        guard !started else { return }
        started = true
        manager = TDLibClientManager()
        makeClient()
    }

    private func makeClient() {
        guard let manager else { return }
        let newClient = manager.createClient { [weak self] data, client in
            guard let update = try? client.decoder.decode(Update.self, from: data) else { return }
            DispatchQueue.main.async {
                self?.handle(update)
            }
        }
        client = newClient
    }

    /// Повторная проверка состояния при возврате приложения на передний план.
    func handleBecameActive() {
        if authStage == .ready {
            refreshChats()
        }
    }

    func refreshChats() {
        guard authStage == .ready else { return }
        loadChatsFromServer()
        if creatorChatId == nil {
            resolveCreator()
        }
    }

    // MARK: - Учётные данные API

    private func loadCredentials() -> SkyCredentials? {
        #if SKY_NATIVE
        // Нет своих ключей в Связке ключей — входим со встроенными ключами SkyGram по номеру телефона.
        guard let bytes = KeychainStore.data("skygram.telegram.app.v1") else { return builtInCredentials }
        #else
        guard let url = Bundle.main.url(forResource: "SkyConfig", withExtension: "json"),
              let bytes = try? Data(contentsOf: url) else { return nil }
        #endif
        guard let config = try? JSONDecoder().decode(AppConfig.self, from: bytes),
              config.api_id > 0, config.api_id <= Int32.max,
              config.api_hash.range(of: "^[a-fA-F0-9]{32}$", options: .regularExpression) != nil else {
            #if SKY_NATIVE
            return builtInCredentials
            #else
            return nil
            #endif
        }
        return SkyCredentials(apiId: config.api_id, apiHash: config.api_hash)
    }

    #if SKY_NATIVE
    func configureApp(_ rawId: String, _ rawHash: String) {
        guard !isBusy, let client else { return }
        let hash = rawHash.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let id = Int32(rawId.trimmingCharacters(in: .whitespacesAndNewlines)), id > 0,
              hash.range(of: "^[a-fA-F0-9]{32}$", options: .regularExpression) != nil else {
            authError = "Проверь API ID и API Hash. В хеше должно быть 32 символа от 0 до 9 и от A до F."
            return
        }
        guard let data = try? JSONEncoder().encode(AppConfig(api_id:Int(id), api_hash:hash.lowercased())),
              KeychainStore.setData(data, for:"skygram.telegram.app.v1"),
              let credentials = loadCredentials() else {
            authError = "Не удалось сохранить данные в Связке ключей iPhone."
            return
        }
        isBusy = true
        authError = nil
        if authStage == .configurationUnavailable {
            applyTdlibParameters(credentials)
        } else {
            do {
                try client.close { [weak self] result in
                    if case .failure(let error) = result {
                        DispatchQueue.main.async {
                            self?.isBusy = false
                            self?.authError = error.localizedDescription
                        }
                    }
                }
            } catch {
                isBusy = false
                authError = error.localizedDescription
            }
        }
    }

    /// Удаляет сохранённые свои ключи и запускает вход со встроенными ключами SkyGram (api_id 2040).
    func useBuiltInCredentials() {
        guard !isBusy, let client else { return }
        KeychainStore.remove("skygram.telegram.app.v1")
        isBusy = true
        authError = nil
        if authStage == .configurationUnavailable {
            applyTdlibParameters(builtInCredentials)
        } else {
            do {
                try client.close { [weak self] result in
                    if case .failure(let error) = result {
                        DispatchQueue.main.async {
                            self?.isBusy = false
                            self?.authError = error.localizedDescription
                        }
                    }
                }
            } catch {
                isBusy = false
                authError = error.localizedDescription
            }
        }
    }

    func fetchTrack(_ id:Int, completion:@escaping (String?) -> Void) {
        guard let client else { completion(nil); return }
        do {
            try client.downloadFile(fileId:id,limit:0,offset:0,priority:16,synchronous:true) { result in
                DispatchQueue.main.async {
                    if case .success(let file) = result, file.local.isDownloadingCompleted,
                       !file.local.path.isEmpty { completion(file.local.path) }
                    else { completion(nil) }
                }
            }
        } catch { completion(nil) }
    }
    #endif

    private struct AppConfig: Codable {
        let api_id: Int
        let api_hash: String
    }

    private func databaseKey() -> Data? {
        if let existing = KeychainStore.data(databaseKeyKey), existing.count == 32 {
            return existing
        }
        var bytes = [UInt8](repeating: 0, count: 32)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        guard status == errSecSuccess else { return nil }
        let data = Data(bytes)
        KeychainStore.setData(data, for: databaseKeyKey)
        return data
    }

    private func applyTdlibParameters(_ credentials: SkyCredentials) {
        guard let client else { return }
        let fileManager = FileManager.default
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let base = support.appendingPathComponent("SkyGram", isDirectory: true)
        let databaseDirectory = base.appendingPathComponent("tdlib-db", isDirectory: true)
        let filesDirectory = base.appendingPathComponent("tdlib-files", isDirectory: true)
        try? fileManager.createDirectory(at: databaseDirectory, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: filesDirectory, withIntermediateDirectories: true)

        let version = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0"
        do {
            try client.setTdlibParameters(
                apiHash: credentials.apiHash,
                apiId: credentials.apiId,
                applicationVersion: version,
                databaseDirectory: databaseDirectory.path,
                databaseEncryptionKey: databaseKey(),
                deviceModel: "SkyGram iOS",
                filesDirectory: filesDirectory.path,
                systemLanguageCode: "ru",
                systemVersion: UIDevice.current.systemVersion,
                useChatInfoDatabase: true,
                useFileDatabase: true,
                useMessageDatabase: true,
                useSecretChats: false,
                useTestDc: false
            ) { [weak self] result in
                if case .failure(let error) = result {
                    DispatchQueue.main.async {
                        guard let self else { return }
                        self.isBusy = false
                        self.authStage = .configurationUnavailable
                        self.authError = self.describe(error)
                    }
                }
            }
        } catch {
            isBusy = false
            authStage = .configurationUnavailable
            authError = describe(error)
        }
    }

    // MARK: - Авторизация

    func submitPhone(_ raw: String) {
        guard let client else { return }
        let phone = normalizePhone(raw)
        guard phone.count >= 9 else {
            authError = "Введите номер телефона в международном формате, например +7 999 123-45-67"
            return
        }
        isBusy = true
        authError = nil
        do {
            try client.setAuthenticationPhoneNumber(phoneNumber: phone, settings: nil) { [weak self] result in
                if case .failure(let error) = result {
                    DispatchQueue.main.async {
                        self?.isBusy = false
                        self?.authError = self?.describe(error)
                    }
                }
            }
        } catch {
            isBusy = false
            authError = describe(error)
        }
    }

    func resendCode() {
        guard let client else { return }
        isBusy = true
        authError = nil
        do {
            try client.resendAuthenticationCode(reason: nil) { [weak self] result in
                if case .failure(let error) = result {
                    DispatchQueue.main.async {
                        self?.isBusy = false
                        self?.authError = self?.describe(error)
                    }
                } else {
                    DispatchQueue.main.async {
                        self?.isBusy = false
                    }
                }
            }
        } catch {
            isBusy = false
            authError = describe(error)
        }
    }

    func submitCode(_ code: String) {
        guard let client else { return }
        let value = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        isBusy = true
        authError = nil
        do {
            try client.checkAuthenticationCode(code: value) { [weak self] result in
                if case .failure(let error) = result {
                    DispatchQueue.main.async {
                        self?.isBusy = false
                        self?.authError = self?.describe(error)
                    }
                }
            }
        } catch {
            isBusy = false
            authError = describe(error)
        }
    }

    func submitPassword(_ password: String) {
        guard let client else { return }
        guard !password.isEmpty else { return }
        isBusy = true
        authError = nil
        do {
            try client.checkAuthenticationPassword(password: password) { [weak self] result in
                if case .failure(let error) = result {
                    DispatchQueue.main.async {
                        self?.isBusy = false
                        self?.authError = self?.describe(error)
                    }
                }
            }
        } catch {
            isBusy = false
            authError = describe(error)
        }
    }

    func submitRegistration(firstName: String, lastName: String) {
        guard let client else { return }
        let first = firstName.trimmingCharacters(in: .whitespacesAndNewlines)
        let last = lastName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !first.isEmpty else {
            authError = "Укажите имя"
            return
        }
        isBusy = true
        authError = nil
        do {
            try client.registerUser(disableNotification: true, firstName: first, lastName: last) { [weak self] result in
                if case .failure(let error) = result {
                    DispatchQueue.main.async {
                        self?.isBusy = false
                        self?.authError = self?.describe(error)
                    }
                }
            }
        } catch {
            isBusy = false
            authError = describe(error)
        }
    }

    func submitEmailAddress(_ email: String) {
        guard let client else { return }
        let value = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.contains("@"), value.count >= 5 else {
            authError = "Введите корректный адрес электронной почты"
            return
        }
        isBusy = true
        authError = nil
        do {
            try client.setAuthenticationEmailAddress(emailAddress: value) { [weak self] result in
                if case .failure(let error) = result {
                    DispatchQueue.main.async {
                        self?.isBusy = false
                        self?.authError = self?.describe(error)
                    }
                }
            }
        } catch {
            isBusy = false
            authError = describe(error)
        }
    }

    func submitEmailCode(_ code: String) {
        guard let client else { return }
        let value = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        isBusy = true
        authError = nil
        do {
            try client.checkAuthenticationEmailCode(code: .emailAddressAuthenticationCode(EmailAddressAuthenticationCode(code: value))) { [weak self] result in
                if case .failure(let error) = result {
                    DispatchQueue.main.async {
                        self?.isBusy = false
                        self?.authError = self?.describe(error)
                    }
                }
            }
        } catch {
            isBusy = false
            authError = describe(error)
        }
    }

    func logout() {
        guard let client else { return }
        isBusy = true
        authError = nil
        do {
            try client.logOut { [weak self] result in
                if case .failure(let error) = result {
                    DispatchQueue.main.async {
                        self?.isBusy = false
                        self?.chatError = self?.describe(error)
                    }
                }
            }
        } catch {
            isBusy = false
            chatError = describe(error)
        }
    }

    private func resetAccountState() {
        chats = []
        chatsLoaded = false
        me = nil
        users = [:]
        filePaths = [:]
        downloadingFiles = []
        messages = [:]
        historyLoaded = []
        historyErrors = [:]
        hasMoreHistory = [:]
        chatItems = [:]
        rawChats = [:]
        historyLoading = []
        creatorUserId = nil
        creatorChatId = nil
        resolvingCreator = false
        activeChatId = nil
        chatError = nil
        connection = .waiting
        isBusy = false
        SkyDeletedStore.shared.removeAll(chatId: nil)
        deletedMessages = []
    }

    private func normalizePhone(_ raw: String) -> String {
        var digits = raw.filter { $0.isNumber }
        if digits.hasPrefix("8") && digits.count == 11 {
            digits = "7" + digits.dropFirst()
        } else if digits.count == 10 {
            digits = "7" + digits
        }
        return "+" + digits
    }

    // MARK: - Приём обновлений TDLib

    private func handle(_ update: Update) {
        switch update {
        case .updateAuthorizationState(let value):
            handleAuthorizationState(value.authorizationState)

        case .updateConnectionState(let value):
            switch value.state {
            case .connectionStateReady:
                connection = .ready
            case .connectionStateConnecting, .connectionStateConnectingToProxy:
                connection = .connecting
            case .connectionStateUpdating:
                connection = .updating
            case .connectionStateWaitingForNetwork:
                connection = .waiting
            default:
                break
            }

        case .updateNewChat(let value):
            storeChat(value.chat)

        case .updateChatTitle(let value):
            guard var item = chatItems[value.chatId] else { break }
            item.title = value.title
            chatItems[value.chatId] = item
            rebuildChats()

        case .updateChatPhoto(let value):
            guard var item = chatItems[value.chatId] else { break }
            item.photoFileId = SkyTDLib.photoFileId(value.photo)
            chatItems[value.chatId] = item
            rebuildChats()

        case .updateChatLastMessage(let value):
            guard var item = ensureChatItem(value.chatId) else { break }
            item.lastMessage = value.lastMessage.map { makeLast($0) }
            if let main = SkyTDLib.mainPosition(value.positions), main.order.rawValue != 0 {
                item.order = main.order.rawValue
                item.isPinned = main.isPinned
                item.hasMainPosition = true
            } else {
                item.hasMainPosition = false
            }
            chatItems[value.chatId] = item
            rebuildChats()

        case .updateChatPosition(let value):
            guard SkyTDLib.isMainList(value.position.list) else { break }
            guard var item = ensureChatItem(value.chatId) else { break }
            if value.position.order.rawValue == 0 {
                item.hasMainPosition = false
            } else {
                item.order = value.position.order.rawValue
                item.isPinned = value.position.isPinned
                item.hasMainPosition = true
            }
            chatItems[value.chatId] = item
            rebuildChats()

        case .updateChatReadInbox(let value):
            guard var item = chatItems[value.chatId] else { break }
            item.unreadCount = max(0, value.unreadCount)
            chatItems[value.chatId] = item
            rebuildChats()

        case .updateDeleteMessages(let value):
            guard var list = messages[value.chatId], !value.messageIds.isEmpty else { break }
            let removed = Set(value.messageIds)
            if !value.fromCache {
                let doomed = list.filter { removed.contains($0.id) }
                archiveDeleted(doomed)
            }
            list.removeAll { removed.contains($0.id) }
            messages[value.chatId] = list

        case .updateNewMessage(let value):
            handleNewMessage(value.message)

        case .updateMessageSendSucceeded(let value):
            replaceMessage(chatId: value.message.chatId, oldId: value.oldMessageId, with: value.message)

        case .updateMessageSendFailed(let value):
            replaceMessage(chatId: value.message.chatId, oldId: value.oldMessageId, with: value.message)

        case .updateMessageContent(let value):
            refreshMessage(chatId: value.chatId, messageId: value.messageId)

        case .updateMessageEdited(let value):
            refreshMessage(chatId: value.chatId, messageId: value.messageId)

        case .updateFile(let value):
            applyFile(value.file)

        default:
            break
        }
    }

    private func handleAuthorizationState(_ state: AuthorizationState) {
        switch state {
        case .authorizationStateWaitTdlibParameters:

            isBusy = true
            authError = nil
            if let credentials = loadCredentials() {
                applyTdlibParameters(credentials)
            } else {
                isBusy = false
                authStage = .configurationUnavailable
            }

        case .authorizationStateWaitPhoneNumber:
            resetAccountState()
            authError = nil
            authStage = .waitPhone
            if wsEnabled && localWS == nil { setWS(true) }

        case .authorizationStateWaitCode(let value):
            isBusy = false
            authError = nil
            authStage = .waitCode(makeCodeInfo(value.codeInfo))

        case .authorizationStateWaitPassword(let value):
            isBusy = false
            authError = nil
            authStage = .waitPassword(value.passwordHint)

        case .authorizationStateWaitRegistration(let value):
            isBusy = false
            authError = nil
            authStage = .waitRegistration(value.termsOfService.text.text)

        case .authorizationStateWaitEmailAddress:
            isBusy = false
            authError = nil
            authStage = .waitEmailAddress

        case .authorizationStateWaitEmailCode(let value):
            isBusy = false
            authError = nil
            authStage = .waitEmailCode(SkyEmailCodeInfo(pattern: value.codeInfo.emailAddressPattern, length: value.codeInfo.length))

        case .authorizationStateWaitOtherDeviceConfirmation(let value):
            isBusy = false
            authError = nil
            authStage = .waitOtherDevice(value.link)

        case .authorizationStateWaitPremiumPurchase:
            isBusy = false
            authError = nil
            authStage = .waitPremium

        case .authorizationStateReady:
            isBusy = false
            authError = nil
            authStage = .ready
            if wsEnabled && localWS == nil { setWS(true) }
            onReady()

        case .authorizationStateLoggingOut:
            authStage = .loggingOut

        case .authorizationStateClosing:
            break

        case .authorizationStateClosed:
            isBusy = false
            authStage = .closed
            client = nil
            makeClient()

        default:
            break
        }
    }

    private func makeCodeInfo(_ info: AuthenticationCodeInfo) -> SkyCodeInfo {
        var length = 0
        let source: String
        switch info.type {
        case .authenticationCodeTypeTelegramMessage(let value):
            source = "Код отправлен сообщением в Telegram"
            length = value.length
        case .authenticationCodeTypeSms(let value):
            source = "Код отправлен по SMS"
            length = value.length
        case .authenticationCodeTypeSmsWord(let value):
            source = "Кодовое слово начинается на «\(value.firstLetter)» и отправлено по SMS"
        case .authenticationCodeTypeSmsPhrase(let value):
            source = "Кодовая фраза начинается со слова «\(value.firstWord)» и отправлена по SMS"
        case .authenticationCodeTypeCall(let value):
            source = "Код будет продиктован в телефонном звонке"
            length = value.length
        case .authenticationCodeTypeFlashCall(let value):
            source = "Введите номер звонящего (шаблон: \(value.pattern))"
        case .authenticationCodeTypeMissedCall(let value):
            source = "Введите последние цифры пропущенного звонка (начало: \(value.phoneNumberPrefix))"
            length = value.length
        case .authenticationCodeTypeFragment(let value):
            source = "Код отправлен на fragment.com"
            length = value.length
        case .authenticationCodeTypeFirebaseAndroid(let value):
            source = "Код отправлен через Firebase"
            length = value.length
        case .authenticationCodeTypeFirebaseIos(let value):
            source = "Код отправлен через Firebase"
            length = value.length
        default:
            source = "Код отправлен"
        }

        var nextTitle: String?
        if let next = info.nextType {
            switch next {
            case .authenticationCodeTypeSms:
                nextTitle = "SMS"
            case .authenticationCodeTypeCall, .authenticationCodeTypeFlashCall, .authenticationCodeTypeMissedCall:
                nextTitle = "звонок"
            case .authenticationCodeTypeTelegramMessage:
                nextTitle = "Telegram"
            case .authenticationCodeTypeFragment:
                nextTitle = "fragment.com"
            default:
                nextTitle = nil
            }
        }

        return SkyCodeInfo(
            phoneNumber: info.phoneNumber,
            length: max(0, length),
            sourceTitle: source,
            nextSourceTitle: nextTitle,
            timeout: max(0, info.timeout)
        )
    }

    // MARK: - Загрузка данных после входа

    private func onReady() {
        guard let client else { return }
        deletedMessages = SkyDeletedStore.shared.items
        try? client.getMe { [weak self] result in
            if case .success(let user) = result {
                DispatchQueue.main.async {
                    guard let self else { return }
                    let sky = self.makeUser(user)
                    self.me = sky
                    self.users[user.id] = sky
                    self.rebuildChats()
                }
            }
        }
        loadChatsFromServer()
        resolveCreator()
    }

    private func loadChatsFromServer() {
        guard let client else { return }
        try? client.loadChats(chatList: .chatListMain, limit: 100) { [weak self] _ in
            guard let self else { return }
            try? client.getChats(chatList: .chatListMain, limit: 100) { [weak self] result in
                guard let self else { return }
                if case .success(let list) = result {
                    for chatId in list.chatIds {
                        try? client.getChat(chatId: chatId) { [weak self] chatResult in
                            if case .success(let chat) = chatResult {
                                DispatchQueue.main.async {
                                    self?.storeChat(chat)
                                }
                            }
                        }
                    }
                }
                DispatchQueue.main.async {
                    self.chatsLoaded = true
                    self.rebuildChats()
                }
            }
        }
    }

    private func resolveCreator() {
        guard let client, creatorChatId == nil, !resolvingCreator else { return }
        resolvingCreator = true
        try? client.searchPublicChat(username: creatorUsername) { [weak self] result in
            guard let self else { return }
            DispatchQueue.main.async {
                self.resolvingCreator = false
                if case .success(let chat) = result {
                    self.creatorChatId = chat.id
                    self.storeChat(chat)
                    self.rebuildChats()
                    if case .chatTypePrivate(let info) = chat.type {
                        self.creatorUserId = info.userId
                        self.fetchUser(info.userId)
                    }
                }
            }
        }
    }

    /// Глобальный поиск публичного чата или пользователя по @username.
    func resolvePublicChat(username raw: String, completion: @escaping (Int64?, String?) -> Void) {
        guard let client else {
            completion(nil, "TDLib ещё не запущен")
            return
        }
        let clean = raw.trimmingCharacters(in: CharacterSet(charactersIn: "@ "))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            completion(nil, "Введите имя пользователя")
            return
        }
        try? client.searchPublicChat(username: clean) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                switch result {
                case .success(let chat):
                    self.storeChat(chat)
                    self.rebuildChats()
                    completion(chat.id, nil)
                case .failure(let error):
                    completion(nil, self.describe(error))
                }
            }
        }
    }

    // MARK: - Пользователи

    private func makeUser(_ user: User) -> SkyUser {
        let names = user.usernames?.activeUsernames ?? []
        let creatorLower = creatorUsername.lowercased()
        let matchedCreator = names.contains { $0.lowercased() == creatorLower }
        let username = names.first { $0.lowercased() == creatorLower } ?? names.first
        let fullName = [user.firstName, user.lastName]
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        let photoId: Int? = {
            if let fileId = user.profilePhoto?.big.id, fileId != 0 { return fileId }
            if let fileId = user.profilePhoto?.small.id, fileId != 0 { return fileId }
            return nil
        }()
        var isBot = false
        if case .userTypeBot = user.type { isBot = true }
        return SkyUser(
            id: user.id,
            firstName: user.firstName,
            lastName: user.lastName,
            displayName: fullName.isEmpty ? "Без имени" : fullName,
            username: username,
            photoFileId: photoId,
            phoneNumber: user.phoneNumber,
            isCreator: matchedCreator || user.id == creatorUserId,
            isPremium: user.isPremium,
            isBot: isBot
        )
    }

    /// Загружает (и кэширует) пользователя по его ID.
    func fetchUser(_ userId: Int64) {
        guard let client, users[userId] == nil else { return }
        try? client.getUser(userId: userId) { [weak self] result in
            if case .success(let user) = result {
                DispatchQueue.main.async {
                    guard let self else { return }
                    let sky = self.makeUser(user)
                    self.users[userId] = sky
                    if sky.isCreator {
                        self.creatorUserId = userId
                        self.rebuildChats()
                    }
                }
            }
        }
    }

    func username(for chat: SkyChat) -> String? {
        if isCreator(chat: chat) { return creatorUsername }
        if let userId = chat.kind.userId {
            return users[userId]?.username
        }
        return nil
    }

    // MARK: - Чаты

    private func ensureChatItem(_ chatId: Int64) -> SkyChat? {
        if let item = chatItems[chatId] { return item }
        guard let raw = rawChats[chatId] else { return nil }
        let item = makeChat(raw)
        chatItems[chatId] = item
        return item
    }

    private func makeChat(_ chat: Chat) -> SkyChat {
        var item = SkyChat(
            id: chat.id,
            title: chat.title,
            kind: SkyTDLib.chatKind(chat.type),
            photoFileId: SkyTDLib.photoFileId(chat.photo),
            lastMessage: chat.lastMessage.map { makeLast($0) },
            unreadCount: chat.unreadCount,
            order: 0,
            isPinned: false,
            hasMainPosition: false
        )
        if let main = SkyTDLib.mainPosition(chat.positions) {
            item.order = main.order.rawValue
            item.isPinned = main.isPinned
            item.hasMainPosition = main.order.rawValue != 0
        }
        return item
    }

    private func makeLast(_ message: Message) -> SkyLastMessage {
        SkyLastMessage(
            id: message.id,
            text: SkyTDLib.previewText(message),
            date: message.date,
            isOutgoing: message.isOutgoing
        )
    }

    private func storeChat(_ chat: Chat) {
        rawChats[chat.id] = chat
        if var item = chatItems[chat.id] {
            item.title = chat.title
            item.kind = SkyTDLib.chatKind(chat.type)
            item.photoFileId = SkyTDLib.photoFileId(chat.photo)
            chatItems[chat.id] = item
        } else {
            chatItems[chat.id] = makeChat(chat)
        }
        rebuildChats()
    }

    private func rebuildChats() {
        var visible: [SkyChat] = []
        for var item in chatItems.values where item.hasMainPosition {
            if let meId = me?.id, let userId = item.kind.userId, userId == meId {
                item.title = "Избранное"
            }
            visible.append(item)
        }
        visible.sort { first, second in
            if first.isPinned != second.isPinned {
                return first.isPinned && !second.isPinned
            }
            if first.order != second.order {
                return first.order > second.order
            }
            let firstDate = first.lastMessage?.date ?? 0
            let secondDate = second.lastMessage?.date ?? 0
            if firstDate != secondDate {
                return firstDate > secondDate
            }
            return first.id > second.id
        }
        chats = visible
    }

    func chat(for chatId: Int64) -> SkyChat? {
        chats.first { $0.id == chatId } ?? chatItems[chatId]
    }

    var totalUnread: Int {
        chats.reduce(0) { $0 + max(0, $1.unreadCount) }
    }

    func isCreator(chat: SkyChat) -> Bool {
        if chat.id == creatorChatId { return true }
        if let userId = chat.kind.userId, userId == creatorUserId { return true }
        return false
    }

    var creatorAvatarFileId: Int? {
        if let creatorUserId, let user = users[creatorUserId] {
            return user.photoFileId
        }
        if let creatorChatId, let chat = chatItems[creatorChatId] {
            return chat.photoFileId
        }
        return nil
    }

    // MARK: - История сообщений

    func openChat(_ chatId: Int64) {
        guard let client else { return }
        activeChatId = chatId
        if !ghostMode { try? client.openChat(chatId: chatId) { _ in } }
        if messages[chatId] == nil {
            loadHistory(chatId)
        } else if let lastIncoming = messages[chatId]?.last(where: { !$0.isOutgoing }) {
            markRead(chatId: chatId, ids: [lastIncoming.id])
        }
    }

    func closeChat(_ chatId: Int64) {
        if activeChatId == chatId {
            activeChatId = nil
        }
        if let client {
            try? client.closeChat(chatId: chatId) { _ in }
        }
    }

    private func loadHistory(_ chatId: Int64) {
        guard let client, !historyLoading.contains(chatId) else { return }
        historyLoading.insert(chatId)
        if messages[chatId] == nil {
            messages[chatId] = []
        }
        historyErrors[chatId] = nil

        try? client.getChatHistory(
            chatId: chatId,
            fromMessageId: 0,
            limit: 50,
            offset: 0,
            onlyLocal: false
        ) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let history):
                let fetched = history.messages ?? []
                DispatchQueue.main.async {
                    var merged: [Int64: Message] = [:]
                    for message in fetched { merged[message.id] = message }
                    for message in self.messages[chatId] ?? [] { merged[message.id] = message }
                    let sorted = merged.values.sorted { self.messageBefore($0, $1) }
                    self.messages[chatId] = sorted
                    self.historyLoaded.insert(chatId)
                    self.historyLoading.remove(chatId)
                    self.hasMoreHistory[chatId] = fetched.count >= 50
                    if let lastIncoming = sorted.last(where: { !$0.isOutgoing }) {
                        self.markRead(chatId: chatId, ids: [lastIncoming.id])
                    }
                }

            case .failure(let error):
                let text = self.describe(error)
                DispatchQueue.main.async {
                    self.historyErrors[chatId] = text
                    self.historyLoaded.insert(chatId)
                    self.historyLoading.remove(chatId)
                    self.hasMoreHistory[chatId] = false
                }
            }
        }
    }

    func reloadHistory(_ chatId: Int64) {
        historyLoading.remove(chatId)
        historyLoaded.remove(chatId)
        historyErrors[chatId] = nil
        hasMoreHistory[chatId] = nil
        messages[chatId] = []
        loadHistory(chatId)
    }

    func loadOlder(_ chatId: Int64) {
        guard let client,
              !historyLoading.contains(chatId),
              hasMoreHistory[chatId] == true,
              let oldest = messages[chatId]?.first else { return }
        historyLoading.insert(chatId)

        try? client.getChatHistory(
            chatId: chatId,
            fromMessageId: oldest.id,
            limit: 50,
            offset: 0,
            onlyLocal: false
        ) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let history):
                let fetched = (history.messages ?? []).filter { $0.id != oldest.id }
                DispatchQueue.main.async {
                    var merged: [Int64: Message] = [:]
                    for message in self.messages[chatId] ?? [] { merged[message.id] = message }
                    for message in fetched where merged[message.id] == nil { merged[message.id] = message }
                    self.messages[chatId] = merged.values.sorted { self.messageBefore($0, $1) }
                    if fetched.count < 49 {
                        self.hasMoreHistory[chatId] = false
                    }
                    self.historyLoading.remove(chatId)
                }

            case .failure:
                DispatchQueue.main.async {
                    self.hasMoreHistory[chatId] = false
                    self.historyLoading.remove(chatId)
                }
            }
        }
    }

    private func handleNewMessage(_ message: Message) {
        let chatId = message.chatId
        if activeChatId == chatId {
            upsert(message)
            if !message.isOutgoing {
                markRead(chatId: chatId, ids: [message.id])
            }
        } else if messages[chatId] != nil {
            upsert(message)
        }
    }

    private func upsert(_ message: Message) {
        var list = messages[message.chatId] ?? []
        if let index = list.firstIndex(where: { $0.id == message.id }) {
            list[index] = message
        } else {
            list.append(message)
        }
        list.sort { messageBefore($0, $1) }
        messages[message.chatId] = list
    }

    private func replaceMessage(chatId: Int64, oldId: Int64, with message: Message) {
        guard var list = messages[chatId] else { return }
        list.removeAll { $0.id == oldId }
        if let index = list.firstIndex(where: { $0.id == message.id }) {
            list[index] = message
        } else {
            list.append(message)
        }
        list.sort { messageBefore($0, $1) }
        messages[chatId] = list
    }

    private func refreshMessage(chatId: Int64, messageId: Int64) {
        guard let client, messages[chatId] != nil else { return }
        try? client.getMessage(chatId: chatId, messageId: messageId) { [weak self] result in
            if case .success(let message) = result {
                DispatchQueue.main.async {
                    guard let self, self.messages[chatId] != nil else { return }
                    self.upsert(message)
                }
            }
        }
    }

    private func messageBefore(_ first: Message, _ second: Message) -> Bool {
        if first.date != second.date { return first.date < second.date }
        return first.id < second.id
    }

    private func markRead(chatId: Int64, ids: [Int64]) {
        guard !ghostMode, let client, !ids.isEmpty else { return }
        try? client.viewMessages(chatId: chatId, forceRead: true, messageIds: ids, source: nil) { _ in }
    }

    // MARK: - Удалённые сообщения

    /// Сохраняет снимки сообщений в локальный архив удалённых (дубли игнорируются).
    private func archiveDeleted(_ list: [Message]) {
        guard !list.isEmpty else { return }
        let snapshots: [SkyDeletedMessage] = list.map { message in
            let content = SkyTDLib.archiveContent(message)
            let title = chatItems[message.chatId]?.title ?? chats.first(where: { $0.id == message.chatId })?.title ?? "Чат"
            return SkyDeletedMessage(
                messageId: message.id,
                chatId: message.chatId,
                chatTitle: title,
                date: message.date,
                deletedAt: Foundation.Date(),
                isOutgoing: message.isOutgoing,
                text: content.text,
                kind: content.kind
            )
        }
        if SkyDeletedStore.shared.add(snapshots) {
            deletedMessages = SkyDeletedStore.shared.items
        }
    }

    /// Удалённые сообщения в хронологическом порядке (для вставки в ленту чата).
    func deletedForChat(_ chatId: Int64) -> [SkyDeletedMessage] {
        deletedMessages.filter { $0.chatId == chatId }
    }

    /// Удалённые сообщения для архива: новые сверху. Если chatId == nil — по всем чатам.
    func deletedArchive(chatId: Int64?) -> [SkyDeletedMessage] {
        let filtered: [SkyDeletedMessage]
        if let chatId {
            filtered = deletedMessages.filter { $0.chatId == chatId }
        } else {
            filtered = deletedMessages
        }
        return filtered.sorted { first, second in
            if first.deletedAt != second.deletedAt { return first.deletedAt > second.deletedAt }
            return first.messageId > second.messageId
        }
    }

    func deletedCount(chatId: Int64? = nil) -> Int {
        if let chatId {
            return deletedMessages.reduce(0) { $0 + ($1.chatId == chatId ? 1 : 0) }
        }
        return deletedMessages.count
    }

    /// Удалить сообщение в Telegram (у всех или только у себя). Перед удалением снимок попадёт в архив.
    func deleteMessage(chatId: Int64, messageId: Int64, revoke: Bool) {
        guard let client else { return }
        let snapshot = messages[chatId]?.first(where: { $0.id == messageId })
        chatError = nil
        do {
            try client.deleteMessages(chatId: chatId, messageIds: [messageId], revoke: revoke) { [weak self] result in
                DispatchQueue.main.async {
                    guard let self else { return }
                    switch result {
                    case .success:
                        if let snapshot {
                            self.archiveDeleted([snapshot])
                        }
                        if var list = self.messages[chatId] {
                            list.removeAll { $0.id == messageId }
                            self.messages[chatId] = list
                        }
                    case .failure(let error):
                        self.chatError = self.describe(error)
                    }
                }
            }
        } catch {
            chatError = describe(error)
        }
    }

    /// Очистить архив удалённых: для одного чата или полностью.
    func clearDeleted(chatId: Int64?) {
        SkyDeletedStore.shared.removeAll(chatId: chatId)
        deletedMessages = SkyDeletedStore.shared.items
    }

    /// Убрать один снимок из архива удалённых.
    func removeDeletedItem(chatId: Int64, messageId: Int64) {
        SkyDeletedStore.shared.remove(chatId: chatId, messageId: messageId)
        deletedMessages = SkyDeletedStore.shared.items
    }

    // MARK: - Отправка сообщений

    func sendMessage(chatId: Int64, text: String) {
        guard let client else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let content = InputMessageContent.inputMessageText(
            InputMessageText(
                clearDraft: true,
                linkPreviewOptions: nil,
                text: FormattedText(entities: [], text: trimmed)
            )
        )
        chatError = nil
        do {
            try client.sendMessage(
                chatId: chatId,
                inputMessageContent: content,
                options: nil,
                replyMarkup: nil,
                replyTo: nil,
                topicId: nil
            ) { [weak self] result in
                guard let self else { return }
                switch result {
                case .success(let message):
                    DispatchQueue.main.async {
                        if self.messages[chatId] != nil {
                            self.upsert(message)
                        }
                    }
                case .failure(let error):
                    let description = self.describe(error)
                    DispatchQueue.main.async {
                        self.chatError = description
                    }
                }
            }
        } catch {
            chatError = describe(error)
        }
    }

    // MARK: - Файлы (аватары и фото)

    func requestFile(fileId: Int) {
        guard fileId > 0, filePaths[fileId] == nil, !downloadingFiles.contains(fileId), let client else { return }
        downloadingFiles.insert(fileId)
        try? client.downloadFile(fileId: fileId, limit: 0, offset: 0, priority: 4, synchronous: false) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                if case .success(let file) = result,
                   file.local.isDownloadingCompleted,
                   !file.local.path.isEmpty {
                    self.filePaths[file.id] = file.local.path
                }
                self.downloadingFiles.remove(fileId)
            }
        }
    }

    private func applyFile(_ file: File) {
        let completed = file.local.isDownloadingCompleted && !file.local.path.isEmpty
        if completed {
            if filePaths[file.id] != file.local.path {
                filePaths[file.id] = file.local.path
            }
            downloadingFiles.remove(file.id)
        }
    }

    // MARK: - Ошибки

    private func describe(_ error: Swift.Error) -> String {
        guard let td = error as? TDLibKit.Error else {
            return error.localizedDescription
        }
        let hint: String
        switch td.message {
        case "API_ID_INVALID", "API_ID_PUBLISHED_FLOOD", "API_ID_INVALID_SCHEME":
            hint = "Telegram отклонил конфигурацию приложения."
        case "PHONE_NUMBER_INVALID":
            hint = "Неверный номер телефона. Укажите номер в международном формате, например +7 999 123-45-67"
        case "PHONE_NUMBER_FLOOD":
            hint = "Слишком много попыток. Попробуйте позже"
        case "PHONE_CODE_INVALID":
            hint = "Неверный код подтверждения"
        case "PHONE_CODE_EXPIRED":
            hint = "Код устарел. Запросите новый"
        case "PHONE_CODE_FLOOD":
            hint = "Слишком много неверных попыток. Попробуйте позже"
        case "PASSWORD_HASH_INVALID":
            hint = "Неверный пароль"
        case "EMAIL_ADDRESS_INVALID":
            hint = "Неверный адрес электронной почты"
        case "EMAIL_CODE_INVALID":
            hint = "Неверный код из письма"
        case "EMAIL_CODE_EXPIRED":
            hint = "Код из письма устарел. Запросите новый"
        case "USERNAME_NOT_OCCUPIED", "USERNAME_INVALID":
            hint = "Такого имени пользователя не существует"
        default:
            hint = td.message
        }
        return "\(hint) (код \(td.code))"
    }
}
