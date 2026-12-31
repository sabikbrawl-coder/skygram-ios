import SwiftUI
import AVFoundation
import UniformTypeIdentifiers
import AVKit
import MediaPlayer

final class Library: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published var urls:[URL] = []
    @Published var selected:URL?
    @Published var playing = false
    @Published var duration = 0.0
    @Published var elapsed = 0.0
    @Published var shuffle = false
    @Published var loop = false
    @Published var rate:Float = 1
    @Published var error = ""
    @Published var artwork:UIImage?
    @Published var artist = ""
    private var engine:AVAudioPlayer?
    private var timer:Timer?
    private let folder = FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0].appendingPathComponent("Audio")
    var title:String { selected?.deletingPathExtension().lastPathComponent ?? "Твоя музыка" }
    override init() {
        super.init()
        installControls()
        do {
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            let files = try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil,options:.skipsHiddenFiles)
            let names = UserDefaults.standard.stringArray(forKey:"queue") ?? []
            urls = files.sorted{ (names.firstIndex(of:$0.lastPathComponent) ?? Int.max) < (names.firstIndex(of:$1.lastPathComponent) ?? Int.max) }
            if let first = urls.first { load(first,auto:false) }
        } catch { self.error = error.localizedDescription }
    }
    func save() { UserDefaults.standard.set(urls.map{$0.lastPathComponent},forKey:"queue") }
    func add(_ items:[URL]) {
        let start = urls.count
        for url in items {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do {
                var dst = folder.appendingPathComponent(url.lastPathComponent)
                var n = 1
                while FileManager.default.fileExists(atPath:dst.path) {
                    n += 1
                    dst = folder.appendingPathComponent(url.deletingPathExtension().lastPathComponent+" (\(n))."+url.pathExtension)
                }
                try FileManager.default.copyItem(at:url,to:dst)
                do { _ = try AVAudioPlayer(contentsOf:dst) }
                catch { try? FileManager.default.removeItem(at:dst); throw error }
                urls.append(dst)
            } catch { self.error = "Не удалось открыть «\(url.lastPathComponent)». Попробуй MP3, M4A или WAV без защиты." }
        }
        save()
        if urls.count > start { load(urls[start]) }
    }
    func remove(_ offsets:IndexSet) {
        for i in offsets.sorted(by:>) {
            let url = urls[i]
            do {
                try FileManager.default.removeItem(at:url)
                if selected == url { pause(); engine = nil; selected = nil; artwork = nil; artist = ""; duration = 0; elapsed = 0 }
                urls.remove(at:i)
            } catch { self.error = error.localizedDescription }
        }
        save()
        if selected == nil { MPNowPlayingInfoCenter.default().nowPlayingInfo = nil }
        if selected == nil, let first = urls.first { load(first,auto:false) }
    }
    func load(_ url:URL,auto:Bool = true) {
        pause()
        do {
            let audio = try AVAudioPlayer(contentsOf:url)
            audio.enableRate = true; audio.rate = rate; audio.delegate = self
            engine = audio; duration = audio.duration; elapsed = 0; selected = url
            artwork = nil; artist = ""
            for field in AVURLAsset(url:url).commonMetadata {
                if field.commonKey == .commonKeyArtwork, let bytes = field.dataValue { artwork = UIImage(data:bytes) }
                if field.commonKey == .commonKeyArtist { artist = field.stringValue ?? "" }
            }
            if auto { play() } else { publishPlayback() }
        } catch { self.error = error.localizedDescription }
    }
    func play() {
        guard let engine else { return }
        do {
            let device = AVAudioSession.sharedInstance()
            try device.setCategory(.playback)
            try device.setActive(true)
            if elapsed >= duration { seek(0) }
            playing = engine.play()
            publishPlayback()
            if !playing { error = "Не удалось запустить воспроизведение"; return }
            timer?.invalidate()
            timer = Timer.scheduledTimer(withTimeInterval:0.25,repeats:true) { [weak self] _ in
                guard let self, let audio = self.engine else { return }
                self.elapsed = audio.currentTime
                if !audio.isPlaying { self.pause() }
            }
        } catch { self.error = error.localizedDescription }
    }
    func pause() { timer?.invalidate(); timer = nil; engine?.pause(); playing = false; publishPlayback() }
    func toggle() { if playing { pause() } else { play() } }
    func seek(_ t:Double) { elapsed = min(duration,max(0,t)); engine?.currentTime = elapsed; publishPlayback() }
    func speed() { rate = rate >= 2 ? 0.75 : rate + 0.25; engine?.rate = rate; publishPlayback() }
    func step(_ delta:Int) {
        guard let selected, let i = urls.firstIndex(of:selected) else { return }
        if shuffle && delta > 0, let other = urls.filter({$0 != selected}).randomElement() { load(other) }
        else { load(urls[(i+delta+urls.count)%urls.count]) }
    }
    private func publishPlayback() {
        guard selected != nil else { return }
        var values:[String:Any] = [
            MPMediaItemPropertyTitle:title, MPMediaItemPropertyArtist:artist,
            MPMediaItemPropertyPlaybackDuration:duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime:elapsed,
            MPNowPlayingInfoPropertyPlaybackRate:playing ? rate : Float(0)
        ]
        if let cover = artwork ?? UIImage(named:"MusicCover") {
            values[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize:cover.size) { _ in cover }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = values
    }
    private func installControls() {
        let c = MPRemoteCommandCenter.shared()
        func bind(_ command:MPRemoteCommand,_ action:@escaping (Library)->Void) {
            command.addTarget { [weak self] _ in
                DispatchQueue.main.async { if let self { action(self) } }
                return .success
            }
        }
        bind(c.playCommand) { $0.play() }
        bind(c.pauseCommand) { $0.pause() }
        bind(c.togglePlayPauseCommand) { $0.toggle() }
        bind(c.nextTrackCommand) { $0.step(1) }
        bind(c.previousTrackCommand) { $0.step(-1) }
        c.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let target = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            DispatchQueue.main.async { self?.seek(target.positionTime) }
            return .success
        }
        NotificationCenter.default.addObserver(self,selector:#selector(audioChanged(_:)),name:AVAudioSession.interruptionNotification,object:nil)
        NotificationCenter.default.addObserver(self,selector:#selector(audioChanged(_:)),name:AVAudioSession.routeChangeNotification,object:nil)
    }
    @objc private func audioChanged(_ note:Notification) {
        if note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue ||
           note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
            DispatchQueue.main.async { [weak self] in self?.pause() }
        }
    }
    func audioPlayerDidFinishPlaying(_ player:AVAudioPlayer,successfully flag:Bool) {
        guard player === engine else { return }
        if loop { seek(0); play() }
        else if shuffle || selected != urls.last { step(1) }
        else { elapsed = duration; pause() }
    }
}
struct MiniBar:View {
    @EnvironmentObject var a:Library
    let open:()->Void
    var body:some View {
        HStack(spacing:16) {
            Button(action:open) {
                HStack { Image(systemName:"waveform"); Text(a.title).font(.subheadline.bold()).lineLimit(1); Spacer() }
            }
            Button(action:a.toggle) { Image(systemName:a.playing ? "pause.fill":"play.fill").frame(width:42,height:42).background(.primary.opacity(0.1),in:Circle()) }
            Button { a.step(1) } label:{ Image(systemName:"forward.end.fill") }
        }.padding(.horizontal,18).padding(.vertical,6).background(Color.accentColor.opacity(0.15),in:RoundedRectangle(cornerRadius:20)).padding(.horizontal,12)
    }
}
struct SkyMusicPlayerView:View {
    @EnvironmentObject var a:Library
    @EnvironmentObject var settings:SkySettings
    let onClose:()->Void
    @State var importing = false
    @State var queue = false
    var p:SkyPalette {settings.palette}
    func time(_ d:Double)->String { String(format:"%d:%02d",Int(d)/60,Int(d)%60) }
    var body:some View {
        ScrollView {
            VStack(spacing:21) {
                HStack {
                    Button(action:onClose){ Image(systemName:"chevron.down").frame(width:42,height:42) }
                    Spacer()
                    Text("Моя музыка").font(.headline)
                    Spacer()
                    Button { importing = true } label:{ Image(systemName:"plus").frame(width:42,height:42).background(p.accent.opacity(0.16),in:Circle()) }
                }
                Color.clear.aspectRatio(1,contentMode:.fit).overlay {
                    if let image = a.artwork { Image(uiImage:image).resizable().scaledToFill() }
                    else { Image("MusicCover").resizable().scaledToFill() }
                }.clipShape(RoundedRectangle(cornerRadius:38))
                if a.selected == nil {
                    Text("Твоя музыка").font(.title.bold())
                    Text("Выбери один или несколько треков из «Файлов». Копии останутся в бете.").multilineTextAlignment(.center).foregroundStyle(.secondary)
                    Button { importing = true } label:{ Label("Добавить музыку",systemImage:"plus").padding(10) }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).foregroundStyle(p.isLight ? Color.white:Color.black)
                } else { controls }
            }.padding(.horizontal,24).padding(.vertical,18)
        }.background(p.groupedBackground.ignoresSafeArea())
        .fileImporter(isPresented:$importing,allowedContentTypes:[.audio],allowsMultipleSelection:true) { result in
            switch result {
            case .success(let files): a.add(files)
            case .failure(let e): a.error = e.localizedDescription
            }
        }
        .alert("Плеер",isPresented:Binding(get:{!a.error.isEmpty},set:{if !$0 {a.error = ""}})){ Button("ОК"){a.error = ""} } message:{Text(a.error)}
        .sheet(isPresented:$queue) {
            NavigationStack {
                List {
                    ForEach(a.urls,id:\.self) { url in
                        Button { a.load(url); queue = false } label:{
                            Label(url.deletingPathExtension().lastPathComponent,systemImage:a.selected == url ? "waveform":"music.note").lineLimit(2)
                        }
                    }.onDelete(perform:a.remove).onMove { from,to in a.urls.move(fromOffsets:from,toOffset:to); a.save() }
                }.navigationTitle("Очередь").toolbar { EditButton(); Button("Готово"){queue = false} }
            }
        }
    }
    @ViewBuilder var controls:some View {
        VStack(alignment:.leading,spacing:6) {
            Text(a.title).font(.title.bold()).lineLimit(2)
            Text(a.artist.isEmpty ? "На устройстве" : a.artist).foregroundStyle(.secondary)
        }.frame(maxWidth:.infinity,alignment:.leading)
        VStack {
            Slider(value:Binding(get:{a.elapsed},set:a.seek),in:0...max(1,a.duration))
            HStack { Text(time(a.elapsed)); Spacer(); Text(time(a.duration)) }.font(.caption.monospacedDigit())
        }
        HStack {
            Button { a.shuffle.toggle() } label:{ Image(systemName:"shuffle").opacity(a.shuffle ? 1:0.45) }
            Spacer()
            Button { a.step(-1) } label:{ Image(systemName:"backward.end.fill") }
            Spacer()
            Button(action:a.toggle) { Image(systemName:a.playing ? "pause.fill":"play.fill").frame(width:86,height:68).foregroundStyle(p.isLight ? Color.white:Color.black).background(p.accent,in:RoundedRectangle(cornerRadius:a.playing ? 20:34)) }
            Spacer()
            Button { a.step(1) } label:{ Image(systemName:"forward.end.fill") }
            Spacer()
            Button { a.loop.toggle() } label:{Image(systemName:"repeat.1").opacity(a.loop ? 1:0.45)}
        }.font(.title2)
        HStack {
            Button(action:a.speed){Text(String(format:"%.3gx",Double(a.rate)))}
            Spacer()
            Button {queue = true} label:{Label("Очередь · \(a.urls.count)",systemImage:"music.note.list")}
        }.padding(18).background(p.accent.opacity(0.13),in:Capsule())
    }
}



struct TrackButton:View {
    @EnvironmentObject var service:TelegramService
    @EnvironmentObject var library:Library
    let fileID:Int
    @State private var downloading = false
    @State private var failed = false
    @State private var opened = false
    @State private var saved:URL?
    var body:some View {
        Button {
            if let saved, library.urls.contains(saved) {
                if library.selected != saved { library.load(saved) }
                else if !library.playing { library.play() }
                opened = true
                return
            }
            downloading = true
            service.fetchTrack(fileID) { path in
                downloading = false
                guard let path else { failed = true; return }
                let count = library.urls.count
                library.add([URL(fileURLWithPath:path)])
                if library.urls.count > count { saved = library.urls.last }
                opened = true
            }
        } label: {
            Label(downloading ? "Загрузка…" : (saved == nil ? "В мою музыку и слушать" : "Слушать"),systemImage:downloading ? "arrow.down.circle" : "play.circle.fill")
        }
        .buttonStyle(.borderless)
        .disabled(downloading)
        .alert("Не удалось загрузить трек",isPresented:$failed) { Button("OK") {} }
        .fullScreenCover(isPresented:$opened) { SkyMusicPlayerView(onClose:{ opened = false }) }
    }
}
