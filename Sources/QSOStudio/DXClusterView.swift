import SwiftUI
import Combine
import AppKit

/// Zakładka DX CLUSTER: połączenie, tabela spotów z filtrami, konsola węzła.
struct DXClusterView: View {
    @ObservedObject var cluster: DXClusterClient
    @ObservedObject var logbook: LogbookStore
    /// Stan krajów z dziennika i potwierdzeń (kolumna DXCC).
    @ObservedObject private var worked = WorkedIndexStore.shared
    @ObservedObject private var cty = CTYDatabase.shared
    let currentBand: String
    let canTune: Bool
    let onTune: (DXSpot) -> Void
    /// Zwykłe kliknięcie spotu - znak do formularza dziennika (bez zmiany zakładki).
    var onSelect: (DXSpot) -> Void = { _ in }

    // Filtry kafelkowe (wielowybór, jak „DX Spots” w RUMlog). Puste = wszystkie.
    @AppStorage("cluster.bandSet") private var bandSetRaw = ""
    @AppStorage("cluster.mineOnly") private var mineOnly = false
    @AppStorage("cluster.modeSet") private var modeSetRaw = ""
    @AppStorage("cluster.digiFilter") private var digiFilter = "all"
    @AppStorage("cluster.spotterCont") private var spotterContRaw = ""
    @AppStorage("cluster.dxCont") private var dxContRaw = ""
    @State private var showContinents = false
    @AppStorage("clusterHideWorked") private var hideWorked = false
    @AppStorage("clusterSetsMode") private var setsMode = true
    /// Jedno kliknięcie spotu stroi radio (jak w POTA); wyłączone - kliknięcie tylko wpisuje znak, stroi dwuklik.
    @AppStorage("cluster.clickTunes") private var clickTunes = true
    @State private var selection = Set<DXSpot.ID>()
    @State private var password = ""
    @State private var showExtras = false
    /// Odświeżanie licznika połączonych dodatkowych węzłów (zmieniają się rzadko - co kilka sekund wystarczy).
    @State private var extrasConnected = 0
    private let extrasTimer = Timer.publish(every: 3, on: .main, in: .common).autoconnect()

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "HH:mm"
        return f
    }()

    /// Najwęższa lista spotów z paskami połączenia i filtrów (przy węższym oknie - suwak poziomy zamiast ściskania
    /// przycisków pasm i przełączników do kolumn z literami w pionie).
    private static let listMinWidth: CGFloat = 860
    private static let minWidth: CGFloat = listMinWidth + 10 + 360

    var body: some View {
        GeometryReader { geo in
            ScrollView(geo.size.width < Self.minWidth ? .horizontal : [], showsIndicators: true) {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 6) {
                        connectionRow
                        filterRow
                        spotTable
                    }
                    .frame(minWidth: Self.listMinWidth, maxWidth: .infinity)
                    consolePanel.frame(width: 360)
                }
                .frame(width: max(geo.size.width, Self.minWidth), height: geo.size.height)
            }
        }
        .onReceive(extrasTimer) { _ in
            let n = cluster.extras.filter { $0.state == .connected }.count
            if n != extrasConnected { extrasConnected = n }
        }
    }

    // MARK: - Połączenie i filtry

    private var connectionRow: some View {
        // w wąskim oknie elementy przechodzą do kolejnego wiersza (wcześniej ucięte po prawej)
        FlowLayout(spacing: 8) {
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
            TextField(L("Adres węzła"), text: $cluster.host).frame(width: 200)
            TextField(L("Port"), value: $cluster.port, format: .number.grouping(.never)).frame(width: 60)
            TextField(L("Znak (pusty = Mój znak)"), text: $cluster.login).frame(width: 150)
            SecureField(cluster.hasPassword ? L("Hasło – zapisane") : L("Hasło (jeśli węzeł wymaga)"), text: $password)
                .frame(width: 150)
                .onSubmit {
                    cluster.setPassword(password)
                    password = ""
                }
                .help(L("Enter zapisuje hasło w pęku kluczy; puste pole + Enter usuwa zapisane hasło"))
            if cluster.state == .disconnected {
                Button(L("Połącz")) { cluster.connect(fallbackCall: logbook.myCall) }
            } else {
                Button(L("Rozłącz")) { cluster.disconnect() }
            }
            Toggle(L("Łącz automatycznie"), isOn: $cluster.autoConnect)
                .help(L("Połącz przy starcie programu i ponawiaj po zerwaniu połączenia"))
            Button {
                showExtras.toggle()
            } label: {
                // krótko: ikona i liczba połączonych - pełna nazwa w podpowiedzi (pasek jest wąski)
                Label("\(extrasConnected)", systemImage: "point.3.connected.trianglepath.dotted")
            }
            .popover(isPresented: $showExtras, arrowEdge: .bottom) {
                ExtraClusterNodes(cluster: cluster, fallbackCall: logbook.myCall).padding(12).frame(width: 840)
            }
            .help(L("Do 3 dodatkowych węzłów (np. RBN, inny DXSpider) - ich spoty trafiają do tej samej listy, bez dubli"))
            Toggle(L("Ostatnie spoty po połączeniu"), isOn: $cluster.fetchRecent)
                .help(L("Po zalogowaniu wysyła sh/dx 30, żeby od razu zobaczyć ostatnie spoty"))
            Text(Lr(cluster.status))
                .font(.caption)
                .foregroundStyle(cluster.state == .connected ? Theme.ok : (isErrorStatus(cluster.status) ? .red : .secondary))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: 320, alignment: .leading)
                .fixedSize(horizontal: true, vertical: false)
        }
        .controlSize(.small)
    }

    private var filterRow: some View {
        VStack(alignment: .leading, spacing: 5) {
            bandTiles
            FlowLayout(spacing: 10) {
                modeTiles
                Menu(digiFilter == "all" ? L("cyfrowe: wszystkie") : L("cyfrowe: {1}", digiFilter == "OTHER" ? L("inne") : digiFilter)) {
                    Button(L("wszystkie")) { digiFilter = "all" }
                    Divider()
                    ForEach(Self.digiModes, id: \.self) { mode in Button(mode) { digiFilter = mode } }
                    Button(L("inne cyfrowe")) { digiFilter = "OTHER" }
                }
                .fixedSize()
                .help(L("Która emisja cyfrowa, gdy wybrany jest kafelek DIGI (albo wszystkie emisje)"))
                Button {
                    showContinents.toggle()
                } label: {
                    Label(continentSummary, systemImage: "globe.europe.africa")
                }
                .popover(isPresented: $showContinents, arrowEdge: .bottom) { continentFilter }
                .help(L("Kontynent spotującego (np. tylko spoty z Europy) i kontynent stacji DX"))
                Toggle(L("Ukryj zrobione na tym paśmie"), isOn: $hideWorked)
                Toggle(L("Kliknięcie stroi radio"), isOn: $clickTunes)
                    .help(L("Jedno kliknięcie spotu stroi radio i wpisuje znak (jak w POTA). Wyłączone: kliknięcie wpisuje znak, stroi dwuklik albo strzałki ↑↓."))
                Toggle(L("Ustaw tryb przy strojeniu"), isOn: $setsMode)
                    .help(L("Podwójne kliknięcie ustawia też tryb (CW / SSB / DATA) zgodnie ze spotem"))
                Text(L("{1} z {2} spotów", filteredSpots.count, cluster.spots.count))
                    .font(.caption)
                    .foregroundStyle(filteredSpots.count < cluster.spots.count ? Color.orange : .secondary)
                    .help(L("Pokazane po filtrach / wszystkie odebrane"))
                Button(L("Wyczyść")) { cluster.clearSpots() }
            }
        }
        .controlSize(.small)
    }

    // MARK: Kafelki

    private func set(_ raw: String) -> Set<String> { Set(raw.split(separator: ",").map(String.init)) }
    private func raw(_ set: Set<String>, order: [String]) -> String { order.filter(set.contains).joined(separator: ",") }

    private var bands: [String] { Bands.table.map(\.name) }

    /// Pasma: „Wszystkie”, „Moje”, potem każde pasmo osobno - kliknięcie włącza/wyłącza (kilka naraz).
    private var bandTiles: some View {
        let selected = set(bandSetRaw)
        return FlowLayout(spacing: 3) {
            tile(L("Wszystkie"), on: selected.isEmpty && !mineOnly) { bandSetRaw = ""; mineOnly = false }
            tile(L("Moje"), on: mineOnly) { mineOnly.toggle() }
                .help(L("Tylko pasmo, na którym jest teraz radio"))
            Rectangle().fill(Color.secondary.opacity(0.4)).frame(width: 1, height: 14).padding(.horizontal, 2)
            ForEach(bands, id: \.self) { band in
                tile(band, on: selected.contains(band)) {
                    var next = selected
                    if next.contains(band) { next.remove(band) } else { next.insert(band) }
                    bandSetRaw = raw(next, order: bands)
                }
                .disabled(mineOnly)
            }
        }
    }

    private static let modeTiles = ["CW", "SSB", "DIGI"]

    private var modeTiles: some View {
        let selected = set(modeSetRaw)
        return HStack(spacing: 3) {
            tile(L("Wszystkie emisje"), on: selected.isEmpty) { modeSetRaw = "" }
            ForEach(Self.modeTiles, id: \.self) { mode in
                tile(mode == "SSB" ? L("Fonia") : (mode == "DIGI" ? L("Cyfrowe") : mode), on: selected.contains(mode)) {
                    var next = selected
                    if next.contains(mode) { next.remove(mode) } else { next.insert(mode) }
                    modeSetRaw = next.count == Self.modeTiles.count ? "" : raw(next, order: Self.modeTiles)
                }
            }
        }
    }

    private func tile(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: on ? .semibold : .regular))
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .foregroundStyle(on ? Color.white : Color.primary.opacity(0.8))
                .background(on ? Color.accentColor : Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
    }

    // MARK: Kontynenty

    private static let continents = ["EU", "NA", "SA", "AF", "AS", "OC", "AN"]
    private static func continentName(_ code: String) -> String {
        switch code {
        case "EU": return L("Europa")
        case "NA": return L("Ameryka Płn.")
        case "SA": return L("Ameryka Płd.")
        case "AF": return L("Afryka")
        case "AS": return L("Azja")
        case "OC": return L("Oceania")
        default: return L("Antarktyda")
        }
    }

    private var continentSummary: String {
        let spotter = set(spotterContRaw), dx = set(dxContRaw)
        if spotter.isEmpty && dx.isEmpty { return L("Kontynenty") }
        var parts: [String] = []
        if !spotter.isEmpty { parts.append(L("spot z {1}", Self.continents.filter(spotter.contains).joined(separator: "+"))) }
        if !dx.isEmpty { parts.append(L("DX z {1}", Self.continents.filter(dx.contains).joined(separator: "+"))) }
        return parts.joined(separator: ", ")
    }

    private var continentFilter: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 24) {
                continentColumn(L("Spotujący z:"), raw: $spotterContRaw)
                Divider()
                continentColumn(L("Stacja DX z:"), raw: $dxContRaw)
            }
            Text(L("Nic nie zaznaczone - wszystkie kontynenty. Kontynent według cty.dat; np. tylko spoty z Europy pokazują, co słychać u nas."))
                .font(.caption).foregroundStyle(.secondary)
                .frame(width: 330, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
    }

    private func continentColumn(_ title: String, raw value: Binding<String>) -> some View {
        let selected = set(value.wrappedValue)
        return VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline)
            ForEach(Self.continents, id: \.self) { code in
                Toggle(isOn: Binding(get: { selected.contains(code) }, set: { on in
                    var next = selected
                    if on { next.insert(code) } else { next.remove(code) }
                    value.wrappedValue = next.count == Self.continents.count ? "" : raw(next, order: Self.continents)
                })) {
                    Text("\(code)  \(Self.continentName(code))")
                }
                .toggleStyle(.checkbox)
            }
        }
    }

    /// Kontynent znaku według cty.dat; spotujący jak „DL1ABC-#” albo „OH8X-1” - bez przyrostka po „-”.
    private func continent(of call: String) -> String? {
        let base = call.split(separator: "-").first.map(String.init) ?? call
        return cty.table?.lookup(base)?.continent
    }

    // MARK: - Tabela spotów

    /// Znaki z dziennika: na jakich pasmach już były łączności.

    private var filteredSpots: [DXSpot] {
        let bandSet = set(bandSetRaw), modeSet = set(modeSetRaw)
        let spotterSet = set(spotterContRaw), dxSet = set(dxContRaw)
        return cluster.spots.filter { spot in
            if mineOnly {
                if spot.band != currentBand { return false }
            } else if !bandSet.isEmpty, !bandSet.contains(spot.band) {
                return false
            }
            if !modeSet.isEmpty, !modeSet.contains(spot.mode.rawValue) { return false }
            if spot.mode == .digi, !Self.matchesMode(spot, digiFilter) { return false }
            if !spotterSet.isEmpty {
                guard let cont = continent(of: spot.spotter), spotterSet.contains(cont) else { return false }
            }
            if !dxSet.isEmpty {
                guard let cont = continent(of: spot.call), dxSet.contains(cont) else { return false }
            }
            if hideWorked, logbook.workedBands(baseCall: QRZClient.baseCall(spot.call))?.contains(spot.band) == true { return false }
            return true
        }
    }

    /// Emisje cyfrowe z osobną pozycją w filtrze (rozpoznawane z komentarza spotu albo częstotliwości FT8).
    static let digiModes = ["FT8", "FT4", "RTTY", "PSK", "JS8", "Q65"]

    /// Filtr trybu: wszystkie / CW / SSB / cyfrowe (wszystkie) / konkretna emisja cyfrowa / inne cyfrowe.
    private static func matchesMode(_ spot: DXSpot, _ filter: String) -> Bool {
        switch filter {
        case "all": return true
        case "CW", "SSB", "DIGI": return spot.mode.rawValue == filter
        case "OTHER":
            guard spot.mode == .digi else { return false }
            let digi = (spot.digiMode ?? "").hasPrefix("PSK") ? "PSK" : (spot.digiMode ?? "")
            return !digiModes.contains(digi)
        case "PSK": return spot.mode == .digi && (spot.digiMode ?? "").hasPrefix("PSK")
        default: return spot.mode == .digi && spot.digiMode == filter
        }
    }

    /// Kraj spotu na tle w kolorze stanu (jak kategorie FT8 / WSJT-X): nowy kraj, nowy na paśmie,
    /// niepotwierdzony (ogólnie / na paśmie); potwierdzony na paśmie - bez tła.
    @ViewBuilder
    private func dxccCell(_ s: DXSpot) -> some View {
        if let match = cty.table?.lookup(s.call) {
            let status = worked.index.dxccStatus(match: match, band: s.band)
            let name = cty.table?.dxccName(CTYTable.dxccKey(match)) ?? match.entity.name
            if let color = status.highlight?.color {
                Text(name).lineLimit(1).foregroundStyle(.black)
                    .padding(.horizontal, 4)
                    .background(color, in: RoundedRectangle(cornerRadius: 3))
                    .help(status.label)
            } else {
                Text(name).lineLimit(1).foregroundStyle(.secondary).help(status.label)
            }
        } else {
            Text("—").foregroundStyle(.secondary)
        }
    }

    private var spotTable: some View {
        return Table(filteredSpots, selection: $selection) {
            TableColumn("UTC") { s in Text(s.timeUTC).monospacedDigit() }
                .width(min: 40, ideal: 48)
            TableColumn("kHz") { s in
                Text(s.kHzText).monospacedDigit()
                    .foregroundStyle(s.band.isEmpty ? Theme.dim : Theme.text)
            }
            .width(min: 60, ideal: 75)
            TableColumn("DX") { s in CallSignLink(call: s.call) }
                .width(min: 70, ideal: 90)
            TableColumn(L("Pasmo")) { s in Text(s.band) }
                .width(min: 40, ideal: 45)
            TableColumn(L("Tryb")) { s in Text(s.digiMode ?? s.mode.rawValue) }
                .width(min: 40, ideal: 50)
            TableColumn(L("Dziennik")) { s in
                let bands = logbook.workedBands(baseCall: QRZClient.baseCall(s.call))   // z indeksu dziennika
                if bands?.contains(s.band) == true {
                    Text("✓ " + s.band).foregroundStyle(Theme.ok)
                } else if bands != nil {
                    Text(L("inne pasmo")).foregroundStyle(Theme.header)
                } else {
                    Text(L("nowy")).foregroundStyle(Theme.accent).bold()
                }
            }
            .width(min: 60, ideal: 75)
            TableColumn("DXCC") { s in dxccCell(s) }
                .width(min: 90, ideal: 130)
            TableColumn(L("Komentarz")) { s in Text(s.comment).lineLimit(1) }
            TableColumn("Spotter") { s in Text(s.spotter).foregroundStyle(.secondary) }
                .width(min: 60, ideal: 80)
        }
        .contextMenu(forSelectionType: DXSpot.ID.self) { ids in
            if let spot = spot(for: ids) {
                Button(L("Dostrój {1} ({2} kHz)", spot.call, spot.kHzText)) { tune(spot) }
                    .disabled(!canTune || spot.band.isEmpty)
                Button(L("Otwórz {1} w QRZ.com", spot.call)) {
                    if let url = URL(string: "https://www.qrz.com/db/\(QRZClient.baseCall(spot.call))") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        } primaryAction: { ids in
            // Podwójne kliknięcie: dostrój radio do spotu.
            if let spot = spot(for: ids) { tune(spot) }
        }
        .help(L("Kliknięcie: znak do dziennika (i strojenie, gdy włączone „Kliknięcie stroi radio”) · podwójne kliknięcie albo strzałki ↑↓: dostrój radio · prawy przycisk: więcej"))
        .onChange(of: selection) { ids in
            guard ids.count == 1, let spot = spot(for: ids) else { return }
            onSelect(spot)
            // strzałki ↑↓ zawsze stroją; kliknięcie myszą - gdy włączone „Kliknięcie stroi radio” (jak w POTA)
            if clickTunes || NSApp.currentEvent?.type == .keyDown { tune(spot) }
        }
    }

    private func spot(for ids: Set<DXSpot.ID>) -> DXSpot? {
        guard let id = ids.first else { return nil }
        return cluster.spots.first { $0.id == id }
    }

    private func tune(_ spot: DXSpot) {
        guard canTune, !spot.band.isEmpty else { return }    // spot spoza pasm programu - nie stroimy
        onTune(spot)
    }

    // MARK: - Konsola

    private var consolePanel: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L("Konsola węzła")).font(.caption.bold()).foregroundStyle(Theme.header)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 1) {
                        ForEach(Array(cluster.console.enumerated()), id: \.offset) { index, line in
                            Text(verbatim: line)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(line.hasPrefix(">") ? Theme.accent : Theme.text)
                                .textSelection(.enabled)
                                .id(index)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .onAppear {                                            // po powrocie na zakładkę - od razu na koniec
                    let last = cluster.console.count - 1
                    guard last >= 0 else { return }
                    DispatchQueue.main.async { proxy.scrollTo(last, anchor: .bottom) }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { proxy.scrollTo(last, anchor: .bottom) }
                }
                .onChange(of: cluster.console.count) { count in
                    if count > 0 { proxy.scrollTo(count - 1, anchor: .bottom) }
                }
            }
            .padding(4)
            .background(Theme.panelInner, in: RoundedRectangle(cornerRadius: 6))
            HStack(spacing: 6) {
                TextField(L("Komenda, np. sh/dx 20"), text: $cluster.draftCommand)
                    .onSubmit(sendCommand)
                Button(L("Wyślij"), action: sendCommand)
                    .disabled(cluster.state != .connected || cluster.draftCommand.isEmpty)
            }
            .controlSize(.small)
        }
    }

    private func sendCommand() {
        let text = cluster.draftCommand.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        cluster.send(text)
        cluster.draftCommand = ""
    }
}

/// Kolor znaku stacji na skopie - wspólny dla skopu w programie i w panelu zdalnym (przeglądarka):
/// obserwowany znak (turkus), potem stan kraju (nowy, nowy na paśmie, niepotwierdzony…); stacja już zrobiona
/// na tym paśmie - bez fioletu „niepotwierdzony” (jak w FT8). nil = zwykły znak (bursztyn).
@MainActor
enum ScopeMarkStyle {
    static func highlight(call: String, band: String) -> FTHighlight? {
        let base = QRZClient.baseCall(call.uppercased())
        let watched = AlertCenter.shared.watchList.uppercased()
            .split(whereSeparator: { $0 == " " || $0 == "," || $0 == ";" || $0 == "\n" })
            .contains { QRZClient.baseCall(String($0)) == base }
        if watched { return .newCall }                     // ten sam turkus co alert „Obserwowany znak”
        let index = WorkedIndexStore.shared.index
        guard let match = CTYDatabase.shared.table?.lookup(call),
              let highlight = index.dxccStatus(match: match, band: band).highlight else { return nil }
        if FTWorkedIndex.unconfirmedKinds.contains(highlight), index.workedOnBand(call, band: band) { return nil }
        return highlight
    }
}


/// Dodatkowe węzły DX Cluster (do 3): adres, port, znak, połącz / rozłącz, status. Spoty z nich trafiają do
/// wspólnej listy głównego węzła (ten sam znak ±1 kHz w ciągu 10 minut - jeden spot). Komendy (sh/dx, spoty,
/// filtry) idą tylko do głównego węzła.
struct ExtraClusterNodes: View {
    let cluster: DXClusterClient
    let fallbackCall: String
    /// W Konfiguracji nagłówek daje sekcja formularza.
    var showTitle = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if showTitle { Text(L("Dodatkowe węzły")).font(.headline) }
            Text(L("Spoty ze wszystkich połączonych węzłów są w jednej liście (ten sam znak ±1 kHz w ciągu 10 minut - jeden spot). Komendy i spoty wysłane z programu idą do głównego węzła."))
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(cluster.extras, id: \.slot) { extra in
                ExtraClusterRow(client: extra, fallbackCall: fallbackCall)
            }
        }
    }
}

private struct ExtraClusterRow: View {
    @ObservedObject var client: DXClusterClient
    let fallbackCall: String
    @State private var password = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text("\(client.slot + 1).").font(.callout.bold()).frame(width: 18, alignment: .trailing)
                Menu(L("Węzły")) {
                    ForEach(DXClusterClient.presets.indices, id: \.self) { index in
                        let preset = DXClusterClient.presets[index]
                        Button("\(preset.name) – \(preset.host):\(preset.port)") {
                            client.host = preset.host
                            client.port = preset.port
                        }
                    }
                }
                .fixedSize()
                // pola bez etykiet (w formularzu Konfiguracji etykieta zabierała miejsce polu) - opis w podpowiedzi
                TextField("", text: $client.host, prompt: Text(L("Adres węzła")))
                    .labelsHidden().textFieldStyle(.roundedBorder).frame(width: 170)
                    .help(L("Adres węzła"))
                TextField("", value: $client.port, format: .number.grouping(.never), prompt: Text(L("Port")))
                    .labelsHidden().textFieldStyle(.roundedBorder).frame(width: 60)
                    .help(L("Port"))
                TextField("", text: $client.login, prompt: Text(L("Znak (pusty = Mój znak)")))
                    .labelsHidden().textFieldStyle(.roundedBorder).frame(width: 130)
                    .help(L("Znak (pusty = Mój znak)"))
                SecureField("", text: $password, prompt: Text(client.hasPassword ? L("Hasło – zapisane") : L("Hasło")))
                    .labelsHidden().textFieldStyle(.roundedBorder).frame(width: 100)
                    .onSubmit { client.setPassword(password); password = "" }
                    .help(L("Hasło, jeśli węzeł wymaga - Enter zapisuje w pęku kluczy"))
                if client.state == .disconnected {
                    Button(L("Połącz")) { client.connect(fallbackCall: fallbackCall) }
                        .buttonStyle(.bordered).fixedSize()
                        .disabled(client.host.isEmpty)
                } else {
                    Button(L("Rozłącz")) { client.disconnect() }
                        .buttonStyle(.bordered).fixedSize()
                }
                Toggle(L("Łącz automatycznie"), isOn: $client.autoConnect)
                    .toggleStyle(.checkbox).fixedSize()
                    .help(L("Połącz przy starcie programu i ponawiaj po zerwaniu połączenia"))
            }
            Text(Lr(client.status))
                .font(.caption2)
                .foregroundStyle(client.state == .connected ? Theme.ok : .secondary)
                .lineLimit(1)
                .padding(.leading, 24)
        }
        .controlSize(.small)
    }
}
