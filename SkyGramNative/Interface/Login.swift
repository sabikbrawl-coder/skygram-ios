import SwiftUI
import UIKit

/// Нативный экран входа в стиле Telegram: телефон, код, облачный пароль, регистрация, email и подтверждение на другом устройстве.
struct AuthFlowView: View {
    @Binding var preview: Bool
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings

    @State private var appId = ""
    @State private var appHash = ""
    @State private var editingApp = false
    @State private var phoneField = ""
    @State private var codeField = ""
    @State private var passwordField = ""
    @State private var firstNameField = ""
    @State private var lastNameField = ""
    @State private var emailField = ""
    @State private var emailCodeField = ""
    @State private var localError: String?
    @FocusState private var focusedField: Field?

    private var palette: SkyPalette { settings.palette }

    enum Field: Hashable {
        case phone
        case code
        case password
        case firstName
        case lastName
        case email
        case emailCode
    }

    var body: some View {
        ZStack {
            SkyBackground()
            ScrollView {
                VStack(spacing: 16) {
                    header
                    if service.authStage != .configurationUnavailable { SkyWSControl() }
                    if editingApp || service.authStage == .configurationUnavailable {
                        appCard
                    } else {
                        stageContent
                        if service.authStage == .waitPhone {
                            Button("Резерв: свои API ID и Hash") { editingApp = true }
                        }
                    }
                    if let message = localError ?? service.authError {
                        errorBanner(message)
                    }
                    Button("Посмотреть без входа") { preview = true }.padding()
                    footer
                }
                .padding(.horizontal, 22)
                .padding(.top, 18)
                .padding(.bottom, 28)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    // MARK: - Шапка и подвал

    private var header: some View {
        VStack(spacing: 8) {
            BrandMark(size: 84)
            Text("SkyGram")
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(palette.text)
            Text("нативный клиент Telegram")
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(palette.secondaryText)
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private var footer: some View {
        Text("SkyGram Native • TDLib 1.8.71 • MTProto без WebView")
            .font(.system(size: 12, weight: .regular))
            .foregroundColor(palette.secondaryText)
            .multilineTextAlignment(.center)
    }

    // MARK: - Содержимое текущего этапа

    @ViewBuilder
    private var stageContent: some View {
        switch service.authStage {
        case .configurationUnavailable:
            Text("Не удалось подключить приложение к Telegram встроенными ключами. Попробуй встроенные ключи ещё раз или укажи свои API ID и API Hash в резервном подключении.").multilineTextAlignment(.center).padding()
        case .waitPhone:
            phoneCard
        case .waitCode(let info):
            codeCard(info)
        case .waitPassword(let hint):
            passwordCard(hint)
        case .waitRegistration(let terms):
            registrationCard(terms)
        case .waitEmailAddress:
            emailCard
        case .waitEmailCode(let info):
            emailCodeCard(info)
        case .waitOtherDevice(let link):
            otherDeviceCard(link)
        case .waitPremium:
            premiumCard
        default:
            EmptyView()
        }
    }

    // MARK: - Карточки этапов (в стиле карточки входа Telegram)

    private var appCard: some View {
        let failed = service.authStage == .configurationUnavailable
        return card(
            title: "Резервное подключение",
            subtitle: failed
                ? "Telegram не принял встроенные ключи SkyGram. Нажми «Попробовать встроенные ключи» ещё раз или укажи API ID и API Hash своего приложения с my.telegram.org — они сохранятся в Связке ключей на этом iPhone."
                : "Обычно ничего вводить не нужно: SkyGram сразу просит номер телефона и входит со встроенными ключами. Свои API ID и API Hash с my.telegram.org нужны только как запасной вариант — они сохранятся в Связке ключей на этом iPhone."
        ) {
            Button {
                localError = nil
                appId = ""
                appHash = ""
                editingApp = false
                service.useBuiltInCredentials()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "key.fill")
                        .font(.system(size: 15, weight: .semibold))
                    Text("Попробовать встроенные ключи")
                        .font(.system(size: 16, weight: .semibold))
                }
                .foregroundColor(palette.accent)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(palette.accent.opacity(0.6), lineWidth: 1.2))
            }
            .buttonStyle(.plain)
            .disabled(service.isBusy)
            TextField("API ID",text:$appId).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
            SecureField("API Hash",text:$appHash).textInputAutocapitalization(.never).autocorrectionDisabled().textFieldStyle(.roundedBorder)
            primaryButton("Продолжить",icon:"arrow.right") {
                localError = nil
                service.configureApp(appId,appHash)
                if service.isBusy { appId = ""; appHash = ""; editingApp = false }
            }
            if editingApp && !failed {
                Button("Отмена") {
                    editingApp = false
                    appId = ""
                    appHash = ""
                    service.authError = nil
                }
            }
        }
    }

    private var phoneCard: some View {
        card(
            title: "Ваш номер телефона",
            subtitle: "Введите номер в международном формате. Код подтверждения придёт в Telegram или по SMS."
        ) {
            glassField("+7 999 123-45-67", text: $phoneField, field: .phone, keyboard: .phonePad)
            primaryButton("Далее", icon: "paperplane.fill") {
                submitPhone()
            }
            Text("SkyGram — неофициальный клиент и не связан с Telegram. Сообщения передаются напрямую через MTProto (TDLib).")
                .font(.system(size: 12, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func codeCard(_ info: SkyCodeInfo) -> some View {
        card(
            title: "Введите код",
            subtitle: "\(info.sourceTitle). Номер: \(info.phoneNumber)." + (info.length > 0 ? " Длина кода — \(info.length)." : "")
        ) {
            glassField(codePlaceholder(info.length), text: $codeField, field: .code, keyboard: .numbersAndPunctuation)
            primaryButton("Войти", icon: "checkmark") {
                submitCode()
            }
            if info.timeout > 0 {
                Text("Если код не пришёл, запросите его повторно примерно через \(info.timeout) с.")
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundColor(palette.secondaryText)
            }
            Button {
                localError = nil
                service.resendCode()
            } label: {
                Text("Отправить код ещё раз")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(palette.accent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
            }
            .buttonStyle(.plain)
            .disabled(service.isBusy)
        }
    }

    private func passwordCard(_ hint: String) -> some View {
        card(
            title: "Двухэтапная защита",
            subtitle: hint.isEmpty
                ? "Введите облачный пароль Telegram, установленный в настройках аккаунта."
                : "Подсказка к паролю: \(hint)"
        ) {
            glassField("Пароль", text: $passwordField, field: .password, secure: true)
            primaryButton("Войти", icon: "lock.open.fill") {
                localError = nil
                guard !passwordField.isEmpty else {
                    localError = "Введите пароль"
                    return
                }
                focusedField = nil
                service.submitPassword(passwordField)
            }
        }
    }

    private func registrationCard(_ terms: String) -> some View {
        card(
            title: "Регистрация в Telegram",
            subtitle: "Похоже, у этого номера ещё нет аккаунта Telegram. Укажите имя и фамилию, чтобы создать его."
        ) {
            glassField("Имя", text: $firstNameField, field: .firstName, capitalization: .words)
            glassField("Фамилия (необязательно)", text: $lastNameField, field: .lastName, capitalization: .words)
            primaryButton("Создать аккаунт", icon: "person.badge.plus") {
                localError = nil
                let first = firstNameField.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !first.isEmpty else {
                    localError = "Укажите имя"
                    return
                }
                focusedField = nil
                service.submitRegistration(firstName: first, lastName: lastNameField)
            }
            if !terms.isEmpty {
                Text("Создавая аккаунт, вы принимаете условия использования Telegram.")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(palette.secondaryText)
            }
        }
    }

    private var emailCard: some View {
        card(
            title: "Подтверждение по email",
            subtitle: "Telegram просит указать адрес электронной почты, чтобы подтвердить вход."
        ) {
            glassField("name@example.com", text: $emailField, field: .email, keyboard: .emailAddress)
            primaryButton("Получить код", icon: "envelope.fill") {
                localError = nil
                let value = emailField.trimmingCharacters(in: .whitespacesAndNewlines)
                guard value.contains("@"), value.count >= 5 else {
                    localError = "Введите корректный адрес почты"
                    return
                }
                focusedField = nil
                service.submitEmailAddress(value)
            }
        }
    }

    private func emailCodeCard(_ info: SkyEmailCodeInfo) -> some View {
        card(
            title: "Код из письма",
            subtitle: "Код отправлен на \(info.pattern)." + (info.length > 0 ? " Длина кода — \(info.length)." : "")
        ) {
            glassField("Код из письма", text: $emailCodeField, field: .emailCode, keyboard: .numberPad)
            primaryButton("Войти", icon: "checkmark") {
                localError = nil
                let value = emailCodeField.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !value.isEmpty else {
                    localError = "Введите код из письма"
                    return
                }
                focusedField = nil
                service.submitEmailCode(value)
            }
        }
    }

    private func otherDeviceCard(_ link: String) -> some View {
        card(
            title: "Подтвердите вход",
            subtitle: "Откройте ссылку на устройстве, где вы уже вошли в Telegram, и подтвердите вход. Этот экран обновится автоматически."
        ) {
            if let url = URL(string: link) {
                primaryButton("Открыть ссылку", icon: "link") {
                    UIApplication.shared.open(url)
                }
            }
            if !link.isEmpty {
                Text(link)
                    .font(.system(size: 11.5, weight: .regular, design: .monospaced))
                    .foregroundColor(palette.secondaryText)
                    .lineLimit(4)
                    .textSelection(.enabled)
            }
        }
    }

    private var premiumCard: some View {
        card(
            title: "Нужен Telegram Premium",
            subtitle: "Для продолжения Telegram предлагает оформить подписку Premium. Оформите её в официальном приложении Telegram и вернитесь в SkyGram."
        ) {
            HStack(spacing: 9) {
                ProgressView()
                    .tint(palette.secondaryText)
                Text("Ожидаем подтверждение…")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundColor(palette.secondaryText)
            }
        }
    }

    // MARK: - Действия


    private func submitPhone() {
        localError = nil
        let digits = phoneField.filter { $0.isNumber }
        guard digits.count >= 10 else {
            localError = "Введите номер телефона, например +7 999 123-45-67"
            return
        }
        focusedField = nil
        service.submitPhone(phoneField)
    }

    private func submitCode() {
        localError = nil
        let value = codeField.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            localError = "Введите код из сообщения"
            return
        }
        focusedField = nil
        service.submitCode(value)
    }

    private func codePlaceholder(_ length: Int) -> String {
        if length > 0 && length <= 8 {
            return String(repeating: "•", count: length)
        }
        return "Код подтверждения"
    }

    // MARK: - Компоненты

    private func card<Content: View>(title: String, subtitle: String?, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(palette.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 14.5, weight: .regular))
                    .foregroundColor(palette.secondaryText)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            content()
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func glassField(
        _ placeholder: String,
        text: Binding<String>,
        field: Field,
        keyboard: UIKeyboardType = .default,
        secure: Bool = false,
        capitalization: TextInputAutocapitalization = .never
    ) -> some View {
        Group {
            if secure {
                SecureField(placeholder, text: text)
            } else {
                TextField(placeholder, text: text)
            }
        }
        .textFieldStyle(.plain)
        .font(.system(size: 16, weight: .regular))
        .foregroundColor(palette.text)
        .tint(palette.accent)
        .keyboardType(keyboard)
        .textInputAutocapitalization(capitalization)
        .autocorrectionDisabled(true)
        .focused($focusedField, equals: field)
        .padding(.horizontal, 14)
        .frame(height: 50)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(palette.fieldBackground))
    }

    private func primaryButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if service.isBusy {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(palette.accent))
            .opacity(service.isBusy ? 0.6 : 1)
        }
        .buttonStyle(.plain)
        .disabled(service.isBusy)
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(palette.danger)
            Text(message)
                .font(.system(size: 13.5, weight: .regular))
                .foregroundColor(palette.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.danger.opacity(0.14)))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(palette.danger.opacity(0.35), lineWidth: 0.5))
    }
}
