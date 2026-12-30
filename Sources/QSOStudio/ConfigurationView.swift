import SwiftUI

/// Okno „Konfiguracja” (⌘,): wszystkie ustawienia w jednym miejscu, z opisami działów.
struct ConfigurationView: View {
    enum Section: String, CaseIterable, Identifiable {
        case station, radios, audio, display, ft8, cw, rotator, cluster, services, alerts, catShare, program
        var id: String { rawValue }

        /// Sekcje w menu (wszystkie - „Widmo i wodospad” wróciła razem ze skopem RF: FT-710 i Icom CI-V).
        static var visible: [Section] { allCases }

        var title: String {
            switch self {
            case .station: return L("Stacja")
            case .radios: return L("Radiostacje")
            case .audio: return "Audio"
            case .display: return L("Widmo i wodospad")
            case .ft8: return "FT8/FT4"
            case .cw: return L("CW – kluczowanie")
            case .rotator: return L("Rotor")
            case .cluster: return "DX Cluster"
            case .services: return L("Dziennik i serwisy")
            case .alerts: return L("Alerty")
            case .catShare: return "CAT Share"
            case .program: return L("Program")
            }
        }

        var icon: String {
            switch self {
            case .station: return "person.text.rectangle"
            case .radios: return "cable.connector"
            case .audio: return "speaker.wave.2"
            case .display: return "waveform"
            case .ft8: return "square.grid.3x3"
            case .cw: return "dot.radiowaves.right"
            case .rotator: return "location.north.circle"
            case .cluster: return "antenna.radiowaves.left.and.right"
            case .services: return "book.closed"
            case .alerts: return "bell"
            case .catShare: return "point.3.connected.trianglepath.dotted"
            case .program: return "gearshape"
            }
        }

        var summary: String {
            switch self {
            case .station: return L("Twój znak, lokator, strefy i dane do dziennika; konta QRZ.com i HamQTH do wyszukiwania stacji.")
            case .radios: return L("Radiostacje sterowane przez CAT: Yaesu, Kenwood, Elecraft, Icom CI-V i dowolne radio przez Hamlib rigctld. Aktywne radio wybiera się na pasku radia.")
            case .audio: return L("Urządzenia audio radia (kodek USB albo interfejs), odsłuch na Macu, nadawanie dźwięku z Maca, redukcja szumu i korektory.")
            case .display: return L("Skop RF radia (FT-710 przez USB, IC-7300 / IC-7300MK2 i inne Icom przez CI-V) oraz widmo audio i wodospady emisji: źródło skopu, paleta, prędkość, skala, spoty na skopie.")
            case .ft8: return L("Zachowanie sekwencji FT8/FT4 (limit wywołań, kolejność wołających, praca split) i zgłaszanie odebranych stacji do PSKReporter.")
            case .cw: return L("Jak program nadaje CW: linią DTR/RTS portu szeregowego (dokładne tempo) albo kluczem radia przez CAT (FT-710, Kenwood, Elecraft, Icom, Hamlib).")
            case .rotator: return L("Rotor anteny: Hamlib rotctld przez sieć albo rotor podłączony do Maca (GS-232, SPID, EasyComm, DCU-1, RT-21…) przez wbudowany Hamlib. Obrót z formularza, karty stacji i panelu Rotor.")
            case .cluster: return L("Węzeł DX Cluster (adres, port, logowanie), automatyczne łączenie i filtry spotów. Lista spotów i łączenie - zakładka DX CLUSTER.")
            case .services: return L("Wysyłanie łączności i pobieranie potwierdzeń: LoTW, eQSL, QRZ Logbook, Club Log, HRDLog, WRL.")
            case .alerts: return L("Powiadomienia o stacjach i krajach: rodzaje alertów, źródła (DX Cluster, POTA, QSL), dźwięk, obserwowane znaki.")
            case .catShare: return L("Serwer zgodny z Hamlib rigctld (127.0.0.1:4532): WSJT-X, JTDX i inne programy sterują aktywnym radiem przez QSO Studio.")
            case .program: return L("Język programu, motyw (jasny, ciemny albo jak w systemie) i skróty klawiszowe (m.in. klawisz PTT).")
            }
        }
    }

    @AppStorage("config.section") private var sectionRaw = Section.station.rawValue
    private var section: Section {
        let saved = Section(rawValue: sectionRaw) ?? .station
        return Section.visible.contains(saved) ? saved : .station        // ukryta sekcja zapamiętana wcześniej
    }

    /// Szerokość części z ustawieniami (Audio z dwoma korektorami mieści się bez przewijania).
    private static let detailWidth: CGFloat = 1040

    var body: some View {
        HStack(spacing: 0) {
            List(Section.visible, selection: Binding(get: { section }, set: { if let s = $0 { sectionRaw = s.rawValue } })) { item in
                Label(item.title, systemImage: item.icon).tag(item)
            }
            .listStyle(.sidebar)
            .frame(width: 210)
            .fixedSize(horizontal: true, vertical: false)
            Divider()
            // Stała szerokość części ustawień: szeroka sekcja (np. Audio z korektorami) nie rozpycha już okna -
            // wcześniej wypychała pasek sekcji poza lewą krawędź okna.
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(section.title).font(.title2.bold())
                    Text(section.summary).font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Divider()
                    content
                }
                .padding(20)
                .frame(width: Self.detailWidth, alignment: .topLeading)
            }
            .frame(width: Self.detailWidth)
            .clipped()
        }
        .frame(width: 210 + 1 + Self.detailWidth)
        .frame(minHeight: 600, idealHeight: 820, maxHeight: .infinity)
        .navigationTitle(L("Konfiguracja"))
    }

    @ViewBuilder
    private var content: some View {
        let services = AppServices.shared
        switch section {
        case .station:
            StationProfileView(embedded: true)
                .environmentObject(services.logbook)
                .environmentObject(services.qrz)
                .environmentObject(services.uploader)
        case .radios:
            RigSettingsView(rig: services.rig, embedded: true)
                .frame(height: 620)
        case .audio:
            AudioSettingsView(audio: services.audio)
        case .display:
            VStack(alignment: .leading, spacing: 12) {
                RFScopeSettingsBox(scope: RFScopeController.shared)
                DisplayView(display: DisplaySettings.shared, vertical: true)
            }
        case .ft8:
            FT8ConfigSection(ft8: services.ft8)
        case .cw:
            CWKeyingSettings(cw: services.cw, cat: services.rig).frame(maxWidth: 520, alignment: .leading)
        case .rotator:
            RotatorSettings(rotator: RotatorController.shared)
        case .cluster:
            ClusterSettingsForm(cluster: services.cluster)
        case .services:
            WSJTXReceiveSettings(store: services.logbook)
            Divider()
            IntegrationsView(uploader: services.uploader, store: services.logbook, embedded: true)
        case .alerts:
            AlertSettingsView(center: AlertCenter.shared)
        case .catShare:
            CATShareSection(share: CATShareServer.shared)
        case .program:
            ProgramSettings()
        }
    }
}

/// Dział „Program”: język, motyw, skróty.
struct ProgramSettings: View {
    @AppStorage(AppLanguage.storageKey) private var languageCode = AppLanguage.current.rawValue
    @AppStorage(AppTheme.storageKey) private var themeRaw = AppTheme.dark.rawValue
    @AppStorage("ptt.key") private var pttKey = PTTKey.none.rawValue
    @AppStorage("ptt.toggle") private var pttToggle = false
    @AppStorage(TXLock.storageKey) private var txLock = false
    @AppStorage("freq.weight") private var freqWeight = "light"
    @AppStorage("form.showDXStats") private var showDXStats = true

    var body: some View {
        Form {
            Picker(L("Język"), selection: $languageCode) {
                ForEach(AppLanguage.allCases, id: \.rawValue) { Text($0.displayName).tag($0.rawValue) }
            }
            Text(L("Język interfejsu i komunikatów (polski albo angielski). Menu systemowe (File, Edit, Window…) zmienia język po ponownym uruchomieniu programu."))
                .font(.caption).foregroundStyle(.secondary)
            Picker(L("Motyw"), selection: $themeRaw) {
                ForEach(AppTheme.allCases) { Text($0.name).tag($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .onChange(of: themeRaw) { AppTheme.saved($0).apply() }
            Text(L("Zmienia się od razu we wszystkich oknach. Skopy, wodospady i mapy zostają ciemne, bo na ciemnym tle lepiej widać słabe sygnały."))
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Picker(L("Cyfry częstotliwości"), selection: $freqWeight) {
                Text(L("lekkie")).tag("light")
                Text(L("zwykłe")).tag("regular")
                Text(L("pogrubione")).tag("bold")
            }
            .pickerStyle(.segmented)
            Toggle(L("Siatka DX Stats w formularzu (kraj i stacja: pasmo × emisja)"), isOn: $showDXStats)
            Text(L("Po wpisaniu znaku, obok listy poprzednich łączności: tabelka pasm (160 m…) i emisji (CW / fonia / cyfrowe) – pomarańczowa kratka: już zrobione, zielona: potwierdzone, dla kraju tej stacji i dla samej stacji. Od razu widać „nowy kraj”, „nowe pasmo”, „nowa emisja”."))
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            PanelPlacementSettings()
            Text(L("Wersja {1}", ADIF.programVersion))

            Section(L("Nadawanie")) {
                Toggle(L("Wymagaj odblokowania nadawania („Odblokuj TX”)"), isOn: $txLock)
                Text(L("Wyłączone: nadawanie działa od razu, gdy radio jest połączone. Włączone: na panelu TX pojawia się „Odblokuj TX” i trzeba je zaznaczyć po każdym uruchomieniu programu, zanim cokolwiek nada."))
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section(L("Skróty klawiszowe")) {
                Picker(L("Klawisz PTT"), selection: $pttKey) {
                    ForEach(PTTKey.allCases) { Text($0.label).tag($0.rawValue) }
                }
                Toggle(L("Przełączanie (naciśnij - nadawanie, naciśnij ponownie - odbiór)"), isOn: $pttToggle)
                Text(txLock ? L("PTT działa tylko przy zaznaczonym „Odblokuj TX” i ma limit czasu nadawania. Spacja i ` w polach tekstowych piszą normalnie - kliknij tabelę dziennika albo tło okna. Klawisze F działają zawsze.")
                            : L("PTT działa przy połączonym radiu i ma limit czasu nadawania. Spacja i ` w polach tekstowych piszą normalnie - kliknij tabelę dziennika albo tło okna. Klawisze F działają zawsze."))
                    .font(.caption).foregroundStyle(.secondary)
                LabeledContent(L("Zapisz łączność"), value: "Enter, ⌘↩")
                LabeledContent(L("Wyczyść formularz"), value: "Esc")
                LabeledContent(L("Radiostacje"), value: "⌥⌘R")
                LabeledContent(L("Połącz / rozłącz radio"), value: "⌥⌘K")
                LabeledContent(L("Jak mnie słychać…"), value: "⌥⌘H")
                LabeledContent(L("Pomiar SWR anteny…"), value: "⌥⌘S")
            }
        }
        .formStyle(.grouped)
        .frame(maxWidth: 620, alignment: .leading)
    }
}

struct ClusterSettingsForm: View {
    @ObservedObject var cluster: DXClusterClient
    @AppStorage("clusterHideWorked") private var hideWorked = false
    @AppStorage("clusterSetsMode") private var setsMode = true
    @State private var password = ""

    var body: some View {
        Form {
            Section(L("Węzeł")) {
                HStack {
                    TextField(L("Adres węzła"), text: $cluster.host)
                    Menu(L("Węzły")) {
                        ForEach(DXClusterClient.presets.indices, id: \.self) { index in
                            let preset = DXClusterClient.presets[index]
                            Button("\(preset.name) – \(preset.host):\(preset.port)") {
                                cluster.host = preset.host
                                cluster.port = preset.port
                            }
                        }
                    }
                    .fixedSize()
                }
                TextField(L("Port"), value: $cluster.port, format: .number.grouping(.never))
                TextField(L("Znak (pusty = Mój znak)"), text: $cluster.login)
                SecureField(cluster.hasPassword ? L("Hasło – zapisane") : L("Hasło (jeśli węzeł wymaga)"), text: $password)
                    .onSubmit { cluster.setPassword(password); password = "" }
                Text(L("Enter zapisuje hasło w pęku kluczy; puste pole + Enter usuwa zapisane hasło"))
                    .font(.caption).foregroundStyle(.secondary)
                Toggle(L("Łącz automatycznie"), isOn: $cluster.autoConnect)
                Text(L("Połącz przy starcie programu i ponawiaj po zerwaniu połączenia")).font(.caption).foregroundStyle(.secondary)
                Toggle(L("Ostatnie spoty po połączeniu"), isOn: $cluster.fetchRecent)
                Text(L("Po zalogowaniu wysyła sh/dx 30, żeby od razu zobaczyć ostatnie spoty")).font(.caption).foregroundStyle(.secondary)
            }
            Section(L("Dodatkowe węzły")) {
                ExtraClusterNodes(cluster: cluster, fallbackCall: UserDefaults.standard.string(forKey: "myCall") ?? "", showTitle: false)
            }
            Section(L("Filtry spotów")) {
                Text(L("Pasma, emisje i kontynenty (spotującego i stacji DX) wybiera się kafelkami w panelu DX Cluster - można zaznaczyć kilka naraz."))
                    .font(.caption).foregroundStyle(.secondary)
                Toggle(L("Ukryj zrobione na tym paśmie"), isOn: $hideWorked)
                Toggle(L("Ustaw tryb przy strojeniu"), isOn: $setsMode)
                Text(L("Podwójne kliknięcie ustawia też tryb (CW / SSB / DATA) zgodnie ze spotem")).font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(maxWidth: 620, alignment: .leading)
    }
}

/// Dział „FT8/FT4”: opcje sekwencji (wspólne z okienkiem „Opcje…”) i PSKReporter.
struct FT8ConfigSection: View {
    @ObservedObject var ft8: FT8Manager

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            FT8SequenceOptionsForm(ft8: ft8)
            Divider()
            Text(L("Filtr krajów FT8/FT4")).font(.headline)
            CountryFilterForm().frame(width: 440)
            Divider()
            Toggle(L("Zgłaszaj odebrane stacje do PSKReporter"), isOn: $ft8.pskEnabled)
            Text(L("Zgłaszanie odebranych stacji do pskreporter.info (co 5 min, każda stacja najwyżej raz na godzinę na paśmie)"))
                .font(.caption).foregroundStyle(.secondary)
            TextField(L("Opis anteny wysyłany do PSKReporter (opcjonalnie)"), text: $ft8.pskAntenna)
                .frame(width: 320)
                .disabled(!ft8.pskEnabled)
            Divider()
            UDPOutSettings()
        }
        .frame(maxWidth: 560, alignment: .leading)
    }
}

/// Wysyłanie UDP w formacie WSJT-X - GridTracker, JTAlert i inne programy „widzą” QSO Studio jak WSJT-X.
struct UDPOutSettings: View {
    @AppStorage(WSJTXBroadcaster.enabledKey) private var enabled = false
    @AppStorage(WSJTXBroadcaster.hostKey) private var host = "127.0.0.1"
    @AppStorage(WSJTXBroadcaster.portKey) private var port = WSJTXBroadcaster.defaultPort

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(L("Wysyłaj dekody i łączności do GridTracker / JTAlert (UDP jak WSJT-X)"), isOn: $enabled)
            HStack {
                TextField(L("Adres"), text: $host).frame(width: 160)
                TextField(L("Port"), value: $port, format: .number.grouping(.never)).frame(width: 80)
                Button(L("Zastosuj")) { WSJTXBroadcaster.shared.restart() }
            }
            .disabled(!enabled)
            Text(L("GridTracker: Settings → General → „UDP Port” (odbiór od WSJT-X) ustaw na ten sam port, domyślnie 2238. Port 2237 zostaw dla odbioru łączności z WSJT-X/JTDX w QSO Studio (jeśli go używasz). GridTracker pokazuje stacje z dekodów FT8/FT4 na mapie, oznacza zapisane łączności, a podwójne kliknięcie stacji w GridTracker wywołuje ją w QSO Studio."))
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onChange(of: enabled) { _ in WSJTXBroadcaster.shared.restart() }
    }
}

/// Odbiór łączności z WSJT-X / JTDX (UDP, komunikat „Logged ADIF”) - wcześniej tylko w osobnym oknie Dziennika.
struct WSJTXReceiveSettings: View {
    @ObservedObject var store: LogbookStore

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L("Łączności z WSJT-X / JTDX")).font(.headline)
            HStack(spacing: 12) {
                Toggle(L("Odbieraj QSO z WSJT-X / JTDX"), isOn: $store.wsjtxEnabled)
                HStack(spacing: 4) {
                    Text(L("port UDP")).font(.caption)
                    TextField("", value: $store.wsjtxPort, format: .number.grouping(.never))
                        .frame(width: 70)
                        .disabled(store.wsjtxEnabled)
                }
                Text(Lr(store.wsjtxStatus)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Text(L("W WSJT-X / JTDX: Settings → Reporting → UDP Server 127.0.0.1, port 2237. Po kliknięciu „OK” w oknie „Log QSO” łączność trafia do dziennika QSO Studio (z danymi z QRZ, do automatycznej wysyłki do serwisów). Duplikaty są pomijane. Nie łącz z „Wysyłaj do GridTracker” na tym samym porcie."))
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
