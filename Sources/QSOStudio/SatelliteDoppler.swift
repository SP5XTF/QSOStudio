import Foundation
import Combine

// MARK: - Poprawka Dopplera przez CAT

/// Śledzenie satelity radiem: co sekundę odbiór (i nadawanie) z poprawką Dopplera dla wybranego nadajnika.
/// Układy: tylko odbiór, split VFO A/B (half-duplex), tryb satelitarny MAIN/SUB (full duplex), dwa radia.
/// Transponder liniowy: strojenie gałką odbioru przesuwa częstotliwość nominalną, a nadawanie idzie za nią
/// (w transponderze odwracającym - w przeciwną stronę), jak w SatPC32 i Gpredict.
@MainActor
final class SatelliteDoppler: ObservableObject {
    static let shared = SatelliteDoppler()

    @Published private(set) var enabled = false
    @Published var layout: SatLayout = SatLayout(rawValue: UserDefaults.standard.string(forKey: "sat.doppler.layout") ?? "") ?? .split {
        didSet {
            guard layout != oldValue else { return }
            UserDefaults.standard.set(layout.rawValue, forKey: "sat.doppler.layout")
            if enabled { restart(finishing: oldValue) }
        }
    }
    /// Radio nadawcze w układzie dwóch radiostacji (profil połączony w tle).
    /// Radio do satelitów (odbiór). nil - aktywne radio, a gdy ono nie ma pasma satelity - pierwsze, które ma.
    /// Wcześniej śledzenie szło zawsze do aktywnego radia, więc po przełączeniu na FT-710 dostawał on 2 m / 70 cm.
    @Published var rxRadioID: UUID? = UserDefaults.standard.string(forKey: "sat.doppler.rxRadio").flatMap(UUID.init(uuidString:)) {
        didSet { UserDefaults.standard.set(rxRadioID?.uuidString, forKey: "sat.doppler.rxRadio") }
    }
    /// Radio, do którego idzie śledzenie - zmiana aktywnego radia w trakcie wyłącza śledzenie.
    private var trackingRadio: UUID?
    @Published var txRadioID: UUID? = UserDefaults.standard.string(forKey: "sat.doppler.txRadio").flatMap(UUID.init(uuidString:)) {
        didSet {
            UserDefaults.standard.set(txRadioID?.uuidString, forKey: "sat.doppler.txRadio")
            if enabled, layout == .twoRadios { restart(finishing: layout) }
        }
    }
    /// Krok poprawki FM (Hz): mniejszy - dokładniej, większy - rzadsze przestrajanie (mniej trzasków blokady szumów).
    @Published var fmStep: Int = UserDefaults.standard.object(forKey: "sat.doppler.fmStep") as? Int ?? 1_000 {
        didSet { UserDefaults.standard.set(fmStep, forKey: "sat.doppler.fmStep") }
    }
    /// SSB / CW: krok poprawki nadawania (Hz), gdy radio musi przy tym przełączać VFO (IC-706MKIIG, FT-817, tryb
    /// satelitarny) - odbiór poprawiany co 10 Hz, nadawanie rzadziej, żeby VFO nie przełączało się co sekundę.
    @Published var txStepSwitching: Int = UserDefaults.standard.object(forKey: "sat.doppler.txStep") as? Int ?? 250 {
        didSet { UserDefaults.standard.set(txStepSwitching, forKey: "sat.doppler.txStep") }
    }
    /// Strojenie gałką odbioru przesuwa częstotliwość nominalną (transponder liniowy).
    @Published var followKnob: Bool = UserDefaults.standard.object(forKey: "sat.doppler.followKnob") as? Bool ?? true {
        didSet { UserDefaults.standard.set(followKnob, forKey: "sat.doppler.followKnob") }
    }
    /// Ton CTCSS nadawania dla wybranego satelity (nil - bez tonu).
    @Published var ctcss: Double? {
        didSet {
            guard ctcss != oldValue, let id = noradID else { return }
            var saved = UserDefaults.standard.dictionary(forKey: "sat.ctcss") as? [String: Double] ?? [:]
            saved[String(id)] = ctcss ?? 0
            UserDefaults.standard.set(saved, forKey: "sat.ctcss")
            if enabled, layout != .rxOnly { rig?.satelliteCTCSS(ctcss, layout: layout, txRadio: txRadioID) }
        }
    }

    @Published private(set) var status = ""
    /// Odbiór na SUB (tryb satelitarny MAIN/SUB, też split w IC-9700) - odsłuch bierze wtedy kanał SUB z USB.
    @Published private(set) var receivesOnSUB = false
    /// Częstotliwości nominalne (w układzie satelity) - po poprawce trafiają do radia; do dziennika.
    @Published private(set) var nominalDown: Int?
    @Published private(set) var nominalUp: Int?
    @Published private(set) var sentRX: Int?
    @Published private(set) var sentTX: Int?

    private(set) var noradID: Int?
    private(set) var transmitter: SatTransmitter?
    private var station: GroundStation?
    private weak var rig: RigController?
    private var timer: Timer?
    private var startedAt = Date.distantPast
    /// Wysłane częstotliwości odbioru z ostatnich sekund - odczyt z radia, który żadnej nie odpowiada, to strojenie gałką.
    private var history: [(hz: Int, at: Date)] = []
    /// Wysłane częstotliwości nadawania - odczyt z radia w chwili przełączenia na VFO B to nie strojenie gałką.
    private var txHistory: [(hz: Int, at: Date)] = []

    private init() {}

    var transmitterUUID: String? { transmitter?.uuid }

    // MARK: Cel

    /// Wybrany satelita i nadajnik (panel Satelity). Zmiana w trakcie śledzenia - radio przestraja się na nowy cel.
    func target(noradID: Int?, transmitter: SatTransmitter?, station: GroundStation?) {
        let changed = noradID != self.noradID || transmitter?.uuid != self.transmitter?.uuid
        self.station = station
        guard changed else { return }
        self.noradID = noradID
        self.transmitter = transmitter
        nominalDown = transmitter?.downlinkHz
        nominalUp = transmitter?.uplinkHz
        loadCTCSS()
        if enabled {
            if transmitter?.downlinkHz == nil { stop(); return }
            restart(finishing: nil)
        }
    }

    /// Powrót do środka transpondera (po strojeniu gałką).
    func resetNominal() {
        nominalDown = transmitter?.downlinkHz
        nominalUp = transmitter?.uplinkHz
        history.removeAll()
        sentRX = nil
        tick()
    }

    // MARK: Start i stop

    func start(rig: RigController) {
        self.rig = rig
        guard transmitter?.downlinkHz != nil else {
            status = L("Wybierz nadajnik z częstotliwością odbioru")
            return
        }
        // radio do satelitów: wybrane w panelu albo pierwsze z pasmem satelity, gdy aktywne go nie ma
        if let want = satelliteRadio(rig), want != rig.selectedID, let profile = rig.profiles.first(where: { $0.id == want }) {
            rig.appendLog(L("! Satelity: przełączam radio na {1}", profile.name))
            rig.select(want)
        }
        guard rig.isConnected else {
            status = L("Połącz radio - śledzenie ruszy po połączeniu")
            return
        }
        if let problem = rangeProblem(rig) {
            status = problem
            rig.appendLog("! " + problem)
            return
        }
        enabled = true
        trackingRadio = rig.selectedID
        prepare()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(timer!, forMode: .common)
        rig.appendLog(L("! Doppler: {1}, {2}", satelliteName, layout.name))
        tick()
    }

    /// Częstotliwości satelity poza zakresem radia (np. 2 m / 70 cm w radiu KF jak FT-710) - śledzenie się
    /// nie włącza. Wcześniej FT-710 dostawał 436,795 / 145,850 MHz i ustawiał przypadkowe częstotliwości KF w FM.
    func rangeProblem(_ rig: RigController) -> String? {
        guard let t = transmitter, let profile = rig.selectedProfile else { return nil }
        let uses = layout != .rxOnly && t.uplinkHz != nil
        if let rx = t.downlinkHz, !profile.covers(rx) {
            return L("{1} nie odbiera {2} MHz (zakres radia: {3}) - śledzenie wyłączone",
                     profile.name, String(format: "%.3f", Double(rx) / 1e6), profile.rangeLabel)
        }
        if uses, layout != .twoRadios, let tx = t.uplinkHz, !profile.covers(tx) {
            return L("{1} nie nadaje na {2} MHz (zakres radia: {3}) - wybierz układ „tylko odbiór” albo drugie radio",
                     profile.name, String(format: "%.3f", Double(tx) / 1e6), profile.rangeLabel)
        }
        return nil
    }

    /// Radio, na które ma iść śledzenie (nil - aktywne zostaje).
    func satelliteRadio(_ rig: RigController) -> UUID? {
        if let rxRadioID, rig.profiles.contains(where: { $0.id == rxRadioID }) { return rxRadioID }
        guard let rx = transmitter?.downlinkHz else { return nil }
        if rig.selectedProfile?.handles(rx) != false { return nil }
        // jak przy strojeniu w trybie kilku radiostacji: radio z tym pasmem na liście pasm, potem z zakresem
        return (rig.radio(for: rx) ?? rig.profiles.first { $0.covers(rx) })?.id
    }

    func stop(sendFinish: Bool = true) {
        timer?.invalidate()
        timer = nil
        guard enabled else { return }
        enabled = false
        receivesOnSUB = false
        trackingRadio = nil
        if sendFinish { finish(layout) }
        rig?.appendLog(L("! Doppler wyłączony"))
        status = L("Wyłączone")
        sentRX = nil
        sentTX = nil
    }

    private func restart(finishing old: SatLayout?) {
        if let rig, let problem = rangeProblem(rig) {             // nowy satelita / układ poza zakresem radia
            stop()
            status = problem
            rig.appendLog("! " + problem)
            return
        }
        if let old { finish(old) }
        prepare()
        tick()
    }

    private func prepare() {
        guard let rig, let t = transmitter else { return }
        let modes = Self.modes(for: t)
        receivesOnSUB = rig.satLayout(layout) == .satMode
        let uses = layout != .rxOnly && t.uplinkHz != nil
        rig.satellitePrepare(layout, rxMode: modes.rx, txMode: uses ? modes.tx : nil, txRadio: txRadioID)
        if uses, ctcss != nil { rig.satelliteCTCSS(ctcss, layout: layout, txRadio: txRadioID) }
        history.removeAll()
        txHistory.removeAll()
        sentRX = nil
        sentTX = nil
        startedAt = Date()
    }

    private func finish(_ old: SatLayout) {
        guard let rig else { return }
        if old != .rxOnly, ctcss != nil { rig.satelliteCTCSS(nil, layout: old, txRadio: txRadioID) }
        rig.satelliteFinish(old)
    }

    // MARK: Co sekundę

    private func tick() {
        guard enabled, let rig, let t = transmitter, let down = nominalDown else { return }
        if rig.selectedID != trackingRadio {
            // aktywne radio zmienione (np. w oknie głównym) - nic nie wysyłamy do innego radia
            stop(sendFinish: false)
            status = L("Zmieniono radio - śledzenie wyłączone")
            rig.appendLog(L("! Doppler wyłączony - zmieniono aktywne radio"))
            return
        }
        guard rig.isConnected else { status = L("Radio rozłączone - czekam"); return }
        guard let id = noradID, let station, let sgp4 = SatelliteTracker.shared.sgp4(id),
              let look = try? Orbit.look(sgp4, from: station, at: Date()) else {
            status = L("Brak orbity albo lokatora stacji")
            return
        }
        let now = Date()
        let modes = Self.modes(for: t)
        let fm = modes.rx == .fm

        if history.isEmpty, let last = sentRX { history.append((last, now.addingTimeInterval(-1))) }
        // strojenie gałką odbioru (transponder liniowy): nowa częstotliwość nominalna, nadawanie idzie za nią
        if followKnob, !fm, now.timeIntervalSince(startedAt) > 3, let last = history.last,
           now.timeIntervalSince(last.at) > 0.8, rig.rigFreq > 0,
           !history.contains(where: { abs($0.hz - rig.rigFreq) <= 30 }),
           !txHistory.contains(where: { abs($0.hz - rig.rigFreq) <= 30 }) {
            let delta = rig.rigFreq - last.hz
            nominalDown = down + delta
            if let up = nominalUp { nominalUp = up + (t.invert == true ? -delta : delta) }
            history.removeAll()
        }

        guard let downNow = nominalDown else { return }
        let step = fm ? max(fmStep, 10) : 10
        // nadawanie: SSB co 20 Hz, a gdy radio musi przy tym przełączać VFO - co wybrany krok (domyślnie 250 Hz)
        let switching = rig.satelliteTXSwitchesVFO(layout)
        let txStep = fm ? step : (switching ? max(txStepSwitching, 10) : 20)
        func quantize(_ hz: Double, _ q: Int) -> Int { Int((hz / Double(q)).rounded()) * q }
        let rx = quantize(Double(downNow) + look.downlinkShift(Double(downNow)), step)
        let usesTX = layout != .rxOnly
        let tx = usesTX ? nominalUp.map { quantize(Double($0) - look.downlinkShift(Double($0)), fm ? step : 10) } : nil

        if layout == .twoRadios {
            guard let txRadio = txRadioID, rig.isStandbyConnected(txRadio) else {
                status = L("Radio nadawcze nie jest połączone w tle (Radiostacje → kilka radiostacji naraz)")
                if sentRX != rx { send(rx: rx, tx: nil, now: now) }
                return
            }
        }

        // odbiór i nadawanie osobno - niezmienione nie idzie do radia (bez zbędnego przełączania VFO)
        let rxChanged = sentRX.map { abs($0 - rx) >= step } ?? true
        let txChanged = tx.map { t in sentTX.map { abs($0 - t) >= txStep } ?? true } ?? false
        if rxChanged || txChanged { send(rx: rxChanged ? rx : nil, tx: txChanged ? tx : nil, now: now) }
        status = look.elevation > 0
            ? L("Śledzenie: elewacja {1}°", String(format: "%.0f", look.elevation))
            : L("Satelita pod horyzontem - radio ustawione na początek przelotu")
    }

    private func send(rx: Int?, tx: Int?, now: Date) {
        rig?.satelliteUpdate(layout, rx: rx, tx: tx, txRadio: txRadioID)
        if let rx {
            sentRX = rx
            history.append((rx, now))
        } else if let last = sentRX {
            history.append((last, now))                // bez zmiany odbioru - ostatnia wartość nadal aktualna
        }
        if let tx {
            sentTX = tx
            txHistory.append((tx, now))
        }
        history.removeAll { now.timeIntervalSince($0.at) > 6 }
        txHistory.removeAll { now.timeIntervalSince($0.at) > 6 }
    }

    // MARK: Pomocnicze

    var satelliteName: String {
        noradID.flatMap { SatelliteTracker.shared.tle($0) }.map { SatelliteTracker.shortName($0.name) } ?? "?"
    }

    /// Tryby odbioru i nadawania z opisu nadajnika SatNOGS. Transponder odwracający: nadawanie LSB, odbiór USB.
    static func modes(for t: SatTransmitter) -> (rx: RigMode, tx: RigMode) {
        let m = (t.mode ?? "").uppercased()
        if t.isTransponder && !m.contains("FM") {
            return (.usb, t.invert == true ? .lsb : .usb)
        }
        if m.contains("FM") || m.contains("AFSK") || m.contains("FSK") { return (.fm, .fm) }
        if m.contains("CW") { return (.cwU, .cwU) }
        if m.contains("LSB") { return (.lsb, .lsb) }
        return (.usb, .usb)
    }

    /// Ton zapisany dla satelity, a bez zapisu - znany ton przemiennika FM albo ton z opisu nadajnika.
    private func loadCTCSS() {
        let saved = UserDefaults.standard.dictionary(forKey: "sat.ctcss") as? [String: Double] ?? [:]
        let value: Double?
        if let id = noradID, let stored = saved[String(id)] {
            value = stored > 0 ? stored : nil
        } else {
            value = transmitter.flatMap { Self.defaultTone(for: $0, satellite: satelliteName) }
        }
        if ctcss != value {
            let id = noradID
            noradID = nil                            // bez zapisu do ustawień - to wartość domyślna
            ctcss = value
            noradID = id
        }
    }

    /// Znane tony przemienników FM (stan 2026) i „CTCSS 67 Hz” w opisie nadajnika SatNOGS.
    static let knownTones: [String: Double] = ["SO-50": 67.0, "AO-91": 67.0, "PO-101": 141.3, "ISS": 67.0]

    static func defaultTone(for t: SatTransmitter, satellite: String) -> Double? {
        guard t.uplinkHz != nil, modes(for: t).tx == .fm else { return nil }
        let text = t.description
        if text.range(of: "ctcss|tone", options: [.regularExpression, .caseInsensitive]) != nil,
           let match = text.range(of: #"\d{2,3}([.,]\d)?\s*Hz"#, options: .regularExpression) {
            let number = text[match].replacingOccurrences(of: ",", with: ".")
                .replacingOccurrences(of: "Hz", with: "").trimmingCharacters(in: .whitespaces)
            if let hz = Double(number), CTCSS.index(hz, in: CTCSS.tones) != nil { return hz }
        }
        return knownTones[satellite.uppercased()]
    }
}
