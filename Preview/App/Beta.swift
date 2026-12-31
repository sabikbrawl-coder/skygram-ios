import SwiftUI

@main struct BetaApp:App {
    @StateObject var settings = SkySettings()
    @StateObject var library = Library()
    var body:some Scene {
        WindowGroup {
            BetaGate().environmentObject(settings).environmentObject(library)
                .preferredColorScheme(settings.theme == .day ? .light : .dark)
                .tint(settings.palette.accent)
        }
    }
}

struct Sample:Identifiable {
    let id:Int
    let name:String
    let icon:String
    let tint:Color
    let unread:Int
    let lines:[String]
    var time:String { "18:" + String(48-id*4) }
}
let demo:[Sample] = [
    Sample(id:0,name:"Избранное",icon:"bookmark.fill",tint:.blue,unread:0,lines:["Идеи на выходные","Взять плёнку для камеры и термос","Маршрут вдоль залива 🌊","Моя музыка"]),
    Sample(id:1,name:"Алиса",icon:"moon.stars.fill",tint:.indigo,unread:2,lines:["Ты уже на месте?","Почти, прохожу мимо маяка","Смотри, какое сегодня небо!","Вижу, тут очень красиво","Я у воды, рядом с пирсом 🌅"]),
    Sample(id:2,name:"SkyGram Lab",icon:"wind",tint:.teal,unread:6,lines:["Собрали первую бету!","Как посмотреть новую тему?","Открой настройки и выбери «Ночь»","А музыку где искать?","Нажми на ноту над списком чатов"]),
    Sample(id:3,name:"Даня",icon:"camera.fill",tint:.orange,unread:0,lines:["Проявил снимки с нашей поездки","Круто! Много получилось?","Почти целая катушка","Покажешь вечером?","Давай в семь у кофейни"]),
    Sample(id:4,name:"Лиза",icon:"leaf.fill",tint:.green,unread:1,lines:["Слышала про новую выставку?","Про ту, где световые инсталляции?","Да!","Я за, когда идём?","В субботу есть билеты ✨"]),
    Sample(id:5,name:"Ночной маршрут",icon:"tram.fill",tint:.purple,unread:3,lines:["Город засыпает","А мы выходим на прогулку","Сегодня снимаем огни набережной"]),
    Sample(id:6,name:"Макс",icon:"headphones",tint:.pink,unread:0,lines:["Собрал подборку для дороги","Отлично, как раз завтра выезжаю","Хорошего пути!"]),
    Sample(id:7,name:"Соня",icon:"sun.max.fill",tint:.cyan,unread:0,lines:["Кофе?","С удовольствием","Тогда беру два капучино ☕️"])
]
struct Portrait:View {
    let person:Sample
    var body:some View {
        Image(systemName:person.icon).font(.title2.bold()).foregroundStyle(.white)
            .frame(width:54,height:54).background(person.tint.gradient,in:Circle())
    }
}
struct Home:View {
    @EnvironmentObject var settings:SkySettings
    @State var tab:SkyTab = .chats
    @State var music = false
    @State var search = ""
    @State var filter = 0
    @EnvironmentObject private var library:Library
    @Binding var preview:Bool
    @State var seen:Set<Int> = []
    @AppStorage("beta.ghost") var ghost = false
    @AppStorage("beta.proxy") var proxy = false
    var p:SkyPalette { settings.palette }
    var rows:[Sample] {
        let list = tab == .chats ? demo : demo.filter{[1,3,4,6,7].contains($0.id)}
        return list.filter { item in filter == 0 || (filter == 1 && item.unread > 0 && !seen.contains(item.id)) || (filter == 2 && [2,5].contains(item.id)) }.filter{search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)}
    }
    var body:some View {
        NavigationStack {
            VStack(spacing:0) {
                header
                if tab == .settings { profile } else { people }
                if library.selected != nil { MiniBar(open:{music = true}).padding(.bottom,6) }
                SkyTabBar(selected:$tab,unread:demo.reduce(0){$0 + (seen.contains($1.id) ? 0 : $1.unread)}) { next in
                    tab = next; search = ""; filter = 0
                }
            }.background(p.listBackground.ignoresSafeArea())
            .toolbar(.hidden,for:.navigationBar)
            .navigationDestination(for:Int.self) { id in
                Conversation(person:demo[id],ghost:$ghost,music:$music)
                    .onAppear { if !ghost { seen.insert(id) } }
            }
        }.fullScreenCover(isPresented:$music) { SkyMusicPlayerView(onClose:{music = false}).environmentObject(library) }.environmentObject(library)
    }
    var header:some View {
        VStack(spacing:12) {
            HStack(spacing:12) {
                Text(tab == .chats ? "SkyGram":tab.title).font(.system(size:30,weight:.medium)).lineLimit(1).minimumScaleFactor(0.75)
                Text("BETA").font(.caption2.bold()).tracking(1).padding(6).background(p.accent.opacity(0.15),in:Capsule())
                Spacer()
                Button { ghost.toggle() } label:{ Image(systemName:ghost ? "eye.slash.fill":"eye").frame(width:40,height:40) }.accessibilityLabel("Режим призрака")
                Button { music = true } label:{ Image(systemName:"music.note").frame(width:46,height:46).foregroundStyle(p.isLight ? Color.white:Color.black).background(p.accent,in:RoundedRectangle(cornerRadius:15)) }.accessibilityLabel("Плеер")
            }.font(.title3)
            if tab != .settings {
                HStack(spacing:14) {
                    Image(systemName:"magnifyingglass")
                    TextField("Поиск по имени",text:$search)
                    if !search.isEmpty { Button { search = "" } label: { Image(systemName:"xmark") } }
                }.padding(.horizontal,20).frame(height:54).background(p.accent.opacity(0.12),in:Capsule())
            }
            if tab == .chats {
                HStack(spacing:7) {
                    ForEach(0..<3) { i in
                        Button { filter = i } label:{
                            HStack(spacing:4) {
                                if filter == i { Image(systemName:"checkmark") }
                                Text(["Все","Непрочитанные","Группы"][i])
                            }.font(.system(size:13,weight:.medium)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal,10).frame(height:34)
                                .background(filter == i ? p.accent.opacity(0.24):Color.clear,in:RoundedRectangle(cornerRadius:10))
                                .overlay(RoundedRectangle(cornerRadius:10).stroke(p.secondaryText.opacity(filter == i ? 0:0.55),lineWidth:1))
                        }.foregroundStyle(p.text)
                    }
                    Spacer(minLength:0)
                }
            }
        }.padding(.horizontal,16).padding(.vertical,10)
    }
    var people:some View {
        ScrollView {
            LazyVStack(spacing:0) {
                if rows.isEmpty { Text("Ничего не найдено").padding() }
                ForEach(rows) { row in
                    NavigationLink(value:row.id) {
                        HStack(spacing:12) {
                            Portrait(person:row)
                            VStack(alignment:.leading,spacing:5) {
                                Text(row.name).font(.headline)
                                Text(tab == .contacts ? "Открыть переписку" : (tab == .calls ? (row.id == 3 ? "Пропущенный":"Входящий") : (row.lines.last ?? "")))
                                    .font(.subheadline).foregroundStyle(p.secondaryText).lineLimit(1)
                            }
                            Spacer(minLength:4)
                            VStack(alignment:.trailing,spacing:5) {
                                Text(row.time).font(.caption).foregroundStyle(p.secondaryText)
                                if tab == .chats && row.unread > 0 && !seen.contains(row.id) {
                                    Text(String(row.unread)).font(.caption.bold()).padding(.horizontal,7).padding(.vertical,3).background(p.accent,in:Capsule()).foregroundStyle(p.isLight ? Color.white:Color.black)
                                }
                            }
                        }.padding(.horizontal).padding(.vertical,10).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    Divider().padding(.leading,82)
                }
            }
        }
    }
    var profile:some View {
        ScrollView {
            VStack(spacing:16) {
                VStack(spacing:10) {
                    Text("🪼     ☁️     🪐").font(.title)
                    Image(systemName:"cloud.moon.fill").symbolRenderingMode(.multicolor).font(.system(size:60)).frame(width:108,height:108).background(.white.opacity(0.22),in:Circle())
                    Text("небесный >_<").font(.system(size:26,weight:.heavy,design:.rounded))
                    Text("@sky_demo").font(.subheadline)
                    Button { music = true } label:{
                        Label("Моя музыка",systemImage:"music.note").bold().frame(maxWidth:.infinity).frame(height:75)
                        .background(Image("MusicCover").resizable().scaledToFill().opacity(0.55)).clipShape(RoundedRectangle(cornerRadius:22))
                    }
                }.padding().foregroundStyle(.white).background(LinearGradient(colors:[Color(hex:"#7961B0"),Color(hex:"#42335C")],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:28))
                VStack(spacing:15) {
                    Picker("Тема",selection:$settings.theme) {
                        ForEach(SkyThemePreset.allCases) { t in Text(t.title).tag(t) }
                    }.pickerStyle(.segmented)
                    Toggle("Режим призрака",isOn:$ghost)
                    Toggle("TG WS Proxy",isOn:$proxy)
                    Text("В режиме призрака счётчики не сбрасываются. Прокси показан для ознакомления. Сетевых подключений нет.").font(.footnote).foregroundStyle(p.secondaryText)
                    Button("К экрану входа") { preview = false }
                    Button("Восстановить непрочитанные") { seen.removeAll() }
                }.padding().background(p.cellBackground,in:RoundedRectangle(cornerRadius:22))
            }.padding(.horizontal).padding(.bottom)
        }
    }
}
struct Conversation:View {
    @EnvironmentObject var settings:SkySettings
    let person:Sample
    @Binding var ghost:Bool
    @Binding var music:Bool
    var p:SkyPalette { settings.palette }
    var body:some View {
        VStack {
            ScrollView {
                VStack(spacing:12) {
                    Text("Сегодня").font(.caption.bold()).padding(8).background(.thinMaterial,in:Capsule())
                    ForEach(person.lines.indices,id:\.self) { i in
                        let mine = i % 2 == 1
                        VStack(alignment:.trailing,spacing:5) {
                            if person.id == 0 && i == 3 {
                                Button { music = true } label:{ Label(person.lines[i],systemImage:"play.circle.fill") }
                            } else { Text(person.lines[i]) }
                            Text(person.time).font(.caption2).foregroundStyle(.secondary)
                        }.padding(12).background(mine ? p.outgoingBubble:p.incomingBubble,in:RoundedRectangle(cornerRadius:22))
                            .frame(maxWidth:.infinity,alignment:mine ? .trailing:.leading)
                    }
                }.padding()
            }
            Label("Только просмотр",systemImage:"lock.fill").font(.subheadline.bold()).frame(maxWidth:.infinity).padding().background(.thinMaterial,in:Capsule()).padding(.horizontal)
        }.background(LinearGradient(colors:settings.theme.chatBackground,startPoint:.top,endPoint:.bottom).ignoresSafeArea())
        .navigationTitle(person.name).navigationBarTitleDisplayMode(.inline).toolbar(.visible,for:.navigationBar)
        .toolbar { Button { ghost.toggle() } label:{ Image(systemName:ghost ? "eye.slash.fill":"eye") } }
    }
}

