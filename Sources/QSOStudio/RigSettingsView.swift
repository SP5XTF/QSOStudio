import SwiftUI

/// Lista radiostacji (po lewej) i ustawienia wybranej (po prawej). Radio dodaje się z gotowego modelu
/// (protokół, prędkość, adres CI-V, zakres pasm), potem wystarczy wskazać port.
struct RigSettingsView: View {
    @ObservedObject var rig: RigController
    /// Wbudowany w okno Konfiguracja (bez własnego tytułu i stałej wysokości).
    var embedded = false
    @State private var selection: UUID?

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                List(selection: $selection) {
                    ForEach(rig.profiles) { profile in
                        HStack(spacing: 6) {
                            Image(systemName: profile.id == rig.selectedID ? "antenna.radiowaves.left.and.right" : "radio")
                                .foregroundStyle(profile.id == rig.selectedID ? Theme.ok : .secondary)
                                .frame(width: 18)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(profile.name)
                                Text(verbatim: profile.proto.name + " · " + (profile.hasBandList
                                        ? (profile.bands ?? []).joined(separator: " ") : profile.rangeLabel))
                                    .font(.caption).foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            if rig.multiRadio, rig.standbyState[profile.id] != nil {
                                Spacer()
                                Text(L("w tle")).font(.caption2).foregroundStyle(Theme.ok)
                            }
                        }
                        .tag(profile.id)
                    }
                }
                .frame(minHeight: 240)
                Toggle(L("Kilka radiostacji naraz"), isOn: $rig.multiRadio)
                    .help(L("Wszystkie radia połączone jednocześnie, każde na swoich pasmach (sekcja „Pasma tego radia”). Strojenie na pasmo innego radia przełącza na nie - bez rozłączania."))
                if rig.multiRadio {
                    Text(L("Aktywne radio: S-metr, PTT, tryb, dźwięk. Pozostałe są połączone w tle (pasek radia pokazuje ich częstotliwość). Każde radio musi mieć własny port."))
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Menu(L("Dodaj radio")) {
                        ForEach(RigProtocol.allCases) { proto in
                            Section(proto.name) {
                                ForEach(RigPreset.all.filter { $0.proto == proto }) { preset in
                                    Button(preset.verified ? preset.model + " ✓" : preset.model) {
                                        let profile = preset.makeProfile()
                                        rig.add(profile)
                                        selection = profile.id
                                    }
                                }
                            }
                        }
                    }
                    .fixedSize()
                    Button(L("Usuń")) {
                        guard let selection else { return }
                        rig.remove(selection)
                        self.selection = rig.profiles.first?.id
                    }
                    .disabled(selection == nil)
                }
            }
            .padding(12)
            .frame(width: 280)
            Divider()
            Group {
                if let profile = rig.profiles.first(where: { $0.id == selection }) {
                    RigProfileEditor(rig: rig, profile: profile)
                        .id(profile.id)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L("Radiostacje")).font(.title2.bold())
                        Text(L("Dodaj swoje radio przyciskiem „Dodaj radio” - program ustawi protokół, prędkość i zakres pasm, Ty wskazujesz tylko port. Możesz dodać kilka radiostacji (np. KF i 2 m / 70 cm / 23 cm) i przełączać je na pasku radia w oknie głównym."))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(L("✓ przy modelu - sterowanie sprawdzone przy prawdziwym radiu."))
                            .foregroundStyle(.secondary)
                        Text(L("Radio spoza listy: „Dowolne radio przez wbudowany Hamlib” - ponad 300 modeli bez osobnego programu. Radio wspólne z WSJT-X: „Inne radio przez Hamlib (rigctld)” z rigctld albo CAT2RIG."))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(minWidth: 820, minHeight: embedded ? 480 : 520)
        .navigationTitle(L("Radiostacje"))
        .onAppear {
            rig.refreshPorts()
            if selection == nil { selection = rig.selectedID ?? rig.profiles.first?.id }
        }
    }
}

/// Ustawienia jednej radiostacji. Zmiany są zapisywane przyciskiem (połączone radio łączy się ponownie).
struct RigProfileEditor: View {
    @ObservedObject var rig: RigController
    @State private var draft: RigProfile
    @State private var civText: String
    @State private var saved = false
    @State private var hamlibSearch = ""

    init(rig: RigController, profile: RigProfile) {
        self.rig = rig
        _draft = State(initialValue: profile)
        _civText = State(initialValue: String(format: "%02X", profile.civAddress))
    }

    private static let bauds = [4800, 9600, 19200, 38400, 57600, 115200]
    private struct RangeChoice: Hashable {
        let label: String
        let max: Int
    }
    private static let ranges: [RangeChoice] = [
        RangeChoice(label: "HF + 6 m", max: RigPreset.hf6), RangeChoice(label: "HF + 6 m + 4 m", max: RigPreset.hf4),
        RangeChoice(label: "HF – 2 m", max: RigPreset.to2m), RangeChoice(label: "HF – 70 cm", max: RigPreset.to70),
        RangeChoice(label: "HF – 23 cm", max: RigPreset.to23)
    ]

    private var isActive: Bool { rig.selectedID == draft.id }

    var body: some View {
        Form {
            Section(L("Radio")) {
                TextField(L("Nazwa (na pasku radia i w polu MY_RIG dziennika)"), text: $draft.name)
                LabeledContent(L("Model"), value: draft.model)
                Picker(L("Protokół"), selection: $draft.proto) {
                    ForEach(RigProtocol.allCases) { Text($0.name).tag($0) }
                }
                if let note = RigPreset.all.first(where: { $0.model == draft.model })?.note, !note.isEmpty {
                    Text(note).font(.caption).foregroundStyle(.secondary)
                }
            }

            if draft.proto.usesSerial {
                Section(L("Port szeregowy")) {
                    HStack {
                        Picker(L("Port"), selection: $draft.port) {
                            Text(L("– wybierz –")).tag("")
                            ForEach(portChoices, id: \.self) { Text($0).tag($0) }
                        }
                        Button(L("Odśwież")) { rig.refreshPorts() }
                    }
                    Text(portHint).font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Picker(L("Prędkość"), selection: $draft.baud) {
                        ForEach(Self.bauds, id: \.self) { Text(verbatim: "\($0)").tag($0) }
                    }
                    Picker(L("Bity stopu"), selection: Binding(get: { draft.stopBits }, set: { draft.stopBitsSetting = $0 })) {
                        Text("1").tag(1)
                        Text("2").tag(2)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 260)
                    Toggle(L("Kontrola przepływu RTS/CTS"), isOn: Binding(get: { draft.rtsCts }, set: { draft.rtsCtsSetting = $0 }))
                    Text(L("Yaesu: włącz, gdy w menu radia jest włączone „CAT RTS” - inaczej radio nie odpowiada. Jeśli radio milczy z włączoną opcją, wyłącz CAT RTS w radiu i tę opcję."))
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Toggle(L("Linie DTR i RTS włączone"), isOn: $draft.serialLinesOn)
                        .disabled(draft.rtsCts || (draft.usesLinePTT && draft.linePTTPort == draft.port))
                    Text(L("Zwykle wyłączone: w wielu radiach RTS lub DTR kluczuje nadajnik. Włącz tylko dla interfejsów CI-V zasilanych z portu."))
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Section("PTT") {
                Picker(L("PTT przez"), selection: Binding(get: { draft.pttLine ?? "" },
                                                          set: { draft.pttLine = $0.isEmpty ? nil : $0 })) {
                    Text(L("Komendę CAT")).tag("")
                    Text(L("Linię DTR")).tag("DTR")
                    Text(L("Linię RTS")).tag("RTS")
                }
                if draft.usesLinePTT {
                    Picker(L("Port linii PTT"), selection: Binding(get: { draft.pttPort ?? "" },
                                                                 set: { draft.pttPort = $0.isEmpty ? nil : $0 })) {
                        Text(L("Port CAT radia")).tag("")
                        ForEach(rig.ports.filter { $0 != draft.port }, id: \.self) { Text($0).tag($0) }
                    }
                }
                Text(L("Linia DTR/RTS: interfejsy bez PTT przez CAT (Digirig, SignaLink z portem COM, kable z kluczowaniem PTT) i radia bez PTT w CAT (IC-706, IC-718, FT-817 przez kabel z PTT). Port CAT radia - gdy radio kluczuje z linii portu CAT (np. Icom „USB SEND” = DTR/RTS); wbudowane sterowniki. Linia jest zerowana po otwarciu portu."))
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if draft.proto == .icom {
                Section("CI-V") {
                    HStack {
                        TextField(L("Adres CI-V (hex)"), text: $civText)
                            .frame(width: 220)
                            .onChange(of: civText) { text in
                                let cleaned = text.uppercased().replacingOccurrences(of: "0X", with: "")
                                    .trimmingCharacters(in: .whitespaces)
                                if let value = Int(cleaned, radix: 16), (1...0xFF).contains(value) { draft.civAddress = value }
                            }
                        Text(verbatim: String(format: "0x%02X", draft.civAddress)).foregroundStyle(.secondary)
                    }
                    Text(L("Ten sam co w menu radia: SET → Connectors → CI-V → CI-V Address. Włącz też „CI-V Transceive”, żeby zmiany z gałki radia przychodziły od razu."))
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Toggle(L("Tryby DATA (komenda 1A 06)"), isOn: $draft.dataCommand)
                    Toggle(L("PTT przez CI-V (komenda 1C 00)"), isOn: Binding(get: { draft.catPTT }, set: { draft.catPTTSetting = $0 }))
                    Toggle(L("Miernik mocy (komenda 15 11)"), isOn: Binding(get: { draft.powerMeter }, set: { draft.powerMeterSetting = $0 }))
                    Text(L("Starsze radia (IC-706, IC-718, IC-746PRO, IC-756PROIII, X108G) nie mają PTT przez CI-V; miernik mocy 15 11 mają nowsze modele."))
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if draft.proto == .yaesu {
                Section("Yaesu") {
                    Picker(L("Cyfry częstotliwości (FA)"), selection: Binding(get: { draft.freqDigits }, set: { draft.freqDigitsSetting = $0 })) {
                        Text(L("9 – FT-710, FT-991, FTDX10/101, FT-891")).tag(9)
                        Text(L("8 – FTDX5000/3000/1200, FT-2000, FT-950, FT-450")).tag(8)
                    }
                }
            }

            if draft.proto == .kenwood {
                Section("Kenwood") {
                    Toggle(L("Tryby DATA (komenda DA - TS-590/890/990)"), isOn: $draft.dataCommand)
                    Text(L("Wyłącz dla starszych modeli (TS-480, TS-2000), jeśli radio odpowiada „?”."))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            if draft.proto == .hamlib {
                hamlibSection
            }

            if draft.proto == .rigctld {
                Section("Hamlib rigctld") {
                    TextField(L("Adres"), text: $draft.host)
                    TextField(L("Port TCP"), value: $draft.tcpPort, format: .number.grouping(.never))
                    Text(L("Uruchom rigctld z modelem swojego radia, np.:"))
                        .font(.caption).foregroundStyle(.secondary)
                    Text(verbatim: "brew install hamlib\nrigctld -l                       # " + L("lista modeli") +
                                   "\nrigctld -m 1020 -r /dev/cu.usbserial-XXXX -s 38400 -t 4532")
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                    Text(L("Ten sam serwer może jednocześnie obsługiwać WSJT-X (Rig: Hamlib NET rigctl)."))
                        .font(.caption).foregroundStyle(.secondary)
                    Text(L("Zamiast rigctld możesz użyć CAT2RIG (github.com/SP5XTF/CAT2RIG) - natywny most CAT dla macOS z wbudowanym Hamlib: jedno radio dla QSO Studio, WSJT-X i JTDX naraz. W QSO Studio: adres 127.0.0.1, port jak w CAT2RIG (domyślnie 4532)."))
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Section(L("Nadajnik")) {
                TextField(L("Moc maksymalna (W)"), value: Binding(get: { draft.ratedPower }, set: { draft.maxPowerW = max($0, 1) }),
                          format: .number.grouping(.never))
                Text(L("Do przeliczania miernika mocy i ustawiania mocy (pomiar SWR)."))
                    .font(.caption).foregroundStyle(.secondary)
                Toggle(L("Dwa odbiorniki (MAIN / SUB, np. IC-9700: 2 m / 70 cm)"),
                       isOn: Binding(get: { draft.hasSubReceiver }, set: { draft.dualReceiver = $0 }))
            }

            Section(L("Zakres pasm")) {
                Picker(L("Najwyższe pasmo"), selection: $draft.maxHz) {
                    ForEach(Self.ranges, id: \.max) { Text($0.label).tag($0.max) }
                    if !Self.ranges.contains(where: { $0.max == draft.maxHz }) {
                        Text(draft.rangeLabel).tag(draft.maxHz)
                    }
                }
                Toggle(L("Tylko VHF/UHF (od 2 m) - radio bez KF, np. IC-9700"), isOn: Binding(
                    get: { draft.minHz >= 144_000_000 },
                    set: { draft.minHz = $0 ? 144_000_000 : 30_000 }))
                Text(L("Pasma spoza zakresu są wyłączone na pasku radia, a spoty z nich nie przestrajają radia (znak i tak trafia do formularza)."))
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section(L("Pasma tego radia (kilka radiostacji naraz)")) {
                let inRange = Bands.table.filter { draft.covers($0.range.lowerBound) || draft.covers($0.range.upperBound) }
                let selected = Set(draft.bands ?? [])
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), alignment: .leading)], alignment: .leading, spacing: 4) {
                    ForEach(inRange, id: \.name) { band in
                        Toggle(band.name, isOn: Binding(get: { selected.contains(band.name) }, set: { on in
                            var next = selected
                            if on { next.insert(band.name) } else { next.remove(band.name) }
                            let order = Bands.table.map(\.name)
                            draft.bands = next.isEmpty ? nil : order.filter(next.contains)
                        }))
                        .toggleStyle(.checkbox)
                    }
                }
                HStack {
                    Button(L("Wszystkie (wg zakresu)")) { draft.bands = nil }
                    Button(L("KF 160 m – 4 m")) {
                        draft.bands = inRange.map(\.name).filter { !["2m", "70cm", "23cm"].contains($0) }
                    }
                    Button(L("UKF 2 m / 70 cm / 23 cm")) {
                        draft.bands = inRange.map(\.name).filter { ["2m", "70cm", "23cm"].contains($0) }
                    }
                }
                .controlSize(.small)
                Text(L("Nic nie zaznaczone - radio obsługuje wszystkie pasma ze swojego zakresu. Przy włączonym „Kilka radiostacji naraz” (lista po lewej) strojenie na pasmo innego radia - przycisk pasma, spot, wpisana częstotliwość - samo przełącza na to radio. Np. FT-710: 160 m – 4 m, IC-706: 2 m i 70 cm."))
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                HStack {
                    Button(L("Zapisz")) { save() }
                    Button(L("Zapisz i połącz")) {
                        save()
                        rig.select(draft.id)
                        if !rig.isConnected { rig.connect() }
                    }
                    .keyboardShortcut(.defaultAction)
                    if saved { Text(L("Zapisano")).font(.caption).foregroundStyle(Theme.ok) }
                    Spacer()
                    if isActive {
                        Text(rig.isConnected ? L("Aktywne - połączone") : L("Aktywne"))
                            .font(.caption).foregroundStyle(rig.isConnected ? Theme.ok : .secondary)
                    } else {
                        Button(L("Ustaw jako aktywne")) { save(); rig.select(draft.id) }
                    }
                }
                if isActive { Text(Lr(rig.status)).font(.caption).foregroundStyle(.secondary) }
            }
        }
        .formStyle(.grouped)
        .onChange(of: draft) { _ in saved = false }
        .onChange(of: draft.proto) { proto in
            // przejście na Hamlib: numer modelu z nazwy radia (np. IC-7300 -> 3073)
            if proto == .hamlib, draft.hamlibModel == nil { draft.hamlibModel = HamlibLibrary.knownModel(for: draft.model) }
        }
    }

    /// Porty systemu i zapisany port (gdy radio jest teraz odłączone).
    private var portChoices: [String] {
        var list = rig.ports
        if !draft.port.isEmpty, !list.contains(draft.port) { list.insert(draft.port, at: 0) }
        return list
    }

    private var portHint: String {
        switch draft.proto {
        case .yaesu: return L("Yaesu tworzy zwykle dwa porty (Enhanced i Standard) - CAT to zwykle pierwszy z pary. Prędkość jak w menu radia (CAT RATE).")
        case .yaesuBinary: return L("FT-817/857/897: kabel CAT (np. CT-62) albo interfejs USB. Prędkość jak w menu radia CAT RATE (zwykle 4800), 2 bity stopu.")
        case .icom: return L("Icom z USB: port „usbserial” albo „usbmodem” radia. Prędkość jak CI-V USB Baud Rate (albo dowolna przy „Auto”).")
        case .kenwood: return L("Kenwood: port USB radia, prędkość jak w menu radia (COM/USB baud rate).")
        case .elecraft: return L("Elecraft: port kabla USB (KXUSB / FTDI), prędkość jak w menu RS232 radia.")
        case .hamlib: return L("Port radia (USB albo interfejs CAT). Prędkość jak w menu radia.")
        case .rigctld: return ""
        }
    }

    private func save() {
        if draft.name.trimmingCharacters(in: .whitespaces).isEmpty { draft.name = draft.model }
        rig.update(draft)
        saved = true
    }
}

extension RigProfileEditor {
    /// Wbudowany Hamlib: stan biblioteki, wyszukiwarka modeli, adres CI-V dla Icom/Xiegu.
    @ViewBuilder var hamlibSection: some View {
        Section(L("Hamlib wbudowany")) {
            if let library = HamlibLibrary.shared {
                LabeledContent(L("Biblioteka"), value: library.version)
                if let id = draft.hamlibModel, let model = library.model(id) {
                    LabeledContent(L("Model"), value: "\(model.displayName) (#\(id), \(model.statusName))")
                } else {
                    Text(L("Wybierz model z listy poniżej.")).foregroundStyle(Theme.warn)
                }
                TextField(L("Szukaj modelu (np. IC-7300, FT-817, TS-590)"), text: $hamlibSearch)
                List(hamlibMatches(library), selection: Binding(get: { draft.hamlibModel }, set: { draft.hamlibModel = $0 })) { model in
                    HStack {
                        Text(model.displayName)
                        Spacer()
                        Text(verbatim: "#\(model.id) · \(model.statusName)").font(.caption).foregroundStyle(.secondary)
                    }
                    .tag(Optional(model.id))
                }
                .frame(height: 180)
                if draft.hamlibCivAddress {
                    HStack {
                        TextField(L("Adres CI-V (hex)"), text: $civText)
                            .frame(width: 220)
                            .onChange(of: civText) { text in
                                let cleaned = text.uppercased().replacingOccurrences(of: "0X", with: "")
                                    .trimmingCharacters(in: .whitespaces)
                                if let value = Int(cleaned, radix: 16), (1...0xFF).contains(value) { draft.civAddress = value }
                            }
                        Text(verbatim: String(format: "0x%02X", draft.civAddress)).foregroundStyle(.secondary)
                    }
                }
                Text(L("Hamlib sam steruje portem radia - nie trzeba uruchamiać rigctld. Bity stopu i RTS/CTS zostają takie jak w Hamlib dla tego modelu, dopóki nie zmienisz ich wyżej. Komunikaty Hamlib: ~/Library/Logs/QSO Studio/hamlib.log."))
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(L("Biblioteka Hamlib nie jest dostępna. Zbuduj program przez ./build_app.sh (dołącza Hamlib do aplikacji) albo zainstaluj: brew install hamlib."))
                    .foregroundStyle(Theme.warn)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Modele pasujące do wyszukiwania (nazwa, producent albo numer); bez wyszukiwania - wybrany i producent radia.
    func hamlibMatches(_ library: HamlibLibrary) -> [HamlibModelInfo] {
        let query = hamlibSearch.trimmingCharacters(in: .whitespaces).lowercased()
        let all = library.models
        guard !query.isEmpty else {
            let maker = draft.model.split(separator: " ").first.map { String($0).lowercased() } ?? ""
            let same = all.filter { $0.manufacturer.lowercased() == maker }
            return same.isEmpty ? Array(all.prefix(200)) : same
        }
        let compact = query.replacingOccurrences(of: "-", with: "")
        return all.filter { model in
            let text = model.displayName.lowercased()
            return text.contains(query) || text.replacingOccurrences(of: "-", with: "").contains(compact)
                || String(model.id) == query
        }
    }
}
