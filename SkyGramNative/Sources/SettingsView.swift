import SwiftUI

// MARK: - Настройки

struct SettingsView: View {
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings

    let onOpenCreator: () -> Void
    let onOpenMusic: () -> Void
    let onOpenChat: (Int64) -> Void

    @State private var showLogoutDialog = false

    private var versionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "3.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    private var statusColor: Color {
        switch service.connection {
        case .ready: return Color(hex: "#3FE0C5")
        case .connecting, .updating: return Color(hex: "#FFD166")
        case .waiting: return Color(hex: "#FF8C9E")
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                topBar
                profileCard
                appearanceCard
                togglesCard
                musicCard
                creatorCard
                aboutCard
                logoutButton
                Text("SkyGram Native • сборка \(versionText)")
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.48))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 122)
        }
        .confirmationDialog(
            "Выйти из аккаунта?",
            isPresented: $showLogoutDialog,
            titleVisibility: .visible
        ) {
            Button("Выйти", role: .destructive) {
                service.logout()
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("TDLib удалит локальную базу сообщений на этом iPhone, а для нового входа снова понадобится код из Telegram. API-ключи и настройки оформления останутся на устройстве.")
        }
        .alert(
            "Не удалось выйти из аккаунта",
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

    // MARK: - Шапка

    private var topBar: some View {
        HStack(spacing: 11) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Настройки")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                HStack(spacing: 5) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 7, height: 7)
                    Text("TDLib · \(service.connection.label)")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.68))
                }
            }
            Spacer(minLength: 0)
            BrandMark(size: 38)
        }
    }

    // MARK: - Мой профиль

    private var profileCard: some View {
        HStack(spacing: 13) {
            AvatarView(fileId: service.me?.photoFileId, title: service.me?.displayName ?? "SkyGram", size: 58)
            VStack(alignment: .leading, spacing: 4) {
                Text(service.me?.displayName ?? "Аккаунт Telegram")
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                if let username = service.me?.username, !username.isEmpty {
                    Text("@\(username)")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundColor(Color(hex: "#BFD2FF"))
                        .lineLimit(1)
                }
                if let phone = service.me?.phoneNumber, !phone.isEmpty {
                    Text(phone)
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.64))
                }
            }
            Spacer(minLength: 0)
            if service.me?.isCreator == true {
                VerifiedBadge(size: 18)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 24, strong: true)
    }

    // MARK: - Оформление

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle(icon: "paintpalette.fill", title: "Оформление")

            VStack(alignment: .leading, spacing: 8) {
                caption("Тема фона")
                HStack(spacing: 8) {
                    ForEach(SkyThemePreset.allCases) { preset in
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                settings.theme = preset
                            }
                        } label: {
                            VStack(spacing: 6) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: preset.background,
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .frame(height: 42)
                                    if settings.theme == preset {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 20, weight: .bold))
                                            .foregroundColor(.white)
                                            .shadow(color: .black.opacity(0.35), radius: 4, x: 0, y: 2)
                                    }
                                }
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(Color.white.opacity(settings.theme == preset ? 0.75 : 0.16), lineWidth: settings.theme == preset ? 1.6 : 1)
                                )

                                Text(preset.title)
                                    .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                                    .foregroundColor(settings.theme == preset ? .white : .white.opacity(0.68))
                            }
                            .padding(6)
                            .frame(maxWidth: .infinity)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(Color.white.opacity(settings.theme == preset ? 0.12 : 0.05))
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Тема \(preset.title)")
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                caption("Акцент")
                HStack(spacing: 10) {
                    ForEach(SkyAccentOption.allCases) { option in
                        Button {
                            settings.accent = option
                        } label: {
                            VStack(spacing: 5) {
                                ZStack {
                                    Circle()
                                        .fill(option.color)
                                        .frame(width: 34, height: 34)
                                    if settings.accent == option {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 13, weight: .black))
                                            .foregroundColor(Color(hex: "#10183A"))
                                    }
                                }
                                .overlay(
                                    Circle().strokeBorder(Color.white.opacity(settings.accent == option ? 0.85 : 0.18), lineWidth: settings.accent == option ? 2 : 1)
                                )
                                Text(option.title)
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .foregroundColor(.white.opacity(settings.accent == option ? 0.92 : 0.6))
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Акцент \(option.title)")
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                caption("Стиль пузырей сообщений")
                HStack(spacing: 8) {
                    ForEach(SkyBubbleStyle.allCases) { style in
                        Button {
                            settings.bubbleStyle = style
                        } label: {
                            Text(style.title)
                                .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                                .foregroundColor(settings.bubbleStyle == style ? Color(hex: "#10183A") : .white.opacity(0.82))
                                .frame(maxWidth: .infinity)
                                .frame(height: 38)
                                .background(
                                    Capsule().fill(
                                        settings.bubbleStyle == style
                                            ? settings.accent.color
                                            : Color.white.opacity(0.08)
                                    )
                                )
                                .overlay(
                                    Capsule().strokeBorder(Color.white.opacity(settings.bubbleStyle == style ? 0.35 : 0.12), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Стиль пузырей \(style.title)")
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 24)
    }

    // MARK: - Переключатели

    private var togglesCard: some View {
        VStack(spacing: 0) {
            Toggle(isOn: $settings.squareAvatars) {
                HStack(spacing: 10) {
                    Image(systemName: "square.fill.on.square.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(settings.accent.color)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Квадратные аватары")
                            .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                        Text("Скруглённые квадраты вместо кругов")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.6))
                    }
                }
            }
            .toggleStyle(SwitchToggleStyle(tint: settings.accent.color))
            .padding(.vertical, 12)

            Rectangle()
                .fill(Color.white.opacity(0.10))
                .frame(height: 1)

            Toggle(isOn: $settings.largeText) {
                HStack(spacing: 10) {
                    Image(systemName: "textformat.size")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(settings.accent.color)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Крупный текст сообщений")
                            .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                        Text("15,5 → 18 pt в пузырях чата")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.6))
                    }
                }
            }
            .toggleStyle(SwitchToggleStyle(tint: settings.accent.color))
            .padding(.vertical, 12)
        }
        .padding(.horizontal, 16)
        .glassCard(radius: 24)
    }

    // MARK: - Музыка

    private var musicCard: some View {
        Button(action: onOpenMusic) {
            HStack(spacing: 13) {
                Image("MusicCover")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 54, height: 54)
                    .background(
                        LinearGradient(
                            colors: [Color(hex: "#9FB6FF"), Color(hex: "#4258BB"), Color(hex: "#1D2A6B")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                    )

                VStack(alignment: .leading, spacing: 3) {
                    Text("Избранное · плеер SkyGram")
                        .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                    Text("red weather — ONDA ANDAR")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundColor(Color(hex: "#BFD2FF"))
                    Text("Демо-трек уже вшит в приложение")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.58))
                }
                Spacer(minLength: 0)
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundColor(settings.accent.color)
            }
            .padding(12)
            .glassCard(radius: 24)
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Открыть плеер Избранное")
    }

    // MARK: - Создатель SkyGram

    private var creatorCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack(alignment: .bottomTrailing) {
                    AvatarView(fileId: service.creatorAvatarFileId, title: "Пача", size: 54)
                    VerifiedBadge(size: 18)
                        .offset(x: 4, y: 4)
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Text("@pachadurovtg")
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                        VerifiedBadge(size: 14)
                    }
                    CreatorPill()
                }
                Spacer(minLength: 0)
            }

            Text("Синий значок с галочкой и плашка «Создатель SkyGram» — фирменные элементы SkyGram для автора проекта. Это не официальная верификация Telegram; SkyGram — неофициальный клиент и не связан с Telegram.")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(.white.opacity(0.68))
                .fixedSize(horizontal: false, vertical: true)

            Button(action: onOpenCreator) {
                HStack(spacing: 7) {
                    Image(systemName: "person.crop.circle.badge.checkmark")
                        .font(.system(size: 14, weight: .bold))
                    Text("Открыть чат и профиль создателя")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(Capsule().fill(Color.white.opacity(0.12)))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 24, strong: true)
    }

    // MARK: - О приложении

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle(icon: "info.circle.fill", title: "О SkyGram Native")

            aboutRow("Движок", "TDLib 1.8.71 (Swiftgram/TDLibKit) — официальная библиотека Telegram, MTProto напрямую с iPhone")
            aboutRow("Интерфейс", "нативный SwiftUI, без WebView и Telegram Web")
            aboutRow("Версия", versionText)
            aboutRow("API-ключи", "встроенные ключи Telegram Desktop (2040): вход сразу по номеру, коду и облачному паролю; свои ключи — только как резерв")
            aboutRow("Данные", "база TDLib и медиафайлы — в контейнере приложения на этом устройстве")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 24)
    }

    // MARK: - Выход

    private var logoutButton: some View {
        Button {
            showLogoutDialog = true
        } label: {
            HStack(spacing: 8) {
                if service.isBusy {
                    ProgressView()
                        .tint(Color(hex: "#FFB4B4"))
                } else {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                        .font(.system(size: 15, weight: .bold))
                }
                Text("Выйти из аккаунта")
                    .font(.system(size: 15.5, weight: .heavy, design: .rounded))
            }
            .foregroundColor(Color(hex: "#FFB4B4"))
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(hex: "#7A2A3A").opacity(0.42))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color(hex: "#FF8C9E").opacity(0.40), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(service.isBusy)
    }

    // MARK: - Мелочи

    private func sectionTitle(icon: String, title: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(settings.accent.color)
            Text(title)
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12.5, weight: .bold, design: .rounded))
            .foregroundColor(.white.opacity(0.64))
    }

    private func aboutRow(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                .foregroundColor(settings.accent.color.opacity(0.95))
            Text(value)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white.opacity(0.78))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
