import SwiftUI
import AppKit

// MARK: - Pozycje paska bocznego

/// Menu programu w pasku bocznym. Pozycja jest panelem (otwiera się na dole, pod dziennikiem), poleceniem
/// dziennika (okno arkusza: statystyki, mapa, import…) albo osobnym oknem.
enum SidebarItem: String, CaseIterable, Identifiable {
    case log, sideLogs
    case addQSO, stats, map, awards, qsl, qslPrint, services, importADIF, exportADIF, backup, restore
    case cluster, pota, bandmap, kst, alerts
    case ft8, cw, rtty, psk, sstv, dvk, contest
    case propagation, heard, swr
    case rigs, audio, spectrum, rfscope, satellites, qo100, repeaters, rotator, catlog
    case profile, config

    var id: String { rawValue }

    enum Kind { case log, panel, logAction(String), window(String) }

    var kind: Kind {
        switch self {
        case .log: return .log
        case .sideLogs: return .window("sidelogs")
        case .addQSO: return .logAction("manual")
        case .stats: return .logAction("stats")
        case .map: return .logAction("map")
        case .awards: return .logAction("awards")
        case .qsl: return .logAction("qsl")
        case .services: return .logAction("services")
        case .importADIF: return .logAction("import")
        case .exportADIF: return .logAction("export")
        case .backup: return .logAction("backup")
        case .restore: return .logAction("restore")
        case .rigs: return .window("rigs")
        case .swr: return .window("swr")
        case .heard: return .window("heard")
        case .profile: return .window("profile")
        case .config: return .window("config")
        default: return .panel
        }
    }

    var isPanel: Bool { if case .panel = kind { return true } else { return false } }

    var title: String {
        switch self {
        case .log: return L("Dziennik")
        case .sideLogs: return L("Osobne logi…")
        case .addQSO: return L("Dodaj QSO…")
        case .stats: return L("Statystyki…")
        case .map: return L("Mapa łączności…")
        case .awards: return L("Dyplomy…")
        case .qsl: return L("Potwierdzenia QSL…")
        case .qslPrint: return L("Druk QSL")
        case .services: return L("Usługi online…")
        case .importADIF: return L("Importuj ADIF…")
        case .exportADIF: return L("Eksportuj ADIF…")
        case .backup: return L("Zrób kopię teraz")
        case .restore: return L("Przywróć z kopii…")
        case .cluster: return "DX Cluster"
        case .pota: return "POTA / SOTA / WWFF"
        case .bandmap: return L("Bandmapa")
        case .alerts: return L("Alerty")
        case .ft8: return "FT8 / FT4"
        case .cw: return "CW"
        case .rtty: return "RTTY"
        case .psk: return "PSK31 / PSK63"
        case .sstv: return "SSTV"
        case .dvk: return L("Klucznik głosowy")
        case .contest: return L("Zawody")
        case .propagation: return L("Propagacja")
        case .heard: return L("Jak mnie słychać…")
        case .swr: return L("Pomiar SWR anteny…")
        case .rigs: return L("Radiostacje…")
        case .audio: return "Audio"
        case .spectrum: return L("Widmo audio")
        case .rfscope: return L("Skop RF (wodospad radia)")
        case .satellites: return L("Satelity")
        case .qo100: return "QO-100"
        case .kst: return L("Czat ON4KST")
        case .rotator: return L("Rotor")
        case .repeaters: return L("Przemienniki")
        case .catlog: return L("Dziennik CAT")
        case .profile: return L("Profil stacji…")
        case .config: return L("Konfiguracja…")
        }
    }

    var icon: String {
        switch self {
        case .log: return "book.closed"
        case .sideLogs: return "book.pages"
        case .addQSO: return "plus.rectangle.on.rectangle"
        case .stats: return "chart.bar.xaxis"
        case .map: return "globe.europe.africa"
        case .awards: return "rosette"
        case .qsl: return "checkmark.seal"
        case .qslPrint: return "printer"
        case .services: return "icloud.and.arrow.up"
        case .importADIF: return "square.and.arrow.down"
        case .exportADIF: return "square.and.arrow.up"
        case .backup: return "externaldrive.badge.icloud"
        case .restore: return "clock.arrow.circlepath"
        case .cluster: return "antenna.radiowaves.left.and.right"
        case .pota: return "leaf"
        case .bandmap: return "ruler"
        case .alerts: return "bell.badge"
        case .ft8: return "square.grid.3x3"
        case .cw: return "dot.radiowaves.right"
        case .rtty: return "character.textbox"
        case .psk: return "waveform.path"
        case .sstv: return "photo"
        case .dvk: return "waveform.badge.mic"
        case .contest: return "trophy"
        case .propagation: return "sun.max"
        case .heard: return "ear"
        case .swr: return "chart.xyaxis.line"
        case .rigs: return "radio"
        case .audio: return "speaker.wave.2"
        case .spectrum: return "waveform"
        case .rfscope: return "water.waves"
        case .satellites: return "globe.europe.africa"
        case .qo100: return "dot.radiowaves.up.forward"
        case .kst: return "bubble.left.and.bubble.right"
        case .rotator: return "location.north.circle"
        case .repeaters: return "antenna.radiowaves.left.and.right.circle"
        case .catlog: return "terminal"
        case .profile: return "person.text.rectangle"
        case .config: return "gearshape"
        }
    }

    struct Group: Identifiable {
        let title: String
        let items: [SidebarItem]
        var id: String { title }
    }

    static let sections: [Group] = [
        Group(title: "Dziennik", items: [.log, .sideLogs, .addQSO, .contest, .stats, .map, .awards, .qsl, .qslPrint, .services]),
        Group(title: "Spoty", items: [.cluster, .pota, .bandmap, .kst, .alerts]),
        Group(title: "Emisje", items: [.ft8, .cw, .rtty, .psk, .sstv, .dvk]),
        Group(title: "Narzędzia", items: [.rfscope, .satellites, .qo100, .repeaters, .rotator, .propagation, .heard, .swr, .spectrum]),
        Group(title: "Ustawienia", items: [.profile, .rigs, .audio, .catlog, .config]),
        Group(title: "Plik", items: [.importADIF, .exportADIF, .backup, .restore])
    ]
}

// MARK: - Okno główne

/// Okno główne QSO Studio w układzie macOS: po lewej menu (pasek boczny), na środku dziennik z paskiem radia
/// i szybkim wpisem, na dole panel funkcji wybranej w menu (spoty, emisje, zawody, audio…) - z płynnym
/// pokazywaniem i chowaniem, zmienną wysokością i rozmytym, szklanym tłem.
struct MainView: View {
    @ObservedObject var rig: RigController
    /// Klaster i POTA - bez obserwowania przez całe okno (spoty przychodzą często); obserwują je ich panele.
    let cluster: DXClusterClient
    let pota: POTAManager
    private var services: AppServices { AppServices.shared }
    private var audio: AudioManager { services.audio }

    @EnvironmentObject private var logbook: LogbookStore
    @EnvironmentObject private var qrz: QRZClient
    @EnvironmentObject private var uploader: LogUploader
    @ObservedObject private var lookup = CallLookup.shared
    @StateObject private var quickLogDraft = QuickLogDraft()
    @Environment(\.openWindow) private var openWindow

    @State private var selection: SidebarItem? = .log
    @AppStorage("main.panel") private var panelRaw = SidebarItem.cluster.rawValue
    @AppStorage("main.panelVisible") private var panelVisible = true
    /// Gdzie jest wodospad FT8: 0 - na środku zamiast dziennika (jak w FT710Control), 1 - w panelu FT8, 2 - ukryty.
    @AppStorage("ft8.waterfallPlace") private var ft8WaterfallPlace = 0
    @State private var showProfilesEditor = false
    @State private var audioSwitching = false

    /// Urządzenia audio wybrane ręcznie (zakładka Audio, menu na pasku) - zapamiętane dla aktywnego radia.
    private func rememberAudioChoice() {
        guard !audioSwitching, rig.selectedProfile != nil, audio.radioIn != 0 || audio.radioOut != 0 else { return }
        rig.rememberAudio(inputUID: audio.inputUID(audio.radioIn), outputUID: audio.outputUID(audio.radioOut))
    }
    // zmierzone wysokości części środka okna (patrz fixedHeight)
    @State private var measuredTop: CGFloat = 130
    @State private var measuredForm: CGFloat = 260
    @State private var measuredUpload: CGFloat = 0
    @AppStorage("main.panelHeight") private var panelHeight: Double = 340
    @AppStorage("main.showCallCard") private var showCallCard = true
    /// Dziennik i karta stacji (QRZ + mapa) w osobnych oknach - w oknie głównym zostaje radio i formularz.
    @AppStorage(DetachedMain.logKey) private var logDetached = false
    @AppStorage(DetachedMain.cardKey) private var cardDetached = false
    @AppStorage(AppLanguage.storageKey) private var languageCode = AppLanguage.current.rawValue
    @State private var columnVisibility = NavigationSplitViewVisibility.all
    @State private var dragStartHeight: Double?
    /// Rozmiary w trakcie przeciągania - zapis do ustawień dopiero po puszczeniu (zapis przy każdym ruchu myszy
    /// wraca z opóźnieniem przez UserDefaults i rozmiar „skacze”).
    @State private var livePanelHeight: Double?
    @State private var liveCardWidth: Double?
    /// Zgoda na nadawanie (PTT z programu, FT8, CW, RTTY, PSK, SSTV) - po starcie zawsze wyłączona.
    @State private var txArmed = false
    @State private var pttPressed = false
    @State private var pttLockedOut = false     // po limicie czasu: PTT nieaktywne do puszczenia przycisku
    /// Monitor klawisza PTT (jeden na okno; usuwany przy zamknięciu).
    @StateObject private var pttKeyMonitor = Unobserved<Any?>(nil)
    @AppStorage("main.cardWidth") private var cardWidth: Double = 360
    @State private var cardDragStart: Double?
    /// Granice z ostatniego układu (najwyższy panel, najszersza karta w tym oknie) - uchwyty zaczynają przeciąganie
    /// od tego, co widać, a nie od zapamiętanej wartości większej niż mieści się w oknie (wtedy uchwyt „nie działał”).
    @State private var limits = LayoutLimits()
    final class LayoutLimits { var maxPanel: Double = 760; var cardRoom: Double = 900 }

    private var panel: SidebarItem {
        let item = SidebarItem(rawValue: panelRaw) ?? .cluster
        return item.isPanel ? item : .cluster
    }

    private static let spring = Animation.spring(response: 0.38, dampingFraction: 0.86)

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebar
                .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 300)
        } detail: {
            detail
        }
        .background(TitlebarSeparatorRemover())          // bez poziomej kreski pod paskiem tytułu przy przewijaniu
        .background(MainWindowTagger())                  // okno główne - do zapisanych układów okien
        .navigationTitle("QSO Studio")
        .navigationSubtitle(Lr(rig.status))
        .toolbar { toolbarContent }
        .id(languageCode)
        .onChange(of: languageCode) { _ in AppLanguage.applySystemLanguage() }
        .preferredColorScheme(.dark)
        .frame(minWidth: 900, minHeight: 600)
        .onAppear {
            installPTTKeyMonitor()
            if panelVisible && PanelPlacement.isDetached(panel) { panelVisible = false }   // ten panel ma swoje okno
            selection = panelVisible ? panel : .log
            AppServices.shared.start()
            // urządzenia audio zapamiętane dla aktywnego radia - także po uruchomieniu programu (wcześniej tylko
            // przy przełączeniu radia, a po starcie wracały ogólne ustawienia z zakładki Audio)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                guard let profile = rig.selectedProfile, profile.audioInUID != nil || profile.audioOutUID != nil else { return }
                audioSwitching = true
                audio.switchRadioAudio(inputUID: profile.audioInUID, outputUID: profile.audioOutUID)
                DispatchQueue.main.async { audioSwitching = false }
            }
            if logDetached { openWindow(id: "logbook") }               // odpięte okna wracają z programem
            if cardDetached { openWindow(id: "stationcard") }
            WindowLayouts.shared.restoreLastIfEnabled(openWindow: openWindow)
            if !UserDefaults.standard.bool(forKey: StationProfileView.completedKey) {
                openWindow(id: "profile")                          // pierwsze uruchomienie: profil stacji
            } else if rig.profiles.isEmpty && !UserDefaults.standard.bool(forKey: "rigsIntroShown") {
                UserDefaults.standard.set(true, forKey: "rigsIntroShown")
                openWindow(id: "rigs")                             // potem: dodanie pierwszego radia
            }
        }
        .onChange(of: selection) { item in handle(item) }
        // Okno panelu „przypięte” z powrotem: panel na dole.
        .onReceive(NotificationCenter.default.publisher(for: .panelDocked)) { note in
            guard let raw = note.userInfo?["panel"] as? String, let item = SidebarItem(rawValue: raw) else { return }
            show(item)
        }
        .sheet(isPresented: $showProfilesEditor) {
            StationProfilesEditor(store: StationProfileStore.shared, logbook: logbook, rig: rig)
        }
        // Aktywność (profil stacji + radio + panel): pokaż jej panel.
        .onReceive(NotificationCenter.default.publisher(for: .activityActivated)) { note in
            guard let raw = note.userInfo?["panel"] as? String, let item = SidebarItem(rawValue: raw), item.isPanel else { return }
            show(item)
        }
        // Spot POTA: numer parku do formularza dziennika (znak przychodzi przez logbook.prefill).
        .onReceive(NotificationCenter.default.publisher(for: .potaSelected)) { note in
            quickLogDraft.potaCall = note.userInfo?["call"] as? String ?? ""
            quickLogDraft.potaRef = note.userInfo?["reference"] as? String ?? ""
            quickLogDraft.potaPark = note.userInfo?["park"] as? String ?? ""
            quickLogDraft.potaProgram = note.userInfo?["program"] as? String ?? "POTA"
        }
        // Kliknięty alert (lista albo powiadomienie macOS) - to samo, co kliknięcie w źródle.
        .onReceive(NotificationCenter.default.publisher(for: .alertActivated)) { note in
            guard let id = note.userInfo?["id"] as? UUID, let item = AlertCenter.shared.item(id) else { return }
            switch item.origin {
            case .cluster(let spot):
                tuneToSpot(spot)
                show(.cluster)
            case .pota(let spot):
                pota.select(spot)
                show(.pota)
            case .ft8(let decode):
                show(.ft8)
                services.ft8.select(decode)
            case .qsl:
                break                                              // dziennik jest w tym oknie
            case .satellite(let id):
                SatelliteTracker.shared.selectedID = id
                show(.satellites)
            }
            NSApp.activate(ignoringOtherApps: true)
        }
        // QSO zapisane inną drogą (WSJT-X, FT8, zawody, okno ręcznego wpisu) - formularz nie trzyma już tej stacji.
        .onReceive(NotificationCenter.default.publisher(for: .qsoLogged)) { note in
            if let call = note.userInfo?["call"] as? String {
                quickLogDraft.loggedElsewhere(call, radioMode: rig.modeCode)
            }
        }
        // Spot przygotowany w dzienniku (menu prawego przycisku) - do pola komendy DX Cluster.
        .onReceive(NotificationCenter.default.publisher(for: .prepareSpot)) { note in
            guard let command = note.userInfo?["command"] as? String else { return }
            cluster.draftCommand = command
            show(.cluster)
        }
        // Nadawanie: cofnięcie zgody i rozłączenie radia zawsze kończą nadawanie we wszystkich modułach.
        .onChange(of: txArmed) { armed in
            rig.txArmed = armed                                    // pomiar SWR (osobne okno) sprawdza zgodę
            if !armed { SWRSweep.shared.stop() }
            if !armed { releasePTT() }
            audio.updateTXPath(armed: armed)
            if !armed { stopAllTX() }
            services.ft8.setTXArmed(armed)
        }
        .onReceive(audio.$txOverUSB) { _ in audio.updateTXPath(armed: txArmed) }
        .onChange(of: rig.txTimeoutCount) { _ in
            // limit czasu: kontroler już zwolnił PTT; wycisz mikrofon i zablokuj PTT do puszczenia przycisku
            if pttPressed {
                pttPressed = false
                pttLockedOut = true
                audio.endTX()
            }
        }
        // inne radio - jego urządzenia audio (zapamiętane w menu Audio na pasku narzędzi)
        .onChange(of: rig.selectedID) { _ in
            guard let profile = rig.selectedProfile else { return }
            audioSwitching = true                          // zmiana urządzeń przez radio - nie zapisuj jej jako wyboru
            audio.switchRadioAudio(inputUID: profile.audioInUID, outputUID: profile.audioOutUID)
            DispatchQueue.main.async { audioSwitching = false }
        }
        // wybór w zakładce Audio (RX / TX do radia) też zapamiętuje się dla aktywnego radia
        .onChange(of: audio.radioIn) { _ in rememberAudioChoice() }
        .onChange(of: audio.radioOut) { _ in rememberAudioChoice() }
        .onChange(of: rig.transmitting) { tx in
            audio.radioTransmitting(tx, cw: rig.modeCode == "3" || rig.modeCode == "7")
        }
        .onChange(of: rig.isConnected) { connected in
            guard !connected else { return }
            releasePTT()
            stopAllTX()
            services.ft8.haltTX()
        }
        .onDisappear {
            if let monitor = pttKeyMonitor.value { NSEvent.removeMonitor(monitor); pttKeyMonitor.value = nil }
            releasePTT()
            audio.stopAll()
            cluster.disconnect()
            rig.disconnect()
        }
    }

    // MARK: Pasek boczny

    private var sidebar: some View {
        List(selection: $selection) {
            ForEach(SidebarItem.sections) { section in
                Section(L(section.title)) {
                    ForEach(section.items) { item in
                        Label(item.title, systemImage: item.icon)
                            .badge(item == .log ? logbook.qsos.count : 0)
                            .tag(item)
                            .contextMenu {
                                if item.isPanel {
                                    if PanelPlacement.isDetached(item) {
                                        Button(L("Pokazuj na dole okna głównego")) {
                                            PanelPlacement.setDetached(item, false)
                                            show(item)
                                        }
                                    } else {
                                        Button(L("Otwieraj w osobnym oknie")) { detach(item) }
                                    }
                                }
                            }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            SidebarStatus(rig: rig)
                .padding(10)
        }
    }

    /// Wybór w menu: panel - pokazany na dole; polecenie albo okno - wykonane, a zaznaczenie wraca do panelu.
    private func handle(_ item: SidebarItem?) {
        guard let item else { return }
        switch item.kind {
        case .log:
            withAnimation(Self.spring) { panelVisible = false }
            if logDetached { DispatchQueue.main.async { openWindow(id: "logbook") } }
        case .panel:
            if PanelPlacement.isDetached(item) {
                // panel w osobnym oknie - okno wyskakuje, na dole bez zmian
                restoreSelection()
                DispatchQueue.main.async { openWindow(id: "panel", value: item.rawValue) }
                return
            }
            withAnimation(Self.spring) {
                panelRaw = item.rawValue
                panelVisible = true
            }
        case .logAction(let action):
            // najpierw lista kończy zmianę zaznaczenia, dopiero potem okno wyboru pliku / arkusz -
            // otwarte w trakcie zmiany zaznaczenia od razu się zamykało
            restoreSelection()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                NotificationCenter.default.post(name: .logbookAction, object: nil, userInfo: ["action": action])
            }
        case .window(let id):
            restoreSelection()
            DispatchQueue.main.async { openWindow(id: id) }
        }
    }

    /// Panel z dołu do osobnego okna: zapamiętane, dół się chowa.
    private func detach(_ item: SidebarItem) {
        PanelPlacement.setDetached(item, true)
        withAnimation(Self.spring) { panelVisible = false }
        selection = .log
        openWindow(id: "panel", value: item.rawValue)
    }

    private func restoreSelection() {
        DispatchQueue.main.async { selection = panelVisible ? panel : .log }
    }

    /// Pokazuje panel (alert, spot) i zaznacza go w menu.
    private func show(_ item: SidebarItem) {
        if PanelPlacement.isDetached(item) {
            openWindow(id: "panel", value: item.rawValue)
            return
        }
        selection = item
        withAnimation(Self.spring) {
            panelRaw = item.rawValue
            panelVisible = true
        }
    }

    // MARK: Środek: radio, wpis, dziennik, panel

    /// Środek okna mieści się zawsze w oknie: panel dolny nie wyższy niż 40 % wysokości, dziennik kurczy się
    /// do ~120 pt - nic nie wychodzi poza okno (inaczej SwiftUI centruje za wysoką treść i ucina górę i dół).
    /// Najmniejszy rozmiar, przy którym środek okna mieści się bez ścisku (pasek radia, formularz, dziennik).
    /// suwaki tylko tam, gdzie naprawdę brakuje miejsca
    private static func scrollAxes(width: CGFloat, height: CGFloat, required: CGFloat) -> Axis.Set {
        var axes: Axis.Set = []
        if width < contentMinWidth { axes.insert(.horizontal) }
        if height < required { axes.insert(.vertical) }
        return axes
    }

    private static let contentMinWidth: CGFloat = 720       // pasek radia, formularz i paski zawijają się do kolejnych rzędów
    /// Najwęższy formularz (pola, ramka informacji o stacji; przyciski w drugim rzędzie) z marginesami.
    private static let formMinWidth: CGFloat = 980
    /// Najwęższa karta stacji - przy mniejszej ilości miejsca karta chowa się sama (wraca, gdy okno jest szersze).
    private static let cardMinWidth: CGFloat = 260

    /// Szerokość karty stacji w oknie o szerokości `width`: zapisana, ale nie szersza niż wolne miejsce obok
    /// formularza; nil - brak miejsca (albo karta schowana). Wcześniej karta 360 pt + formularz były szersze
    /// niż okno i SwiftUI centrował za szeroką treść - formularz uciekał w lewo, karta w prawo.
    private func visibleCardWidth(in width: CGFloat) -> CGFloat? {
        guard showCallCard, !cardDetached else { return nil }
        let room = width - 24 - Self.formMinWidth - 22
        guard room >= Self.cardMinWidth else { return nil }
        limits.cardRoom = Double(room)
        return min(CGFloat(liveCardWidth ?? cardWidth), room)
    }
    private static let contentMinHeight: CGFloat = 640
    /// Najmniejsza wysokość tabeli dziennika (pasek filtrów + kilka wierszy).
    /// Najmniejsza wysokość dziennika przy przeciąganiu panelu: pasek filtrów i nagłówek tabeli. Wcześniej 190 pt -
    /// w niższym oknie panel był wtedy „zablokowany” na najmniejszej wysokości i uchwyt nic nie robił.
    private static let logMinHeight: CGFloat = 80
    /// Dziennik w oknie głównym zawsze co najmniej tej wysokości (pasek filtrów, nagłówek i kilka wierszy).
    private static let logKeepHeight: CGFloat = 200
    /// Najmniejsza wysokość dolnego panelu, gdy jest pokazany.
    private static let panelMinHeight: CGFloat = 110

    /// Wysokość treści nad panelem dolnym, której nie da się ścisnąć: pasek radia, formularz (rośnie z siatką
    /// DX Stats i listą poprzednich QSO), najmniejszy dziennik. Mierzone na żywo - panel dolny dostaje tylko resztę,
    /// a gdy i tego brak, pojawiają się suwaki. Wcześniej panel i formularz nachodziły na siebie.
    private var fixedHeight: CGFloat {
        if ft8InCenter { return 24 + measuredTop + 10 + Self.ft8WaterfallMinHeight }
        // dziennik nie znika przy zmniejszaniu okna - zostaje co najmniej kilka wierszy, a gdy okno jest za niskie,
        // pojawia się suwak z prawej strony okna (wcześniej z otwartym panelem dziennik chował się zupełnie)
        let logMin = logDetached ? 0 : Self.logKeepHeight
        return 24 + measuredTop + 10 + (measuredForm + 12) + 10 + measuredUpload + logMin
    }

    private static let ft8WaterfallMinHeight: CGFloat = 160

    /// Panel FT8 otwarty i wodospad ustawiony „na środku”: dziennik ustępuje miejsca wodospadowi.
    private var ft8InCenter: Bool {
        panelVisible && panelRaw == SidebarItem.ft8.rawValue && ft8WaterfallPlace == 0
    }

    private func requiredHeight() -> CGFloat {
        max(Self.contentMinHeight, fixedHeight + (panelVisible ? 10 + 12 + Self.panelMinHeight : 0))
    }

    /// Środek okna: wypełnia okno; gdy okno jest mniejsze niż minimum treści - suwaki w poziomie i pionie
    /// (wcześniej treść była ucinana z lewej i prawej, np. okienko z dziennikiem chowało się w lewo).
    private var detail: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, Self.contentMinWidth)
            let card = visibleCardWidth(in: width)
            let required = requiredHeight()
            let height = max(geo.size.height, required)
            // suwak tylko w tym kierunku, w którym naprawdę brakuje miejsca (wcześniej brak wysokości
            // włączał też suwak poziomy i treść dawała się przesuwać w bok)
            let axes = Self.scrollAxes(width: geo.size.width, height: geo.size.height, required: required)
            // panel: najwyżej 75 % okna i nie więcej niż zostaje po pasku radia, formularzu i pasku filtrów dziennika
            let room = height - fixedHeight - 10 - 12
            let maxPanel = max(Double(Self.panelMinHeight), min(Double(height) * 0.75, Double(room)))
            let _ = { limits.maxPanel = maxPanel }()
            ScrollView(axes, showsIndicators: true) {
                detailContent(maxPanel: maxPanel, card: card)
                    .frame(width: width, height: height)
            }
            // nowy widok przewijania przy zmianie kierunków: przy starcie okno chwilę jest niższe (pasek kart,
            // odtwarzanie rozmiaru), włączał się suwak pionowy i treść zostawała przesunięta do góry
            .id(axes.rawValue)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(backdrop)
    }

    private func detailContent(maxPanel: Double, card: CGFloat?) -> some View {
        VStack(spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                RigBar(rig: rig)
                TXPanel(rig: rig, audio: audio, txArmed: $txArmed, pttPressed: $pttPressed, pttLockedOut: $pttLockedOut,
                        onPress: pressPTT, onRelease: { pttLockedOut = false; releasePTT() })
                    .frame(width: 250)
            }
            .fixedSize(horizontal: false, vertical: true)          // pasek radia i panel TX - ta sama wysokość
            .readHeight(TopHeightKey.self) { measuredTop = $0 }
            Group {
                if ft8InCenter {
                    ft8CenterArea
                        .transition(.opacity)
                } else {
                    logArea(card: card)
                        .transition(.opacity)
                }
            }
            .frame(minHeight: 0, maxHeight: .infinity)
            .layoutPriority(-1)                                      // przy braku miejsca kurczy się dziennik
            .animation(.easeInOut(duration: 0.2), value: ft8InCenter)
            if panelVisible {
                VStack(spacing: 0) {
                    resizeHandle
                    bottomPanel
                        .frame(height: CGFloat(min(livePanelHeight ?? panelHeight, maxPanel)))
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(12)
    }

    /// Tło pod szklanymi panelami: delikatny gradient, żeby rozmycie miało co rozmywać.
    private var backdrop: some View {
        LinearGradient(colors: [Theme.background, Color(red: 0.06, green: 0.08, blue: 0.12),
                                Color(red: 0.04, green: 0.05, blue: 0.07)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
            .ignoresSafeArea()
    }

    /// FT8/FT4: wodospad audio na środku okna (w miejscu dziennika), obok karta stacji. Łączności FT8 zapisują się
    /// do dziennika same (Tx5/73); dziennik wraca po wybraniu innego panelu albo przyciskiem „Dziennik”.
    private var ft8CenterArea: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Label(L("Wodospad FT8 / FT4"), systemImage: "water.waves")
                        .font(.headline)
                    Text(L("lewy przycisk - odbiór, prawy (lub Shift) - nadawanie; znaczniki można przeciągać"))
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        ft8WaterfallPlace = 1
                    } label: {
                        Label(L("Dziennik"), systemImage: "book")
                    }
                    .help(L("Pokaż dziennik na środku, a wodospad w panelu FT8"))
                }
                FT8WaterfallView(model: services.ft8.waterfall, ft8: services.ft8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .padding(8)
            .glassCard()
            if showCallCard && !cardDetached {
                HStack(spacing: 0) {
                    cardResizeHandle
                    CallInfoCard(lookup: lookup, qrz: qrz, myGrid: logbook.myGrid, myCall: logbook.myCall)
                        .frame(width: CGFloat(liveCardWidth ?? cardWidth))
                        .frame(maxHeight: .infinity)
                        .glassCard()
                }
            }
        }
    }

    /// Po lewej: formularz nowej łączności (z ramką informacji o stacji) i dziennik pod nim;
    /// po prawej: karta stacji z mapą na całą wysokość obu (szerokość zmieniana uchwytem).
    private func logArea(card: CGFloat?) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 10) {
                VStack(spacing: 8) {
                    // łączności idą do osobnego logu (bez wysyłki) - widoczne nad formularzem
                    SideLogBanner { openWindow(id: "sidelogs") }
                    QuickLogView(store: logbook, cat: rig, lookup: lookup, qrz: qrz, draft: quickLogDraft)
                        .padding(6)
                        .glassCard()
                }
                .fixedSize(horizontal: false, vertical: true)    // formularz nigdy nie jest ściskany
                .readHeight(FormHeightKey.self) { measuredForm = $0 }
                UploadSummaryLine(uploader: uploader)
                    .readHeight(UploadHeightKey.self) { measuredUpload = $0 > 0 ? $0 + 10 : 0 }
                // przy braku miejsca (otwarty panel w niskim oknie) dziennik znika, zamiast wypychać okno
                if logDetached {
                    detachedPlaceholder(L("Dziennik jest w osobnym oknie"), icon: "book") {
                        openWindow(id: "logbook")
                    }
                    .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
                } else {
                    GeometryReader { box in
                        if box.size.height >= 70 {
                            EmbeddedLogbook { [lookup, qrz, logbook] qso in
                                lookup.request(qso.call, using: qrz, gridHint: logbook.mapGrid(for: qso))
                            }
                            .equatable()
                            .glassCard(material: .regularMaterial)
                            .frame(width: box.size.width, height: box.size.height)
                            .overlay(alignment: .topTrailing) {
                                detachButton(L("Dziennik w osobnym oknie - w oknie głównym zostaje radio i formularz")) {
                                    logDetached = true
                                    openWindow(id: "logbook")
                                }
                            }
                        }
                    }
                    .frame(minHeight: 0, maxHeight: .infinity)
                }
            }
            if let card {
                HStack(spacing: 0) {
                    cardResizeHandle
                    CallInfoCard(lookup: lookup, qrz: qrz, myGrid: logbook.myGrid, myCall: logbook.myCall)
                        .frame(width: card)
                        .frame(maxHeight: .infinity)
                        .glassCard()
                        .overlay(alignment: .bottomTrailing) {
                            detachButton(L("Karta stacji i mapa w osobnym oknie")) {
                                cardDetached = true
                                openWindow(id: "stationcard")
                            }
                        }
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
    }

    /// Mały przycisk „do osobnego okna” w rogu dziennika i karty stacji.
    private func detachButton(_ help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "macwindow.on.rectangle")
                .font(.system(size: 11))
                .frame(width: 22, height: 20)
                .background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
        .padding(6)
        .help(help)
    }

    /// W miejscu odpiętego dziennika: krótka informacja i przycisk pokazania okna.
    private func detachedPlaceholder(_ text: String, icon: String, show: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(.secondary)
            Text(text).font(.caption).foregroundStyle(.secondary)
            Button(L("Pokaż okno"), action: show).controlSize(.small)
            Button(L("Do okna głównego")) { logDetached = false; DetachedMain.closeWindow(id: "logbook") }
                .controlSize(.small)
            Spacer()
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .glassCard()
    }

    /// Uchwyt po lewej stronie karty stacji: przeciąganie zmienia szerokość (większa mapa), dwuklik - domyślna.
    private var cardResizeHandle: some View {
        Capsule()
            .fill(Color.white.opacity(0.25))
            .frame(width: 5, height: 44)
            .frame(width: 12)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .onHover { inside in if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() } }
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { value in
                        let start = cardDragStart ?? min(cardWidth, limits.cardRoom)   // od widocznej szerokości
                        if cardDragStart == nil { cardDragStart = start }
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) {
                            let upper = max(Double(Self.cardMinWidth), min(900, limits.cardRoom))
                            liveCardWidth = min(max(start - Double(value.translation.width), Double(Self.cardMinWidth)), upper)
                        }
                    }
                    .onEnded { _ in
                        if let liveCardWidth { cardWidth = liveCardWidth }
                        liveCardWidth = nil
                        cardDragStart = nil
                    }
            )
            .onTapGesture(count: 2) { withAnimation(Self.spring) { cardWidth = 360 } }
            .help(L("Przeciągnij, aby zmienić szerokość karty stacji i mapy; dwuklik - domyślna"))
    }

    /// Uchwyt nad panelem: przeciąganie zmienia wysokość, dwuklik chowa panel.
    private var resizeHandle: some View {
        Capsule()
            .fill(Color.white.opacity(0.25))
            .frame(width: 44, height: 5)
            .frame(maxWidth: .infinity, minHeight: 12)
            .contentShape(Rectangle())
            .onHover { inside in if inside { NSCursor.resizeUpDown.push() } else { NSCursor.pop() } }
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { value in
                        let start = dragStartHeight ?? min(panelHeight, limits.maxPanel)   // od widocznej wysokości
                        if dragStartHeight == nil { dragStartHeight = start }
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) {
                            let upper = min(760, limits.maxPanel)
                            livePanelHeight = min(max(start - Double(value.translation.height), min(160, upper)), upper)
                        }
                    }
                    .onEnded { _ in
                        if let livePanelHeight { panelHeight = livePanelHeight }
                        livePanelHeight = nil
                        dragStartHeight = nil
                    }
            )
            .onTapGesture(count: 2) {
                withAnimation(Self.spring) { panelVisible = false }
                selection = .log
            }
            .help(L("Przeciągnij, aby zmienić wysokość panelu; dwuklik chowa panel"))
    }

    private var bottomPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: panel.icon)
                    .foregroundStyle(Theme.accent)
                Text(panel.title)
                    .font(.headline)
                Spacer()
                AlertBellButton()
                Button {
                    detach(panel)
                } label: {
                    Image(systemName: "macwindow.badge.plus")
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(L("Otwórz ten panel w osobnym oknie (zapamiętane - następnym razem też wyskoczy jako okno)"))
                Button {
                    withAnimation(Self.spring) { panelVisible = false }
                    selection = .log
                } label: {
                    Image(systemName: "chevron.down.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(L("Schowaj panel"))
            }
            Divider()
            panelContent
                .id(panel)
                .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 14)),
                                        removal: .opacity))
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(12)
        .glassCard(cornerRadius: 16)
        .animation(Self.spring, value: panelRaw)
    }

    private var panelContent: some View {
        PanelContentView(item: panel)
    }

    // MARK: Pasek narzędzi

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            StationProfileMenu(store: StationProfileStore.shared, logbook: logbook, rig: rig,
                               showEditor: $showProfilesEditor)
            AudioSourceMenu(audio: audio, rig: rig)
            StatusAudioControl(audio: audio)
            Button {
                if cardDetached { openWindow(id: "stationcard"); return }    // karta ma swoje okno
                withAnimation(Self.spring) { showCallCard.toggle() }
            } label: {
                Label(L("Karta stacji"), systemImage: "person.crop.rectangle")
            }
            .help(L("Pokaż / schowaj kartę stacji (QRZ, mapa)"))
            Button {
                if !panelVisible && PanelPlacement.isDetached(panel) {
                    openWindow(id: "panel", value: panel.rawValue)    // ostatni panel jest w osobnym oknie
                    return
                }
                withAnimation(Self.spring) { panelVisible.toggle() }
                selection = panelVisible ? panel : .log
            } label: {
                Label(L("Panel"), systemImage: panelVisible ? "rectangle.bottomhalf.filled" : "rectangle.bottomhalf.inset.filled")
            }
            .help(L("Pokaż / schowaj panel funkcji pod dziennikiem"))
            Button {
                logDetached = true                                       // w oknie głównym zostaje radio i formularz
                openWindow(id: "logbook")
            } label: {
                Label(L("Dziennik w osobnym oknie"), systemImage: "macwindow.on.rectangle")
            }
            .help(L("Dziennik w osobnym oknie - w oknie głównym zostaje radio i formularz"))
        }
    }

    // MARK: Pomocnicze

    /// Spot z klastra: częstotliwość (w trybach cyfrowych - „dial” FT8/FT4) i opcjonalnie tryb, znak do formularza.
    private func tuneToSpot(_ spot: DXSpot) { services.tuneToSpot(spot) }

    /// PTT z przycisku albo klawisza: tylko przy „Odblokuj TX”. Gdy włączone nadawanie dźwięku z Maca, a audio
    /// nie jest gotowe - nie kluczujemy (cisza w eterze); bez tej opcji fonia idzie z mikrofonu radia.
    private func pressPTT() {
        guard txArmed, rig.isConnected, !pttPressed, !pttLockedOut else { return }
        if audio.txOverUSB {
            guard audio.beginTX() else { return }
        }
        pttPressed = true
        rig.ptt(true)
    }

    /// Klawisz PTT (Konfiguracja → Program): przytrzymanie albo przełączanie.
    private func installPTTKeyMonitor() {
        guard pttKeyMonitor.value == nil else { return }
        pttKeyMonitor.value = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { event in
            let key = PTTKey.current
            guard let code = key.keyCode, event.keyCode == code,
                  event.modifierFlags.intersection([.command, .option, .control]).isEmpty else { return event }
            // spacja i ` w polu tekstowym piszą normalnie; klawisze F działają zawsze
            if key.typesText, NSApp.keyWindow?.firstResponder is NSTextView { return event }
            if event.type == .keyDown {
                guard !event.isARepeat else { return nil }
                if PTTKey.toggleMode {
                    if pttPressed { pttLockedOut = false; releasePTT() } else { pressPTT() }
                } else {
                    pressPTT()
                }
            } else if !PTTKey.toggleMode {
                pttLockedOut = false
                releasePTT()
            }
            return nil
        }
    }

    private func releasePTT() {
        guard pttPressed else { return }
        pttPressed = false
        audio.endTX()
        rig.ptt(false)
    }

    private func stopAllTX() {
        services.cw.shutdownTX()
        if services.rtty.transmitting { services.rtty.stopTX() }
        if services.psk.transmitting { services.psk.stopTX() }
        if services.sstv.transmitting { services.sstv.stopTX() }
    }
}

/// Dół paska bocznego: aktywne radio, częstotliwość i zegar UTC.
struct SidebarStatus: View {
    @ObservedObject var rig: RigController

    private static let utc: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle()
                    .fill(rig.transmitting ? Theme.tx : (rig.isConnected ? Theme.ok : Theme.dim))
                    .frame(width: 8, height: 8)
                Text(rig.selectedProfile?.name ?? L("Bez radia (ręcznie)"))
                    .font(.caption.bold())
                    .lineLimit(1)
            }
            Text(verbatim: rig.activeFreq > 0 ? formatFrequency(rig.activeFreq) + "  " + rig.modeName : "—")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.secondary)
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(verbatim: Self.utc.string(from: context.date) + " UTC")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .glassCard(cornerRadius: 10)
    }
}

// MARK: - Szkło i rozmycie

extension View {
    /// Karta w stylu macOS: na macOS 26 i nowszym szkło systemowe (Liquid Glass), na starszych - materiał
    /// z rozmyciem tła i cienką ramką. `tint` - kolor ramki (np. czerwony podczas nadawania).
    @ViewBuilder
    func glassCard(cornerRadius: CGFloat = 12, material: Material = .ultraThinMaterial, tint: Color? = nil) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            self.glassEffect(.regular, in: shape)
                .overlay(shape.stroke(tint ?? Color.clear, lineWidth: 1.5))
        } else {
            self.background(material, in: shape)
                .overlay(shape.stroke(tint ?? Color.white.opacity(0.09), lineWidth: tint == nil ? 1 : 1.5))
                .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
        }
        #else
        self.background(material, in: shape)
            .overlay(shape.stroke(tint ?? Color.white.opacity(0.09), lineWidth: tint == nil ? 1 : 1.5))
            .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
        #endif
    }
}

// MARK: - Pasek radia

/// Wybór radiostacji i połączenie, częstotliwość (kółko myszy nad cyfrą, wpis z klawiatury), tryb i pasma
/// od 160 m do 23 cm. Bez połączenia ustawienia są „ręczne” i trafiają do dziennika tak samo jak z radia.
struct RigBar: View {
    @ObservedObject var rig: RigController
    @Environment(\.openWindow) private var openWindow

    private var band: String? { Bands.name(for: rig.activeFreq) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // szerokie okno: sterowanie | częstotliwość | miernik w jednym rzędzie; węższe - bloki schodzą
            // do kolejnych rzędów (zawijanie, jak pasek FT8), zamiast wychodzić poza okno
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 16) {
                    controls
                        .frame(width: 300, alignment: .leading)
                    Spacer(minLength: 8)
                    frequencyBlock
                    Spacer(minLength: 8)
                    meter
                }
                WrapLayout(spacing: 16, lineSpacing: 10) {
                    controls
                        .frame(width: 300, alignment: .leading)
                    frequencyBlock
                    meter
                }
            }
            WrapLayout(spacing: 4, lineSpacing: 4) {
                BandButtons(rig: rig)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(10)
        .glassCard()
        .onChange(of: rig.activeFreq) { _ in BandMemory.remember(rig) }
        .onChange(of: rig.modeCode) { _ in BandMemory.remember(rig) }
    }

    /// Środek: duża częstotliwość, pod nią wpis z klawiatury.
    private var frequencyBlock: some View {
                VStack(spacing: 6) {
                    if rig.awaitingRadio {
                        Text(L("Czekam na odczyt z radia…"))
                            .font(.system(size: 22, weight: .medium, design: .monospaced))
                            .foregroundStyle(Theme.dim)
                            .frame(height: 50)
                            .help(L("Radio połączone, ale nie podało częstotliwości - sprawdź Dziennik CAT (adres CI-V, prędkość, port)."))
                    } else {
                        FrequencyDigits(hz: rig.activeFreq, vfo: rig.vfo.rawValue, maxFontSize: 46,
                                        color: rig.transmitting ? Theme.tx : (rig.isConnected ? Theme.text : Theme.header),
                                        enabled: true, selection: .constant(nil), onStep: { weight, steps in
                            rig.setFrequency(rig.activeFreq + weight * steps)
                        }, alignment: .center)
                        .frame(width: 400, height: 56)
                        .help(rig.isConnected ? L("Częstotliwość z radia - kółko myszy nad cyfrą stroi radio")
                                              : L("Częstotliwość ręczna (bez radia) - kółko myszy nad cyfrą albo wpis poniżej"))
                    }
                    FrequencyEntryField(enabled: true, large: true) { hz in rig.setFrequency(hz) }
                        .frame(width: 230)
                }
    }

    /// Miernik: S-metr przy odbiorze, moc i SWR przy nadawaniu.
    private var meter: some View {
                SMeterGauge(meters: rig.meters, transmitting: rig.transmitting, connected: rig.isConnected,
                            hasPowerMeter: rig.hasPowerMeter, ratedPower: rig.selectedProfile?.ratedPower ?? 100,
                            powerSetting: rig.powerSetting, peakHold: $rig.peakHold)
                    .frame(width: 320, height: 122)
    }

    /// Lewa kolumna: radio i połączenie, pasmo i tryb, VFO A/B oraz odbiornik Main/Sub.
    private var controls: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle()
                    .fill(rig.transmitting ? Theme.tx : (rig.isConnected ? (rig.awaitingRadio ? Color.orange : Theme.ok) : Theme.dim))
                    .frame(width: 8, height: 8)
                Picker("", selection: Binding(get: { rig.selectedID }, set: { rig.select($0) })) {
                    Text(L("Bez radia (ręcznie)")).tag(UUID?.none)
                    ForEach(rig.profiles) { profile in
                        Text(profile.name).tag(Optional(profile.id))
                    }
                }
                .labelsHidden()
                .frame(width: 170)
                .help(L("Radio, z którym pracujesz - listę radiostacji ustawisz w oknie Radiostacje (⌥⌘R)"))
                Button(rig.isConnected ? L("Rozłącz") : L("Połącz")) {
                    if rig.isConnected { rig.userDisconnect() } else { rig.connect() }
                }
                .disabled(rig.selectedProfile == nil)
                Button { openWindow(id: "rigs") } label: { Image(systemName: "slider.horizontal.3") }
                    .help(L("Radiostacje…"))
            }
            .controlSize(.small)
            // kilka radiostacji: radia połączone w tle - kliknięcie przełącza na nie
            if rig.multiRadio, !rig.standbyState.isEmpty {
                HStack(spacing: 6) {
                    ForEach(rig.profiles.filter { rig.standbyState[$0.id] != nil }) { profile in
                        let state = rig.standbyState[profile.id]
                        Button {
                            rig.select(profile.id)
                        } label: {
                            HStack(spacing: 4) {
                                Circle().fill(Theme.ok).frame(width: 5, height: 5)
                                Text(profile.name).lineLimit(1)
                                if let hz = state?.hz, hz > 0 {
                                    Text(formatFrequency(hz)).monospacedDigit().foregroundStyle(.secondary)
                                }
                            }
                            .font(.system(size: 10))
                        }
                        .buttonStyle(.plain)
                        .help(L("{1} - połączone w tle; kliknij, aby pracować tym radiem", profile.name))
                    }
                }
            }
            HStack(spacing: 10) {
                Text(band ?? "–")
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .foregroundStyle(band.map(BandColors.color) ?? Theme.dim)
                    .frame(width: 64, alignment: .leading)
                Picker("", selection: Binding(get: { rig.activeMode ?? .usb }, set: { rig.setModeByUser($0) })) {
                    ForEach(RigMode.selectable) { Text($0.label).tag($0) }
                }
                .labelsHidden()
                .frame(width: 110)
            }
            HStack(spacing: 6) {
                ForEach(RigVFO.allCases) { vfo in
                    Button("VFO " + vfo.rawValue) { rig.selectVFO(vfo) }
                        .buttonStyle(RigButtonStyle(selected: rig.vfo == vfo, height: 22, fontSize: 11))
                        .fixedSize()
                }
                if rig.selectedProfile?.hasSubReceiver == true {
                    Divider().frame(height: 16)
                    Button("MAIN") { rig.selectReceiver(main: true) }
                        .buttonStyle(RigButtonStyle(selected: rig.mainReceiver, height: 22, fontSize: 11))
                        .fixedSize()
                        .help(L("Odbiornik główny (np. IC-9700: górny)"))
                    Button("SUB") { rig.selectReceiver(main: false) }
                        .buttonStyle(RigButtonStyle(selected: !rig.mainReceiver, height: 22, fontSize: 11))
                        .fixedSize()
                        .help(L("Odbiornik pomocniczy (np. IC-9700: dolny)"))
                    Button { rig.exchangeReceivers() } label: {
                        Image(systemName: "arrow.up.arrow.down")
                    }
                    .buttonStyle(RigButtonStyle(height: 22, fontSize: 11))
                    .fixedSize()
                    .help(L("Zamień MAIN ⇄ SUB - pasmo z dołu przechodzi na górę (w IC-9700 nadaje tylko MAIN)"))
                }
            }
            .disabled(!rig.isConnected)
            Text(Lr(rig.status))
                .font(.caption)
                .foregroundStyle(rig.isConnected && !rig.awaitingRadio ? Theme.ok : .secondary)
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }
}

/// Przyciski pasm 160 m – 23 cm. Kliknięcie: ostatnia częstotliwość i tryb na tym paśmie (pamięć pasma),
/// a za pierwszym razem - typowa częstotliwość fonii. Pasma spoza zakresu podłączonego radia są wyłączone.
struct BandButtons: View {
    @ObservedObject var rig: RigController

    var body: some View {
        let current = Bands.name(for: rig.activeFreq)
        // bez własnego HStack: przyciski są elementami zawijanego rzędu (WrapLayout w pasku radia)
        Group {
            ForEach(Bands.table.map { $0.name }, id: \.self) { name in
                let available = isAvailable(name)
                Button {
                    let target = BandMemory.target(for: name)
                    rig.tune(hz: target.hz, mode: target.mode.rawValue)
                } label: {
                    HStack(spacing: 4) {
                        Circle().fill(BandColors.color(name)).frame(width: 6, height: 6)
                        Text(name)
                    }
                    .padding(.horizontal, 4)
                }
                .buttonStyle(RigButtonStyle(selected: current == name, height: 22, fontSize: 11))
                .fixedSize()
                .disabled(!available)
                .help(available ? (radioName(name).map { L("Pasmo {1} - radio {2}", name, $0) }
                                    ?? L("Pasmo {1} - ostatnia częstotliwość i tryb", name))
                                : L("Pasmo {1} poza zakresem radia", name))
            }
        }
    }
}

extension BandButtons {
    /// Pasmo w zakresie podłączonego radia (bez radia - wszystkie pasma).
    fileprivate func isAvailable(_ band: String) -> Bool {
        guard let range = Bands.table.first(where: { $0.name == band })?.range else { return true }
        // kilka radiostacji: pasmo dostępne, jeśli obsługuje je którekolwiek radio (kliknięcie przełącza radio)
        if rig.multiRadio {
            let mid = (range.lowerBound + range.upperBound) / 2
            return rig.radio(for: mid) != nil || rig.profiles.isEmpty
        }
        guard rig.isConnected, let profile = rig.selectedProfile else { return true }
        return profile.covers(range.lowerBound) || profile.covers(range.upperBound)
    }

    /// Kilka radiostacji: które radio obsługuje pasmo (do podpowiedzi przycisku).
    fileprivate func radioName(_ band: String) -> String? {
        guard rig.multiRadio, let range = Bands.table.first(where: { $0.name == band })?.range else { return nil }
        return rig.radio(for: (range.lowerBound + range.upperBound) / 2)?.name
    }
}

/// Pamięć pasma: ostatnia częstotliwość i tryb na każdym paśmie (jak „band stacking” w radiu).
@MainActor
enum BandMemory {
    /// Typowe częstotliwości startowe (fonia; IARU R1).
    static let defaults: [String: Int] = [
        "160m": 1_840_000, "80m": 3_700_000, "60m": 5_354_000, "40m": 7_100_000, "30m": 10_136_000,
        "20m": 14_200_000, "17m": 18_130_000, "15m": 21_250_000, "12m": 24_950_000, "10m": 28_500_000,
        "6m": 50_150_000, "4m": 70_200_000, "2m": 144_300_000, "70cm": 432_200_000, "23cm": 1_296_200_000
    ]

    static func target(for band: String) -> (hz: Int, mode: RigMode) {
        let d = UserDefaults.standard
        let hz = d.integer(forKey: "bandmem.\(band).hz")
        if hz > 0, Bands.name(for: hz) == band,
           let mode = RigMode(rawValue: d.string(forKey: "bandmem.\(band).mode") ?? "") {
            return (hz, mode)
        }
        let start = defaults[band] ?? 14_200_000
        let mode: RigMode = band == "30m" ? .dataU : RigMode.ssb(for: start)    // 30 m - bez fonii
        return (start, mode)
    }

    static func remember(_ rig: RigController) {
        guard let band = Bands.name(for: rig.activeFreq), let mode = rig.activeMode else { return }
        let d = UserDefaults.standard
        d.set(rig.activeFreq, forKey: "bandmem.\(band).hz")
        d.set(mode.rawValue, forKey: "bandmem.\(band).mode")
    }
}


// MARK: - Nadawanie

/// Zgoda na nadawanie, limit czasu i PTT fonii z mikrofonu Maca (przytrzymanie przycisku).
/// Moduły FT8, CW, RTTY, PSK i SSTV nadają tylko przy zaznaczonej zgodzie.
struct TXPanel: View {
    @ObservedObject var rig: RigController
    let audio: AudioManager
    @Binding var txArmed: Bool
    @Binding var pttPressed: Bool
    @Binding var pttLockedOut: Bool
    let onPress: () -> Void
    let onRelease: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Toggle(L("Odblokuj TX"), isOn: $txArmed)
                    .toggleStyle(.checkbox)
                    .disabled(!rig.isConnected && !txArmed)
                    .help(L("Zgoda na nadawanie z programu (PTT, FT8, CW, RTTY, PSK, SSTV). Wyłączenie zawsze kończy nadawanie."))
                Spacer()
                Picker("", selection: $rig.txTimeout) {
                    Text("1 min").tag(60.0)
                    Text("3 min").tag(180.0)
                    Text("5 min").tag(300.0)
                }
                .labelsHidden()
                .frame(width: 80)
                .help(L("Limit czasu nadawania: po nim program sam kończy nadawanie"))
            }
            HStack(spacing: 8) {
                Text(rig.transmitting ? "TX" : "RX")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(rig.transmitting ? Color.white : Theme.ok)
                    .frame(width: 40, height: 30)
                    .background(rig.transmitting ? Theme.tx : Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
                Text("PTT")
                    .font(.system(size: 15, weight: .bold))
                    .frame(maxWidth: .infinity, minHeight: 30)
                    .background(pttPressed ? Theme.tx : Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(pttPressed ? Theme.tx : Color.white.opacity(0.15)))
                    .foregroundStyle(pttPressed ? .white : Theme.text)
                    .opacity(txArmed && rig.isConnected ? 1 : 0.35)
                    .help(L("Przytrzymaj, aby nadawać (także klawiszem PTT z Konfiguracji → Program). Fonia z mikrofonu radia albo z Maca (Audio → „Nadawaj audio z Maca przez USB”)."))
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { _ in onPress() }
                            .onEnded { _ in
                                pttLockedOut = false
                                onRelease()
                            }
                    )
            }
            Divider().opacity(0.5)
            TXInfo(rig: rig, meters: rig.meters)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(10)
        .glassCard(tint: rig.transmitting ? Theme.tx : nil)
        .animation(.easeInOut(duration: 0.2), value: rig.transmitting)
    }
}

/// Stan nadajnika pod przyciskiem PTT: moc ustawiona, tuner i SWR z ostatniego nadawania.
struct TXInfo: View {
    @ObservedObject var rig: RigController
    @ObservedObject var meters: RigMeters

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 3) {
            GridRow {
                Text(L("Moc")).foregroundStyle(.secondary)
                Text(rig.powerSetting.map { "\($0) W" } ?? "–")
                    + Text(verbatim: " / \(rig.selectedProfile?.ratedPower ?? 100) W").foregroundColor(.secondary)
            }
            GridRow {
                Text(L("Tuner")).foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    Button(rig.tunerOn.map { $0 ? L("włączony") : L("wyłączony") } ?? L("wł./wył.")) {
                        rig.setTuner(!(rig.tunerOn ?? false))
                    }
                    .buttonStyle(RigButtonStyle(selected: rig.tunerOn == true, height: 18, fontSize: 10))
                    .fixedSize()
                    .help(L("Włącz / wyłącz tuner antenowy radia"))
                    Button(L("Strój")) { rig.startTune() }
                        .buttonStyle(RigButtonStyle(height: 18, fontSize: 10))
                        .fixedSize()
                        .help(L("Uruchom strojenie tunera (radio nadaje krótko nośną)"))
                }
                .disabled(!rig.isConnected)
            }
            GridRow {
                Text("SWR").foregroundStyle(.secondary)
                Text(meters.swr >= 1 ? String(format: "%.1f", meters.swr)
                     : (rig.transmitting && rig.hasPowerMeter && meters.watts < 0.5 ? L("– brak mocy") : "–"))
                    .foregroundStyle(meters.swr >= 3 ? Theme.tx : (meters.swr >= 2 ? Color.orange : Theme.text))
                    .help(rig.transmitting ? L("SWR teraz. Radio mierzy SWR tylko przy mocy wyjściowej - w SSB bez modulacji (sam PTT) moc i SWR są zerowe; użyj tonu (Pomiar SWR) albo trybu CW/FM.") : L("SWR z ostatniego nadawania"))
            }
        }
        .font(.system(size: 11, design: .monospaced))
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(rig.isConnected ? 1 : 0.5)
    }
}

/// Klawisz PTT z Konfiguracji → Program.
enum PTTKey: String, CaseIterable, Identifiable {
    case none, space, backquote, f1, f2, f3, f4, f5, f6, f7, f8, f9, f10, f11, f12
    var id: String { rawValue }

    static var current: PTTKey { PTTKey(rawValue: UserDefaults.standard.string(forKey: "ptt.key") ?? "") ?? .none }
    /// Przełączanie (naciśnij - nadawanie, naciśnij ponownie - odbiór) zamiast przytrzymania.
    static var toggleMode: Bool { UserDefaults.standard.bool(forKey: "ptt.toggle") }

    var label: String {
        switch self {
        case .none: return L("brak")
        case .space: return L("Spacja (poza polami tekstowymi)")
        case .backquote: return L("` (poza polami tekstowymi)")
        default: return rawValue.uppercased()
        }
    }

    /// Klawisz piszący znak - w polu tekstowym nie działa jako PTT.
    var typesText: Bool { self == .space || self == .backquote }

    var keyCode: UInt16? {
        switch self {
        case .none: return nil
        case .space: return 49
        case .backquote: return 50
        case .f1: return 122
        case .f2: return 120
        case .f3: return 99
        case .f4: return 118
        case .f5: return 96
        case .f6: return 97
        case .f7: return 98
        case .f8: return 100
        case .f9: return 101
        case .f10: return 109
        case .f11: return 103
        case .f12: return 111
        }
    }
}

/// Pasek narzędzi: szybki wybór dźwięku z radia (np. przy dwóch radiostacjach) i zapamiętanie go dla radia.
struct AudioSourceMenu: View {
    @ObservedObject var audio: AudioManager
    @ObservedObject var rig: RigController

    /// Na pasku: wyjście odsłuchu (głośniki / słuchawki) - przełączane w trakcie odsłuchu. Wejście i wyjście
    /// radia przypisuje się do radia (przełączają się razem z nim), więc są niżej w tym samym menu.
    var body: some View {
        Menu {
            Section(L("Odsłuch (głośniki / słuchawki)")) {
                ForEach(audio.outputs) { device in
                    Button {
                        audio.selectSpeaker(device.id)                 // od razu, bez zatrzymywania odsłuchu
                    } label: {
                        let name = audio.label(for: device, in: audio.outputs)
                        if device.id == audio.speakerOut { Label(name, systemImage: "checkmark") } else { Text(name) }
                    }
                }
            }
            Menu(L("Z radia (RX): {1}", audio.radioInName)) {
                ForEach(audio.inputs) { device in
                    Button {
                        audio.selectRadioInput(device.id)
                        remember()
                    } label: {
                        let name = audio.label(for: device, in: audio.inputs)
                        if device.id == audio.radioIn { Label(name, systemImage: "checkmark") } else { Text(name) }
                    }
                }
            }
            Menu(L("Do radia (TX): {1}", audio.radioOutName)) {
                ForEach(audio.outputs) { device in
                    Button {
                        audio.selectRadioOutput(device.id)
                        remember()
                    } label: {
                        let name = audio.label(for: device, in: audio.outputs)
                        if device.id == audio.radioOut { Label(name, systemImage: "checkmark") } else { Text(name) }
                    }
                }
            }
            if let profile = rig.selectedProfile {
                Divider()
                // informacja (w menu macOS zawsze szara - to nie jest przycisk)
                Label(profile.audioInUID != nil || profile.audioOutUID != nil
                      ? L("Zapamiętane dla radia {1} - przełącza się razem z radiem", profile.name)
                      : L("Wybór zapamiętuje się dla radia {1}", profile.name), systemImage: "info.circle")
            }
            Divider()
            Button(L("Odśwież urządzenia")) { audio.refreshDevices() }
        } label: {
            Label(audio.speakerName, systemImage: "headphones")
                .labelStyle(.titleAndIcon)
        }
        .fixedSize()
        .help(L("Odsłuch: {1} - przełączany bez zatrzymywania odsłuchu. Dźwięk radia (przypisany do radia): RX {2}, TX {3}",
                audio.speakerName, audio.radioInName, audio.radioOutName))
    }

    /// Wybór urządzenia zapamiętuje się dla aktywnego radia (RX i TX razem) i w ustawieniach Audio.
    private func remember() {
        rig.rememberAudio(inputUID: audio.inputUID(audio.radioIn), outputUID: audio.outputUID(audio.radioOut))
        audio.saveSettings()
    }
}

// MARK: - Pomiar wysokości

struct TopHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}
struct FormHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}
struct UploadHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

extension View {
    /// Mierzy wysokość widoku i przekazuje ją (z zaokrągleniem, żeby nie było pętli przeliczeń o ułamki punktu).
    func readHeight<Key: PreferenceKey>(_ key: Key.Type, _ action: @escaping (CGFloat) -> Void) -> some View
        where Key.Value == CGFloat {
        background(GeometryReader { geo in Color.clear.preference(key: key, value: geo.size.height) })
            .onPreferenceChange(key) { value in action(value.rounded(.up)) }
    }
}

/// Dziennik w oknie głównym. Okno główne odświeża się przy każdej zmianie stanu radia (kilka razy na sekundę),
/// a domknięcie `onSelectQSO` jest za każdym razem „nowe” - bez `.equatable()` tabela z tysiącami łączności była
/// przeliczana przy każdym odczycie CAT. Dziennik odświeża się sam, gdy zmieni się to, co obserwuje (dziennik,
/// filtry, wysyłka); domknięcie wywołuje tylko obiekty, które się nie zmieniają (CallLookup, QRZClient).
struct EmbeddedLogbook: View, Equatable {
    let onSelectQSO: (QSO) -> Void
    nonisolated static func == (lhs: EmbeddedLogbook, rhs: EmbeddedLogbook) -> Bool { true }
    var body: some View { LogbookWindowView(embedded: true, onSelectQSO: onSelectQSO) }
}
