import SwiftUI

struct BetaGate: View {
    @StateObject private var service = TelegramService()
    @State private var preview = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if preview {
                Home(preview: $preview)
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
        .task { service.start() }
        .onChange(of:phase) { value in
            if value == .active { service.handleBecameActive() }
        }
    }
}

