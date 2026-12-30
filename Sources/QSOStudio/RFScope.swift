import SwiftUI
import AppKit
import Combine
import CoreVideo
import QuartzCore

// MARK: - Źródło skopu RF

/// Skąd skop RF bierze dane widma.
/// - FT-710: wbudowany mostek USB FT4222 (osobno od portu CAT; biblioteki FTDI są wbudowane w aplikację).
/// - Icom: dane widma przez CI-V (komenda 27) na tym samym porcie co CAT - IC-7300, IC-7300MK2, IC-705, IC-9700,
///   IC-7610, IC-905. Najlepiej przy 115200 Bd.
enum RFScopeSource: String, CaseIterable, Identifiable {
    case auto, ft4222, icom
    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return L("Automatycznie (wg aktywnego radia)")
        case .ft4222: return L("FT-710 – USB (FT4222)")
        case .icom: return L("Icom – CI-V (IC-7300, IC-7300MK2, IC-705…)")
        }
    }
}

/// Składanie ramek widma Icom 27 00 z części (IC-7300 przez USB: 11 części - pierwsza z nagłówkiem,
/// kolejne po 50 punktów, razem 475; przez LAN jedna ramka z całością).
/// Nagłówek: tryb (00 środek, 01 stały, 02/03 przewijanie), częstotliwość 1 (środek albo dolna krawędź),
/// częstotliwość 2 (połowa spanu - „±” - albo górna krawędź), poza zakresem (00/01).
struct IcomScopeAssembler {
    struct Frame {
        let amplitudes: [UInt8]   // 0…160 (0xA0)
        let lowHz: Int
        let highHz: Int
        let spanHz: Int
        let centerHz: Int
        let fixedMode: Bool
        let outOfRange: Bool
    }

    private var points: [UInt8] = []
    private var header: (low: Int, high: Int, center: Int, fixed: Bool, outOfRange: Bool)?
    private var expected = 1

    static func bcd(_ byte: UInt8) -> Int { Int(byte >> 4) * 10 + Int(byte & 0x0F) }

    /// Częstotliwość w 5 bajtach BCD, najmłodsze cyfry pierwsze.
    static func frequency(_ bytes: ArraySlice<UInt8>) -> Int {
        var hz = 0, multiplier = 1
        for byte in bytes {
            hz += bcd(byte) * multiplier
            multiplier *= 100
        }
        return hz
    }

    /// `part`: [main/sub, nr części (BCD), liczba części (BCD), dane…]. Zwraca pełną linię widma po ostatniej części.
    mutating func feed(_ part: [UInt8]) -> Frame? {
        guard part.count >= 3, part[0] == 0x00 else { return nil }          // tylko odbiornik główny
        let index = Self.bcd(part[1]), count = Self.bcd(part[2])
        guard count >= 1, index >= 1, index <= count else { return nil }
        if index == 1 {
            points.removeAll(keepingCapacity: true)
            header = nil
            guard part.count >= 15 else { return nil }
            let mode = part[3]
            let f1 = Self.frequency(part[4..<9]), f2 = Self.frequency(part[9..<14])
            let fixed = mode == 0x01 || mode == 0x03
            if fixed {
                header = (min(f1, f2), max(f1, f2), (f1 + f2) / 2, true, part[14] != 0)
            } else {
                header = (max(f1 - f2, 0), f1 + f2, f1, false, part[14] != 0)
            }
            if part.count > 15 { points += part[15...] }
            expected = 2
        } else {
            guard header != nil, index == expected else { header = nil; return nil }   // zgubiona część
            points += part[3...]
            expected += 1
        }
        guard index == count, let header, !points.isEmpty, header.high > header.low else { return nil }
        return Frame(amplitudes: points, lowHz: header.low, highHz: header.high, spanHz: header.high - header.low,
                     centerHz: header.center, fixedMode: header.fixed, outOfRange: header.outOfRange)
    }
}

// MARK: - Kontroler skopu

/// Skop RF: wybór źródła wg aktywnego radia, odbiór ramek (FT4222 albo CI-V) i model wodospadu.
@MainActor
final class RFScopeController: ObservableObject {
    static let shared = RFScopeController()
    /// Skop Icom (CI-V): 600 wierszy, obraz odświeżany z częstotliwością ekranu.
    let icomModel = SpectrumModel(rows: 600)
    /// Skop FT-710 (FT4222): dokładnie jak w FT710Control - 320 wierszy, wiersz waterfalla na każdą ramkę
    /// z radia (ok. 28 na sekundę), uśrednianie 0,6, bez przesuwania historii przy strojeniu.
    let ft710Model = SpectrumModel(rows: 320)
    /// Model aktywnego źródła (widok skopu i suwaki działają na nim).
    @Published private(set) var model: SpectrumModel

    @Published var enabled = UserDefaults.standard.object(forKey: "rfScope.enabled") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(enabled, forKey: "rfScope.enabled")
            if enabled { ft4222Failed = false }
            reconfigure()
        }
    }
    @Published var source = RFScopeSource(rawValue: UserDefaults.standard.string(forKey: "rfScope.source") ?? "") ?? .auto {
        didSet {
            UserDefaults.standard.set(source.rawValue, forKey: "rfScope.source")
            ft4222Failed = false
            reconfigure()
        }
    }

    @Published private(set) var status = L("Wyłączony")
    @Published private(set) var receiving = false
    @Published private(set) var lowHz = 0
    @Published private(set) var highHz = 0
    @Published private(set) var spanHz = 0
    @Published private(set) var fixedMode = false
    /// FT-710 w trybie CURSOR: okno stoi, a VFO przesuwa się po nim.
    @Published private(set) var cursorMode = false
    /// Środek skopu wg radia (w trybie CENTER = częstotliwość VFO, w tej samej chwili co linia widma).
    @Published private(set) var centerHz = 0
    @Published private(set) var outOfRange = false
    @Published private(set) var fps = 0
    @Published private(set) var log: [String] = []
    /// Źródło, z którego skop teraz czyta (nil - żadne).
    @Published private(set) var activeSource: RFScopeSource?
    /// Podpowiedź pod skopem (np. prędkość portu CI-V za mała).
    @Published private(set) var hint = ""

    private weak var rig: RigController?
    private var cancellables: Set<AnyCancellable> = []
    private let reader = FT4222ScopeReader()
    private var ft4222Running = false
    private var ft4222Failed = false
    private weak var icomDriver: IcomDriver?
    private var assembler = IcomScopeAssembler()
    /// Ułamek kolumny z poprzednich przesunięć waterfalla (strojenie małym krokiem nie gubi przesunięcia).
    private var shiftRemainder = 0.0

    /// Prędkość przemiatania skopu w radiu Icom (27 1A): -1 bez zmian, 0 szybko, 1 średnio, 2 wolno.
    /// Wolniej = mniej danych na łączu CI-V, więc szybsze odpowiedzi radia przy strojeniu.
    @Published var icomSweepSpeed = UserDefaults.standard.object(forKey: "rfScope.icomSpeed") as? Int ?? 1 {
        didSet {
            UserDefaults.standard.set(icomSweepSpeed, forKey: "rfScope.icomSpeed")
            if icomSweepSpeed >= 0 { icomDriver?.setScopeSweepSpeed(icomSweepSpeed) }
        }
    }
    private var framesThisSecond = 0
    private let frameMailbox = ScopeFrameMailbox()
    private var secondStart = Date()
    private var lastFrameAt = Date.distantPast
    private var watchdog: Timer?
    private var terminateObserver: NSObjectProtocol?

    private init() {
        model = icomModel
        // wygląd każdego skopu zapamiętany osobno; FT-710 domyślnie jak w FT710Control
        bindSettings(icomModel, prefix: "rfScope.", range: 60, gamma: 1.3, smoothing: 0.3)
        bindSettings(ft710Model, prefix: "rfScope.ft710.", range: 60, gamma: 1.0, smoothing: 0.6)
        // ramki z wątku FT4222 (ok. 28/s) przez skrzynkę: na główny wątek idzie najwyżej jedno zadanie naraz,
        // a gdy nie nadąża - stare ramki są odrzucane. Wcześniej każda ramka była osobnym zadaniem: przy zajętym
        // głównym wątku kolejka rosła bez końca (24 GB pamięci) i program przestawał odpowiadać.
        let mailbox = frameMailbox
        reader.onEvent = { [weak self] event in
            if case .frame = event {
                guard mailbox.put(event) else { return }           // zadanie już czeka - weźmie najnowszą ramkę
                Task { @MainActor in
                    guard let self else { return }
                    for queued in mailbox.take() { self.handleFT4222(queued) }
                }
            } else {
                Task { @MainActor in self?.handleFT4222(event) }
            }
        }
        terminateObserver = NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil,
                                               queue: nil) { [reader = self.reader] _ in
            reader.stopAndWait()
        }
    }

    private func bindSettings(_ m: SpectrumModel, prefix: String, range: Float, gamma: Float, smoothing: Float) {
        let defaults = UserDefaults.standard
        func float(_ key: String) -> Float? { (defaults.object(forKey: prefix + key) as? NSNumber)?.floatValue }
        m.rangeDB = float("range") ?? range
        m.gamma = float("gamma") ?? gamma
        m.smoothing = float("smoothing") ?? smoothing
        m.autoFloor = defaults.object(forKey: prefix + "autoFloor") as? Bool ?? true
        if !m.autoFloor { m.floorDB = float("floor") ?? -110 }
        m.$rangeDB.dropFirst().sink { defaults.set($0, forKey: prefix + "range") }.store(in: &cancellables)
        m.$gamma.dropFirst().sink { defaults.set($0, forKey: prefix + "gamma") }.store(in: &cancellables)
        m.$smoothing.dropFirst().sink { defaults.set($0, forKey: prefix + "smoothing") }.store(in: &cancellables)
        m.$autoFloor.dropFirst().sink { defaults.set($0, forKey: prefix + "autoFloor") }.store(in: &cancellables)
        m.$floorDB.dropFirst().debounce(for: .seconds(1), scheduler: RunLoop.main)
            .sink { defaults.set($0, forKey: prefix + "floor") }.store(in: &cancellables)
    }

    /// Połączenie z kontrolerem radia (raz, przy starcie programu).
    func attach(rig: RigController) {
        guard self.rig == nil else { return }
        self.rig = rig
        rig.$driverChange.removeDuplicates().sink { [weak self] _ in
            Task { @MainActor in self?.reconfigure() }          // po ustawieniu sterownika (didSet)
        }.store(in: &cancellables)
        rig.$selectedID.removeDuplicates().sink { [weak self] _ in
            Task { @MainActor in self?.reconfigure() }
        }.store(in: &cancellables)
        // ramki przestały przychodzić (radio wyłączone, port zamknięty) - status „czekam”
        watchdog = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkStale() }
        }
        reconfigure()
    }

    /// Źródło wynikające z ustawienia i aktywnego radia.
    var effectiveSource: RFScopeSource? {
        guard let profile = rig?.selectedProfile else { return source == .auto ? nil : source }
        switch source {
        case .auto:
            if profile.hasCIVScope { return .icom }
            if profile.hasFT4222Scope { return .ft4222 }
            // Icom przez Hamlib - źródło Icom, żeby status podpowiedział zmianę protokołu
            if profile.proto == .hamlib, ["7300", "705", "9700", "7610", "905"].contains(where: { profile.model.contains($0) }) {
                return .icom
            }
            return nil
        default:
            return source
        }
    }

    /// Ponowna próba po błędzie FT4222 (np. po zainstalowaniu biblioteki).
    func retry() {
        ft4222Failed = false
        reconfigure()
    }

    /// Widoki skopu na ekranie. Bez żadnego radio nie wysyła widma - port CI-V nie jest niepotrzebnie zajęty.
    private var viewers = 0
    func viewAppeared() { viewers += 1; if viewers == 1 { reconfigure() } }
    func viewDisappeared() { viewers = max(viewers - 1, 0); if viewers == 0 { reconfigure() } }

    func reconfigure() {
        let want: RFScopeSource? = enabled && viewers > 0 ? effectiveSource : nil
        let icom = want == .icom ? rig?.activeIcomDriver : nil

        // Icom: odłącz poprzednie radio (inne albo przeparkowane w tle)
        if let current = icomDriver, current !== icom {
            current.setScopeOutput(false)
            current.onScopeData = nil
            icomDriver = nil
        }
        if want != .ft4222, ft4222Running {
            ft4222Running = false
            reader.stop()
        }
        if activeSource != want {
            activeSource = want
            resetView()
            let wanted = want == .ft4222 ? ft710Model : icomModel
            if model !== wanted { model = wanted }
        }
        hint = ""

        switch want {
        case .icom:
            guard let icom else {
                if let profile = rig?.selectedProfile, profile.proto == .hamlib {
                    status = L("Skop Icom wymaga protokołu „Icom CI-V” (przez Hamlib danych widma nie ma)")
                } else {
                    status = L("Połącz radio Icom przez CI-V (IC-7300, IC-7300MK2, IC-705…)")
                }
                return
            }
            if icomDriver !== icom {
                icomDriver = icom
                assembler = IcomScopeAssembler()
                icom.onScopeData = { [weak self] part in self?.ingestIcom(part) }
                icom.setScopeOutput(true)
                if icomSweepSpeed >= 0 { icom.setScopeSweepSpeed(icomSweepSpeed) }
                status = L("Czekam na dane skopu z radia…")
                appendLog(L("Skop przez CI-V: {1}", rig?.selectedProfile?.name ?? "Icom"))
            }
            if let baud = rig?.selectedProfile?.baud, baud < 115_200 {
                hint = L("Port CI-V ma {1} Bd - dla płynnego skopu ustaw 115200 Bd w profilu i w menu radia (CI-V USB Baud Rate).", baud)
            }
        case .ft4222:
            if ft4222Failed { return }                            // błąd zostaje w statusie do „Spróbuj ponownie”
            if !ft4222Running {
                ft4222Running = true
                status = L("Otwieranie FT4222…")
                reader.start()
            }
        case .auto, nil:
            if !enabled { status = L("Wyłączony") }
            else if viewers == 0 { status = L("Skop wstrzymany - otwórz panel Skop RF") }
            else { status = L("Aktywne radio nie ma skopu RF dostępnego dla programu") }
        }
    }

    private func resetView() {
        stopDisplayLink()
        icomModel.clear()
        ft710Model.clear()
        receiving = false
        fps = 0
        lowHz = 0; highHz = 0; spanHz = 0; centerHz = 0
        shiftRemainder = 0
        outOfRange = false
    }

    // MARK: Ramki

    private func ingestIcom(_ part: [UInt8]) {
        guard activeSource == .icom, let frame = assembler.feed(part) else { return }
        if outOfRange != frame.outOfRange { outOfRange = frame.outOfRange }
        // 0…160 -> ok. -130…-20 dB (względnie, jak przy FT-710)
        ingest(line: frame.amplitudes.map { -130 + Float(min($0, 160)) * (110 / 160) },
               low: frame.lowHz, high: frame.highHz, span: frame.spanHz, fixed: frame.fixedMode,
               center: frame.centerHz)
    }

    // MARK: Obraz z częstotliwością ekranu

    /// Odświeżanie obrazu zsynchronizowane z ekranem (CVDisplayLink): linia widma przechodzi płynnie między
    /// ramkami z radia, a waterfall przesuwa się równo - prędkość jak w radiu (Waterfall: szybko…bardzo wolno).
    private var displayLink: CVDisplayLink?
    private let tickGate = TickGate()
    private var lastTick = CACurrentMediaTime()

    /// Wiersze waterfalla na sekundę dla ustawienia „Waterfall” - czas przejścia przez całą wysokość obrazu
    /// (niezależnie od wielkości okna): szybko 2,5 s, średnio 5 s, wolno 10 s, bardzo wolno 20 s.
    private var rowsPerSecond: Double {
        let seconds: Double
        switch DisplaySettings.shared.speed {
        case ...1: seconds = 2.5
        case 2: seconds = 5
        case 3...4: seconds = 10
        default: seconds = 20
        }
        return Double(icomModel.rows) / seconds
    }

    private func startDisplayLink() {
        guard displayLink == nil else { return }
        var link: CVDisplayLink?
        CVDisplayLinkCreateWithActiveCGDisplays(&link)
        guard let link else { return }
        let context = Unmanaged.passUnretained(tickGate).toOpaque()
        CVDisplayLinkSetOutputCallback(link, { (_, _, _, _, _, context) -> CVReturn in
            guard let context else { return kCVReturnSuccess }
            let gate = Unmanaged<TickGate>.fromOpaque(context).takeUnretainedValue()
            gate.fire()                                    // na wątku ekranu - do głównego najwyżej jedna klatka
            return kCVReturnSuccess
        }, context)
        tickGate.onTick = { [weak self] in self?.displayTick() }
        lastTick = CACurrentMediaTime()
        CVDisplayLinkStart(link)
        displayLink = link
    }

    private func stopDisplayLink() {
        guard let link = displayLink else { return }
        CVDisplayLinkStop(link)
        displayLink = nil
    }

    private func displayTick() {
        let now = CACurrentMediaTime()
        guard now - lastTick >= 0.0125 else { return }   // ekrany 120 Hz: obraz najwyżej ok. 60-80 razy na sekundę
        let elapsed = min(now - lastTick, 0.1)
        lastTick = now
        guard receiving, activeSource == .icom else { return }
        icomModel.renderTick(rowsPerSecond: rowsPerSecond, elapsed: elapsed)
    }

    private func ingest(line: [Float], low: Int, high: Int, span: Int, fixed: Bool, center: Int) {
        apply(line: line, low: low, high: high, span: span, fixed: fixed, center: center)
        startDisplayLink()
    }

    private func apply(line: [Float], low: Int, high: Int, span: Int, fixed: Bool, center: Int) {
        if span != spanHz || fixed != fixedMode || highHz <= lowHz {
            icomModel.clear()                                         // stare wiersze nie pasowałyby do nowej osi
            shiftRemainder = 0
        } else if lowHz != low {
            // strojenie w trybie CENTER: historia przesuwa się razem z widmem (jak w radiu), bez skoku
            let hzPerColumn = Double(highHz - lowHz) / Double(icomModel.columns)
            shiftRemainder += Double(lowHz - low) / hzPerColumn
            let whole = Int(shiftRemainder.rounded(.towardZero))
            shiftRemainder -= Double(whole)
            if whole != 0 { icomModel.shift(columns: whole) } else { icomModel.rangeShifted() }
        }
        if centerHz != center { centerHz = center }
        // przypisujemy tylko faktyczne zmiany - każde przypisanie @Published przerysowuje obserwatorów
        if lowHz != low { lowHz = low }
        if highHz != high { highHz = high }
        if spanHz != span { spanHz = span }
        if fixedMode != fixed { fixedMode = fixed }
        if cursorMode { cursorMode = false }
        if !receiving { receiving = true }
        icomModel.receive(line: line)
        lastFrameAt = Date()
        countFrame()
    }

    private func handleFT4222(_ event: FT4222ScopeReader.Event) {
        if case .stopped = event {} else if !ft4222Running { return }   // skop przełączony na inne źródło
        switch event {
        case .opened(let path):
            status = L("Połączono z FT4222, czekam na ramki…")
            appendLog(L("Biblioteka: {1}", path))
            // dlaczego odrzucono wcześniejsze kandydatki (np. wbudowaną w aplikację) - diagnostyka instalacji
            for note in FT4222Library.skippedCandidates.prefix(6) { appendLog(L("Pominięto: {1}", note)) }
            if !path.contains("/Contents/Frameworks/") {
                appendLog(L("Uwaga: skop używa biblioteki spoza aplikacji - wbudowana nie została załadowana (przyczyna wyżej)."))
            }
        case .frame(let frame):
            // dokładnie jak w FT710Control: wiersz waterfalla na każdą ramkę z FT4222 (ok. 28 na sekundę)
            let fixed = frame.mode == .fixed, cursor = frame.mode == .cursor
            // inny span albo tryb - stare wiersze nie pasowałyby do nowej osi
            if frame.spanHz != spanHz || fixed != fixedMode || cursor != cursorMode { ft710Model.clear() }
            if lowHz != frame.lowHz, lowHz != 0 { ft710Model.rangeShifted() }  // strojenie - peak hold od nowa
            if outOfRange { outOfRange = false }
            if lowHz != frame.lowHz { lowHz = frame.lowHz }
            if highHz != frame.highHz { highHz = frame.highHz }
            if spanHz != frame.spanHz { spanHz = frame.spanHz }
            if fixedMode != fixed { fixedMode = fixed }
            if cursorMode != cursor { cursorMode = cursor }
            if centerHz != frame.centerHz { centerHz = frame.centerHz }
            if !receiving { receiving = true }
            // 0…255 -> ok. -130…-20 dB (ta sama skala co w RigControl Web; względna, nie kalibrowana)
            ft710Model.ingest(line: frame.amplitudes.map { -130 + Float($0) * (110 / 255) })
            lastFrameAt = Date()
            countFrame()
        case .log(let message):
            appendLog(message)
        case .recovering(let message):
            appendLog(message)
            status = message
            if receiving { receiving = false }
        case .recovered(let message):
            appendLog(message)
            status = L("Połączono z FT4222, czekam na ramki…")
        case .error(let message):
            ft4222Failed = true
            status = L("Błąd: {1}", message)
            appendLog(message)
        case .stopped:
            ft4222Running = false
            receiving = false
            fps = 0
        }
    }

    private func checkStale() {
        guard receiving, Date().timeIntervalSince(lastFrameAt) > 3 else { return }
        receiving = false
        fps = 0
        status = activeSource == .icom ? L("Czekam na dane skopu z radia…") : L("Połączono z FT4222, czekam na ramki…")
    }

    private func countFrame() {
        framesThisSecond += 1
        let elapsed = Date().timeIntervalSince(secondStart)
        if elapsed >= 1 {
            let measured = Int((Double(framesThisSecond) / elapsed).rounded())
            if measured != fps { fps = measured }
            framesThisSecond = 0
            secondStart = Date()
            let text = L("Odbiór: {1} kl./s", fps)
            if text != status { status = text }
        }
    }

    private func appendLog(_ line: String) {
        let time = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        log.append("\(time)  \(line)")
        if log.count > 20 { log.removeFirst(log.count - 20) }
    }
}

// MARK: - Ustawienia skopu (Konfiguracja → Widmo i wodospad)

struct RFScopeSettingsBox: View {
    @ObservedObject var scope: RFScopeController

    var body: some View {
        GroupBox(L("Skop RF radia")) {
            VStack(alignment: .leading, spacing: 8) {
                Toggle(L("Skop RF włączony"), isOn: $scope.enabled)
                Picker(L("Źródło danych"), selection: $scope.source) {
                    ForEach(RFScopeSource.allCases) { Text($0.title).tag($0) }
                }
                .frame(maxWidth: 460)
                Picker(L("Prędkość skopu w radiu Icom"), selection: $scope.icomSweepSpeed) {
                    Text(L("bez zmian (jak w radiu)")).tag(-1)
                    Text(L("szybko")).tag(0)
                    Text(L("średnio")).tag(1)
                    Text(L("wolno")).tag(2)
                }
                .frame(maxWidth: 460)
                ScopeStatusText(scope: scope)
                Text(L("FT-710: skop przez wbudowany układ USB FT4222 (sterowniki FTDI są w aplikacji), ustawienia i obraz jak w FT710Control; w radiu SCU-LAN10 = ON."))
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Text(L("Icom IC-7300 / IC-7300MK2 / IC-705 / IC-9700 / IC-7610 / IC-905: dane widma przez CI-V na porcie CAT (protokół „Icom CI-V”, nie Hamlib), najlepiej 115200 Bd. Span i tryb (środek / stały) ustawia się w radiu."))
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Widok skopu

/// Panel skopu: widok dla modelu aktywnego źródła (FT-710 i Icom mają osobne modele i ustawienia).
struct RFScopePanel: View {
    @ObservedObject var scope: RFScopeController
    @ObservedObject var rig: RigController
    var cluster: DXClusterClient? = nil
    var pota: POTAManager? = nil
    var onSpot: ((DXSpot) -> Void)? = nil
    var onPOTA: ((POTASpot) -> Void)? = nil
    var listeningFilter: ListeningFilterState? = nil

    var body: some View {
        RFScopeView(scope: scope, model: scope.model, rig: rig, cluster: cluster, pota: pota,
                    onSpot: onSpot, onPOTA: onPOTA, listeningFilter: listeningFilter)
    }
}

/// Skop RF radia: linia widma, wodospad, oś w MHz, znacznik VFO, spoty, strojenie kliknięciem i kółkiem.
struct RFScopeView: View {
    @ObservedObject var scope: RFScopeController
    @ObservedObject var model: SpectrumModel
    @ObservedObject var rig: RigController
    var cluster: DXClusterClient? = nil
    var pota: POTAManager? = nil
    var onSpot: ((DXSpot) -> Void)? = nil
    var onPOTA: ((POTASpot) -> Void)? = nil
    var listeningFilter: ListeningFilterState? = nil

    @State private var hoverX: CGFloat?
    @State private var dragLastX: CGFloat = 0
    @State private var panTarget: Int?
    @State private var lastPanSend = Date.distantPast
    @State private var lastPanInput = Date.distantPast
    @State private var wheelAccumulator: CGFloat = 0
    @State private var showLog = false
    @AppStorage("rfScope.step") private var stepHz = 500
    @ObservedObject private var look = DisplaySettings.shared

    private var vfoHz: Int { rig.activeFreq }
    /// Znacznik VFO: w trybie CENTER środek z ramki skopu (ta sama chwila co widmo - znacznik nie „pływa”, gdy
    /// odczyt częstotliwości przez CAT przychodzi później niż widmo), w trybie stałym - częstotliwość z CAT.
    private var markerHz: Int { !scope.fixedMode && scope.centerHz > 0 ? scope.centerHz : vfoHz }
    /// Ostatni cel strojenia kółkiem - kolejne „ząbki” liczą się od niego, nie od odczytu z radia, który
    /// przychodzi z opóźnieniem (inaczej strojenie cofało się i skakało).
    @State private var wheelTarget: Int?
    @State private var lastWheelInput = Date.distantPast
    private var modeName: String { rig.modeName }
    private var canTune: Bool { rig.isConnected }
    private func traceHeight(_ total: CGFloat) -> CGFloat { total * CGFloat(look.spectrumFraction) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            controls
            display
            bandStrip
            axis
            footer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear { scope.viewAppeared() }
        .onDisappear { scope.viewDisappeared() }
    }

    // MARK: Sterowanie

    private var controls: some View {
        WrapLayout(spacing: 10, lineSpacing: 6) {
            Toggle(L("Włączony"), isOn: $scope.enabled).fixedSize()
            ScopeStatusText(scope: scope).frame(minWidth: 140, maxWidth: 300)
            if scope.spanHz > 0 {
                Text(verbatim: "span \(spanText(scope.spanHz)) · \(scope.fixedMode ? "FIX" : scope.cursorMode ? "CURSOR" : "CENTER")"
                     + (scope.outOfRange ? " · " + L("poza zakresem") : ""))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(scope.outOfRange ? Theme.warn : .primary)
                    .fixedSize()
            }
            HStack(spacing: 4) {
                Toggle("Auto", isOn: $model.autoFloor).font(.caption).fixedSize()
                    .help(L("Poziom tła (szumu) dobierany automatycznie - wyłącz, żeby ustawić suwakiem „Tło”"))
                Text(L("Tło")).font(.caption).fixedSize()
                Slider(value: $model.floorDB, in: -140 ... -40).frame(width: 80)
                    .disabled(model.autoFloor)
                    .help(L("Poziom, który jest czarny - w prawo: ciemniejsze tło (mniej szumu)"))
            }
            HStack(spacing: 4) {
                Text(L("Kontrast")).font(.caption).fixedSize()
                // w prawo = większy kontrast = mniejszy zakres dB od tła do bieli
                Slider(value: Binding(get: { 120 - model.rangeDB }, set: { model.rangeDB = 120 - $0 }),
                       in: 20...100).frame(width: 80)
                    .help(L("Zakres od tła do najjaśniejszego koloru: {1} dB. W prawo - mocniejsze kolory słabych sygnałów.", Int(model.rangeDB)))
            }
            HStack(spacing: 4) {
                Text(L("Gamma")).font(.caption).fixedSize()
                Slider(value: $model.gamma, in: 0.5...2.5).frame(width: 70)
                    .help(L("Krzywa jasności waterfalla: w lewo - słabe sygnały jaśniejsze, w prawo - szum ciemniejszy, a silne sygnały wyraźniej odcięte od tła."))
            }
            HStack(spacing: 4) {
                Text(L("Wygładzanie")).font(.caption).fixedSize()
                Slider(value: $model.smoothing, in: 0...0.9).frame(width: 70)
                    .help(L("Uśrednianie linii widma w czasie: w prawo - spokojniejsza linia, w lewo - szybsza reakcja. Waterfall zawsze bez wygładzania - ostry jak w radiu."))
            }
            // Picker w WrapLayout bez stałej szerokości zwija się do samej strzałki - etykieta osobno,
            // lista o stałej szerokości.
            HStack(spacing: 4) {
                Text(verbatim: "Waterfall").font(.caption).fixedSize()
                Picker("Waterfall", selection: $look.speed) {
                    ForEach(DisplaySettings.speeds.indices, id: \.self) { index in
                        let option = DisplaySettings.speeds[index]
                        Text(L(option.name)).tag(option.value)
                    }
                }
                .labelsHidden()
                .frame(width: 120)
            }
            .help(L("Prędkość przesuwu waterfalla - jak w radiu"))
            HStack(spacing: 4) {
                Text(L("Krok")).font(.caption).fixedSize()
                Picker(L("Krok"), selection: $stepHz) {
                    ForEach([10, 50, 100, 500, 1_000, 5_000], id: \.self) { step in
                        Text(verbatim: step >= 1_000 ? "\(step / 1_000) kHz" : "\(step) Hz").tag(step)
                    }
                }
                .labelsHidden()
                .frame(width: 90)
            }
            .help(L("Krok strojenia kółkiem myszy nad skopem"))
            Picker("", selection: $look.mode) {
                Text(verbatim: "2D").tag(WaterfallMode.flat)
                Text(verbatim: "3D").tag(WaterfallMode.threeD)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 80)
            .help(L("Widok: 2D - waterfall, 3D - perspektywa (to samo co w Konfiguracji → Widmo i wodospad)"))
            if look.mode == .threeD {
                // pochylenie widoku 3D od razu na pasku (0 % - bez zbiegania się linii do środka)
                Slider(value: $look.tilt3D, in: 0...0.7).frame(width: 70)
                    .help(L("Perspektywa widoku 3D: w lewo - linie równoległe, bez pochylenia; w prawo - mocniejsze zbieganie do środka"))
            }
            if scope.activeSource == .icom {
                HStack(spacing: 4) {
                    Text(L("Radio")).font(.caption).fixedSize()
                    Picker(L("Radio"), selection: $scope.icomSweepSpeed) {
                        Text(L("szybko")).tag(0)
                        Text(L("średnio")).tag(1)
                        Text(L("wolno")).tag(2)
                    }
                    .labelsHidden()
                    .frame(width: 100)
                }
                .help(L("Prędkość przemiatania skopu w radiu (SPEED). Szybko - najpłynniejszy obraz, ale łącze CI-V jest zapchane widmem i radio wolniej odpowiada na strojenie; średnio - zwykle najlepszy kompromis."))
            }
            Button(showLog ? L("Ukryj log") : "Log") { showLog.toggle() }.fixedSize()
        }
        .controlSize(.small)
    }

    // MARK: Obraz

    private var display: some View {
        GeometryReader { geo in
            let size = geo.size
            ScopeRenderView(frames: model.frames, traceHeight: traceHeight(size.height),
                            color: look.traceNSColor, display: look)
                .frame(width: size.width, height: size.height)
                .overlay(gridCanvas)
                .overlay {
                    if let listeningFilter {
                        ScopePassbandOverlay(filter: listeningFilter, vfoHz: vfoHz, modeName: modeName,
                                             cwPitchHz: 700, lowHz: lowHz, highHz: highHz)
                    }
                }
                // uchwyt podziału pod tabliczkami spotów - wcześniej leżał nad nimi i przejmował kliknięcia
                // (tabliczka pokazywała podpowiedź uchwytu, a kliknięcie nie stroiło radia)
                .overlay(alignment: .topLeading) {
                    if look.mode == .flat { splitHandle(height: size.height) }
                }
                .overlay(alignment: .top) {
                    if let cluster, let pota {
                        RFScopeSpotMarks(cluster: cluster, pota: pota, lowHz: lowHz, highHz: highHz, canTune: canTune,
                                         onSpot: { onSpot?($0) }, onPOTA: { onPOTA?($0) })
                            .frame(height: look.mode == .threeD ? max(60, size.height * 0.25) : traceHeight(size.height))
                    }
                }
                .overlay(alignment: .topLeading) { cursor(in: size) }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let point): hoverX = point.x
                    case .ended: hoverX = nil
                    }
                }
                .onTapGesture(coordinateSpace: .local) { location in
                    guard canTune, let hz = frequency(atX: location.x, width: size.width) else { return }
                    rig.tune(hz: rounded(hz), mode: nil)
                }
                .gesture(DragGesture(minimumDistance: 5).onChanged { drag in
                    pan(points: drag.translation.width - dragLastX, width: size.width)
                    dragLastX = drag.translation.width
                }.onEnded { _ in
                    dragLastX = 0
                    finishPan()
                })
                .background(ScopeScrollCatcher { dx, dy, precise in
                    scroll(dx: dx, dy: dy, precise: precise, width: size.width)
                })
        }
        .frame(minHeight: 160, maxHeight: .infinity)
        .background(Color.black)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .darkSurface()
    }

    // MARK: Podział widmo / waterfall

    @State private var splitDragStart: Double?

    /// Linia między widmem a waterfallem (widok 2D): przeciągnięcie zmienia proporcję (jak suwak w Konfiguracji →
    /// Ekran), dwuklik - domyślne 30%.
    private func splitHandle(height: CGFloat) -> some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 10)
            .contentShape(Rectangle())
            .offset(y: max(traceHeight(height) - 5, 34))           // nie na wierszach tabliczek spotów
            .onHover { inside in
                if inside { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
            }
            .onTapGesture(count: 2) { look.spectrumFraction = 0.3 }
            .highPriorityGesture(DragGesture(minimumDistance: 1).onChanged { drag in
                let start = splitDragStart ?? look.spectrumFraction
                if splitDragStart == nil { splitDragStart = start }
                guard height > 0 else { return }
                let next = min(max(start + Double(drag.translation.height / height), 0.1), 0.75)
                if abs(next - look.spectrumFraction) > 0.002 { look.spectrumFraction = next }
            }.onEnded { _ in
                splitDragStart = nil
            })
            .help(L("Przeciągnij, aby zmienić wysokość widma względem waterfalla; dwuklik - domyślnie"))
    }

    // MARK: Przewijanie i strojenie

    /// Przesunięcie widma o `points` punktów. W trybie CENTER radio trzyma VFO w środku - przewinięcie = strojenie.
    private func pan(points: CGFloat, width: CGFloat) {
        guard canTune, width > 0, highHz > lowHz else { return }
        let hzPerPoint = Double(highHz - lowHz) / Double(width)
        let continuing = panTarget != nil && Date().timeIntervalSince(lastPanInput) < 0.8
        let base = continuing ? (panTarget ?? markerHz) : markerHz
        let target = base - Int((Double(points) * hzPerPoint).rounded())
        panTarget = target
        lastPanInput = Date()
        if Date().timeIntervalSince(lastPanSend) > 0.05 {             // najwyżej 20 komend CAT na sekundę
            lastPanSend = Date()
            rig.tune(hz: (target / 10) * 10, mode: nil)
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                guard let pending = panTarget, Date().timeIntervalSince(lastPanSend) >= 0.05 else { return }
                lastPanSend = Date()
                rig.tune(hz: (pending / 10) * 10, mode: nil)
            }
        }
    }

    private func finishPan() {
        if let target = panTarget { rig.tune(hz: (target / 10) * 10, mode: nil) }
        panTarget = nil
    }

    private func scroll(dx: CGFloat, dy: CGFloat, precise: Bool, width: CGFloat) {
        guard canTune else { return }
        if abs(dx) > abs(dy) {
            pan(points: precise ? dx : (dx > 0 ? width / 20 : -width / 20), width: width)
            return
        }
        guard dy != 0 else { return }
        var steps = 0
        if precise {
            wheelAccumulator += dy
            steps = Int(wheelAccumulator / 12)
            wheelAccumulator -= CGFloat(steps) * 12
        } else {
            steps = dy > 0 ? 1 : -1
        }
        guard steps != 0 else { return }
        let step = max(stepHz, 1)
        let continuing = wheelTarget != nil && Date().timeIntervalSince(lastWheelInput) < 0.8
        let base = continuing ? (wheelTarget ?? vfoHz) : (vfoHz / step) * step
        let target = base + steps * step
        wheelTarget = target
        lastWheelInput = Date()
        rig.tune(hz: target, mode: nil)
    }

    // MARK: Siatka, kursor, oś

    private var gridCanvas: some View {
        Canvas { context, size in
            for hz in ticks {
                guard let x = xPosition(of: hz, width: size.width) else { continue }
                var p = Path()
                p.move(to: CGPoint(x: x, y: 0))
                p.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(p, with: .color(.white.opacity(0.15)), lineWidth: 1)
            }
            if look.mode == .flat {
                let y = traceHeight(size.height)
                var separator = Path()
                separator.move(to: CGPoint(x: 0, y: y))
                separator.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(separator, with: .color(.white.opacity(0.25)), lineWidth: 1)
            }
            if let x = xPosition(of: markerHz, width: size.width) {
                var marker = Path()
                marker.move(to: CGPoint(x: x, y: 0))
                marker.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(marker, with: .color(.red.opacity(0.85)), lineWidth: 1.5)
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func cursor(in size: CGSize) -> some View {
        if let x = hoverX, let hz = frequency(atX: x, width: size.width) {
            ZStack(alignment: .topLeading) {
                Rectangle().fill(Color.white.opacity(0.7)).frame(width: 1, height: size.height).offset(x: x)
                Text(verbatim: formatFrequency(rounded(hz)) + (canTune ? L("  (kliknij, aby dostroić)") : ""))
                    .font(.system(size: 11, design: .monospaced))
                    .padding(.horizontal, 5).padding(.vertical, 2)
                    .background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 4))
                    .foregroundStyle(.white)
                    .offset(x: x + 260 > size.width ? x - 260 : x + 6, y: 4)
            }
            .allowsHitTesting(false)
        }
    }

    /// Pasek planu pasma (IARU R1, jak na bandmapie) pod obrazem.
    @ViewBuilder
    private var bandStrip: some View {
        if look.bandPlan, highHz > lowHz, let band = Bands.name(for: (lowHz + highHz) / 2) {
            let segments = BandGuide.segments(for: band).filter { $0.high > lowHz && $0.low < highHz }
            Canvas { context, size in
                for segment in segments {
                    guard let a = xPosition(of: max(segment.low, lowHz), width: size.width),
                          let b = xPosition(of: min(segment.high, highHz), width: size.width) else { continue }
                    let rect = CGRect(x: a, y: 0, width: max(b - a, 1), height: size.height)
                    context.fill(Path(rect), with: .color(segment.kind.color.opacity(0.55)))
                    if b - a > 34 {
                        context.draw(Text(segment.label).font(.system(size: 9, weight: .semibold)).foregroundColor(.black),
                                     at: CGPoint(x: (a + b) / 2, y: size.height / 2))
                    }
                }
            }
            .frame(height: 12)
            .clipShape(RoundedRectangle(cornerRadius: 2))
        }
    }

    private var axis: some View {
        GeometryReader { geo in
            ForEach(ticks, id: \.self) { hz in
                if let x = xPosition(of: hz, width: geo.size.width) {
                    Text(verbatim: tickLabel(hz))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .fixedSize()
                        .position(x: min(max(x, 24), geo.size.width - 24), y: 6)
                }
            }
        }
        .frame(height: 12)
    }

    @ViewBuilder
    private var footer: some View {
        if showLog {
            VStack(alignment: .leading, spacing: 1) {
                ForEach(Array(scope.log.enumerated()), id: \.offset) { _, line in
                    Text(verbatim: line).font(.system(size: 11, design: .monospaced))
                }
            }
            .textSelection(.enabled)
        } else if !scope.hint.isEmpty {
            Text(scope.hint).font(.caption).foregroundStyle(Theme.warn)
        } else if !scope.receiving {
            Text(scope.activeSource == .ft4222
                 ? L("FT-710: kabel USB i SCU-LAN10 = ON w radiu. Span i tryb ustawia się w radiu.")
                 : L("IC-7300 / IC-7300MK2: protokół „Icom CI-V”, 115200 Bd. Span i tryb (środek / stały) ustawia się w radiu."))
                .font(.caption).foregroundStyle(.secondary)
        } else {
            Text(L("Czerwona linia: VFO. Kliknij, żeby dostroić; kółko - strojenie krokiem, przeciągnij albo przewiń w bok - przesuwanie."))
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: Przeliczenia

    private var lowHz: Int { scope.lowHz }
    private var highHz: Int { scope.highHz }

    private func xPosition(of hz: Int, width: CGFloat) -> CGFloat? {
        guard highHz > lowHz, hz >= lowHz, hz <= highHz else { return nil }
        return width * CGFloat(Double(hz - lowHz) / Double(highHz - lowHz))
    }

    private func frequency(atX x: CGFloat, width: CGFloat) -> Int? {
        guard highHz > lowHz, width > 0 else { return nil }
        let t = Double(min(max(x / width, 0), 1))
        return lowHz + Int((t * Double(highHz - lowHz)).rounded())
    }

    private func rounded(_ hz: Int) -> Int { (hz + 5) / 10 * 10 }

    private var tickStep: Int {
        switch scope.spanHz {
        case ..<1_500: return 200
        case ..<3_000: return 500
        case ..<7_000: return 1_000
        case ..<15_000: return 2_000
        case ..<30_000: return 5_000
        case ..<70_000: return 10_000
        case ..<150_000: return 20_000
        case ..<300_000: return 50_000
        case ..<700_000: return 100_000
        default: return 200_000
        }
    }

    private var ticks: [Int] {
        guard highHz > lowHz else { return [] }
        let step = tickStep
        let first = (lowHz + step - 1) / step * step
        return Array(stride(from: first, through: highHz, by: step))
    }

    private func tickLabel(_ hz: Int) -> String {
        tickStep < 1_000 ? String(format: "%.4f", Double(hz) / 1e6) : String(format: "%.3f", Double(hz) / 1e6)
    }

    private func spanText(_ hz: Int) -> String {
        hz >= 1_000_000 ? "\(hz / 1_000_000) MHz" : "\(hz / 1_000) kHz"
    }
}

/// Znaki z DX Cluster i POTA nad linią widma - kliknięcie stroi radio.
struct RFScopeSpotMarks: View {
    @ObservedObject var cluster: DXClusterClient
    @ObservedObject var pota: POTAManager
    @AppStorage("scope.showCluster") private var showCluster = true
    @AppStorage("scope.showPOTA") private var showPOTA = true
    let lowHz: Int
    let highHz: Int
    let canTune: Bool
    let onSpot: (DXSpot) -> Void
    let onPOTA: (POTASpot) -> Void

    private struct Mark: Identifiable {
        let id: String
        let call: String
        let hz: Int
        let isPOTA: Bool
        let tooltip: String
        let action: () -> Void
    }

    private struct Placed: Identifiable {
        let mark: Mark
        let x: CGFloat
        let labelX: CGFloat
        let width: CGFloat
        let row: Int
        var id: String { mark.id }
    }

    private var marks: [Mark] {
        var byCall: [String: Mark] = [:]
        if showCluster {
            for spot in cluster.scopeSpots(lowHz: lowHz, highHz: highHz) {
                byCall[spot.call] = Mark(id: "c-" + spot.id.uuidString, call: spot.call, hz: spot.frequencyHz, isPOTA: false,
                                         tooltip: "\(spot.call)  \(spot.kHzText) kHz  \(spot.digiMode ?? spot.mode.rawValue)  \(spot.comment)  (\(spot.spotter), \(spot.timeUTC))",
                                         action: { onSpot(spot) })
            }
        }
        if showPOTA {
            for spot in pota.spots where spot.endedAt == nil && spot.frequencyHz >= lowHz && spot.frequencyHz <= highHz {
                byCall[spot.activator] = Mark(id: "p-" + spot.id, call: spot.activator, hz: spot.frequencyHz, isPOTA: true,
                                              tooltip: "POTA \(spot.reference) \(spot.parkName)\n\(spot.activator)  \(String(format: "%.1f", spot.frequencyKHz)) kHz  \(spot.mode)",
                                              action: { onPOTA(spot) })
            }
        }
        return byCall.values.sorted { $0.hz < $1.hz }
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let placed = layout(width: width)
            ZStack(alignment: .topLeading) {
                ForEach(placed) { item in
                    Path { p in
                        p.move(to: CGPoint(x: item.x, y: CGFloat(item.row) * 15 + 13))
                        p.addLine(to: CGPoint(x: item.x, y: geo.size.height))
                    }
                    .stroke(item.mark.isPOTA ? Color.green.opacity(0.7) : Theme.header.opacity(0.45), lineWidth: 1)
                    .allowsHitTesting(false)
                    ScopeSpotLabel(call: item.mark.call, isPOTA: item.mark.isPOTA, width: item.width,
                                   tooltip: item.mark.tooltip, enabled: canTune, action: item.mark.action)
                        .offset(x: item.labelX, y: CGFloat(item.row) * 15)
                }
            }
        }
    }

    private func layout(width: CGFloat) -> [Placed] {
        guard width > 20, highHz > lowHz else { return [] }
        var rowEnds = [CGFloat](repeating: -.infinity, count: 4)
        var result: [Placed] = []
        for mark in marks {
            let x = width * CGFloat(Double(mark.hz - lowHz) / Double(highHz - lowHz))
            let w = CGFloat(mark.call.count) * 6.6 + 8
            let labelX = min(max(x - w / 2, 0), max(width - w, 0))
            let row = rowEnds.firstIndex { $0 + 3 <= labelX } ?? rowEnds.indices.min { rowEnds[$0] < rowEnds[$1] } ?? 0
            rowEnds[row] = labelX + w
            result.append(Placed(mark: mark, x: x, labelX: labelX, width: w, row: row))
        }
        return result
    }
}

/// Tabliczka spotu nad widmem: cała tabliczka klikalna (nie tylko litery), nad nią kursor łapki i podświetlenie -
/// widać, że kliknięcie trafi w spot, a nie w widmo (strojenie na częstotliwość pod kursorem).
private struct ScopeSpotLabel: View {
    let call: String
    let isPOTA: Bool
    let width: CGFloat
    let tooltip: String
    let enabled: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        let base = isPOTA ? Color.green : Theme.header
        Text(verbatim: call)
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .foregroundStyle(.black)
            .padding(.horizontal, 3)
            .frame(width: width, height: 13)
            .background(hovering ? Color.white : base.opacity(0.92), in: RoundedRectangle(cornerRadius: 3))
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(hovering ? base : .clear, lineWidth: 1.5))
            .contentShape(Rectangle())                         // cała tabliczka, także odstępy między literami
            .help(tooltip)
            // kursor łapki ustawiany przy każdym ruchu myszy - widok skopu pod spodem (NSView z obszarem śledzenia)
            // przestawiał kursor z powrotem na strzałkę, więc jednorazowe push() nie wystarczało
            .onContinuousHover { phase in
                switch phase {
                case .active:
                    guard enabled else { return }
                    if !hovering { hovering = true }
                    NSCursor.pointingHand.set()
                case .ended:
                    if hovering { hovering = false; NSCursor.arrow.set() }
                }
            }
            .onDisappear { if hovering { hovering = false; NSCursor.arrow.set() } }
            .highPriorityGesture(TapGesture().onEnded { if enabled { action() } })   // pierwszeństwo przed strojeniem skopu
    }
}

/// Kółko myszy i gładzik nad skopem: (dx, dy, czy precyzyjne - gładzik). Kliknięcia przechodzą dalej.
struct ScopeScrollCatcher: NSViewRepresentable {
    let onScroll: (CGFloat, CGFloat, Bool) -> Void

    func makeNSView(context: Context) -> CatcherView {
        let view = CatcherView()
        view.onScroll = onScroll
        return view
    }

    func updateNSView(_ view: CatcherView, context: Context) { view.onScroll = onScroll }

    final class CatcherView: NSView {
        var onScroll: ((CGFloat, CGFloat, Bool) -> Void)?
        private var monitor: Any?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                guard let self, let window = self.window, event.window === window else { return event }
                let point = self.convert(event.locationInWindow, from: nil)
                guard self.bounds.contains(point) else { return event }
                self.onScroll?(event.scrollingDeltaX, event.scrollingDeltaY, event.hasPreciseScrollingDeltas)
                return nil
            }
        }

        deinit { if let monitor { NSEvent.removeMonitor(monitor) } }
    }
}

/// Stan skopu (obserwuje tylko skop).
struct ScopeStatusText: View {
    @ObservedObject var scope: RFScopeController

    var body: some View {
        Text(Lr(scope.status))
            .font(.caption)
            .foregroundStyle(isErrorStatus(scope.status) ? .red : .secondary)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .leading)
            .help(Lr(scope.status))
    }
}

/// Filtr odsłuchu na skopie RF: żółte pasmo (to, co słychać) i czerwone wycięcia.
struct ScopePassbandOverlay: View {
    @ObservedObject var filter: ListeningFilterState
    let vfoHz: Int
    let modeName: String
    let cwPitchHz: Double
    let lowHz: Int
    let highHz: Int

    var body: some View {
        Canvas { context, size in
            guard highHz > lowHz else { return }
            func x(_ audio: Double) -> CGFloat? {
                guard let rf = ListeningFilterState.rfHz(audioHz: audio, vfoHz: vfoHz, mode: modeName, cwPitch: cwPitchHz)
                else { return nil }
                return size.width * CGFloat(Double(rf - lowHz) / Double(highHz - lowHz))
            }
            if filter.enabled, let a = x(filter.low), let b = x(filter.high) {
                let left = min(a, b), right = max(a, b)
                context.fill(Path(CGRect(x: left, y: 0, width: max(right - left, 1), height: size.height)),
                             with: .color(.yellow.opacity(0.10)))
                for edge in [left, right] {
                    var line = Path()
                    line.move(to: CGPoint(x: edge, y: 0))
                    line.addLine(to: CGPoint(x: edge, y: size.height))
                    context.stroke(line, with: .color(.yellow.opacity(0.75)), lineWidth: 1)
                }
            }
            for hz in filter.notches {
                guard let nx = x(hz) else { continue }
                var line = Path()
                line.move(to: CGPoint(x: nx, y: 0))
                line.addLine(to: CGPoint(x: nx, y: size.height))
                context.stroke(line, with: .color(.red.opacity(0.85)), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
        }
        .allowsHitTesting(false)
    }
}

/// Klatki ekranu z wątku CVDisplayLink do głównego wątku - najwyżej jedna czekająca (gdy główny wątek
/// jest zajęty, klatki nie gromadzą się w kolejce, tylko kolejna zaczyna od bieżącego czasu).
final class TickGate: @unchecked Sendable {
    private let lock = NSLock()
    private var queued = false
    /// Wywoływane na głównym wątku (ustawiane raz, przed startem CVDisplayLink).
    var onTick: (@MainActor @Sendable () -> Void)?

    func fire() {
        lock.lock()
        if queued { lock.unlock(); return }
        queued = true
        lock.unlock()
        let tick = onTick
        Task { @MainActor in
            self.release()
            tick?()
        }
    }

    private func release() {
        lock.lock()
        queued = false
        lock.unlock()
    }
}


/// Najnowsze ramki skopu FT4222 czekające na główny wątek (najwyżej 2; starsze odrzucane).
/// `put` zwraca true, gdy trzeba zaplanować zadanie odbioru (żadne jeszcze nie czeka).
final class ScopeFrameMailbox: @unchecked Sendable {
    private let lock = NSLock()
    private var pending: [FT4222ScopeReader.Event] = []
    private var scheduled = false

    func put(_ event: FT4222ScopeReader.Event) -> Bool {
        lock.lock(); defer { lock.unlock() }
        pending.append(event)
        if pending.count > 2 { pending.removeFirst(pending.count - 2) }
        if scheduled { return false }
        scheduled = true
        return true
    }

    func take() -> [FT4222ScopeReader.Event] {
        lock.lock(); defer { lock.unlock() }
        let events = pending
        pending.removeAll()
        scheduled = false
        return events
    }
}
