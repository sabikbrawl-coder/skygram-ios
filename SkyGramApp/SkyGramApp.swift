import SwiftUI
import UIKit

@main
struct SkyGramApp: App {
    @StateObject private var settings = SkyGramSettings()

    var body: some Scene {
        WindowGroup {
            RootView(settings: settings)
        }
    }
}

struct RootView: View {
    @ObservedObject var settings: SkyGramSettings
    @StateObject private var model = WebViewModel()
    @State private var showPanel = false
    @State private var showMusic = false
    @State private var selectedTab: SkyTab = .chats

    private var accent: Color {
        Color(hex: settings.effectiveAccentHex)
    }

    /// Плавающая панель вкладок видна на списке чатов и не мешает открытой переписке.
    private var showTabBar: Bool {
        model.hasLoadedOnce && !model.isChatOpen && !model.isAuthPage && model.errorMessage == nil && !showPanel
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                SkyGramWebView(settings: settings, model: model)
                    .ignoresSafeArea()

                if !model.hasLoadedOnce, model.errorMessage == nil {
                    SplashView(accent: accent)
                        .transition(.opacity)
                }

                if let message = model.errorMessage {
                    ErrorView(message: message, accent: accent) {
                        model.reload()
                    }
                    .transition(.opacity)
                }

                if model.isLoading && model.hasLoadedOnce && model.errorMessage == nil {
                    loadingBar
                        .transition(.opacity)
                }

                if showPanel {
                    Color.black.opacity(0.5)
                        .ignoresSafeArea()
                        .onTapGesture { closePanel() }
                        .transition(.opacity)

                    CustomizationPanel(settings: settings, isPresented: $showPanel) {
                        model.reload()
                    }
                    .frame(maxHeight: geo.size.height * 0.84)
                    .transition(.move(edge: .bottom))
                } else {
                    if showTabBar {
                        SkyTabBar(
                            selected: $selectedTab,
                            unread: model.unreadCount,
                            onSelect: { tab in handleTab(tab) },
                            onSearch: {
                                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                                model.openSection("search")
                            },
                            onMusic: {
                                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                                    showMusic = true
                                }
                            }
                        )
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    if model.errorMessage == nil {
                        FloatingButton(settings: settings, containerSize: geo.size) {
                            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                                showPanel = true
                            }
                        }
                    }
                }
            }
            .animation(.spring(response: 0.36, dampingFraction: 0.86), value: showTabBar)
        }
        .background(Color(hex: "#2a3a9e").ignoresSafeArea())
        .sheet(item: $model.activeSheet) { sheet in
            switch sheet {
            case .safari(let url):
                SafariView(url: url)
                    .ignoresSafeArea()
            case .share(let url):
                ActivityView(items: [url])
            }
        }
        .fullScreenCover(isPresented: $showMusic) {
            SkyMusicPlayerView {
                showMusic = false
            }
            .preferredColorScheme(.dark)
        }
        .onChange(of: model.isChatOpen) { open in
            if !open {
                selectedTab = .chats
            }
        }
        .preferredColorScheme(preferredScheme)
    }

    private func handleTab(_ tab: SkyTab) {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        selectedTab = tab
        model.openSection(tab.rawValue)
    }

    private var loadingBar: some View {
        VStack(spacing: 0) {
            GeometryReader { bar in
                ZStack(alignment: .leading) {
                    Color.clear
                    Capsule()
                        .fill(LinearGradient(colors: [Color(hex: "#a9bcff"), Color(hex: "#5e79f0")], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(8, bar.size.width * CGFloat(min(max(model.progress, 0.03), 1.0))), height: 2.5)
                }
            }
            .frame(height: 2.5)
            Spacer()
        }
        .allowsHitTesting(false)
    }

    /// Для темы «Telegram» следуем системной схеме, для остальных — фиксируем светлую/тёмную,
    /// чтобы Web K и строка состояния согласованно выбирали оформление.
    private var preferredScheme: ColorScheme? {
        switch settings.config.theme {
        case "tg":
            return nil
        case "light":
            return .light
        default:
            return .dark
        }
    }

    private func closePanel() {
        withAnimation(.easeInOut(duration: 0.22)) {
            showPanel = false
        }
    }
}

struct SkyBrandMark: View {
    var size: CGFloat = 100
    var corner: CGFloat = 28

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#a9bcff"), Color(hex: "#6e86f5"), Color(hex: "#3c52c4")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Circle()
                .fill(Color.white.opacity(0.22))
                .frame(width: size * 0.62, height: size * 0.62)
                .blur(radius: size * 0.12)
                .offset(x: size * 0.22, y: -size * 0.24)
            Image(systemName: "paperplane.fill")
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundColor(.white)
                .rotationEffect(.degrees(-10))
                .shadow(color: Color(hex: "#1b2a7a").opacity(0.35), radius: size * 0.04, x: 0, y: size * 0.025)
        }
        .frame(width: size, height: size)
    }
}

struct SplashView: View {
    let accent: Color
    @State private var pulse = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "#5d7cf0"), Color(hex: "#3e55c4"), Color(hex: "#232f7a")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(Color(hex: "#b5c5ff").opacity(0.34))
                .frame(width: 340, height: 340)
                .blur(radius: 90)
                .offset(x: -110, y: -250)

            Circle()
                .fill(Color(hex: "#1b2a82").opacity(0.52))
                .frame(width: 360, height: 360)
                .blur(radius: 95)
                .offset(x: 150, y: 300)

            VStack(spacing: 18) {
                SkyBrandMark(size: 108, corner: 30)
                    .shadow(color: accent.opacity(pulse ? 0.85 : 0.4), radius: pulse ? 34 : 20, x: 0, y: 8)
                    .scaleEffect(pulse ? 1.03 : 1.0)

                VStack(spacing: 7) {
                    Text("SkyGram")
                        .font(.system(size: 32, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .shadow(color: Color(hex: "#16225f").opacity(0.4), radius: 8, x: 0, y: 3)
                    Text("СкайГрам · загружаем Telegram…")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white.opacity(0.72))
                }

                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(.white)
                    .scaleEffect(1.1)
                    .padding(.top, 6)
            }
            .padding(30)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

struct ErrorView: View {
    let message: String
    let accent: Color
    let onRetry: () -> Void

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "#4a66dc"), Color(hex: "#2b3c98"), Color(hex: "#151d52")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.09))
                        .frame(width: 88, height: 88)
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 36, weight: .semibold))
                        .foregroundColor(.white)
                }

                Text("Нет связи с Telegram")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(.white)

                Text(message)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white.opacity(0.68))
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .padding(.horizontal, 12)

                Button(action: onRetry) {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.clockwise")
                        Text("Повторить")
                    }
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(Color(hex: "#1c2560"))
                    .padding(.horizontal, 28)
                    .padding(.vertical, 13)
                    .background(
                        Capsule()
                            .fill(LinearGradient(colors: [Color(hex: "#d6dfff"), Color(hex: "#a5b8ff")], startPoint: .leading, endPoint: .trailing))
                    )
                    .shadow(color: Color(hex: "#13205f").opacity(0.4), radius: 16, x: 0, y: 6)
                }
                .buttonStyle(.plain)
                .padding(.top, 6)

                Text("Проверьте интернет или включите VPN, если Telegram недоступен в вашем регионе.")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.44))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 26)
                    .padding(.top, 8)
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Перетаскиваемая круглая кнопка открытия панели кастомизации.
struct FloatingButton: View {
    @ObservedObject var settings: SkyGramSettings
    let containerSize: CGSize
    let onTap: () -> Void

    @State private var savedCenter: CGPoint?
    @State private var dragTranslation: CGSize = .zero
    @State private var isDragging = false

    private let diameter: CGFloat = 50

    private var accent: Color {
        Color(hex: settings.effectiveAccentHex)
    }

    private var margin: CGFloat {
        diameter / 2 + 8
    }

    private var defaultCenter: CGPoint {
        CGPoint(
            x: max(margin + 4, containerSize.width - diameter / 2 - 12),
            y: max(margin + 8, containerSize.height * 0.42)
        )
    }

    var body: some View {
        GeometryReader { _ in
            let base = savedCenter ?? defaultCenter
            let current = clamped(CGPoint(x: base.x + dragTranslation.width, y: base.y + dragTranslation.height))

            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "#b7c6ff"), accent, Color(hex: "#3d52c0")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: diameter, height: diameter)
                    .shadow(color: accent.opacity(isDragging ? 0.9 : 0.6), radius: isDragging ? 20 : 13, x: 0, y: 5)

                Circle()
                    .strokeBorder(Color.white.opacity(0.38), lineWidth: 1)
                    .frame(width: diameter, height: diameter)

                Image(systemName: "paintpalette.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.35), radius: 2, x: 0, y: 1)
            }
            .scaleEffect(isDragging ? 1.1 : 1.0)
            .position(current)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !isDragging {
                            let distance = hypot(value.translation.width, value.translation.height)
                            if distance > 6 {
                                isDragging = true
                            }
                        }
                        if isDragging {
                            dragTranslation = value.translation
                        }
                    }
                    .onEnded { value in
                        if isDragging {
                            let candidate = CGPoint(x: base.x + value.translation.width, y: base.y + value.translation.height)
                            savedCenter = clamped(candidate)
                            dragTranslation = .zero
                            isDragging = false
                        } else {
                            dragTranslation = .zero
                            isDragging = false
                            onTap()
                        }
                    }
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func clamped(_ point: CGPoint) -> CGPoint {
        let minX = margin
        let maxX = max(minX, containerSize.width - margin)
        let minY = margin
        let maxY = max(minY, containerSize.height - margin)
        return CGPoint(
            x: min(maxX, max(minX, point.x)),
            y: min(maxY, max(minY, point.y))
        )
    }
}
