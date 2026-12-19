import Foundation
import Network

// MARK: - QO-100 WB (DATV): widmo z monitora BATC, wykryte sygnały, strojenie MiniTiounera

/// Transponder szerokopasmowy QO-100 (DVB-S2). Widmo przychodzi z monitora BATC / AMSAT-UK w Goonhilly
/// (wss://eshail.batc.org.uk/wb/fft: kolejne ramki binarne, 922 wartości UInt16 LE od 10490,5 do 10499,5 MHz).
/// Sygnały są wykrywane jak w QO-100 WB Quick Tune (M0DTS): próg na uśrednionym widmie, szerokość → prędkość
/// symbolowa. Kliknięcie sygnału wysyła polecenie UDP do MiniTiounera / WinterHilla i ustawia częstotliwość do dziennika.
@MainActor
final class QO100WBMonitor: ObservableObject {
    static let shared = QO100WBMonitor()

    nonisolated static let spanLow = 10_490_500_000
    nonisolated static let spanHigh = 10_499_500_000
    static let feedURL = URL(string: "wss://eshail.batc.org.uk/wb/fft")!
    nonisolated static let beacon = 10_491_500_000

    struct Signal: Identifiable, Equatable {
        var id: Int { downlink / 10_000 }
        let downlink: Int            // Hz
        let symbolRate: Int          // kS/s
        let level: Double            // 0...1 (skala monitora)
        let startFraction: Double    // początek i koniec na osi widma (0...1)
        let endFraction: Double
        var isBeacon: Bool { abs(downlink - QO100WBMonitor.beacon) < 300_000 && symbolRate >= 1000 }
        var uplink: Int { downlink - QO100Station.translation }
    }

    /// Kanał z planu pasma BATC V3 (luty 2021).
    struct Channel: Identifiable {
        var id: String { "\(kind)-\(downlink)" }
        enum Kind: String { case beacon, wide, narrow, veryNarrow }
        let kind: Kind
        let downlink: Int
        let rates: String
    }

    static let channels: [Channel] = {
        var list = [Channel(kind: .beacon, downlink: beacon, rates: "1500 kS")]
        for mhz in [10_493.25, 10_494.75, 10_496.25] {
            list.append(Channel(kind: .wide, downlink: Int(mhz * 1e6), rates: "1000/1500 kS"))
        }
        for i in 0..<14 {                                               // 10492,75 ... 10499,25 co 0,5 MHz
            list.append(Channel(kind: .narrow, downlink: 10_492_750_000 + i * 500_000,
                                rates: i < 9 ? "500/333/250 kS" : "333/250 kS"))
        }
        for i in 0..<27 {                                               // co 0,25 MHz
            list.append(Channel(kind: .veryNarrow, downlink: 10_492_750_000 + i * 250_000, rates: "125/66/33 kS"))
        }
        return list
    }()

    @Published private(set) var fft: [UInt16] = []
    @Published private(set) var signals: [Signal] = []
    @Published private(set) var status = ""
    @Published private(set) var live = false { didSet { if live != oldValue { AppLog.info("QO-100 WB", live ? "widmo BATC na żywo" : "widmo BATC zatrzymane") } } }
    /// Wybrany sygnał (do dziennika i tunera).
    @Published var downlink: Int { didSet { d.set(downlink, forKey: "qo100wb.downlink") } }
    @Published var symbolRate: Int { didSet { d.set(symbolRate, forKey: "qo100wb.sr") } }

    // MiniTiouner / WinterHill (UDP)
    @Published var tunerEnabled: Bool { didSet { d.set(tunerEnabled, forKey: "qo100wb.tuner") } }
    @Published var tunerKind: TunerKind {
        didSet {
            d.set(tunerKind.rawValue, forKey: "qo100wb.tunerKind")
            // domyślne porty (jak w QO-100 WB Quick Tune): MiniTioune 6789, WinterHill 9921 - tylko gdy nie zmieniony ręcznie
            if TunerKind.allCases.map(\.defaultPort).contains(tunerPort) { tunerPort = tunerKind.defaultPort }
        }
    }
    @Published var tunerHost: String { didSet { d.set(tunerHost, forKey: "qo100wb.host") } }
    @Published var tunerPort: Int { didSet { d.set(tunerPort, forKey: "qo100wb.port") } }
    @Published var tunerSocket: String { didSet { d.set(tunerSocket, forKey: "qo100wb.socket") } }   // FPlug A/B
    @Published private(set) var tunerMessage = ""

    enum TunerKind: String, CaseIterable, Identifiable {
        case minitioune, winterhill
        var id: String { rawValue }
        var title: String { self == .minitioune ? "MiniTioune" : "WinterHill" }
        var defaultPort: Int { self == .minitioune ? 6789 : 9921 }
    }

    private let d = UserDefaults.standard
    private var task: URLSessionWebSocketTask?
    private var users = 0
    private var lastPublish = Date.distantPast
    private var smoothed: [Double] = []
    private var retry: Task<Void, Never>?

    private init() {
        downlink = d.object(forKey: "qo100wb.downlink") as? Int ?? 10_499_250_000
        symbolRate = d.object(forKey: "qo100wb.sr") as? Int ?? 333
        tunerEnabled = d.bool(forKey: "qo100wb.tuner")
        tunerKind = TunerKind(rawValue: d.string(forKey: "qo100wb.tunerKind") ?? "") ?? .minitioune
        tunerHost = d.string(forKey: "qo100wb.host") ?? "127.0.0.1"
        tunerPort = d.object(forKey: "qo100wb.port") as? Int ?? 6789
        tunerSocket = d.string(forKey: "qo100wb.socket") ?? "A"
    }

    // MARK: Połączenie z monitorem BATC (tylko gdy widok WB jest otwarty)

    func attach() {
        users += 1
        if users == 1 { connect() }
    }

    func detach() {
        users = max(0, users - 1)
        if users == 0 { disconnect() }
    }

    private func connect() {
        retry?.cancel()
        var request = URLRequest(url: Self.feedURL)
        request.setValue("https://eshail.batc.org.uk", forHTTPHeaderField: "Origin")
        request.setValue("QSOStudio/\(ADIF.programVersion)", forHTTPHeaderField: "User-Agent")
        let task = URLSession.shared.webSocketTask(with: request)
        self.task = task
        status = L("Łączenie z monitorem BATC…")
        task.resume()
        receive(task)
    }

    private func disconnect() {
        retry?.cancel()
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        live = false
        status = ""
    }

    private func receive(_ task: URLSessionWebSocketTask) {
        task.receive { [weak self] result in
            Task { @MainActor [weak self] in
                guard let self, self.task === task else { return }
                switch result {
                case .success(let message):
                    if case .data(let data) = message { self.handle(data) }
                    self.receive(task)
                case .failure(let error):
                    self.live = false
                    self.status = L("Monitor BATC niedostępny: {1} - ponawiam za 10 s", error.localizedDescription)
                    AppLog.warn("QO-100 WB", "monitor BATC: \(error.localizedDescription)")
                    self.task = nil
                    self.retry = Task { [weak self] in
                        try? await Task.sleep(nanoseconds: 10_000_000_000)
                        guard let self, !Task.isCancelled, self.users > 0 else { return }
                        self.connect()
                    }
                }
            }
        }
    }

    private func handle(_ data: Data) {
        guard data.count >= 200 else { return }
        var values = [UInt16](repeating: 0, count: data.count / 2)
        data.withUnsafeBytes { raw in
            for i in values.indices { values[i] = UInt16(raw[2 * i]) | UInt16(raw[2 * i + 1]) << 8 }
        }
        // lekkie uśrednienie (monitor wysyła kilka ramek na sekundę)
        if smoothed.count != values.count { smoothed = values.map(Double.init) }
        for i in values.indices { smoothed[i] = smoothed[i] * 0.5 + Double(values[i]) * 0.5 }
        guard Date().timeIntervalSince(lastPublish) > 0.2 else { return }
        lastPublish = Date()
        fft = smoothed.map { UInt16(min(65535, max(0, $0))) }
        signals = Self.detect(fft)
        live = true
        status = L("Na żywo z Goonhilly (BATC / AMSAT-UK) - sygnałów: {1}", signals.count)
    }

    // MARK: Wykrywanie sygnałów

    /// Próg i wyznaczanie szerokości jak w QO-100 WB Quick Tune (M0DTS); szerokość → najbliższa typowa prędkość.
    static func detect(_ fft: [UInt16]) -> [Signal] {
        let n = fft.count
        guard n > 10 else { return [] }
        let noise = 11_000.0, threshold = 16_000.0
        let spanMHz = Double(spanHigh - spanLow) / 1e6
        var result: [Signal] = []
        var inSignal = false
        var start = 0
        for i in 2..<n {
            let avg = (Double(fft[i]) + Double(fft[i - 1]) + Double(fft[i - 2])) / 3
            if !inSignal {
                if avg > threshold { inSignal = true; start = i }
                continue
            }
            guard avg < threshold else { continue }
            inSignal = false
            var end = i
            let a = Int(Double(start) + 0.3 * Double(end - start)), b = Int(Double(start) + 0.8 * Double(end - start))
            guard b > a else { continue }
            let strength = Double(fft[a..<b].reduce(0) { $0 + Int($1) }) / Double(b - a)
            // właściwy początek i koniec „dachu” sygnału (75% ponad szumem)
            var s = start
            while s < end, Double(fft[s]) - noise < 0.75 * (strength - noise) { s += 1 }
            var e = end
            while e > s, Double(fft[e]) - noise < 0.75 * (strength - noise) { e -= 1 }
            start = s; end = e
            let mid = Double(start) + Double(end - start) / 2
            let widthMHz = Double(end - start) * spanMHz / Double(n)
            let sr = alignedSymbolRate(widthMHz)
            guard sr >= 33 else { continue }
            let mhz = Double(spanLow) / 1e6 + (mid + 1) / Double(n) * spanMHz
            result.append(Signal(downlink: Int((mhz * 1000).rounded()) * 1000, symbolRate: sr,
                                 level: min(1, max(0, (strength - noise) / (65535 - noise))),
                                 startFraction: Double(start) / Double(n), endFraction: Double(end) / Double(n)))
        }
        return result
    }

    static func alignedSymbolRate(_ widthMHz: Double) -> Int {
        switch widthMHz {
        case ..<0.022: return 0
        case ..<0.065: return 35
        case ..<0.086: return 66
        case ..<0.195: return 125
        case ..<0.277: return 250
        case ..<0.388: return 333
        case ..<0.700: return 500
        case ..<1.2: return 1000
        case ..<1.6: return 1500
        case ..<2.2: return 2000
        default: return Int((widthMHz * 5).rounded() / 5 * 1000)
        }
    }

    // MARK: Wybór sygnału i strojenie tunera

    func select(downlink hz: Int, symbolRate sr: Int, station: QO100Station) {
        downlink = hz
        symbolRate = sr
        if tunerEnabled { tune(station: station) }
    }

    /// LO odbiornika DATV w kHz (LNB z panelu konwerterów, z poprawką kalibracji).
    func lnbOffsetKHz(_ station: QO100Station) -> Int {
        Int(((station.rxLOMHz * 1e6 + Double(station.rxCorrHz)) / 1000).rounded())
    }

    /// Polecenie UDP: MiniTioune „[GlobalMsg],Freq=…” (kHz), WinterHill „[to@wh] rcv=0,freq=…”.
    func command(station: QO100Station) -> String {
        let freqKHz = downlink / 1000
        switch tunerKind {
        case .minitioune:
            return "[GlobalMsg],Freq=\(freqKHz),Offset=\(lnbOffsetKHz(station)),Doppler=0,Srate=\(symbolRate),"
                + "WideScan=0,LowSR=0,DVBmode=Auto,FPlug=\(tunerSocket),Voltage=0,22kHz=Off\n"
        case .winterhill:
            return "[to@wh] rcv=0,freq=\(freqKHz),Srate=\(symbolRate),Offset=\(lnbOffsetKHz(station))\n"
        }
    }

    func tune(station: QO100Station) {
        let text = command(station: station)
        guard let port = NWEndpoint.Port(rawValue: UInt16(clamping: tunerPort)), !tunerHost.isEmpty else {
            tunerMessage = L("Podaj adres i port tunera")
            return
        }
        let connection = NWConnection(host: NWEndpoint.Host(tunerHost), port: port, using: .udp)
        connection.start(queue: .global(qos: .utility))
        connection.send(content: text.data(using: .ascii), completion: .contentProcessed { [weak self] error in
            connection.cancel()
            Task { @MainActor [weak self] in
                self?.tunerMessage = error.map { L("Błąd UDP: {1}", $0.localizedDescription) }
                    ?? L("Wysłano do {1}: {2} MHz, {3} kS", "\(self?.tunerHost ?? ""):\(self?.tunerPort ?? 0)",
                         String(format: "%.3f", Double(self?.downlink ?? 0) / 1e6), self?.symbolRate ?? 0)
            }
        })
    }
}
