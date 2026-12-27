import SwiftUI
import AVFoundation
import Combine

// MARK: - Вкладки нижней панели

enum SkyTab: String, CaseIterable, Identifiable {
    case chats
    case calls
    case contacts
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .chats: return "Чаты"
        case .calls: return "Звонки"
        case .contacts: return "Контакты"
        case .settings: return "Настройки"
        }
    }

    var icon: String {
        switch self {
        case .chats: return "bubble.left.and.bubble.right.fill"
        case .calls: return "phone.fill"
        case .contacts: return "person.2.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

/// Плавающая нижняя панель в стиле референса: капсула с вкладками + круглые кнопки музыки и поиска.
struct SkyTabBar: View {
    @Binding var selected: SkyTab
    let unread: Int
    let onSelect: (SkyTab) -> Void
    let onSearch: () -> Void
    let onMusic: () -> Void

    private var unreadLabel: String {
        unread > 99 ? "99+" : "\(unread)"
    }

    var body: some View {
        HStack(spacing: 6) {
            HStack(spacing: 2) {
                ForEach(SkyTab.allCases) { tab in
                    tabButton(tab)
                }
            }
            .padding(5)
            .background(Capsule().fill(Color(hex: "#0b1025").opacity(0.94)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.10), lineWidth: 1))
            .shadow(color: Color.black.opacity(0.42), radius: 20, x: 0, y: 9)

            circleButton(icon: "music.note", label: "Музыка SkyGram", action: onMusic)
            circleButton(icon: "magnifyingglass", label: "Поиск", action: onSearch)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
    }

    private func tabButton(_ tab: SkyTab) -> some View {
        let isSelected = selected == tab
        return Button {
            onSelect(tab)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: tab.icon)
                    .font(.system(size: 15, weight: .bold))
                    .frame(width: 20, height: 20)

                if isSelected {
                    Text(tab.title)
                        .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                        .fixedSize(horizontal: true, vertical: false)
                }

                if tab == .chats && isSelected && unread > 0 {
                    Text(unreadLabel)
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, unread > 9 ? 5 : 0)
                        .frame(minWidth: 21, minHeight: 21)
                        .background(Capsule().fill(Color(hex: "#2b2b7c")))
                }
            }
            .foregroundColor(isSelected ? Color(hex: "#1a1645") : Color(hex: "#c9c6ee"))
            .padding(.horizontal, isSelected ? 9 : 8)
            .frame(height: 38)
            .background(
                Capsule()
                    .fill(
                        isSelected
                            ? LinearGradient(
                                colors: [Color(hex: "#d6d1ff"), Color(hex: "#b2abff")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            : LinearGradient(colors: [Color.clear, Color.clear], startPoint: .top, endPoint: .bottom)
                    )
            )
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(isSelected ? 0.40 : 0.0), lineWidth: 1)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
    }

    private func circleButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 42, height: 42)
                .background(
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#9c97f2"), Color(hex: "#6c67d6")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                .shadow(color: Color(hex: "#5a55c8").opacity(0.5), radius: 12, x: 0, y: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - Аудиоплеер

final class SkyMusicPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published var isPlaying = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var isShuffleOn = false
    @Published var isRepeatOn = true
    @Published var rate: Float = 1.0
    @Published var isAvailable = false

    private var player: AVAudioPlayer?
    private var timer: Timer?

    override init() {
        super.init()
        configure()
    }

    deinit {
        timer?.invalidate()
    }

    private func configure() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [])
        try? session.setActive(true)

        guard let url = Bundle.main.url(forResource: "red-weather", withExtension: "wav") else {
            isAvailable = false
            return
        }
        do {
            let audio = try AVAudioPlayer(contentsOf: url)
            audio.delegate = self
            audio.enableRate = true
            audio.prepareToPlay()
            player = audio
            duration = audio.duration
            isAvailable = true
        } catch {
            isAvailable = false
        }
    }

    func togglePlay() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func play() {
        guard let audio = player else { return }
        if audio.currentTime >= max(0, audio.duration - 0.15) {
            audio.currentTime = 0
        }
        audio.rate = rate
        audio.play()
        isPlaying = true
        startTimer()
    }

    func pause() {
        player?.pause()
        isPlaying = false
        timer?.invalidate()
        timer = nil
    }

    func seek(to time: Double) {
        guard let audio = player else { return }
        let clamped = max(0, min(audio.duration, time))
        audio.currentTime = clamped
        currentTime = clamped
    }

    func cycleRate() {
        let options: [Float] = [1.0, 1.25, 1.5, 0.75]
        let index = options.firstIndex(of: rate) ?? 0
        rate = options[(index + 1) % options.count]
        player?.rate = rate
    }

    func toggleShuffle() {
        isShuffleOn.toggle()
    }

    func toggleRepeat() {
        isRepeatOn.toggle()
    }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            guard let self = self, let audio = self.player else { return }
            self.currentTime = audio.currentTime
            if !audio.isPlaying && self.isPlaying {
                self.isPlaying = false
                self.timer?.invalidate()
                self.timer = nil
            }
        }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if self.isRepeatOn {
                player.currentTime = 0
                player.rate = self.rate
                player.play()
                self.isPlaying = true
                self.startTimer()
            } else {
                self.isPlaying = false
                self.currentTime = 0
                self.timer?.invalidate()
                self.timer = nil
            }
        }
    }
}

// MARK: - Волнистый прогресс-бар

struct WaveformSeekBar: View {
    let progress: Double
    let onSeek: (Double) -> Void

    @State private var dragProgress: Double?

    private static let amplitudes: [CGFloat] = [
        16, 26, 12, 30, 20, 10, 24, 34, 18, 28, 14, 32,
        22, 12, 30, 26, 18, 34, 16, 28, 22, 36, 20, 30,
        14, 26, 32, 18, 24, 12, 28, 34, 20, 16, 30, 22,
        28, 14, 26, 18, 32, 24, 12, 28, 20, 16
    ]

    var body: some View {
        GeometryReader { geo in
            let shown = dragProgress ?? max(0, min(1, progress))
            let count = Self.amplitudes.count
            let gap: CGFloat = 3
            let barWidth = max(1.4, (geo.size.width - gap * CGFloat(count - 1)) / CGFloat(count))

            HStack(alignment: .center, spacing: gap) {
                ForEach(0..<count, id: \.self) { index in
                    let threshold = (Double(index) + 0.5) / Double(count)
                    Capsule()
                        .fill(threshold <= shown ? Color.white : Color.white.opacity(0.30))
                        .frame(width: barWidth, height: Self.amplitudes[index])
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let fraction = max(0, min(1, Double(value.location.x / max(1, geo.size.width))))
                        dragProgress = fraction
                    }
                    .onEnded { value in
                        let fraction = max(0, min(1, Double(value.location.x / max(1, geo.size.width))))
                        dragProgress = nil
                        onSeek(fraction)
                    }
            )
        }
    }
}

// MARK: - Экран плеера «Избранное»

struct SkyMusicPlayerView: View {
    let onClose: () -> Void

    @StateObject private var audio = SkyMusicPlayer()
    @State private var liked = true
    @State private var showQueue = false

    var body: some View {
        GeometryReader { geo in
            let coverSize = min(geo.size.width - 64, max(174, geo.size.height * 0.365))

            ZStack {
                playerBackground

                VStack(spacing: 0) {
                    header

                    Spacer(minLength: 8)

                    cover(size: coverSize)

                    Spacer(minLength: 12)

                    titleRow

                    Spacer(minLength: 10)

                    waveformSection

                    Spacer(minLength: 12)

                    controls

                    Spacer(minLength: 12)

                    bottomBar
                }
                .padding(.horizontal, 24)
                .padding(.top, 6)
                .padding(.bottom, 10)
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                audio.play()
            }
        }
        .onDisappear {
            audio.pause()
        }
    }

    // MARK: Фон

    private var playerBackground: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "#6e83e0"), Color(hex: "#4a5cbb"), Color(hex: "#222c6e")],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            Circle()
                .fill(Color(hex: "#b5c5ff").opacity(0.34))
                .frame(width: 380, height: 380)
                .blur(radius: 95)
                .offset(x: -130, y: -240)

            Circle()
                .fill(Color(hex: "#1b2a82").opacity(0.55))
                .frame(width: 430, height: 430)
                .blur(radius: 105)
                .offset(x: 150, y: 300)

            Circle()
                .fill(Color(hex: "#8fb0ff").opacity(0.18))
                .frame(width: 240, height: 240)
                .blur(radius: 70)
                .offset(x: 130, y: -90)
        }
    }

    // MARK: Шапка

    private var header: some View {
        HStack(spacing: 8) {
            Button(action: onClose) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Color.white.opacity(0.13)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Закрыть плеер")

            Spacer()

            HStack(spacing: 7) {
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 15, weight: .bold))
                    .rotationEffect(.degrees(-14))
                Text("Избранное")
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
            }
            .foregroundColor(.white)
            .shadow(color: .black.opacity(0.22), radius: 6, x: 0, y: 2)

            Spacer()

            Button {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                    showQueue.toggle()
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 19, weight: .heavy))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Очередь воспроизведения")
        }
    }

    // MARK: Обложка

    private func cover(size: CGFloat) -> some View {
        ZStack(alignment: .bottomTrailing) {
            Image("MusicCover")
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .background(
                    LinearGradient(
                        colors: [Color(hex: "#9fb6ff"), Color(hex: "#4258bb"), Color(hex: "#1d2a6b")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.20), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.45), radius: 28, x: 0, y: 18)

            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    liked.toggle()
                }
            } label: {
                Image(systemName: liked ? "heart.fill" : "heart")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(Color(hex: "#66d8cf")))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 1))
                    .shadow(color: Color(hex: "#66d8cf").opacity(0.45), radius: 14, x: 0, y: 6)
            }
            .buttonStyle(.plain)
            .padding(10)
            .accessibilityLabel(liked ? "Убрать из избранного" : "В избранное")
        }
        .scaleEffect(liked ? 1.0 : 0.995)
    }

    // MARK: Название

    private var titleRow: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("red weather")
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text("ONDA ANDAR")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .tracking(1.3)
                    .foregroundColor(.white.opacity(0.78))
            }
            Spacer(minLength: 8)
            Text("SkyGram")
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .foregroundColor(.white.opacity(0.85))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.14)))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
        }
    }

    // MARK: Волна и время

    private var waveformSection: some View {
        VStack(spacing: 4) {
            WaveformSeekBar(progress: audio.duration > 0 ? audio.currentTime / audio.duration : 0) { fraction in
                audio.seek(to: fraction * audio.duration)
            }
            .frame(height: 42)

            HStack {
                Text(formatTime(audio.currentTime))
                Spacer()
                Text(formatTime(audio.duration))
            }
            .font(.system(size: 12, weight: .semibold, design: .monospaced))
            .foregroundColor(.white.opacity(0.74))
        }
    }

    // MARK: Кнопки воспроизведения

    private var controls: some View {
        HStack(spacing: 6) {
            Button {
                audio.toggleShuffle()
            } label: {
                Image(systemName: "shuffle")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(audio.isShuffleOn ? Color(hex: "#d2e2ff") : Color.white.opacity(0.68))
                    .frame(width: 38, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Перемешать")

            Spacer(minLength: 2)

            Button {
                audio.seek(to: 0)
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.system(size: 23, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(Color.white.opacity(0.15)))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("В начало")

            Spacer(minLength: 2)

            Button {
                audio.togglePlay()
            } label: {
                Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 33, weight: .heavy))
                    .foregroundColor(Color(hex: "#16214f"))
                    .frame(width: 94, height: 66)
                    .background(
                        RoundedRectangle(cornerRadius: 25, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "#c9dcff"), Color(hex: "#8eabff")],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 25, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.45), lineWidth: 1)
                    )
                    .shadow(color: Color(hex: "#9db7ff").opacity(0.5), radius: 18, x: 0, y: 8)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(audio.isPlaying ? "Пауза" : "Играть")

            Spacer(minLength: 2)

            Button {
                audio.seek(to: 0)
                if !audio.isPlaying { audio.play() }
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 23, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(Color.white.opacity(0.15)))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Повторить трек")

            Spacer(minLength: 2)

            Button {
                audio.toggleRepeat()
            } label: {
                Image(systemName: "repeat")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(audio.isRepeatOn ? Color(hex: "#d2e2ff") : Color.white.opacity(0.68))
                    .frame(width: 38, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Повтор")
        }
    }

    // MARK: Нижняя панель: скорость и очередь

    private var bottomBar: some View {
        VStack(spacing: 8) {
            if showQueue {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        Image("MusicCover")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 38, height: 38)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                        VStack(alignment: .leading, spacing: 1) {
                            Text("red weather")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Text("ONDA ANDAR")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .tracking(0.8)
                                .foregroundColor(.white.opacity(0.65))
                        }

                        Spacer()

                        Image(systemName: "waveform")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(Color(hex: "#bfe0ff"))
                    }

                    Text("Демо-трек SkyGram • играет по кругу")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.58))
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(hex: "#18245f").opacity(0.78))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
                )
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            HStack(spacing: 0) {
                Button {
                    audio.cycleRate()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "headphones")
                            .font(.system(size: 14, weight: .bold))
                        Text(rateLabel)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .frame(minWidth: 34)
                    }
                    .foregroundColor(.white.opacity(0.92))
                    .padding(.horizontal, 14)
                    .frame(height: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Скорость воспроизведения")

                Rectangle()
                    .fill(Color.white.opacity(0.22))
                    .frame(width: 1, height: 18)

                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        showQueue.toggle()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "music.note.list")
                            .font(.system(size: 14, weight: .bold))
                        Text("Очередь")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                        Spacer()
                        Image(systemName: showQueue ? "chevron.down" : "chevron.up")
                            .font(.system(size: 12, weight: .heavy))
                    }
                    .foregroundColor(.white.opacity(0.92))
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Очередь")
            }
            .background(Capsule().fill(Color.white.opacity(0.14)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
        }
    }

    private var rateLabel: String {
        if abs(audio.rate - 1.0) < 0.01 { return "1x" }
        if abs(audio.rate - 1.25) < 0.01 { return "1.25x" }
        if abs(audio.rate - 1.5) < 0.01 { return "1.5x" }
        return "0.75x"
    }

    private func formatTime(_ value: Double) -> String {
        let total = max(0, Int(value.rounded(.down)))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
