import SwiftUI

// MARK: - Модели для списков настроек

struct ThemePreset: Identifiable {
    let id: String
    let title: String
    let colors: [Color]
    let isDark: Bool
}

struct AccentPreset: Identifiable {
    let id: String
    let title: String
    let hex: String?
}

struct BubbleStylePreset: Identifiable {
    let id: String
    let title: String
    let icon: String
}

struct ChatBgPreset: Identifiable {
    let id: String
    let title: String
    let colors: [Color]
    let highlight: Color
}

struct FontOption: Identifiable {
    let id: String
    let title: String
    let design: Font.Design
}

private let themePresets: [ThemePreset] = [
    ThemePreset(id: "sky", title: "Скай", colors: [Color(hex: "#4a66dc"), Color(hex: "#8fa6ff"), Color(hex: "#33499f")], isDark: true),
    ThemePreset(id: "tg", title: "Telegram", colors: [Color(hex: "#1d2b3a"), Color(hex: "#3390ec")], isDark: true),
    ThemePreset(id: "neon", title: "Неон", colors: [Color(hex: "#0b0a24"), Color(hex: "#ff2d95")], isDark: true),
    ThemePreset(id: "cyber", title: "Кибер", colors: [Color(hex: "#04121e"), Color(hex: "#00e5ff")], isDark: true),
    ThemePreset(id: "sunset", title: "Закат", colors: [Color(hex: "#200d26"), Color(hex: "#ff7a59")], isDark: true),
    ThemePreset(id: "matrix", title: "Матрица", colors: [Color(hex: "#03140a"), Color(hex: "#39ff88")], isDark: true),
    ThemePreset(id: "midnight", title: "Полночь", colors: [Color(hex: "#081226"), Color(hex: "#6ea8ff")], isDark: true),
    ThemePreset(id: "light", title: "Светлая", colors: [Color(hex: "#f2f1fa"), Color(hex: "#6c5ce7")], isDark: false)
]

private let accentPresets: [AccentPreset] = [
    AccentPreset(id: "auto", title: "Авто", hex: nil),
    AccentPreset(id: "sky", title: "Небесный", hex: "#8fa6ff"),
    AccentPreset(id: "blue", title: "Синий", hex: "#3390ec"),
    AccentPreset(id: "pink", title: "Розовый", hex: "#ff2d95"),
    AccentPreset(id: "cyan", title: "Циан", hex: "#00e5ff"),
    AccentPreset(id: "violet", title: "Фиолетовый", hex: "#8b5cf6"),
    AccentPreset(id: "green", title: "Зелёный", hex: "#39ff88"),
    AccentPreset(id: "orange", title: "Оранжевый", hex: "#ff7a45"),
    AccentPreset(id: "gold", title: "Золотой", hex: "#ffd166")
]

private let bubbleStylePresets: [BubbleStylePreset] = [
    BubbleStylePreset(id: "default", title: "Стандарт", icon: "bubble.left.and.bubble.right.fill"),
    BubbleStylePreset(id: "neon", title: "Неон", icon: "sparkles"),
    BubbleStylePreset(id: "glass", title: "Стекло", icon: "square.on.square"),
    BubbleStylePreset(id: "minimal", title: "Минимал", icon: "minus.circle")
]

private let chatBgPresets: [ChatBgPreset] = [
    ChatBgPreset(id: "sky", title: "Скай", colors: [Color(hex: "#5d7cf0"), Color(hex: "#4965da"), Color(hex: "#3449ad")], highlight: Color(hex: "#a9bcff")),
    ChatBgPreset(id: "default", title: "Стандарт", colors: [Color(hex: "#1b2433"), Color(hex: "#29405c")], highlight: Color(hex: "#3390ec")),
    ChatBgPreset(id: "aurora", title: "Аврора", colors: [Color(hex: "#0b1030"), Color(hex: "#1b2a6b"), Color(hex: "#3a1a6e")], highlight: Color(hex: "#00e5ff")),
    ChatBgPreset(id: "neon", title: "Неон", colors: [Color(hex: "#0a0a24"), Color(hex: "#3a1050"), Color(hex: "#0a2040")], highlight: Color(hex: "#ff2d95")),
    ChatBgPreset(id: "sunset", title: "Закат", colors: [Color(hex: "#2a0f33"), Color(hex: "#7a2a55"), Color(hex: "#ff8a5c")], highlight: Color(hex: "#ffb86b")),
    ChatBgPreset(id: "space", title: "Космос", colors: [Color(hex: "#050814"), Color(hex: "#16224d"), Color(hex: "#3a1a5e")], highlight: Color(hex: "#9db7ff")),
    ChatBgPreset(id: "matrix", title: "Матрица", colors: [Color(hex: "#020a05"), Color(hex: "#0f3a22"), Color(hex: "#020a05")], highlight: Color(hex: "#39ff88"))
]

private let fontOptions: [FontOption] = [
    FontOption(id: "system", title: "Системный", design: .default),
    FontOption(id: "rounded", title: "Округлый", design: .rounded),
    FontOption(id: "mono", title: "Моно", design: .monospaced),
    FontOption(id: "serif", title: "С засечками", design: .serif)
]

// MARK: - Панель кастомизации

struct CustomizationPanel: View {
    @ObservedObject var settings: SkyGramSettings
    @Binding var isPresented: Bool
    var onReload: () -> Void

    private var accent: Color {
        Color(hex: settings.effectiveAccentHex)
    }

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Color.white.opacity(0.22))
                .frame(width: 42, height: 5)
                .padding(.top, 10)
                .padding(.bottom, 8)

            header
                .padding(.horizontal, 18)
                .padding(.bottom, 12)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    themeSection
                    accentSection
                    bubbleSection
                    chatBgSection
                    fontSection
                    extrasSection
                    footerSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 30)
            }
        }
        .background(panelBackground)
    }

    // MARK: Фон и шапка

    private var panelBackground: some View {
        ZStack {
            Color(hex: "#0c1230")
            LinearGradient(colors: [accent.opacity(0.22), Color(hex: "#4a66dc").opacity(0.10), Color.clear], startPoint: .topTrailing, endPoint: .center)
        }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(Color.white.opacity(0.1), lineWidth: 1)
        )
        .ignoresSafeArea(edges: .bottom)
        .shadow(color: Color.black.opacity(0.55), radius: 30, x: 0, y: -8)
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "#b7c6ff"), accent, Color(hex: "#3d52c0")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 38, height: 38)
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                    .rotationEffect(.degrees(-10))
            }
            .shadow(color: accent.opacity(0.5), radius: 10, x: 0, y: 3)

            VStack(alignment: .leading, spacing: 1) {
                Text("SkyGram")
                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                Text("СкайГрам · настройка оформления")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.52))
            }

            Spacer(minLength: 8)

            Button {
                withAnimation(.easeInOut(duration: 0.24)) {
                    isPresented = false
                }
            } label: {
                Text("Готово")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(accent.opacity(0.92)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Секции

    private var themeSection: some View {
        PanelSection(title: "Тема оформления", systemImage: "paintpalette.fill") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(themePresets) { preset in
                        ThemeCard(preset: preset, isSelected: settings.config.theme == preset.id, accent: accent) {
                            settings.config.theme = preset.id
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var accentSection: some View {
        PanelSection(title: "Акцентный цвет", systemImage: "drop.fill") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 11) {
                    ForEach(accentPresets) { preset in
                        AccentSwatch(hex: preset.hex, isSelected: settings.config.accent == (preset.hex ?? "auto")) {
                            settings.config.accent = preset.hex ?? "auto"
                        }
                    }
                    customColorPicker
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 3)
            }
        }
    }

    private var isCustomAccent: Bool {
        let current = settings.config.accent
        if current == "auto" {
            return false
        }
        return !accentPresets.contains { $0.hex == current }
    }

    private var customAccentBinding: Binding<Color> {
        Binding<Color>(
            get: {
                if isCustomAccent {
                    return Color(hex: settings.config.accent)
                }
                return Color(hex: "#8b5cf6")
            },
            set: { newValue in
                if let hex = newValue.hexString {
                    settings.config.accent = hex
                }
            }
        )
    }

    private var customColorPicker: some View {
        ZStack {
            if isCustomAccent {
                Circle()
                    .fill(Color(hex: settings.config.accent))
                    .frame(width: 34, height: 34)
                ColorPicker("Свой цвет", selection: customAccentBinding, supportsOpacity: false)
                    .labelsHidden()
                    .frame(width: 34, height: 34)
                    .opacity(0.12)
                Circle()
                    .strokeBorder(Color.white, lineWidth: 2.5)
                    .frame(width: 34, height: 34)
                    .allowsHitTesting(false)
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.65), radius: 2, x: 0, y: 1)
                    .allowsHitTesting(false)
            } else {
                Circle()
                    .fill(
                        AngularGradient(
                            gradient: Gradient(colors: [
                                Color(hex: "#ff4d6d"), Color(hex: "#ffd166"), Color(hex: "#39ff88"),
                                Color(hex: "#00e5ff"), Color(hex: "#8b5cf6"), Color(hex: "#ff2d95"), Color(hex: "#ff4d6d")
                            ]),
                            center: .center
                        )
                    )
                    .frame(width: 34, height: 34)
                ColorPicker("Свой цвет", selection: customAccentBinding, supportsOpacity: false)
                    .labelsHidden()
                    .frame(width: 34, height: 34)
                    .opacity(0.001)
            }
            Image(systemName: "plus")
                .font(.system(size: 8, weight: .black))
                .foregroundColor(.white)
                .frame(width: 15, height: 15)
                .background(Circle().fill(Color.black.opacity(0.7)))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 0.8))
                .offset(x: 11, y: 11)
                .allowsHitTesting(false)
        }
        .frame(width: 34, height: 34)
        .overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
        .padding(.trailing, 12)
        .accessibilityLabel("Свой акцентный цвет")
    }

    private var bubbleSection: some View {
        PanelSection(title: "Пузыри сообщений", systemImage: "bubble.left.and.bubble.right.fill") {
            VStack(alignment: .leading, spacing: 14) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(bubbleStylePresets) { preset in
                            StyleChip(title: preset.title, icon: preset.icon, isSelected: settings.config.bubble == preset.id, accent: accent) {
                                settings.config.bubble = preset.id
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Скругление пузырей")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.86))
                        Spacer()
                        Text("\(Int(settings.config.radius.rounded())) pt")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(accent.opacity(0.16)))
                    }
                    Slider(value: $settings.config.radius, in: 4...28, step: 1)
                        .tint(accent)
                    HStack {
                        Text("Острые")
                        Spacer()
                        Text("Округлые")
                    }
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.35))
                }

                Toggle(isOn: $settings.config.glow) {
                    toggleLabel("Свечение пузырей", "Неоновая подсветка своих сообщений")
                }
                .toggleStyle(SwitchToggleStyle(tint: accent))
            }
        }
    }

    private var chatBgSection: some View {
        PanelSection(title: "Фон чата", systemImage: "photo.fill") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(chatBgPresets) { preset in
                        ChatBgCard(
                            preset: preset,
                            isSelected: settings.config.chatBackground == preset.id,
                            accent: accent,
                            isDarkTheme: settings.config.theme != "light"
                        ) {
                            settings.config.chatBackground = preset.id
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var fontSection: some View {
        PanelSection(title: "Шрифт интерфейса", systemImage: "textformat") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(fontOptions) { option in
                        FontChip(option: option, isSelected: settings.config.font == option.id, accent: accent) {
                            settings.config.font = option.id
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var extrasSection: some View {
        PanelSection(title: "Дополнительно", systemImage: "slider.horizontal.3") {
            VStack(spacing: 13) {
                Toggle(isOn: $settings.config.glass) {
                    toggleLabel("Стеклянные панели", "Полупрозрачные шапки с размытием")
                }
                .toggleStyle(SwitchToggleStyle(tint: accent))

                sectionDivider

                Toggle(isOn: $settings.config.squareAvatars) {
                    toggleLabel("Квадратные аватары", "Скруглённые квадраты вместо кругов")
                }
                .toggleStyle(SwitchToggleStyle(tint: accent))

                sectionDivider

                Toggle(isOn: $settings.config.hideStories) {
                    toggleLabel("Скрыть истории", "Убрать ленту историй из списка чатов")
                }
                .toggleStyle(SwitchToggleStyle(tint: accent))

                sectionDivider

                Toggle(isOn: $settings.config.noAnimations) {
                    toggleLabel("Без анимаций", "Мгновенные переходы и реакции")
                }
                .toggleStyle(SwitchToggleStyle(tint: accent))

                sectionDivider

                Toggle(isOn: $settings.config.badge) {
                    toggleLabel("Плашка «SkyGram»", "Маленький фирменный значок в углу экрана")
                }
                .toggleStyle(SwitchToggleStyle(tint: accent))
            }
        }
    }

    private var footerSection: some View {
        VStack(spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    settings.reset()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.counterclockwise")
                    Text("Сбросить всё оформление")
                }
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(Color(hex: "#ff7b93"))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color(hex: "#ff4d6d").opacity(0.12))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color(hex: "#ff4d6d").opacity(0.3), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.easeInOut(duration: 0.22)) {
                    isPresented = false
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    onReload()
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "arrow.clockwise")
                    Text("Перезагрузить Telegram")
                }
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.6))
                .padding(.vertical, 9)
            }
            .buttonStyle(.plain)

            Text("Оформление хранится только на этом устройстве. Вход, сообщения, звонки и медиа идут через официальный Telegram Web K — приложение не перехватывает ваши данные. Галочка и плашка «Создатель SkyGram» у @pachadurovtg — косметический мод, видны только в SkyGram.")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.white.opacity(0.38))
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .padding(.horizontal, 10)
                .padding(.top, 2)
        }
        .padding(.top, 4)
    }

    private var sectionDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.07))
            .frame(height: 1)
    }

    private func toggleLabel(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.9))
            Text(subtitle)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(.white.opacity(0.42))
        }
    }
}

// MARK: - Строительные блоки панели

struct PanelSection<Content: View>: View {
    let title: String
    let systemImage: String
    let content: Content

    init(title: String, systemImage: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.systemImage = systemImage
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 7) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(Color(hex: "#a9bcff"))
                Text(title.uppercased())
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1.0)
                    .foregroundColor(.white.opacity(0.52))
            }
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.white.opacity(0.045))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.07), lineWidth: 1)
                )
        )
    }
}

struct ThemeCard: View {
    let preset: ThemePreset
    let isSelected: Bool
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    ZStack(alignment: .bottom) {
                        LinearGradient(colors: preset.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                        VStack(spacing: 4) {
                            HStack {
                                Capsule()
                                    .fill(preset.isDark ? Color.white.opacity(0.22) : Color.black.opacity(0.12))
                                    .frame(width: 40, height: 10)
                                Spacer()
                            }
                            HStack {
                                Spacer()
                                Capsule()
                                    .fill((preset.colors.last ?? Color.white).opacity(0.9))
                                    .frame(width: 52, height: 12)
                            }
                            HStack {
                                Capsule()
                                    .fill(preset.isDark ? Color.white.opacity(0.22) : Color.black.opacity(0.12))
                                    .frame(width: 30, height: 10)
                                Spacer()
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.bottom, 10)
                    }
                    .frame(width: 104, height: 66)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(isSelected ? Color.white : Color.white.opacity(0.12), lineWidth: isSelected ? 2.5 : 1)
                    )
                    .shadow(color: isSelected ? accent.opacity(0.55) : Color.clear, radius: 12, x: 0, y: 3)

                    if isSelected {
                        ZStack {
                            Circle()
                                .fill(Color.white)
                                .frame(width: 20, height: 20)
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .heavy))
                                .foregroundColor(Color(hex: "#0c1230"))
                        }
                        .padding(6)
                    }
                }

                Text(preset.title)
                    .font(.system(size: 12, weight: isSelected ? .bold : .medium, design: .rounded))
                    .foregroundColor(isSelected ? .white : Color.white.opacity(0.6))
            }
        }
        .buttonStyle(.plain)
    }
}

struct AccentSwatch: View {
    let hex: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if let hex = hex {
                    Circle().fill(Color(hex: hex))
                } else {
                    Circle()
                        .fill(
                            AngularGradient(
                                gradient: Gradient(colors: [
                                    Color(hex: "#ff4d6d"), Color(hex: "#ffd166"), Color(hex: "#39ff88"),
                                    Color(hex: "#00e5ff"), Color(hex: "#8b5cf6"), Color(hex: "#ff2d95"), Color(hex: "#ff4d6d")
                                ]),
                                center: .center
                            )
                        )
                }
                if isSelected {
                    Circle()
                        .strokeBorder(Color.white, lineWidth: 2.5)
                        .padding(2)
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.65), radius: 2, x: 0, y: 1)
                }
            }
            .frame(width: 34, height: 34)
            .overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
            .shadow(color: glowColor, radius: 9, x: 0, y: 0)
        }
        .buttonStyle(.plain)
    }

    private var glowColor: Color {
        guard isSelected, let hex = hex else { return Color.clear }
        return Color(hex: hex).opacity(0.6)
    }
}

struct StyleChip: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                Text(title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
            }
            .foregroundColor(isSelected ? .white : Color.white.opacity(0.7))
            .padding(.horizontal, 13)
            .padding(.vertical, 9)
            .background(
                Capsule()
                    .fill(isSelected ? accent.opacity(0.9) : Color.white.opacity(0.07))
            )
            .overlay(
                Capsule()
                    .strokeBorder(isSelected ? Color.white.opacity(0.35) : Color.white.opacity(0.08), lineWidth: 1)
            )
            .shadow(color: isSelected ? accent.opacity(0.45) : Color.clear, radius: 10, x: 0, y: 4)
        }
        .buttonStyle(.plain)
    }
}

struct ChatBgCard: View {
    let preset: ChatBgPreset
    let isSelected: Bool
    let accent: Color
    let isDarkTheme: Bool
    let action: () -> Void

    private var colors: [Color] {
        if preset.id == "default" {
            return isDarkTheme
                ? [Color(hex: "#182233"), Color(hex: "#2b4663")]
                : [Color(hex: "#e7e5f5"), Color(hex: "#c7c1ea")]
        }
        return preset.colors
    }

    private var miniBubbleColor: Color {
        if preset.id == "default" && !isDarkTheme {
            return Color.black.opacity(0.55)
        }
        return Color.white.opacity(0.82)
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    Circle()
                        .fill(preset.highlight.opacity(0.55))
                        .frame(width: 46, height: 46)
                        .blur(radius: 14)
                        .offset(x: 22, y: -16)
                    Circle()
                        .fill(Color.white.opacity(0.22))
                        .frame(width: 34, height: 34)
                        .blur(radius: 12)
                        .offset(x: -24, y: 18)
                    VStack(spacing: 4) {
                        HStack {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(miniBubbleColor)
                                .frame(width: 42, height: 13)
                            Spacer()
                        }
                        HStack {
                            Spacer()
                            RoundedRectangle(cornerRadius: 6)
                                .fill(accent.opacity(0.92))
                                .frame(width: 36, height: 13)
                        }
                        HStack {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(miniBubbleColor)
                                .frame(width: 50, height: 13)
                            Spacer()
                        }
                    }
                    .padding(.horizontal, 9)
                }
                .frame(width: 92, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(isSelected ? accent : Color.white.opacity(0.12), lineWidth: isSelected ? 2.5 : 1)
                )
                .shadow(color: isSelected ? accent.opacity(0.4) : Color.clear, radius: 10, x: 0, y: 3)

                Text(preset.title)
                    .font(.system(size: 12, weight: isSelected ? .bold : .medium, design: .rounded))
                    .foregroundColor(isSelected ? .white : Color.white.opacity(0.6))
            }
        }
        .buttonStyle(.plain)
    }
}

struct FontChip: View {
    let option: FontOption
    let isSelected: Bool
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Text("Aa")
                    .font(.system(size: 19, weight: .bold, design: option.design))
                Text(option.title)
                    .font(.system(size: 11, weight: isSelected ? .bold : .medium, design: .rounded))
            }
            .foregroundColor(isSelected ? .white : Color.white.opacity(0.7))
            .frame(width: 86, height: 62)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? accent.opacity(0.32) : Color.white.opacity(0.055))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isSelected ? accent : Color.white.opacity(0.08), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}
