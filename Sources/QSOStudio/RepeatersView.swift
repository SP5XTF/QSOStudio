import SwiftUI
import MapKit
import UniformTypeIdentifiers

// MARK: - Panel „Przemienniki”

/// Baza przemienników: lista z filtrami (pasmo, emisja, promień od Twojego lokatora), mapa z grupowaniem punktów,
/// szczegóły i strojenie radia przez CAT (odbiór na wyjściu, nadawanie na wejściu ze splitem i tonem CTCSS),
/// łączności „via przemiennik” w dzienniku.
struct RepeatersPanel: View {
    @ObservedObject var store = RepeaterStore.shared
    @ObservedObject var rig: RigController
    @ObservedObject var logbook: LogbookStore

    @AppStorage("rpt.band") private var band = "all"
    @AppStorage("rpt.mode") private var mode = "all"
    @AppStorage("rpt.radius") private var radius = 100.0
    @AppStorage("rpt.onlyWorking") private var onlyWorking = true
    @AppStorage("rpt.onlyFavorites") private var onlyFavorites = false
    @State private var search = ""
    @State private var selectedID: String?
    @State private var importInfo: String?

    private var home: CLLocationCoordinate2D? { Geo.coordinate(fromGrid: logbook.myGrid) }

    struct Row: Identifiable {
        let repeater: Repeater
        let distance: Double?
        let bearing: Double?
        var id: String { repeater.id }
    }

    /// Przefiltrowane i posortowane wg odległości (bez lokatora - wg znaku).
    private var rows: [Row] {
        let query = search.trimmingCharacters(in: .whitespaces).uppercased()
        var result: [Row] = []
        result.reserveCapacity(512)
        for r in store.repeaters {
            if onlyWorking && !r.working { continue }
            if onlyFavorites && !store.favorites.contains(r.id) { continue }
            if band != "all" {
                if band == "other" { if r.band == "2m" || r.band == "70cm" { continue } } else if r.band != band { continue }
            }
            if mode != "all", !r.modes.contains(where: { $0.contains(mode) }) { continue }
            if !query.isEmpty, !(r.call.contains(query) || r.qth.uppercased().contains(query)
                                 || String(format: "%.3f", Double(r.outputHz) / 1e6).contains(query)) { continue }
            var distance: Double?, bearing: Double?
            if let home, let c = r.coordinate {
                distance = Geo.distanceKm(home, c)
                bearing = Geo.bearing(home, c)
            }
            if radius < 5000, query.isEmpty, let d = distance, d > radius { continue }
            result.append(Row(repeater: r, distance: distance, bearing: bearing))
        }
        return result.sorted { ($0.distance ?? .greatestFiniteMagnitude, $0.repeater.call) < ($1.distance ?? .greatestFiniteMagnitude, $1.repeater.call) }
    }

    var body: some View {
        let list = rows
        let selected = list.first { $0.id == selectedID }
            ?? selectedID.flatMap { id in store.repeaters.first { $0.id == id } }.map { Row(repeater: $0, distance: nil, bearing: nil) }
        HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 6) {
                filters
                listView(list)
                sourcesBar
            }
            .frame(width: 330)
            RepeaterMap(rows: Array(list.prefix(3000)), home: home, selectedID: $selectedID) { id in
                // dwuklik na pinezce - jak dwuklik na liście: FM - do pracy, inne - nasłuch
                guard let r = repeater(id), rig.isConnected else { return }
                selectedID = id
                if r.isFM { work(r) } else { listen(r) }
            }
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .frame(minWidth: 260, maxWidth: .infinity, maxHeight: .infinity)
            detail(selected)
                .frame(width: 290)
        }
        .onAppear { store.refresh() }
    }

    // MARK: Filtry

    private var filters: some View {
        VStack(spacing: 6) {
            TextField(L("Szukaj: znak, QTH, częstotliwość"), text: $search)
                .textFieldStyle(.roundedBorder)
            HStack(spacing: 6) {
                Picker("", selection: $band) {
                    Text(L("Pasma")).tag("all")
                    Text("2m").tag("2m")
                    Text("70cm").tag("70cm")
                    Text(L("inne")).tag("other")
                }
                .labelsHidden().frame(width: 84)
                Picker("", selection: $mode) {
                    Text(L("Emisje")).tag("all")
                    ForEach(["FM", "DMR", "C4FM", "D-STAR", "ECHOLINK"], id: \.self) { Text($0).tag($0) }
                }
                .labelsHidden().frame(width: 96)
                Picker("", selection: $radius) {
                    ForEach([25.0, 50, 100, 200, 500], id: \.self) { Text(verbatim: "\(Int($0)) km").tag($0) }
                    Text(L("wszystkie")).tag(10_000.0)
                }
                .labelsHidden().frame(width: 96)
                .help(L("Promień od Twojego lokatora (Profil stacji); przy wyszukiwaniu - bez limitu"))
            }
            .controlSize(.small)
            HStack(spacing: 10) {
                Toggle(L("Tylko działające"), isOn: $onlyWorking)
                Toggle(L("Ulubione"), isOn: $onlyFavorites)
                Spacer()
            }
            .controlSize(.small)
        }
    }

    // MARK: Lista

    private func listView(_ list: [Row]) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(L("{1} przemienników", list.count)).font(.caption).foregroundStyle(.secondary)
                Spacer()
                if home == nil {
                    Text(L("Ustaw lokator w Profilu stacji")).font(.caption2).foregroundStyle(Theme.warn)
                }
            }
            .padding(.bottom, 4)
            ScrollViewReader { proxy in
                List(selection: $selectedID) {
                    ForEach(list.prefix(1500)) { row in
                        rowView(row).tag(row.id).id(row.id)
                    }
                }
                .listStyle(.plain)
                // dwuklik w wiersz: od razu „Ustaw do pracy” (emisja cyfrowa - „Słuchaj”); prawy klik - menu
                .contextMenu(forSelectionType: String.self) { ids in
                    if let r = repeater(ids.first) {
                        Button(L("Słuchaj")) { listen(r) }
                        Button(L("Ustaw do pracy")) { work(r) }.disabled(!r.isFM)
                        Button(store.favorites.contains(r.id) ? L("Usuń z ulubionych") : L("Dodaj do ulubionych")) { toggleFavorite(r) }
                    }
                } primaryAction: { ids in
                    guard let r = repeater(ids.first), rig.isConnected else { return }
                    if r.isFM { work(r) } else { listen(r) }
                }
                .onChange(of: selectedID) { id in
                    if let id { withAnimation { proxy.scrollTo(id, anchor: .center) } }
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func rowView(_ row: Row) -> some View {
        let r = row.repeater
        return HStack(spacing: 6) {
            Image(systemName: store.favorites.contains(r.id) ? "star.fill" : "star")
                .foregroundStyle(store.favorites.contains(r.id) ? Theme.yellow : .secondary)
                .onTapGesture { toggleFavorite(r) }
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(r.call).bold()
                    Text(r.modeLabel).font(.caption2).foregroundStyle(.secondary)
                }
                Text(r.qth).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 1) {
                Text(String(format: "%.4f", Double(r.outputHz) / 1e6)).font(.callout.monospacedDigit())
                HStack(spacing: 4) {
                    Text(Self.offsetText(r)).font(.caption2.monospacedDigit())
                    if let tone = r.toneHz { Text(String(format: "%.1f", tone)).font(.caption2.monospacedDigit()).foregroundStyle(Theme.warn) }
                    if let d = row.distance {
                        Text(String(format: "%.0f km", d)).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .opacity(r.working ? 1 : 0.5)
        .help(L("Dwuklik - ustaw przemiennik w radiu (duplex i ton)"))
    }

    private func repeater(_ id: String?) -> Repeater? {
        id.flatMap { id in store.repeaters.first { $0.id == id } }
    }

    static func offsetText(_ r: Repeater) -> String {
        let off = r.offsetHz
        if off == 0 { return L("simpleks") }
        return (off > 0 ? "+" : "−") + String(format: "%.1f", Double(abs(off)) / 1e6)
    }

    private func toggleFavorite(_ r: Repeater) {
        if store.favorites.contains(r.id) { store.favorites.remove(r.id) } else { store.favorites.insert(r.id) }
    }

    // MARK: Źródła

    private var sourcesBar: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Menu {
                    ForEach(RepeaterSource.allCases) { source in
                        Toggle(isOn: Binding(get: { store.enabledSources.contains(source) },
                                             set: { on in
                                                 if on { store.enabledSources.insert(source) } else { store.enabledSources.remove(source) }
                                                 if on { store.refresh() }
                                             })) {
                            Text(source.name + " (\(store.count(source)))")
                        }
                        .help(source.note)
                    }
                    Divider()
                    Button(L("Wyczyść zaimportowane pliki")) { store.clearFiles() }
                } label: { Label(L("Źródła"), systemImage: "square.stack.3d.up") }
                .fixedSize()
                Button { store.refresh(force: true) } label: { Image(systemName: "arrow.clockwise") }
                    .disabled(store.loading)
                    .help(L("Pobierz bazy od nowa (same odświeżają się co tydzień)"))
                Button(L("Importuj…")) { importFile() }
                    .help(L("CHIRP CSV (np. eksport z RepeaterBook, przemienniki.net), KML albo GPX z mapy"))
                if store.loading { ProgressView().controlSize(.small) }
                Spacer()
            }
            .controlSize(.small)
            Text(importInfo ?? store.status).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
            Text(L("Dane: przemienniki.net (SQ5LWN), hearham.com")).font(.caption2).foregroundStyle(.tertiary)
        }
    }

    private func importFile() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.commaSeparatedText, .plainText, .xml,
                                     UTType(filenameExtension: "kml") ?? .xml, UTType(filenameExtension: "gpx") ?? .xml]
        panel.begin { response in
            guard response == .OK else { return }
            Task { @MainActor in
                let total = panel.urls.reduce(0) { $0 + store.importFile($1) }
                importInfo = total > 0 ? L("Zaimportowano {1} przemienników", total)
                                       : L("W pliku nie znaleziono przemienników (CHIRP CSV, KML, GPX)")
            }
        }
    }

    // MARK: Szczegóły

    @ViewBuilder
    private func detail(_ row: Row?) -> some View {
        if let row {
            let r = row.repeater
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(r.call).font(.title2.bold())
                        Spacer()
                        Button { toggleFavorite(r) } label: {
                            Image(systemName: store.favorites.contains(r.id) ? "star.fill" : "star")
                                .foregroundStyle(store.favorites.contains(r.id) ? Theme.yellow : .secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    Text(r.qth).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 4) {
                        GridRow { label(L("Odbiór (wyjście)")); value(String(format: "%.4f MHz", Double(r.outputHz) / 1e6)) }
                        GridRow { label(L("Nadawanie (wejście)")); value(String(format: "%.4f MHz", Double(r.inputHz) / 1e6)) }
                        GridRow { label(L("Przesunięcie")); value(Self.offsetText(r) + (r.offsetHz == 0 ? "" : " MHz")) }
                        GridRow { label("CTCSS"); value(r.toneHz.map { String(format: "%.1f Hz", $0) } ?? L("brak / nieznany")) }
                        GridRow { label(L("Emisja")); value(r.modeLabel) }
                        if !r.locator.isEmpty { GridRow { label(L("Lokator")); value(r.locator) } }
                        if let d = row.distance, let b = row.bearing {
                            GridRow { label(L("Odległość")); value(String(format: "%.0f km · %.0f° %@", d, b, Geo.compass(b))) }
                        }
                        GridRow { label(L("Stan")); value(r.working ? L("działa") : L("nieczynny / planowany")) }
                        GridRow { label(L("Źródło")); value(r.source) }
                    }
                    .font(.callout)
                    if !r.note.isEmpty {
                        Text(r.note).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            .lineLimit(8)
                    }
                    radioBox(r)
                    logBox(r)
                }
                .padding(10)
            }
            .glassCard()
        } else {
            VStack(spacing: 8) {
                Image(systemName: "antenna.radiowaves.left.and.right").font(.largeTitle).foregroundStyle(.secondary)
                Text(L("Wybierz przemiennik z listy albo z mapy")).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .glassCard()
        }
    }

    private func label(_ text: String) -> some View { Text(text).foregroundStyle(.secondary) }
    private func value(_ text: String) -> some View { Text(text).monospacedDigit().textSelection(.enabled) }

    private func radioBox(_ r: Repeater) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Button(L("Słuchaj")) { listen(r) }
                        .help(L("Radio na wyjście przemiennika, emisja FM - bez splitu i tonu"))
                    Button(L("Ustaw do pracy")) { work(r) }
                        .help(L("Duplex DUP− / DUP+ z przesunięciem przemiennika i ton z blokadą szumów (FM-TSQ) - jak ustawienie przemiennika w radiu"))
                        .disabled(!r.isFM)
                    Button(L("Koniec")) { rig.finishRepeater() }
                        .help(L("Simpleks i bez tonu"))
                }
                .controlSize(.small)
                .disabled(!rig.isConnected)
                Text(rig.isConnected
                     ? (r.isFM ? L("Ustaw do pracy: duplex (DUP−/DUP+) i ton TSQL; przemiennik międzypasmowy - split VFO A/B.")
                               : L("Emisja cyfrowa ({1}) - przez CAT tylko nasłuch na wyjściu w FM; tryb cyfrowy ustaw w radiu.", r.modeLabel))
                     : L("Połącz radio, żeby stroić przez CAT."))
                    .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: { Label(L("Radio"), systemImage: "dot.radiowaves.left.and.right") }
    }

    private func logBox(_ r: Repeater) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 4) {
                Toggle(L("Łączności z formularza przez ten przemiennik"), isOn: Binding(
                    get: { store.logEnabled && store.logVia?.id == r.id },
                    set: { on in store.logVia = on ? r : nil; store.logEnabled = on }))
                Text(L("Zapis: PROP_MODE=RPT i „via {1}” w uwagach.", r.call))
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: { Label(L("Dziennik"), systemImage: "book") }
    }

    private func listen(_ r: Repeater) {
        rig.tuneRepeater(output: r.outputHz, input: r.inputHz, tone: nil, mode: .fm, listenOnly: true)
    }

    private func work(_ r: Repeater) {
        rig.tuneRepeater(output: r.outputHz, input: r.inputHz, tone: r.toneHz, mode: .fm, listenOnly: false)
    }
}

// MARK: - Mapa przemienników

struct RepeaterMap: NSViewRepresentable {
    let rows: [RepeatersPanel.Row]
    let home: CLLocationCoordinate2D?
    @Binding var selectedID: String?
    /// Dwuklik na pinezce przemiennika (id) - ustawienie w radiu.
    var onActivate: ((String) -> Void)? = nil

    final class Pin: MKPointAnnotation {
        var repeaterID = ""
        var band = ""
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var parent: RepeaterMap
        var pins: [String: Pin] = [:]
        var homePin: HomeAnnotation?
        var centered = false
        var selecting = false
        init(_ parent: RepeaterMap) { self.parent = parent }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is HomeAnnotation {
                let view = MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: "home")
                view.markerTintColor = .systemGreen
                view.glyphImage = NSImage(systemSymbolName: "house.fill", accessibilityDescription: nil)
                view.displayPriority = .required
                return view
            }
            if let cluster = annotation as? MKClusterAnnotation {
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: "cluster") as? MKMarkerAnnotationView
                    ?? MKMarkerAnnotationView(annotation: cluster, reuseIdentifier: "cluster")
                view.annotation = cluster
                view.markerTintColor = .systemIndigo
                view.glyphText = "\(cluster.memberAnnotations.count)"
                return view
            }
            guard let pin = annotation as? Pin else { return nil }
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: "rpt") as? MKMarkerAnnotationView
                ?? MKMarkerAnnotationView(annotation: pin, reuseIdentifier: "rpt")
            view.annotation = pin
            view.clusteringIdentifier = "rpt"
            view.canShowCallout = false
            view.markerTintColor = pin.band == "2m" ? .systemBlue : (pin.band == "70cm" ? .systemOrange : .systemGray)
            view.glyphText = pin.band == "70cm" ? "70" : (pin.band == "2m" ? "2m" : "•")
            return view
        }

        /// macOS: zaznaczenie przychodzi przez widok punktu (wariant z samym MKAnnotation jest tylko na iOS).
        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            guard let annotation = view.annotation else { return }
            if let cluster = annotation as? MKClusterAnnotation {
                mapView.showAnnotations(cluster.memberAnnotations, animated: true)
                mapView.deselectAnnotation(cluster, animated: false)
                return
            }
            guard !selecting, let pin = annotation as? Pin else { return }
            DispatchQueue.main.async { self.parent.selectedID = pin.repeaterID }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> MKMapView {
        let map = ZoomableMKMapView()
        HeardMeMap.apply(style: 0, to: map)
        map.delegate = context.coordinator
        map.showsZoomControls = true
        let coordinator = context.coordinator
        map.onAnnotationDoubleClick = { [weak coordinator] annotation in
            guard let pin = annotation as? Pin, let coordinator, let action = coordinator.parent.onActivate else { return false }
            action(pin.repeaterID)
            return true
        }
        return map
    }

    func updateNSView(_ map: MKMapView, context: Context) {
        let c = context.coordinator
        c.parent = self
        // punkty: tylko różnice (bez przerysowania tysięcy punktów co odświeżenie)
        var wanted: [String: RepeatersPanel.Row] = [:]
        for row in rows where row.repeater.coordinate != nil { wanted[row.id] = row }
        let remove = c.pins.filter { wanted[$0.key] == nil }
        if !remove.isEmpty {
            map.removeAnnotations(Array(remove.values))
            remove.keys.forEach { c.pins[$0] = nil }
        }
        var added: [Pin] = []
        for (id, row) in wanted where c.pins[id] == nil {
            let pin = Pin()
            pin.repeaterID = id
            pin.band = row.repeater.band
            pin.coordinate = row.repeater.coordinate!
            pin.title = row.repeater.call
            c.pins[id] = pin
            added.append(pin)
        }
        if !added.isEmpty { map.addAnnotations(added) }
        // dom
        if let home {
            if c.homePin == nil {
                let pin = HomeAnnotation()
                pin.coordinate = home
                c.homePin = pin
                map.addAnnotation(pin)
            } else {
                c.homePin?.coordinate = home
            }
            if !c.centered {
                c.centered = true
                map.setRegion(MKCoordinateRegion(center: home, latitudinalMeters: 300_000, longitudinalMeters: 300_000),
                              animated: false)
            }
        }
        // wybrany z listy - pokaż na mapie
        if let id = selectedID, let pin = c.pins[id], !map.selectedAnnotations.contains(where: { $0 === pin }) {
            c.selecting = true
            map.setCenter(pin.coordinate, animated: true)
            map.selectAnnotation(pin, animated: true)
            c.selecting = false
        }
    }
}
