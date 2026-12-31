import SwiftUI

struct BetaGate: View {
    @StateObject private var service = TelegramService()
    @State private var preview = false
    @Environment(\.scenePhase) private var phase
    private let configured = Bundle.main.url(forResource: "SkyConfig", withExtension: "json") != nil
    var body: some View {
        Group {
            if preview {
                Home(preview: $preview)
            } else if !configured {
                LoginTour(preview: $preview)
            } else {
                switch service.authStage {
                case .ready: MainTabsView()
                case .starting, .loggingOut: ProgressView("SkyGram")
                case .closed:
                    VStack {
                        Text("Открой SkyGram заново для входа")
                        Button("Посмотреть без входа") { preview = true }
                    }
                default: AuthFlowView(preview: $preview)
                }
            }
        }
        .environmentObject(service)
        .task { if configured { service.start() } }
        .onChange(of:phase) { value in
            if configured && value == .active { service.handleBecameActive() }
        }
    }
}

struct LoginTour:View {
    @Binding var preview:Bool
    @EnvironmentObject var settings:SkySettings
    @State private var step = 0
    private var p:SkyPalette { settings.palette }
    private let titles = ["Номер телефона","Код подтверждения","Облачный пароль"]
    private let tips = ["Номер указывается вместе с кодом страны.","На этом шаге Telegram запрашивает код входа.","Этот шаг нужен только при двухэтапной защите."]
    private let icons = ["phone.fill","number","lock.fill"]
    private let examples = ["+7 000 000-00-00","•   •   •   •   •","••••••••"]
    var body:some View {
        ScrollView {
            VStack(spacing:22) {
                HStack {
                    Image(systemName:"wind").foregroundStyle(p.accent)
                    Text("SkyGram").font(.title2.bold())
                    Spacer()
                    Text("ДЕМО").font(.caption.bold()).padding(9).background(p.accent.opacity(0.16),in:Capsule())
                }
                HStack(spacing:6) {
                    ForEach(0..<3) { i in
                        Capsule().fill(p.accent.opacity(i <= step ? 1:0.18)).frame(height:5)
                    }
                }
                Image(systemName:icons[step]).font(.system(size:40,weight:.medium))
                    .foregroundStyle(p.accent).frame(width:100,height:100)
                    .background(p.accent.opacity(0.14),in:RoundedRectangle(cornerRadius:34)).padding(.top,16)
                Text(titles[step]).font(.system(size:28,weight:.semibold)).multilineTextAlignment(.center)
                Text(tips[step]).multilineTextAlignment(.center).foregroundStyle(p.secondaryText)
                Text(examples[step]).font(.title3.monospaced()).frame(maxWidth:.infinity).padding(18)
                    .background(p.accent.opacity(0.1),in:RoundedRectangle(cornerRadius:18))
                Text("Это обзор экранов входа. Telegram не подключён, данные вводить не нужно.").font(.footnote).foregroundStyle(p.secondaryText).multilineTextAlignment(.center)
                Button {
                    withAnimation { step = (step + 1) % 3 }
                } label: {
                    Text(["Показать экран кода","Показать экран пароля","Вернуться к номеру"][step])
                        .font(.headline).frame(maxWidth:.infinity).padding(16)
                        .background(p.accent,in:Capsule()).foregroundStyle(p.isLight ? Color.white:Color.black)
                }
                Button("Посмотреть без входа") { preview = true }.font(.headline).padding(.bottom,16)
            }.padding(24).frame(maxWidth:520)
        }.frame(maxWidth:.infinity).background(p.listBackground.ignoresSafeArea())
    }
}
