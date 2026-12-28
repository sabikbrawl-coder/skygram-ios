import SwiftUI
import UIKit

/// Нативный экран входа: API-ключи, телефон, код, облачный пароль, регистрация, email и подтверждение на другом устройстве.
struct AuthFlowView: View {
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings

    @State private var apiIdField = ""
    @State private var apiHashField = ""
    @State private var phoneField = ""
    @State private var codeField = ""
    @State private var passwordField = ""
    @State private var firstNameField = ""
    @State private var lastNameField = ""
    @State private var emailField = ""
    @State private var emailCodeField = ""
    @State private var localError: String?
    @FocusState private var focusedField: Field?

    enum Field: Hashable {
        case apiId
        case apiHash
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
                    stageContent
                    if let message = localError ?? service.authError {
                        errorBanner(message)
                    }
                    footer
                }
                .padding(.horizontal, 22)
                .padding(.top, 14)
                .padding(.bottom, 28)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    // MARK: - Шапка и подвал

    private var header: some View {
        VStack(spacing: 10) {
            BrandMark(size: 84)
            Text("СкайГрам")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
            Text("нативный клиент Telegram")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.72))
        }
        .padding(.top, 6)
    }

    private var footer: some View {
        Text("SkyGram Native • TDLib 1.8.71 • MTProto без WebView")
            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
            .foregroundColor(.white.opacity(0.5))
            .multilineTextAlignment(.center)
    }

    // MARK: - Содержимое текущего этапа

    @ViewBuilder
    private var stageContent: some View {
        switch service.authStage {
        case .needsCredentials:
            credentialsCard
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

    // MARK: - Карточки этапов

    private var credentialsCard: some View {
        card(
            title: "Резервное подключение",
            subtitle: "Обычно этот экран не появляется: SkyGram входит сразу по номеру телефона. Он открылся, потому что встроенные ключи Telegram сейчас не сработали. Попробуйте их ещё раз или вставьте собственные api_id и api_hash с my.telegram.org (раздел «API development tools») — они сохранятся в Keychain."
        ) {
            glassField("api_id (например, 1234567)", text: $apiIdField, field: .apiId, keyboard: .numberPad)
            glassField("api_hash (32 символа)", text: $apiHashField, field: .apiHash)
            primaryButton("Продолжить", icon: "arrow.right") {
                submitCredentials()
            }
            Button {
                localError = nil
                service.useBuiltInCredentials()
            } label: {
                Text("Попробовать встроенные ключи")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundColor(settings.accent.color)
            }
            .buttonStyle(.plain)
            .disabled(service.isBusy)
            Link(destination: URL(string: "https://my.telegram.org/apps")!) {
                HStack(spacing: 7) {
                    Image(systemName: "safari.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text("Открыть my.telegram.org")
                        .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 12, weight: .heavy))
                }
                .foregroundColor(Color(hex: "#CFE0FF"))
                .padding(.horizontal, 13)
                .frame(height: 42)
                .frame(maxWidth: .infinity)
                .background(Capsule().fill(Color.white.opacity(0.10)))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
            }
        }
    }

    private var phoneCard: some View {
        card(
            title: "Вход в Telegram",
            subtitle: "Введите номер телефона в международном формате. Код подтверждения придёт в Telegram или по SMS."
        ) {
            glassField("+7 999 123-45-67", text: $phoneField, field: .phone, keyboard: .phonePad)
            primaryButton("Получить код", icon: "paperplane.fill") {
                submitPhone()
            }
            Text("SkyGram — неофициальный клиент и не связан с Telegram. Сообщения передаются напрямую через MTProto (TDLib).")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(.white.opacity(0.55))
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
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.6))
            }
            Button {
                localError = nil
                service.resendCode()
            } label: {
                Text("Отправить код ещё раз")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundColor(settings.accent.color)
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
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.55))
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
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(.white.opacity(0.55))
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
                    .tint(.white)
                Text("Ожидаем подтверждение…")
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.78))
            }
        }
    }

    // MARK: - Действия

    private func submitCredentials() {
        localError = nil
        let idText = apiIdField.trimmingCharacters(in: .whitespacesAndNewlines)
        let hash = apiHashField.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let apiId = Int(idText), apiId > 0 else {
            localError = "API ID должен быть положительным числом из my.telegram.org"
            return
        }
        guard hash.count >= 16 else {
            localError = "API hash слишком короткий. Скопируйте его целиком с my.telegram.org"
            return
        }
        focusedField = nil
        service.submitCredentials(apiId: apiId, apiHash: hash)
    }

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
        VStack(alignment: .leading, spacing: 13) {
            Text(title)
                .font(.system(size: 21, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
            }
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 26, strong: true)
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
        .font(.system(size: 16, weight: .semibold, design: .rounded))
        .foregroundColor(.white)
        .tint(settings.accent.color)
        .keyboardType(keyboard)
        .textInputAutocapitalization(capitalization)
        .autocorrectionDisabled(true)
        .focused($focusedField, equals: field)
        .padding(.horizontal, 14)
        .frame(height: 50)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.black.opacity(0.24)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
    }

    private func primaryButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if service.isBusy {
                    ProgressView()
                        .tint(Color(hex: "#10183A"))
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .heavy))
                }
                Text(title)
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
            }
            .foregroundColor(Color(hex: "#10183A"))
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "#D6D1FF"), Color(hex: "#A9C6FF")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.white.opacity(0.4), lineWidth: 1))
            .opacity(service.isBusy ? 0.6 : 1)
        }
        .buttonStyle(.plain)
        .disabled(service.isBusy)
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(Color(hex: "#FFD166"))
            Text(message)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundColor(.white)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(hex: "#7A2A3A").opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color(hex: "#FF8C9E").opacity(0.45), lineWidth: 1))
    }
}
