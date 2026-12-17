import SwiftUI
import WebKit

// MARK: - Panel QO-100

/// Panel QO-100: częstotliwość w satelicie, plan pasma NB, konwertery (LNB i upkonwerter) z kalibracją na beaconie,
/// sterowanie radiem przez CAT, WebSDR BATC w panelu (z dźwiękiem do dekoderów) i zapis łączności jako QO-100.
struct QO100Panel: View {
    @ObservedObject var station: QO100Station
    @ObservedObject var rig: RigController
    @ObservedObject var audio: AudioManager
    @ObservedObject var cluster: DXClusterClient
    @ObservedObject private var route = WebSDRAudioRoute.shared
    @ObservedObject private var player = WebSDRPlayer.shared
    @AppStorage("qo100.webSDRFollows") private var webSDRFollows = true
    /// Transponder: "nb" - wąskopasmowy (SSB, CW, cyfrowe), "wb" - szerokopasmowy (DATV).
    @AppStorage("qo100.section") private var section = "nb"
    @State private var freqText = ""
    @State private var spotSelection: UUID?

    var body: some View {
        GeometryReader { geo in
            ScrollView(geo.size.width < 900 ? .horizontal : [], showsIndicators: true) {
                VStack(alignment: .leading, spacing: 10) {
                    Picker("", selection: $section) {
                        Text(L("NB – wąskopasmowy (SSB, CW, cyfrowe)")).tag("nb")
                        Text(L("WB – szerokopasmowy (DATV)")).tag("wb")
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(maxWidth: 520)
                    if section == "wb" {
                        QO100WBView(station: station)
                    } else {
                        nbContent
                    }
                }
                .padding(10)
                .frame(width: max(geo.size.width, 900), alignment: .topLeading)
                .frame(minHeight: geo.size.height, alignment: .top)
            }
        }
        .onAppear {
            station.rig = rig
            freqText = Self.mhz(station.downlink)
        }
        .onChange(of: station.downlink) { hz in freqText = Self.mhz(hz) }
    }

    @ViewBuilder private var nbContent: some View {
        HStack(alignment: .top, spacing: 14) {
            tuningBox.frame(width: 430)
            convertersBox.frame(width: 330)
            VStack(alignment: .leading, spacing: 10) {
                radioBox
                logBox
            }
            .frame(minWidth: 260, maxWidth: .infinity)
        }
        spotsBox
        webSDRBox
    }

    static func mhz(_ hz: Int) -> String { String(format: "%.6f", Double(hz) / 1e6) }

    private static func grouped(_ hz: Int) -> String {
        // 10 489,750.000 → „10489.750 000”
        let mhz = hz / 1_000_000, khz = (hz / 1000) % 1000, rest = hz % 1000
        return String(format: "%d.%03d %03d", mhz, khz, rest)
    }

    // MARK: Strojenie

    private var tuningBox: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Self.grouped(station.downlink))
                        .font(.system(size: 30, weight: .medium, design: .monospaced))
                        .foregroundStyle(station.inPassband ? Color.primary : Color.orange)
                        .qoScrollWheel { delta in station.step(delta > 0 ? 10 : -10) }
                        .help(L("Kółko myszy: ±10 Hz"))
                    Text("MHz").foregroundStyle(.secondary)
                }
                HStack(spacing: 12) {
                    Label(L("Nadawanie {1} MHz", Self.mhz(station.uplink)), systemImage: "arrow.up")
                    Label(L("Odbiór {1} MHz", Self.mhz(station.downlink)), systemImage: "arrow.down")
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)

                QO100BandBar(station: station, spots: station.spots(from: cluster))
                    .frame(height: 74)

                HStack(spacing: 4) {
                    ForEach([-1000, -100, -10], id: \.self) { s in
                        Button(String(format: "%+d", s)) { station.step(s) }
                    }
                    TextField("", text: $freqText, prompt: Text("10489.750"))
                        .labelsHidden().textFieldStyle(.roundedBorder).frame(width: 110)
                        .font(.system(.body, design: .monospaced))
                        .onSubmit {
                            let t = freqText.replacingOccurrences(of: ",", with: ".")
                            if let v = Double(t) { station.tune(Int((v * 1e6).rounded())) }
                        }
                    ForEach([10, 100, 1000], id: \.self) { s in
                        Button(String(format: "+%d", s)) { station.step(s) }
                    }
                }
                .controlSize(.small)

                FlowLayout(spacing: 4) {
                    ForEach(QO100Station.spots) { spot in
                        Button(spot.name) { station.tune(spot.hz) }
                            .controlSize(.small)
                            .help(Self.mhz(spot.hz))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: { Label("QO-100 · NB", systemImage: "dot.radiowaves.up.forward") }
    }

    // MARK: Konwertery

    private var convertersBox: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                Text(L("Odbiór – konwerter LNB")).font(.caption.bold())
                HStack(spacing: 6) {
                    Text(L("LO")).foregroundStyle(.secondary)
                    TextField("", value: $station.rxLOMHz, format: .number.precision(.fractionLength(0...6)))
                        .labelsHidden().textFieldStyle(.roundedBorder).frame(width: 110)
                    Text("MHz").foregroundStyle(.secondary)
                    Menu(L("Typowe")) {
                        ForEach(QO100Station.rxConverters) { c in Button(c.name) { station.rxLOMHz = c.loMHz } }
                    }
                    .fixedSize()
                }
                HStack(spacing: 6) {
                    Text(L("Poprawka")).foregroundStyle(.secondary)
                    TextField("", value: $station.rxCorrHz, format: .number.grouping(.never))
                        .labelsHidden().textFieldStyle(.roundedBorder).frame(width: 80)
                    Text("Hz").foregroundStyle(.secondary)
                    Button(L("Zeruj")) { station.rxCorrHz = 0 }.controlSize(.small)
                }
                Text(L("Kalibracja dryfu LNB: dostrój radio do beaconu (CW – na zero, PSK – środek sygnału) i kliknij:"))
                    .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    Button(L("To beacon CW")) { station.calibrate(onBeacon: 10_489_500_000) }
                    Button(L("To beacon PSK")) { station.calibrate(onBeacon: 10_489_750_000) }
                }
                .controlSize(.small)
                Divider()
                Text(L("Nadawanie – upkonwerter 2,4 GHz")).font(.caption.bold())
                HStack(spacing: 6) {
                    Text(L("LO")).foregroundStyle(.secondary)
                    TextField("", value: $station.txLOMHz, format: .number.precision(.fractionLength(0...6)))
                        .labelsHidden().textFieldStyle(.roundedBorder).frame(width: 110)
                    Text("MHz").foregroundStyle(.secondary)
                    Menu(L("Typowe")) {
                        ForEach(QO100Station.txConverters) { c in Button(c.name) { station.txLOMHz = c.loMHz } }
                    }
                    .fixedSize()
                }
                HStack(spacing: 6) {
                    Text(L("Poprawka")).foregroundStyle(.secondary)
                    TextField("", value: $station.txCorrHz, format: .number.grouping(.never))
                        .labelsHidden().textFieldStyle(.roundedBorder).frame(width: 80)
                    Text("Hz").foregroundStyle(.secondary)
                }
                Text(L("Gdy własny sygnał wraca przesunięty o X Hz, wpisz X w poprawce nadawania (wyżej – dodatnia)."))
                    .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Divider()
                Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 2) {
                    GridRow {
                        Text(L("Radio odbiera")).foregroundStyle(.secondary)
                        Text(Self.mhz(station.rxIF) + " MHz").monospacedDigit()
                    }
                    GridRow {
                        Text(L("Radio nadaje")).foregroundStyle(.secondary)
                        Text(Self.mhz(station.txIF) + " MHz").monospacedDigit()
                    }
                }
                .font(.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: { Label(L("Konwertery"), systemImage: "arrow.left.arrow.right") }
    }

    // MARK: Radio

    private var radioBox: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    if station.active {
                        Button(L("Zatrzymaj")) { station.stop() }
                    } else {
                        Button(L("Steruj radiem")) { station.rig = rig; station.start() }
                            .buttonStyle(.borderedProminent)
                            .disabled(!rig.isConnected)
                    }
                    Picker("", selection: $station.mode) {
                        ForEach(QO100Station.Mode.allCases) { Text($0.name).tag($0) }
                    }
                    .labelsHidden().pickerStyle(.segmented).frame(width: 180)
                }
                Picker(L("Układ"), selection: $station.layout) {
                    ForEach(SatLayout.allCases) { Text($0.name).tag($0) }
                }
                .help(L("Split: odbiór VFO A, nadawanie VFO B. Tryb satelitarny: MAIN nadaje, SUB odbiera (IC-9700 i podobne). Dwa radia: drugie radio połączone w tle nadaje. Sam odbiór: bez nadawania."))
                if station.layout == .twoRadios {
                    Picker(L("Nadaje"), selection: $station.txRadioID) {
                        Text(L("wybierz radio")).tag(UUID?.none)
                        ForEach(rig.profiles.filter { $0.id != rig.selectedID }) { p in Text(p.name).tag(UUID?.some(p.id)) }
                    }
                }
                Toggle(L("Gałka radia przestraja QO-100"), isOn: $station.followKnob)
                    .help(L("Strojenie gałką odbioru zmienia częstotliwość w satelicie, nadawanie idzie za nią (poza trybem satelitarnym MAIN/SUB)"))
                if !station.status.isEmpty {
                    Text(Lr(station.status)).font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !rig.isConnected {
                    Text(L("Bez radia: słuchaj przez WebSDR niżej – dźwięk może iść do dekoderów."))
                        .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: { Label(L("Radio"), systemImage: "radio") }
    }

    private var logBox: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 4) {
                Toggle(L("Łączności przez QO-100"), isOn: $station.logEnabled)
                Text(L("Zapis (formularz, FT8, RTTY, PSK, SSTV): PROP_MODE=SAT, SAT_NAME=QO-100, SAT_MODE=S/X; FREQ – nadawanie 2,4 GHz (13 cm), FREQ_RX – odbiór 10 GHz (3 cm)."))
                    .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: { Label(L("Dziennik"), systemImage: "book") }
    }

    // MARK: Spoty

    private var spotsBox: some View {
        let list = station.spots(from: cluster)
        return GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Text(cluster.state == .connected
                         ? L("Spoty QO-100 z DX Cluster z ostatniej godziny: {1}", list.count)
                         : L("DX Cluster nie jest połączony - spoty QO-100 pojawią się po połączeniu"))
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button(L("Pobierz ostatnie")) { station.requestClusterSpots(cluster) }
                        .controlSize(.small)
                        .disabled(cluster.state != .connected)
                        .help(L("Prosi węzeł o ostatnie spoty z pasm 3 cm i 13 cm (DXSpider: sh/dx on 3cm / 13cm)"))
                }
                if !list.isEmpty {
                    Table(list, selection: $spotSelection) {
                        TableColumn("UTC") { Text($0.timeUTC).monospacedDigit() }.width(50)
                        TableColumn(L("Znak")) { spot in Text(spot.call).bold() }.width(min: 70, ideal: 90)
                        TableColumn(L("Downlink")) { spot in
                            Text(String(format: "%.3f", Double(spot.downlink) / 1e6)).monospacedDigit()
                        }.width(min: 80, ideal: 90)
                        TableColumn(L("Komentarz")) { Text($0.comment).foregroundStyle(.secondary) }
                        TableColumn(L("Zgłosił")) { Text($0.spotter).foregroundStyle(.secondary) }.width(min: 60, ideal: 80)
                    }
                    .contextMenu(forSelectionType: QO100Station.QOSpot.ID.self) { _ in
                        EmptyView()
                    } primaryAction: { ids in
                        if let id = ids.first, let spot = list.first(where: { $0.id == id }) { tune(spot) }
                    }
                    .frame(height: min(CGFloat(list.count) * 22 + 30, 200))
                    Text(L("Dwuklik w spot albo kliknięcie znaku na planie pasma stroi QO-100 i wpisuje znak do dziennika."))
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: { Label(L("Spoty QO-100"), systemImage: "antenna.radiowaves.left.and.right") }
    }

    private func tune(_ spot: QO100Station.QOSpot) {
        station.tune(spot.downlink)
        station.selectCall(spot.call)
    }

    // MARK: WebSDR

    private var webSDRBox: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                FlowLayout(spacing: 10) {
                    if player.playing {
                        Button { player.stop() } label: { Label(L("Wyłącz WebSDR"), systemImage: "stop.fill") }
                            .tint(.red).buttonStyle(.borderedProminent)
                            .help(L("Zatrzymuje WebSDR i jego dźwięk"))
                    } else {
                        Button { player.start(url: station.webSDRURL, hz: station.downlink) } label: {
                            Label(L("Słuchaj WebSDR"), systemImage: "play.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        .help(L("WebSDR gra dalej także po przejściu do innego panelu (np. SSTV albo FT8) - do „Wyłącz WebSDR”"))
                    }
                    Toggle(L("Za częstotliwością QO-100"), isOn: $webSDRFollows)
                        .disabled(!player.playing)
                    Toggle(L("Dźwięk WebSDR → dekodery"), isOn: Binding(
                        get: { route.enabled },
                        set: { $0 ? route.enable(audio: audio) : route.disable(audio: audio) }))
                        .help(L("WebSDR gra przez urządzenie pętli (BlackHole) - słychać go w odsłuchu, a FT8, CW, RTTY, PSK i SSTV dekodują jego dźwięk. Wyłączenie przywraca dźwięk z radia."))
                    Button(L("Otwórz w przeglądarce")) { NSWorkspace.shared.open(station.webSDRURL) }
                        .controlSize(.small)
                }
                if !route.message.isEmpty {
                    Text(Lr(route.message)).font(.caption).foregroundStyle(route.enabled ? Color.green : Color.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if player.playing {
                    WebSDRView(url: station.webSDRURL, downlink: station.downlink, follows: webSDRFollows)
                        .frame(minHeight: 420)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: { Label(L("WebSDR BATC (Goonhilly)"), systemImage: "globe") }
    }
}

// MARK: - Plan pasma NB

/// Pasek 10489,500–10490,000 MHz: odcinki planu pasma, beacony, znacznik częstotliwości. Kliknięcie stroi.
struct QO100BandBar: View {
    @ObservedObject var station: QO100Station
    var spots: [QO100Station.QOSpot] = []

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let span = Double(QO100Station.downlinkHigh - QO100Station.downlinkLow)
            let x = { (hz: Int) in CGFloat(Double(hz - QO100Station.downlinkLow) / span) * w }
            ZStack(alignment: .topLeading) {
                // znaki ze spotów nad paskiem (dwa rzędy, żeby się nie nakładały) - kliknięcie stroi
                ForEach(Array(spots.prefix(30).sorted { $0.downlink < $1.downlink }.enumerated()), id: \.element.id) { index, spot in
                    Button {
                        station.tune(spot.downlink)
                        station.selectCall(spot.call)
                    } label: {
                        Text(spot.call)
                            .font(.system(size: 9, weight: .semibold))
                            .padding(.horizontal, 3)
                            .background(Color.green.opacity(0.25), in: RoundedRectangle(cornerRadius: 3))
                            .fixedSize()
                    }
                    .buttonStyle(.plain)
                    .help("\(spot.call)  \(String(format: "%.3f", Double(spot.downlink) / 1e6)) MHz  \(spot.timeUTC)\n\(spot.comment)")
                    .offset(x: min(max(0, x(spot.downlink) - 14), w - 50), y: CGFloat(index % 2) * 12)
                }
                ForEach(Array(QO100Station.segments.enumerated()), id: \.offset) { _, seg in
                    Rectangle()
                        .fill(seg.kind.color.opacity(0.35))
                        .frame(width: max(1, x(seg.high) - x(seg.low)), height: 22)
                        .offset(x: x(seg.low), y: 26)
                    if x(seg.high) - x(seg.low) > 40 {
                        Text(seg.name).font(.system(size: 9)).foregroundStyle(.secondary)
                            .offset(x: x(seg.low) + 3, y: 31)
                    }
                }
                ForEach([10_489_500_000, 10_489_600_000, 10_489_700_000, 10_489_800_000, 10_489_900_000, 10_490_000_000],
                        id: \.self) { hz in
                    Text(String(format: "%.1f", Double(hz % 1_000_000_000 / 1000) / 1000))
                        .font(.system(size: 9).monospacedDigit()).foregroundStyle(.secondary)
                        .fixedSize()
                        .offset(x: min(max(0, x(hz) - 14), w - 30), y: 52)
                }
                Rectangle()
                    .fill(Color.red)
                    .frame(width: 2, height: 22)
                    .offset(x: min(max(0, x(station.downlink) - 1), w - 2), y: 26)
            }
            .contentShape(Rectangle())
            .onTapGesture { location in
                let hz = QO100Station.downlinkLow + Int(Double(location.x / max(w, 1)) * span)
                station.tune((hz / 100) * 100)
            }
        }
        .help(L("Plan pasma NB (AMSAT-DL) - kliknięcie stroi"))
    }
}

// MARK: - WebSDR w panelu

/// Jeden WebSDR na cały program: gra dalej po przejściu do innego panelu (np. SSTV albo FT8 dekodują jego dźwięk),
/// a zatrzymuje się dopiero przyciskiem „Wyłącz WebSDR”.
@MainActor
final class WebSDRPlayer: ObservableObject {
    static let shared = WebSDRPlayer()
    @Published private(set) var playing = false
    private(set) lazy var webView: WKWebView = {
        let config = WKWebViewConfiguration()
        config.mediaTypesRequiringUserActionForPlayback = []
        return WKWebView(frame: .zero, configuration: config)
    }()
    private var lastHz = 0
    private var lastReload = Date.distantPast
    /// Niewidoczne okno na WebSDR, gdy panel QO-100 jest zamknięty - WebKit wycisza strony bez okna.
    private lazy var parking: NSWindow = {
        let w = NSWindow(contentRect: NSRect(x: -4000, y: -4000, width: 800, height: 600),
                         styleMask: .borderless, backing: .buffered, defer: false)
        w.alphaValue = 0.01
        w.ignoresMouseEvents = true
        w.isReleasedWhenClosed = false
        return w
    }()

    /// Panel QO-100 znika - WebSDR gra dalej w niewidocznym oknie.
    func park() {
        guard playing, webView.superview !== parking.contentView else { return }
        webView.removeFromSuperview()
        webView.frame = parking.contentView?.bounds ?? .zero
        parking.contentView?.addSubview(webView)
        parking.orderBack(nil)
    }

    func start(url: URL, hz: Int) {
        webView.load(URLRequest(url: url))
        lastHz = hz
        lastReload = Date()
        playing = true
    }

    func stop() {
        parking.orderOut(nil)
        webView.stopLoading()
        webView.loadHTMLString("<html><body style='background:#111'></body></html>", baseURL: nil)  // koniec dźwięku
        playing = false
    }

    /// Strojenie za QO-100: funkcja strony WebSDR (bez przeładowania), a gdy jej nie ma - przeładowanie z ?tune=
    /// najwyżej co 3 s.
    func follow(url: URL, hz: Int) {
        guard playing, hz != lastHz else { return }
        lastHz = hz
        let khz = String(format: "%.3f", Double(hz) / 1000)
        let js = "(function(){try{if(typeof setfreqif==='function'){setfreqif('\(khz)');return 'ok';}}catch(e){}return 'no';})()"
        webView.evaluateJavaScript(js) { [weak self] result, _ in
            guard let self, (result as? String) != "ok" else { return }
            Task { @MainActor in
                guard Date().timeIntervalSince(self.lastReload) > 3 else { return }
                self.lastReload = Date()
                self.webView.load(URLRequest(url: url))
            }
        }
    }
}

/// Miejsce na wspólny WebSDR w panelu QO-100.
struct WebSDRView: NSViewRepresentable {
    let url: URL
    let downlink: Int
    let follows: Bool

    func makeNSView(context: Context) -> NSView {
        let container = NSView()
        let web = WebSDRPlayer.shared.webView
        web.removeFromSuperview()
        web.translatesAutoresizingMaskIntoConstraints = true
        web.frame = container.bounds
        web.autoresizingMask = [.width, .height]
        container.addSubview(web)
        return container
    }

    func updateNSView(_ view: NSView, context: Context) {
        let player = WebSDRPlayer.shared
        if player.webView.superview !== view {
            player.webView.removeFromSuperview()
            player.webView.translatesAutoresizingMaskIntoConstraints = true
            view.addSubview(player.webView)
            player.webView.frame = view.bounds
            player.webView.autoresizingMask = [.width, .height]
        }
        if follows { player.follow(url: url, hz: downlink) }
    }

    static func dismantleNSView(_ view: NSView, coordinator: ()) {
        WebSDRPlayer.shared.park()
    }
}

// MARK: - Kółko myszy

private struct ScrollWheelModifier: ViewModifier {
    let action: (CGFloat) -> Void
    func body(content: Content) -> some View {
        content.overlay(ScrollCatcher(action: action))
    }

    private struct ScrollCatcher: NSViewRepresentable {
        let action: (CGFloat) -> Void
        final class CatchView: NSView {
            var action: ((CGFloat) -> Void)?
            override func scrollWheel(with event: NSEvent) {
                let dy = event.scrollingDeltaY
                if abs(dy) > 0.5 { action?(dy) } else { super.scrollWheel(with: event) }
            }
        }
        func makeNSView(context: Context) -> CatchView { let v = CatchView(); v.action = action; return v }
        func updateNSView(_ view: CatchView, context: Context) { view.action = action }
    }
}

extension View {
    fileprivate func qoScrollWheel(_ action: @escaping (CGFloat) -> Void) -> some View {
        modifier(ScrollWheelModifier(action: action))
    }
}

