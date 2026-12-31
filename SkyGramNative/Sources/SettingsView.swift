import SwiftUI

// MARK: - Настройки в стиле Telegram

struct SettingsView: View {
    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings

    let onOpenCreator: () -> Void
    let onOpenMusic: () -> Void
    let onOpenChat: (Int64) -> Void

    @State private var showLogoutDialog = false
    @State private var showDeletedArchive = false
    @State private var showClearArchiveDialog = false

    private var palette: SkyPalette { settings.palette }
    private var deletedTotal: Int { service.deletedCount() }

    private var versionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "4.6"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "7"
        return "\(version) (\(build))"
    }

    private var statusColor: Color {
        switch service.connection {
        case .ready: return palette.success
        case .connecting, .updating: return palette.warning
        case .waiting: return palette.danger
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex:"#5687ca"), Color(hex:"#526db4"), palette.groupedBackground], startPoint: .top, endPoint: .bottom).ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    topBar
                    profileSection
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle(isOn: $service.ghostMode) {
                            Label("Режим призрака", systemImage: "eye.slash.fill")
                        }.tint(.teal)
                        Text("При просмотре чатов SkyGram не отправляет отметки о прочтении. Статус в сети и действия в других клиентах остаются видимыми.")
                            .font(.caption).foregroundStyle(.secondary)
                    }.padding(16).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20)).padding(.horizontal,16)
                    SkyWSControl()
                    appearanceSection
                    deletedSection
                    musicSection
                    creatorSection
                    aboutSection
                    logoutButton
                    Text("SkyGram Native • сборка \(versionText)")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(palette.secondaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 2)
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 26)
            }
        }
        .sheet(isPresented: $showDeletedArchive) {
            DeletedArchiveView(chatId: nil)
        }
        .confirmationDialog(
            "Очистить весь архив удалённых?",
            isPresented: $showClearArchiveDialog,
            titleVisibility: .visible
        ) {
            Button("Очистить", role: .destructive) {
                service.clearDeleted(chatId: nil)
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Снимки удалённых сообщений будут удалены с этого iPhone без возможности восстановления.")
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
            Text("TDLib удалит локальную базу сообщений и архив удалённых на этом iPhone, а для нового входа снова понадобится код из Telegram. Настройки оформления останутся на устройстве.")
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

    // MARK: Шапка

    private var topBar: some View {
        Text("SkyGram").font(.system(size:16, weight:.heavy, design:.rounded))
            .foregroundColor(.white).padding(.horizontal,16).padding(.vertical,6)
            .background(Color.white.opacity(0.2), in: Capsule()).frame(maxWidth:.infinity)
    }

    private var profileSection: some View {
        VStack(spacing: 10) {
            HStack(spacing:24) {
                Text("🪼").font(.title)
                AvatarView(fileId: service.me?.photoFileId, title: service.me?.displayName ?? "SkyGram", size: 102)
                Text("🪐").font(.title)
            }
            Text(service.me?.displayName ?? "SkyGram")
                .font(.system(size:26,weight:.heavy,design:.rounded))
            HStack {
                Circle().fill(statusColor).frame(width:8,height:8)
                Text(service.connection.label).font(.subheadline)
            }
            if let name = service.me?.username, !name.isEmpty {
                Text("@"+name).bold().padding(.horizontal,16).padding(.vertical,6)
                    .background(Color.black.opacity(0.17), in: Capsule())
            }
            Button(action:onOpenMusic) {
                Label("Музыка", systemImage:"music.note").bold()
                    .frame(maxWidth:.infinity).frame(height:64)
                    .background(LinearGradient(colors:[Color.indigo.opacity(0.7),Color.teal.opacity(0.6)],startPoint:.leading,endPoint:.trailing),in:RoundedRectangle(cornerRadius:20))
            }
        }.foregroundColor(.white).padding(.horizontal,16).frame(maxWidth:.infinity)
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            sectionHeader("Оформление")

            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        iconBox("moon.fill", tint: Color(hex: "#5856D6"))
                        Text("Тема")
                            .font(.system(size: 16, weight: .regular))
                            .foregroundColor(palette.text)
                    }
                    HStack(spacing: 10) {
                        ForEach(SkyThemePreset.allCases) { preset in
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    settings.theme = preset
                                }
                            } label: {
                                VStack(spacing: 6) {
                                    ZStack(alignment: .topTrailing) {
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .fill(
                                                LinearGradient(
                                                    colors: preset.chatBackground,
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                )
                                            )
                                            .frame(height: 56)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                    .strokeBorder(
                                                        settings.theme == preset ? palette.accent : palette.separator,
                                                        lineWidth: settings.theme == preset ? 2 : 0.5
                                                    )
                                            )
                                        if settings.theme == preset {
                                            ZStack {
                                                Circle().fill(Color.white).frame(width: 20, height: 20)
                                                Image(systemName: "checkmark")
                                                    .font(.system(size: 11, weight: .bold))
                                                    .foregroundColor(palette.accent)
                                            }
                                            .padding(5)
                                        }
                                    }
                                    Text(preset.title)
                                        .font(.system(size: 12.5, weight: settings.theme == preset ? .semibold : .regular))
                                        .foregroundColor(settings.theme == preset ? palette.accent : palette.text)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Тема \(preset.title)")
                        }
                    }
                    .padding(.leading, 41)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                iconDivider

                toggleRow(
                    "Крупный текст сообщений",
                    subtitle: "18 pt вместо 16,5 pt в пузырях чата",
                    icon: "textformat.size",
                    tint: Color(hex: "#007AFF"),
                    isOn: $settings.largeText
                )
            }
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    // MARK: Удалённые сообщения

    private var deletedSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            sectionHeader("Удалённые сообщения")

            VStack(spacing: 0) {
                toggleRow(
                    "Показывать удалённые в чатах",
                    subtitle: "Сообщения, удалённые после загрузки в SkyGram, остаются в ленте с пометкой «Удалено»",
                    icon: "eye.slash.fill",
                    tint: Color(hex: "#FF3B30"),
                    isOn: $settings.ghostMode
                )

                iconDivider

                Button {
                    showDeletedArchive = true
                } label: {
                    HStack(spacing: 12) {
                        iconBox("tray.full.fill", tint: Color(hex: "#FF9500"))
                        Text("Архив удалённых")
                            .font(.system(size: 16, weight: .regular))
                            .foregroundColor(palette.text)
                        Spacer(minLength: 0)
                        if deletedTotal > 0 {
                            Text("\(deletedTotal)")
                                .font(.system(size: 15, weight: .regular))
                                .foregroundColor(palette.secondaryText)
                        }
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(palette.secondaryText.opacity(0.7))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if deletedTotal > 0 {
                    iconDivider
                    Button {
                        showClearArchiveDialog = true
                    } label: {
                        HStack(spacing: 12) {
                            iconBox("trash.fill", tint: Color(hex: "#FF3B30"))
                            Text("Очистить архив удалённых")
                                .font(.system(size: 16, weight: .regular))
                                .foregroundColor(palette.danger)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Text("SkyGram сохраняет только сообщения, которые уже были загружены в приложении до удаления. Архив хранится локально на этом iPhone и очищается при выходе из аккаунта.")
                .font(.system(size: 12.5, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
        }
    }

    // MARK: Музыка

    private var musicSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            sectionHeader("Музыка")

            Button(action: onOpenMusic) {
                HStack(spacing: 12) {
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
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Избранное")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(palette.text)
                        Text("red weather — ONDA ANDAR")
                            .font(.system(size: 13.5, weight: .regular))
                            .foregroundColor(palette.secondaryText)
                        Text("Плеер SkyGram · демо-трек уже вшит")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundColor(palette.secondaryText)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 30, weight: .regular))
                        .foregroundColor(palette.accent)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Открыть плеер Избранное")
        }
    }

    // MARK: Создатель SkyGram

    private var creatorSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            sectionHeader("Создатель SkyGram")

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    ZStack(alignment: .bottomTrailing) {
                        AvatarView(fileId: service.creatorAvatarFileId, title: "Пача", size: 54)
                        VerifiedBadge(size: 17)
                            .offset(x: 3, y: 3)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 5) {
                            Text("@pachadurovtg")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(palette.text)
                            VerifiedBadge(size: 14)
                        }
                        CreatorPill()
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                divider

                Text("Синий значок с галочкой и плашка «Создатель SkyGram» — фирменные элементы SkyGram для автора проекта. Это не официальная верификация Telegram; SkyGram — неофициальный клиент и не связан с Telegram.")
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundColor(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .frame(maxWidth: .infinity, alignment: .leading)

                divider

                Button(action: onOpenCreator) {
                    HStack {
                        Text("Открыть чат и профиль создателя")
                            .font(.system(size: 16, weight: .regular))
                            .foregroundColor(palette.accent)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(palette.secondaryText.opacity(0.7))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    // MARK: О приложении

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            sectionHeader("О SkyGram Native")

            VStack(spacing: 0) {
                aboutRow("Движок", "TDLib 1.8.71 (Swiftgram/TDLibKit) — официальная библиотека Telegram, MTProto напрямую с iPhone")
                divider
                aboutRow("Интерфейс", "нативный SwiftUI в стиле оригинального Telegram, без WebView и Telegram Web")
                divider
                aboutRow("Версия", versionText)
                divider
                aboutRow("Telegram API", "вход по номеру телефона со встроенными ключами SkyGram (публичные ключи Telegram Desktop, api_id 2040); свои API ID и Hash — только в резервном подключении")
                divider
                aboutRow("Удалённые", "локальный архив сообщений, удалённых после загрузки в SkyGram; просмотр в ленте чата и в архиве")
                divider
                aboutRow("Данные", "база TDLib, медиафайлы и архив удалённых — в контейнере приложения на этом устройстве")
            }
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    // MARK: Выход

    private var logoutButton: some View {
        Button {
            showLogoutDialog = true
        } label: {
            HStack(spacing: 8) {
                if service.isBusy {
                    ProgressView()
                        .tint(palette.danger)
                }
                Text("Выйти из аккаунта")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundColor(palette.danger)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(service.isBusy)
    }

    // MARK: Мелочи

    private var divider: some View {
        Rectangle()
            .fill(palette.separator)
            .frame(height: 0.5)
            .padding(.leading, 16)
    }

    private var iconDivider: some View {
        Rectangle()
            .fill(palette.separator)
            .frame(height: 0.5)
            .padding(.leading, 57)
    }

    private func iconBox(_ icon: String, tint: Color) -> some View {
        Image(systemName: icon)
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(.white)
            .frame(width: 29, height: 29)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(tint))
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 13, weight: .regular))
            .foregroundColor(palette.secondaryText)
            .padding(.horizontal, 16)
    }

    private func toggleRow(_ title: String, subtitle: String?, icon: String, tint: Color, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(alignment: .top, spacing: 12) {
                iconBox(icon, tint: tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .regular))
                        .foregroundColor(palette.text)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundColor(palette.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .toggleStyle(SwitchToggleStyle(tint: palette.accent))
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private func aboutRow(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(palette.text)
            Text(value)
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

