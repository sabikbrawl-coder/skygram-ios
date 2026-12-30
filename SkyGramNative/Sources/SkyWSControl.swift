import SwiftUI
struct SkyWSControl: View {
    @EnvironmentObject var service: TelegramService
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            Toggle("TG WS Proxy",isOn:Binding(get:{service.wsEnabled},set:{service.setWS($0)}))
                .disabled(service.wsBusy).tint(.teal)
            Text(service.wsStatus.isEmpty ? "Только для SkyGram · WebSocket с резервным TCP" : service.wsStatus)
                .font(.caption)
        }.padding(16).background(.thinMaterial,in:RoundedRectangle(cornerRadius:20)).padding(.horizontal,16)
    }
}
