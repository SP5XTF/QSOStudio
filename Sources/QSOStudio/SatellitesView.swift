import SwiftUI
import MapKit

// MARK: - Panel „Satelity”

/// Satelity amatorskie: przeloty nad lokatorem, mapa ze śladem i zasięgiem, wykres biegunowy przelotu,
/// położenie na żywo z efektem Dopplera dla wybranego nadajnika i łączności satelitarne w dzienniku.
struct SatellitesPanel: View {
    @ObservedObject var tracker: SatelliteTracker
    @ObservedObject var logbook: LogbookStore
    @ObservedObject var rig: RigController
    @ObservedObject var doppler = SatelliteDoppler.shared
    @StateObject private var mapZoom = MapZoomController()
    @AppStorage("sat.leftTab") private var leftTab = 0
    @AppStorage("sat.onlyFavorites") private var onlyFavorites = false
    /// Mapa: false - mapa świata (cała Ziemia, rysowana w programie), true - globus MapKit.
    @AppStorage("sat.globeMap") private var globe = false
    @State private var search = ""
    @State private var transmitterID: String?
    @State private var selectedPasses: [SatellitePass] = []
    @State private var worldRequest = 0

    private var station: GroundStation? {
        Geo.coordinate(fromGrid: logbook.myGrid).map { GroundStation(latitude: $0.latitude, longitude: $0.longitude) }
    }

    private var selectedTLE: TLE? { tracker.selectedID.flatMap { tracker.tle($0) } }
    private var selectedTransmitters: [SatTransmitter] { tracker.selectedID.flatMap { tracker.transmitters[$0] } ?? [] }
    private var transmitter: SatTransmitter? {
        selectedTransmitters.first { $0.uuid == transmitterID } ?? selectedTransmitters.first
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            leftColumn
                .frame(width: 270)
            TimelineView(.periodic(from: Date(), by: 1)) { context in
                mapArea(now: context.date)
            }
            .frame(minWidth: 280, maxWidth: .infinity, maxHeight: .infinity)
            TimelineView(.periodic(from: Date(), by: 1)) { context in
                detail(now: context.date)
            }
            .frame(width: 300)
        }
        .onAppear {
            tracker.start()
            computeSelectedPasses()
            retargetDoppler()
        }
        .onChange(of: tracker.selectedID) { _ in
            transmitterID = nil
            computeSelectedPasses()
            retargetDoppler(onlyTracked: true)
        }
        .onChange(of: transmitterID) { _ in retargetDoppler(onlyTracked: true) }
        .onChange(of: tracker.transmitters.count) { _ in retargetDoppler(onlyTracked: true) }
        .onChange(of: tracker.satellites.count) { _ in computeSelectedPasses() }
        .onChange(of: logbook.myGrid) { _ in computeSelectedPasses() }
    }

    // MARK: Lewa kolumna: przeloty / satelity

    private var leftColumn: some View {
        VStack(alignment: .leading, spacing: 6) {
            Picker("", selection: $leftTab) {
                Text(L("Przeloty")).tag(0)
                Text(L("Satelity")).tag(1)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            if leftTab == 0 { passList } else { satelliteList }
            HStack(spacing: 6) {
                Text(Lr(tracker.status)).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                Spacer()
                Button { Task { await tracker.refresh() } } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.borderless)
                    .help(L("Pobierz aktualne orbity (CelesTrak) i nadajniki (SatNOGS DB)"))
            }
        }
    }

    private var passList: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(L("Ulubione, najbliższa doba, elewacja od")).font(.caption).foregroundStyle(.secondary)
                Picker("", selection: $tracker.minElevation) {
                    ForEach([0.0, 10, 20, 30, 45], id: \.self) { Text(verbatim: "\(Int($0))°").tag($0) }
                }
                .labelsHidden()
                .frame(width: 64)
                if tracker.computing { ProgressView().controlSize(.mini) }
            }
            if station == nil {
                Text(L("Ustaw lokator stacji (Konfiguracja → Stacja), żeby liczyć przeloty."))
                    .font(.caption).foregroundStyle(Theme.warn)
            }
            TimelineView(.periodic(from: Date(), by: 5)) { context in
                List(tracker.passes) { pass in
                    PassRow(pass: pass, now: context.date, selected: pass.noradID == tracker.selectedID,
                            tracked: isTracked(pass.noradID))
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { track(pass.noradID) }
                        .onTapGesture { tracker.selectedID = pass.noradID }
                }
                .listStyle(.plain)
            }
        }
    }

    private var satelliteList: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                TextField(L("Szukaj (np. SO-50, ISS)"), text: $search)
                    .textFieldStyle(.roundedBorder)
                Toggle(isOn: $onlyFavorites) { Image(systemName: "star.fill") }
                    .toggleStyle(.button)
                    .help(L("Tylko ulubione"))
            }
            .controlSize(.small)
            let filtered = tracker.satellites.filter { tle in
                (!onlyFavorites || tracker.favorites.contains(tle.noradID))
                    && (search.isEmpty || tle.name.localizedCaseInsensitiveContains(search)
                        || String(tle.noradID).hasPrefix(search))
            }
            TimelineView(.periodic(from: Date(), by: 5)) { context in
                List(filtered, id: \.noradID) { tle in
                    satelliteRow(tle, now: context.date)
                }
                .listStyle(.plain)
            }
        }
    }

    private func satelliteRow(_ tle: TLE, now: Date) -> some View {
        let favorite = tracker.favorites.contains(tle.noradID)
        let look = station.flatMap { s in tracker.sgp4(tle.noradID).flatMap { try? Orbit.look($0, from: s, at: now) } }
        let hasUplink = tracker.transmitters[tle.noradID]?.contains { $0.uplinkHz != nil } ?? false
        return HStack(spacing: 6) {
            Button {
                if favorite { tracker.favorites.remove(tle.noradID) } else { tracker.favorites.insert(tle.noradID) }
            } label: {
                Image(systemName: favorite ? "star.fill" : "star").foregroundStyle(favorite ? Theme.yellow : .secondary)
            }
            .buttonStyle(.borderless)
            .help(favorite ? L("Usuń z ulubionych") : L("Dodaj do ulubionych - przeloty na liście"))
            VStack(alignment: .leading, spacing: 0) {
                Text(SatelliteTracker.shortName(tle.name)).font(.callout.weight(.semibold))
                Text(verbatim: tle.name == SatelliteTracker.shortName(tle.name) ? "#\(tle.noradID)" : tle.name)
                    .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if hasUplink {
                Image(systemName: "arrow.up.arrow.down").font(.caption2).foregroundStyle(.secondary)
                    .help(L("Ma przemiennik albo transponder (nadawanie do satelity)"))
            }
            if let look, look.elevation > 0 {
                Text(verbatim: String(format: "%.0f°", look.elevation))
                    .font(.caption.monospacedDigit().weight(.bold)).foregroundStyle(Theme.green)
                    .help(L("Teraz nad horyzontem"))
            }
        }
        .padding(.vertical, 1)
        .background(SatellitesPanel.rowBackground(selected: tle.noradID == tracker.selectedID, tracked: isTracked(tle.noradID)))
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { track(tle.noradID) }
        .onTapGesture { tracker.selectedID = tle.noradID }
        .help(L("Klik - podgląd na mapie, dwuklik - śledzenie radiem (CAT)"))
    }

    /// Satelita śledzony radiem (dwuklik) - mocne niebieskie tło; tylko podglądany (klik) - jasne.
    static func rowBackground(selected: Bool, tracked: Bool) -> some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(tracked ? Theme.accent.opacity(0.75) : (selected ? Theme.accent.opacity(0.18) : .clear))
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(tracked && selected ? Theme.ink.opacity(0.6) : .clear))
    }

    private func isTracked(_ id: Int) -> Bool { doppler.enabled && doppler.noradID == id }

    /// Dwuklik na liście: wybór satelity i od razu śledzenie radiem (albo przestawienie śledzenia na niego).
    private func track(_ id: Int) {
        tracker.selectedID = id
        transmitterID = nil
        guard rig.isConnected, transmitter?.downlinkHz != nil else { return }
        retargetDoppler()
        if !doppler.enabled { doppler.start(rig: rig) }
    }

    // MARK: Mapa

    @ViewBuilder
    private func mapArea(now: Date) -> some View {
        let sgp4 = tracker.selectedID.flatMap { tracker.sgp4($0) }
        let home = station
        let look = home.flatMap { s in sgp4.flatMap { try? Orbit.look($0, from: s, at: now) } }
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(selectedTLE.map { SatelliteTracker.shortName($0.name) } ?? L("Wybierz satelitę"))
                    .font(.headline)
                if let look {
                    Text(verbatim: String(format: "%.1f° N/S %.1f° E/W · %.0f km", look.subLatitude, look.subLongitude, look.altitudeKm))
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                Spacer()
                Picker("", selection: $globe) {
                    Text(L("Mapa świata")).tag(false)
                    Text(L("Globus")).tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 170)
                .controlSize(.small)
                .help(L("Mapa świata: cała Ziemia naraz, ślad przez południk 180° bez przerw. Globus: kula ziemska z rzeźbą terenu."))
                Button(L("Cały świat")) { worldRequest += 1 }.controlSize(.small)
            }
            let satName = selectedTLE.map { SatelliteTracker.shortName($0.name) } ?? ""
            let homePoint = home.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
            Group {
                if globe {
                    SatelliteMap(sgp4: sgp4, satID: tracker.selectedID ?? 0, satName: satName, look: look, home: homePoint,
                                 station: home, now: now, worldRequest: worldRequest, zoom: mapZoom, globe: true)
                        .overlay(alignment: .topTrailing) { MapZoomButtons(controller: mapZoom) }
                } else {
                    SatelliteWorldMap(sgp4: sgp4, satName: satName, look: look, home: homePoint, station: home,
                                      now: now, worldRequest: worldRequest)
                }
            }
            .darkSurface()
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    // MARK: Prawa kolumna: na żywo, wykres biegunowy, dziennik

    @ViewBuilder
    private func detail(now: Date) -> some View {
        let sgp4 = tracker.selectedID.flatMap { tracker.sgp4($0) }
        let look = station.flatMap { s in sgp4.flatMap { try? Orbit.look($0, from: s, at: now) } }
        let pass = selectedPasses.first { $0.los > now }
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let look {
                    liveBox(look)
                } else if selectedTLE != nil {
                    Text(station == nil ? L("Ustaw lokator stacji (Konfiguracja → Stacja), żeby liczyć przeloty.")
                                        : L("Brak orbity dla tego satelity (orbita daleka albo nieaktualne dane)."))
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let pass, let sgp4, let station {
                    passBox(pass, now: now, sgp4: sgp4, station: station, current: look)
                }
                transmitterBox(look: look)
                catBox
                logBox
            }
        }
    }

    private func liveBox(_ look: LookAngles) -> some View {
        GroupBox {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 2) {
                GridRow {
                    Text(L("Azymut")).foregroundStyle(.secondary)
                    Text(verbatim: String(format: "%.0f° %@", look.azimuth, Geo.compass(look.azimuth))).monospacedDigit()
                }
                GridRow {
                    Text(L("Elewacja")).foregroundStyle(.secondary)
                    Text(verbatim: String(format: "%.1f°", look.elevation)).monospacedDigit()
                        .foregroundStyle(look.elevation > 0 ? Theme.green : .secondary)
                        .fontWeight(look.elevation > 0 ? .bold : .regular)
                }
                GridRow {
                    Text(L("Odległość")).foregroundStyle(.secondary)
                    Text(verbatim: String(format: "%.0f km", look.rangeKm)).monospacedDigit()
                }
                GridRow {
                    Text(L("Prędkość radialna")).foregroundStyle(.secondary)
                    Text(verbatim: String(format: "%+.2f km/s", look.rangeRateKmS)).monospacedDigit()
                        .help(L("Minus - satelita się zbliża (częstotliwość odbioru wyższa), plus - oddala"))
                }
            }
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Label(look.elevation > 0 ? L("Teraz nad horyzontem") : L("Teraz pod horyzontem"),
                  systemImage: look.elevation > 0 ? "antenna.radiowaves.left.and.right" : "moon.zzz")
        }
    }

    private func passBox(_ pass: SatellitePass, now: Date, sgp4: SGP4, station: GroundStation, current: LookAngles?) -> some View {
        let inProgress = pass.aos <= now
        return GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: "\(Self.time.string(from: pass.aos)) – \(Self.time.string(from: pass.los))"
                     + "  ·  max \(Int(pass.maxElevation.rounded()))°  ·  \(Int(pass.duration / 60)) min")
                    .font(.callout.monospacedDigit())
                Text(verbatim: "AOS \(Geo.compass(pass.aosAzimuth)) \(Int(pass.aosAzimuth))°  →  LOS \(Geo.compass(pass.losAzimuth)) \(Int(pass.losAzimuth))°")
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                Text(inProgress ? L("Trwa - koniec za {1}", Self.countdown(pass.los.timeIntervalSince(now)))
                                : L("Początek za {1}", Self.countdown(pass.aos.timeIntervalSince(now))))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(inProgress ? Theme.green : Theme.accent)
                PolarPlot(track: Orbit.skyTrack(sgp4, station: station, pass: pass),
                          current: current.flatMap { $0.elevation > 0 ? ($0.azimuth, $0.elevation) : nil })
                    .frame(height: 220)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Label(inProgress ? L("Bieżący przelot") : L("Następny przelot"), systemImage: "scope")
        }
    }

    private func transmitterBox(look: LookAngles?) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                if selectedTransmitters.isEmpty {
                    Text(L("Brak nadajników w SatNOGS DB dla tego satelity.")).font(.caption).foregroundStyle(.secondary)
                } else {
                    Picker("", selection: Binding(get: { transmitter?.uuid ?? "" }, set: { transmitterID = $0 })) {
                        ForEach(selectedTransmitters) { t in Text(t.label).tag(t.uuid) }
                    }
                    .labelsHidden()
                    if let t = transmitter {
                        if let down = t.downlinkHz {
                            frequencyLine(L("Odbiór"), nominal: down,
                                          corrected: look.map { Double(down) + $0.downlinkShift(Double(down)) })
                        }
                        if let up = t.uplinkHz {
                            // satelita odbiera f·(1 - v/c): żeby trafić w częstotliwość nominalną, nadajemy odwrotnie
                            frequencyLine(L("Nadawanie"), nominal: up,
                                          corrected: look.map { Double(up) - $0.downlinkShift(Double(up)) })
                        }
                        if t.invert == true, t.isTransponder {
                            Text(L("Transponder odwracający: wyżej na nadawaniu = niżej na odbiorze."))
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Label(L("Częstotliwości i efekt Dopplera"), systemImage: "waveform.path")
        }
    }

    // MARK: Śledzenie radiem (CAT)

    private var catBox: some View {
        let t = transmitter
        let hasUplink = t?.uplinkHz != nil
        let fm = t.map { SatelliteDoppler.modes(for: $0).rx == .fm } ?? false
        return GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                Toggle(L("Śledź Dopplera radiem (CAT)"), isOn: Binding(
                    get: { doppler.enabled },
                    set: { on in
                        if on { retargetDoppler(); doppler.start(rig: rig) } else { doppler.stop() }
                    }))
                    .disabled(!doppler.enabled && t?.downlinkHz == nil)
                if rig.profiles.count > 1 {
                    Picker(L("Radio"), selection: $doppler.rxRadioID) {
                        Text(L("Aktywne ({1})", rig.selectedProfile?.name ?? "–")).tag(UUID?.none)
                        ForEach(rig.profiles) { p in
                            Text("\(p.name) · \(p.rangeLabel)").tag(UUID?.some(p.id))
                        }
                    }
                    .disabled(doppler.enabled)
                    .help(L("Radio do satelitów - przy włączaniu śledzenia staje się aktywnym radiem. „Aktywne”: obecne radio, a gdy nie ma pasma satelity - pierwsze, które ma."))
                }
                if doppler.enabled, doppler.noradID != tracker.selectedID {
                    // podgląd innego satelity w trakcie śledzenia - radio zostaje na śledzonym (niebieski na liście)
                    Text(L("Radio śledzi {1} (niebieski na liście) - dwuklik na innym satelicie przestawia śledzenie",
                           doppler.satelliteName))
                        .font(.caption).foregroundStyle(Theme.warn)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Picker(L("Układ"), selection: $doppler.layout) {
                    ForEach(SatLayout.allCases) { Text($0.name).tag($0) }
                }
                .controlSize(.small)
                .help(L("Split: jedno radio, odbiór VFO A, nadawanie VFO B - także między pasmami (np. IC-706MKIIG, FT-817). Tryb satelitarny: IC-9700, IC-910H i podobne - nadawanie i odbiór jednocześnie. Dwa radia: drugie radio połączone w tle nadaje."))
                if doppler.layout == .split, let model = rig.selectedProfile?.model,
                   ["9700", "910", "9100"].contains(where: { model.contains($0) }) {
                    Text(L("{1}: half-duplex między pasmami działa przez tryb satelitarny - MAIN nadaje, SUB odbiera.", model))
                        .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                if doppler.layout == .twoRadios {
                    Picker(L("Nadaje"), selection: $doppler.txRadioID) {
                        Text(L("wybierz radio")).tag(UUID?.none)
                        ForEach(rig.profiles.filter { $0.id != rig.selectedID }) { p in
                            Text(p.name).tag(UUID?.some(p.id))
                        }
                    }
                    .controlSize(.small)
                    if !rig.multiRadio {
                        Text(L("Włącz „kilka radiostacji naraz” w Radiostacjach - radio nadawcze musi być połączone w tle."))
                            .font(.caption2).foregroundStyle(Theme.warn).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if hasUplink && doppler.layout != .rxOnly {
                    HStack(spacing: 6) {
                        Text(L("CTCSS")).font(.caption).foregroundStyle(.secondary)
                        Picker("CTCSS", selection: $doppler.ctcss) {
                            Text(L("wył.")).tag(Double?.none)
                            ForEach(CTCSS.tones, id: \.self) { tone in
                                Text(verbatim: String(format: "%.1f Hz", tone)).tag(Double?.some(tone))
                            }
                        }
                        .labelsHidden()
                        .frame(width: 100)
                        .help(L("Ton nadawania wymagany przez przemiennik FM satelity (np. SO-50, AO-91: 67 Hz; PO-101: 141,3 Hz)"))
                    }
                    .controlSize(.small)
                }
                if fm {
                    HStack(spacing: 6) {
                        Text(L("Krok FM")).font(.caption).foregroundStyle(.secondary)
                        Picker("", selection: $doppler.fmStep) {
                            ForEach([500, 1_000, 2_500, 5_000], id: \.self) { step in
                                Text(verbatim: step >= 1_000 ? String(format: "%g kHz", Double(step) / 1000) : "\(step) Hz").tag(step)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 90)
                        .help(L("Radio przestraja się, gdy poprawka zmieni się o krok - większy krok to rzadsze przestrajanie"))
                    }
                    .controlSize(.small)
                }
                if !fm, hasUplink, rig.satelliteTXSwitchesVFO(doppler.layout) {
                    HStack(spacing: 6) {
                        Text(L("Krok nadawania")).font(.caption).foregroundStyle(.secondary)
                        Picker("", selection: $doppler.txStepSwitching) {
                            ForEach([50, 100, 250, 500, 1_000], id: \.self) { step in
                                Text(verbatim: step >= 1_000 ? "1 kHz" : "\(step) Hz").tag(step)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 90)
                        .help(L("To radio przy ustawianiu nadawania przełącza VFO (np. IC-706MKIIG, FT-817) - odbiór poprawiany jest co 10 Hz, a nadawanie dopiero po zmianie o ten krok, więc VFO nie przełącza się co sekundę."))
                    }
                    .controlSize(.small)
                }
                if !fm, t?.isTransponder == true {
                    Toggle(L("Gałka odbioru przesuwa nadawanie (transponder)"), isOn: $doppler.followKnob)
                        .controlSize(.small)
                        .help(L("Stroisz gałką na odbiorze - program przelicza częstotliwość w satelicie i ustawia nadawanie tak, żeby trafić w to samo miejsce transpondera (w odwracającym - w przeciwną stronę)."))
                }
                if doppler.enabled {
                    VStack(alignment: .leading, spacing: 2) {
                        if let rx = doppler.sentRX {
                            Text(verbatim: L("Odbiór") + String(format: " %.4f MHz", Double(rx) / 1e6))
                        }
                        if let tx = doppler.sentTX, doppler.layout != .rxOnly {
                            Text(verbatim: L("Nadawanie") + String(format: " %.4f MHz", Double(tx) / 1e6))
                        }
                    }
                    .font(.caption.monospacedDigit())
                    if t?.isTransponder == true, doppler.nominalDown != t?.downlinkHz {
                        Button(L("Środek transpondera")) { doppler.resetNominal() }.controlSize(.small)
                    }
                }
                Text(Lr(doppler.status)).font(.caption2).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Label(L("Radio"), systemImage: "dot.radiowaves.left.and.right")
        }
    }

    /// `onlyTracked`: w trakcie śledzenia kliknięcie innego satelity na liście nie rusza radia (przestrajanie,
    /// tryb satelitarny, tryby - IC-9700 przełączał przy tym, skąd idzie dźwięk) - radio zostaje na śledzonym
    /// satelicie, a zmiana celu to dwuklik na liście. Zmiana nadajnika śledzonego satelity - od razu.
    private func retargetDoppler(onlyTracked: Bool = false) {
        if onlyTracked, doppler.enabled, doppler.noradID != tracker.selectedID { return }
        doppler.target(noradID: tracker.selectedID, transmitter: transmitter, station: station)
    }

    private func frequencyLine(_ title: String, nominal: Int, corrected: Double?) -> some View {
        HStack(spacing: 6) {
            Text(title).foregroundStyle(.secondary).frame(width: 74, alignment: .leading)
            Text(verbatim: String(format: "%.3f", Double(nominal) / 1e6)).monospacedDigit()
            if let corrected {
                Image(systemName: "arrow.right").font(.caption2).foregroundStyle(.secondary)
                Text(verbatim: String(format: "%.4f", corrected / 1e6)).monospacedDigit().fontWeight(.semibold)
                Text(verbatim: String(format: "(%+.1f kHz)", (corrected - Double(nominal)) / 1000))
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
        .font(.callout)
    }

    private var logBox: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                Toggle(L("Łączności z formularza przez satelitę"), isOn: $tracker.logEnabled)
                HStack(spacing: 6) {
                    TextField("SAT_NAME", text: $tracker.logSatName).textFieldStyle(.roundedBorder).frame(width: 110)
                    TextField("SAT_MODE", text: $tracker.logSatMode).textFieldStyle(.roundedBorder).frame(width: 70)
                    Button(L("Ten satelita")) {
                        if let id = tracker.selectedID { tracker.useForLog(id, transmitter: transmitter) }
                    }
                    .disabled(tracker.selectedID == nil)
                    .help(L("Nazwa, tryb i częstotliwości wybranego satelity i nadajnika do dziennika"))
                }
                .controlSize(.small)
                Text(L("Zapis: PROP_MODE=SAT, SAT_NAME, SAT_MODE; FREQ - nadawanie, FREQ_RX - odbiór (wymagane przez LoTW)."))
                    .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Label(L("Dziennik"), systemImage: "book")
        }
    }

    // MARK: Pomocnicze

    private func computeSelectedPasses() {
        guard let id = tracker.selectedID, let sgp4 = tracker.sgp4(id), let tle = tracker.tle(id), let station else {
            selectedPasses = []
            return
        }
        Task.detached(priority: .userInitiated) {
            let now = Date()
            let list = Orbit.passes(sgp4, tle: tle, station: station, from: now.addingTimeInterval(-900),
                                    to: now.addingTimeInterval(2 * 86_400))
            await MainActor.run { selectedPasses = list }
        }
    }

    static let time: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    static func countdown(_ seconds: TimeInterval) -> String {
        let s = max(Int(seconds), 0)
        if s >= 3600 { return String(format: "%d h %02d min", s / 3600, (s % 3600) / 60) }
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// Wiersz listy przelotów.
struct PassRow: View {
    let pass: SatellitePass
    let now: Date
    let selected: Bool
    var tracked = false

    private static let day: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE HH:mm"
        return f
    }()

    var body: some View {
        let inProgress = pass.aos <= now && pass.los > now
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 0) {
                Text(SatelliteTracker.shortName(pass.name)).font(.callout.weight(.semibold))
                Text(verbatim: Self.day.string(from: pass.aos) + " · \(Int(pass.duration / 60)) min · "
                     + "\(Geo.compass(pass.aosAzimuth))→\(Geo.compass(pass.losAzimuth))")
                    .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text(verbatim: "\(Int(pass.maxElevation.rounded()))°")
                    .font(.callout.monospacedDigit().weight(.bold))
                    .foregroundStyle(pass.maxElevation >= 45 ? Theme.green : (pass.maxElevation >= 20 ? Theme.yellow : .secondary))
                Text(inProgress ? L("teraz") : SatellitesPanel.countdown(pass.aos.timeIntervalSince(now)))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(inProgress ? Theme.green : .secondary)
            }
        }
        .padding(.vertical, 1)
        .background(SatellitesPanel.rowBackground(selected: selected, tracked: tracked))
    }
}

/// Wykres biegunowy przelotu: środek - zenit, okrąg - horyzont, północ u góry.
struct PolarPlot: View {
    let track: [(az: Double, el: Double)]
    let current: (Double, Double)?

    var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2 - 14
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            func point(_ az: Double, _ el: Double) -> CGPoint {
                let r = radius * CGFloat((90 - max(el, 0)) / 90)
                let a = az * .pi / 180
                return CGPoint(x: center.x + r * CGFloat(sin(a)), y: center.y - r * CGFloat(cos(a)))
            }
            for el in [0.0, 30, 60] {
                let r = radius * CGFloat((90 - el) / 90)
                context.stroke(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)),
                               with: .color(Theme.ink.opacity(el == 0 ? 0.45 : 0.18)), lineWidth: 1)
            }
            var cross = Path()
            cross.move(to: CGPoint(x: center.x - radius, y: center.y)); cross.addLine(to: CGPoint(x: center.x + radius, y: center.y))
            cross.move(to: CGPoint(x: center.x, y: center.y - radius)); cross.addLine(to: CGPoint(x: center.x, y: center.y + radius))
            context.stroke(cross, with: .color(Theme.ink.opacity(0.15)), lineWidth: 1)
            for (label, az) in [("N", 0.0), ("E", 90), ("S", 180), ("W", 270)] {
                let p = point(az, -8)
                context.draw(Text(verbatim: label).font(.caption2.bold()).foregroundColor(.secondary), at: p)
            }
            if track.count > 1 {
                var path = Path()
                path.move(to: point(track[0].az, track[0].el))
                for p in track.dropFirst() { path.addLine(to: point(p.az, p.el)) }
                context.stroke(path, with: .color(Theme.accent), lineWidth: 2)
                let start = point(track[0].az, track[0].el)
                context.fill(Path(ellipseIn: CGRect(x: start.x - 3, y: start.y - 3, width: 6, height: 6)), with: .color(.green))
                let end = point(track[track.count - 1].az, track[track.count - 1].el)
                context.fill(Path(ellipseIn: CGRect(x: end.x - 3, y: end.y - 3, width: 6, height: 6)), with: .color(.red))
            }
            if let now = current {
                let p = point(now.0, now.1)
                context.fill(Path(ellipseIn: CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12)), with: .color(.yellow))
                context.stroke(Path(ellipseIn: CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12)), with: .color(.black), lineWidth: 1)
            }
        }
        .help(L("Wykres biegunowy: środek - nad głową, okrąg - horyzont, północ u góry; zielony - początek, czerwony - koniec, żółty - teraz"))
    }
}

// MARK: - Mapa satelity

/// Mapa: ślad satelity (−45…+100 min), koło zasięgu, satelita, Twoja stacja, noc i terminator.
struct SatelliteMap: NSViewRepresentable {
    let sgp4: SGP4?
    let satID: Int
    let satName: String
    let look: LookAngles?
    let home: CLLocationCoordinate2D?
    let station: GroundStation?
    let now: Date
    var worldRequest = 0
    var zoom: MapZoomController? = nil
    /// Kula ziemska (3D) - można oddalić do całej Ziemi; płaska mapa MapKit kończy oddalanie na szerokości świata.
    var globe = true

    static let trackTag = "qsostudio.sat.track"
    static let footprintTag = "qsostudio.sat.footprint"
    /// Wewnętrzny okrąg: satelita co najmniej 10° nad horyzontem (praktyczny zasięg łączności).
    static let footprint10Tag = "qsostudio.sat.footprint10"

    /// Zasięg: punkty o ciągłej długości geograficznej (przez południk 180° bez skoku - MapKit rysuje takie
    /// wielokąty w poprzek 180°), a gdy zasięg obejmuje biegun - domknięty przez biegun.
    static func footprintPolygon(center: CLLocationCoordinate2D, radiusKm: Double) -> MKPolygon {
        let ring = Orbit.footprint(center: center, radiusKm: radiusKm, points: 120)
        let world = MKMapSize.world.width
        var points: [MKMapPoint] = []
        var shift = 0.0, lastLon: Double?
        for c in ring {
            if let lastLon {
                let d = c.longitude + shift - lastLon
                if d > 180 { shift -= 360 } else if d < -180 { shift += 360 }
            }
            let lon = c.longitude + shift
            lastLon = lon
            let base = MKMapPoint(CLLocationCoordinate2D(latitude: max(min(c.latitude, 85), -85), longitude: c.longitude))
            points.append(MKMapPoint(x: base.x + world * ((lon - c.longitude) / 360), y: base.y))
        }
        // biegun w zasięgu: pierścień „obiega” Ziemię - domknięcie wzdłuż krawędzi mapy
        if let first = points.first, let last = points.last, abs(last.x - first.x) > world / 2 {
            let pole = center.latitude >= 0 ? MKMapPoint(CLLocationCoordinate2D(latitude: 85, longitude: 0)).y
                                            : MKMapPoint(CLLocationCoordinate2D(latitude: -85, longitude: 0)).y
            points.append(MKMapPoint(x: last.x, y: pole))
            points.append(MKMapPoint(x: first.x, y: pole))
        }
        return MKPolygon(points: points, count: points.count)
    }

    func makeNSView(context: Context) -> MKMapView {
        let map = ZoomableMKMapView()
        Self.applyStyle(globe: globe, to: map)
        context.coordinator.globe = globe
        map.keepsDistanceOnPan = globe
        map.delegate = context.coordinator
        map.showsCompass = false
        map.cameraZoomRange = MKMapView.CameraZoomRange(maxCenterCoordinateDistance: 60_000_000)
        let center = home ?? CLLocationCoordinate2D(latitude: 50, longitude: 15)
        map.setCamera(MKMapCamera(lookingAtCenter: center, fromDistance: 30_000_000, pitch: 0, heading: 0), animated: false)
        zoom?.map = map
        zoom?.homeRegion = MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: 100, longitudeDelta: 140))
        return map
    }

    /// Ciemna, stonowana mapa (jak „Jak mnie słychać”); kula - z rzeźbą terenu (globus przy oddaleniu).
    static func applyStyle(globe: Bool, to map: MKMapView) {
        if globe {
            let config = MKStandardMapConfiguration(elevationStyle: .realistic, emphasisStyle: .muted)
            config.pointOfInterestFilter = .excludingAll
            config.showsTraffic = false
            map.preferredConfiguration = config
            map.appearance = NSAppearance(named: .darkAqua)
        } else {
            HeardMeMap.apply(style: 0, to: map)
        }
    }

    func updateNSView(_ map: MKMapView, context: Context) {
        let c = context.coordinator
        if globe != c.globe {
            c.globe = globe
            (map as? ZoomableMKMapView)?.noteZoom()
            Self.applyStyle(globe: globe, to: map)
            (map as? ZoomableMKMapView)?.keepsDistanceOnPan = globe
        }
        zoom?.map = map
        if worldRequest != c.worldRequest {
            c.worldRequest = worldRequest
            let center = CLLocationCoordinate2D(latitude: 20, longitude: home?.longitude ?? 15)
            (map as? ZoomableMKMapView)?.noteZoom()
            map.setCamera(MKMapCamera(lookingAtCenter: center, fromDistance: 50_000_000, pitch: 0, heading: 0), animated: true)
        }
        // noc i terminator - co minutę; ślad satelity - co minutę i po zmianie satelity
        let minute = Int(now.timeIntervalSince1970 / 60)
        if satID != c.drawnSat, c.drawnSat != -1, let look {
            // inny satelita - przesuń widok na niego (bez zmiany wysokości kamery)
            map.setCenter(CLLocationCoordinate2D(latitude: look.subLatitude, longitude: look.subLongitude), animated: true)
        }
        if minute != c.drawnMinute || satID != c.drawnSat {
            c.drawnMinute = minute
            c.drawnSat = satID
            map.removeOverlays(map.overlays.filter {
                let tag = ($0 as? MKShape)?.title
                return tag == HeardMeMap.nightTag || tag == HeardMeMap.terminatorTag || tag == Self.trackTag
            })
            let pieces = SolarTerminator.nightPolygons(at: now).map { MKPolygon(coordinates: $0, count: $0.count) }
            let night = MKMultiPolygon(pieces)
            night.title = HeardMeMap.nightTag
            map.addOverlay(night, level: .aboveRoads)
            if let sgp4, let station {
                let points = Orbit.groundTrack(sgp4, station: station, from: now.addingTimeInterval(-45 * 60),
                                               to: now.addingTimeInterval(100 * 60), step: 30)
                // podział na odcinki przy przejściu przez południk 180° (inaczej linia przez całą mapę)
                var segments: [[CLLocationCoordinate2D]] = [[]]
                for p in points {
                    if let last = segments[segments.count - 1].last, abs(p.longitude - last.longitude) > 180 {
                        segments.append([])
                    }
                    segments[segments.count - 1].append(p)
                }
                let lines = segments.filter { $0.count > 1 }.map { MKPolyline(coordinates: $0, count: $0.count) }
                if !lines.isEmpty {
                    let track = MKMultiPolyline(lines)
                    track.title = Self.trackTag
                    map.addOverlay(track, level: .aboveRoads)
                }
            }
        }
        // zasięg i satelita - co sekundę
        map.removeOverlays(map.overlays.filter {
            let title = ($0 as? MKShape)?.title
            return title == Self.footprintTag || title == Self.footprint10Tag
        })
        if let look {
            let sub = CLLocationCoordinate2D(latitude: look.subLatitude, longitude: look.subLongitude)
            // zasięg jako wielokąt z punktów na kole wielkim (MKCircle to koło w rzucie Mercatora - przy dużym
            // promieniu i dalekiej północy na globusie wypadał przesunięty na południe i za duży)
            let footprint = Self.footprintPolygon(center: sub, radiusKm: look.footprintRadiusKm)
            footprint.title = Self.footprintTag
            map.addOverlay(footprint, level: .aboveRoads)
            let radius10 = look.footprintRadiusKm(minElevation: 10)
            if radius10 > 50 {
                let inner = Self.footprintPolygon(center: sub, radiusKm: radius10)
                inner.title = Self.footprint10Tag
                map.addOverlay(inner, level: .aboveRoads)
            }
            if let sat = c.satellite {
                sat.coordinate = sub
                sat.title = satName
            } else {
                let sat = MovingAnnotation(coordinate: sub, title: satName, isHome: false)
                c.satellite = sat
                map.addAnnotation(sat)
            }
        } else if let sat = c.satellite {
            map.removeAnnotation(sat)
            c.satellite = nil
        }
        if let home, c.home == nil {
            let annotation = MovingAnnotation(coordinate: home, title: L("Twoja stacja"), isHome: true)
            c.home = annotation
            map.addAnnotation(annotation)
        } else if let home, let annotation = c.home {
            annotation.coordinate = home
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class MovingAnnotation: NSObject, MKAnnotation {
        @objc dynamic var coordinate: CLLocationCoordinate2D
        var title: String?
        let isHome: Bool
        init(coordinate: CLLocationCoordinate2D, title: String?, isHome: Bool) {
            self.coordinate = coordinate
            self.title = title
            self.isHome = isHome
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var drawnMinute = -1
        var drawnSat = -1
        var worldRequest = 0
        var globe = true

        func mapViewDidChangeVisibleRegion(_ mapView: MKMapView) {
            (mapView as? ZoomableMKMapView)?.visibleRegionChanged()
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            (mapView as? ZoomableMKMapView)?.visibleRegionChanged()
        }
        var satellite: MovingAnnotation?
        var home: MovingAnnotation?

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let item = annotation as? MovingAnnotation else { return nil }
            let id = item.isHome ? "home" : "sat"
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView
                ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: id)
            view.annotation = annotation
            view.markerTintColor = item.isHome ? .systemGreen : .systemYellow
            view.glyphImage = NSImage(systemSymbolName: item.isHome ? "house.fill" : "antenna.radiowaves.left.and.right",
                                      accessibilityDescription: nil)
            view.titleVisibility = .visible
            view.displayPriority = .required
            return view
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            let tag = (overlay as? MKShape)?.title
            if let multi = overlay as? MKMultiPolygon {
                let r = MKMultiPolygonRenderer(multiPolygon: multi)
                r.fillColor = NSColor.black.withAlphaComponent(0.35)
                r.strokeColor = .clear
                return r
            }
            if let multi = overlay as? MKMultiPolyline, tag == SatelliteMap.trackTag {
                let r = MKMultiPolylineRenderer(multiPolyline: multi)
                r.strokeColor = NSColor.systemYellow.withAlphaComponent(0.85)
                r.lineWidth = 2
                r.lineDashPattern = [6, 4]
                return r
            }
            if let polygon = overlay as? MKPolygon, tag == SatelliteMap.footprint10Tag {
                let r = MKPolygonRenderer(polygon: polygon)          // elewacja ≥ 10°: linia przerywana, bez wypełnienia
                r.fillColor = .clear
                r.strokeColor = NSColor.systemYellow.withAlphaComponent(0.55)
                r.lineWidth = 1.2
                r.lineDashPattern = [4, 4]
                return r
            }
            if let polygon = overlay as? MKPolygon, tag == SatelliteMap.footprintTag {
                let r = MKPolygonRenderer(polygon: polygon)
                r.fillColor = NSColor.systemYellow.withAlphaComponent(0.10)
                r.strokeColor = NSColor.systemYellow.withAlphaComponent(0.7)
                r.lineWidth = 1.5
                return r
            }
            if let circle = overlay as? MKCircle {
                let r = MKCircleRenderer(circle: circle)
                r.fillColor = NSColor.systemYellow.withAlphaComponent(0.10)
                r.strokeColor = NSColor.systemYellow.withAlphaComponent(0.7)
                r.lineWidth = 1.5
                return r
            }
            if let line = overlay as? MKPolyline, tag == HeardMeMap.terminatorTag {
                let r = MKPolylineRenderer(polyline: line)
                r.strokeColor = NSColor.orange.withAlphaComponent(0.5)
                r.lineWidth = 1
                return r
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}
