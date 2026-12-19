import Foundation
import AppKit
import CoreAudio
import WebKit

// MARK: - QO-100 (Es'hail-2), transponder wąskopasmowy

/// Stacja QO-100: częstotliwość w satelicie (downlink 10 489,500–10 490,000 MHz) jest „główna”, a program liczy
/// z niej odbiór radia (za konwerterem LNB) i nadawanie (przed upkonwerterem 2,4 GHz) i ustawia je przez CAT -
/// tym samym torem co śledzenie satelitów (split, tryb satelitarny MAIN/SUB, dwa radia, sam odbiór).
/// Satelita geostacjonarny - bez Dopplera; dryf LNB kalibruje się na beaconie. Dźwięk: z radia (wszystkie dekodery
/// jak zwykle) albo z WebSDR BATC przez urządzenie pętli (BlackHole) - wtedy też FT8, RTTY, SSTV, PSK i CW.
@MainActor
final class QO100Station: ObservableObject {
    static let shared = QO100Station()

    // pasmo NB (AMSAT-DL): uplink 2400,000–2400,500 MHz, downlink 10489,500–10490,000 MHz
    static let downlinkLow = 10_489_500_000
    static let downlinkHigh = 10_490_000_000
    /// Downlink − uplink (przemiana w satelicie).
    nonisolated static let translation = 8_089_500_000

    struct Spot: Identifiable {
        let name: String
        let hz: Int
        var id: Int { hz }
    }
    static let spots: [Spot] = [
        Spot(name: L("Beacon CW"), hz: 10_489_500_000),
        Spot(name: "FT8", hz: 10_489_540_000),
        Spot(name: L("Beacon PSK"), hz: 10_489_750_000),
        Spot(name: L("Ratunkowa"), hz: 10_489_860_000),
        Spot(name: L("Beacon górny"), hz: 10_490_000_000),
    ]

    /// Plan pasma NB (downlink, w przybliżeniu wg AMSAT-DL).
    struct Segment { let low: Int; let high: Int; let name: String; let kind: BandSegment.Kind }
    static let segments: [Segment] = [
        Segment(low: 10_489_500_000, high: 10_489_505_000, name: L("beacon"), kind: .beacon),
        Segment(low: 10_489_505_000, high: 10_489_540_000, name: "CW", kind: .cw),
        Segment(low: 10_489_540_000, high: 10_489_650_000, name: L("cyfrowe"), kind: .digi),
        Segment(low: 10_489_650_000, high: 10_489_745_000, name: "SSB / CW", kind: .mixed),
        Segment(low: 10_489_745_000, high: 10_489_755_000, name: "PSK", kind: .beacon),
        Segment(low: 10_489_755_000, high: 10_489_990_000, name: "SSB / CW", kind: .mixed),
        Segment(low: 10_489_990_000, high: 10_490_000_000, name: L("beacon"), kind: .beacon),
    ]

    struct Converter: Identifiable {
        let name: String
        let loMHz: Double
        var id: String { name }
    }
    static let rxConverters: [Converter] = [
        Converter(name: L("LNB 9750 MHz – odbiór na 739,5 MHz (SDR)"), loMHz: 9750),
        Converter(name: L("LNB 10057 MHz – odbiór na 432,5 MHz (70 cm)"), loMHz: 10057),
        Converter(name: L("LNB 10345 MHz – odbiór na 144,5 MHz (2 m)"), loMHz: 10345),
        Converter(name: L("Bez konwertera – radio odbiera 10 GHz (np. IC-905 z CX-10G)"), loMHz: 0),
    ]
    static let txConverters: [Converter] = [
        Converter(name: L("Upkonwerter 2256 MHz – nadawanie z 144 MHz (2 m)"), loMHz: 2256),
        Converter(name: L("Upkonwerter 1968 MHz – nadawanie z 432 MHz (70 cm)"), loMHz: 1968),
        Converter(name: L("Upkonwerter 2372 MHz – nadawanie z 28 MHz (10 m)"), loMHz: 2372),
        Converter(name: L("Bez konwertera – radio nadaje 2,4 GHz (np. IC-905)"), loMHz: 0),
    ]

    enum Mode: String, CaseIterable, Identifiable {
        case usb, cw, dataU
        var id: String { rawValue }
        var name: String { self == .usb ? "USB" : (self == .cw ? "CW" : "DATA-U") }
        var rig: RigMode { self == .usb ? .usb : (self == .cw ? .cwU : .dataU) }
    }

    // MARK: Ustawienia

    private let d = UserDefaults.standard
    @Published var rxLOMHz: Double { didSet { d.set(rxLOMHz, forKey: "qo100.rxLO"); push() } }
    @Published var rxCorrHz: Int { didSet { d.set(rxCorrHz, forKey: "qo100.rxCorr"); push() } }
    @Published var txLOMHz: Double { didSet { d.set(txLOMHz, forKey: "qo100.txLO"); push() } }
    @Published var txCorrHz: Int { didSet { d.set(txCorrHz, forKey: "qo100.txCorr"); push() } }
    @Published var layout: SatLayout { didSet { d.set(layout.rawValue, forKey: "qo100.layout"); restartIfActive(oldValue) } }
    @Published var txRadioID: UUID? { didSet { d.set(txRadioID?.uuidString, forKey: "qo100.txRadio") } }
    @Published var mode: Mode { didSet { d.set(mode.rawValue, forKey: "qo100.mode"); if active { rig?.setMode(mode.rig) } } }
    /// Gałka radia (odbiór) przestraja downlink - nadawanie idzie za nią (poza trybem satelitarnym MAIN/SUB).
    @Published var followKnob: Bool { didSet { d.set(followKnob, forKey: "qo100.followKnob") } }
    /// Łączności z formularza, FT8 i emisji cyfrowych zapisywane jako QO-100 (PROP_MODE=SAT, SAT_NAME=QO-100).
    @Published var logEnabled: Bool { didSet { d.set(logEnabled, forKey: "qo100.log"); if logEnabled { wbLog = false } } }
    /// Łączności DATV przez transponder WB (emisja ATV, częstotliwość wybranego sygnału WB).
    @Published var wbLog: Bool { didSet { d.set(wbLog, forKey: "qo100.wbLog"); if wbLog { logEnabled = false } } }
    /// Zapis łączności przez QO-100 włączony (NB albo WB).
    var isLogging: Bool { logEnabled || wbLog }

    /// Częstotliwość w satelicie (downlink, Hz).
    @Published var downlink: Int { didSet { d.set(downlink, forKey: "qo100.downlink"); push() } }
    @Published private(set) var active = false
    @Published private(set) var status = "" { didSet { if !status.isEmpty, status != oldValue { AppLog.info("QO-100", status) } } }

    weak var rig: RigController?
    private var timer: Timer?
    private var lastSentRX: Int?
    private var lastSentTX: Int?

    private init() {
        rxLOMHz = d.object(forKey: "qo100.rxLO") as? Double ?? 10057
        rxCorrHz = d.object(forKey: "qo100.rxCorr") as? Int ?? 0
        txLOMHz = d.object(forKey: "qo100.txLO") as? Double ?? 2256
        txCorrHz = d.object(forKey: "qo100.txCorr") as? Int ?? 0
        layout = SatLayout(rawValue: d.string(forKey: "qo100.layout") ?? "") ?? .split
        txRadioID = d.string(forKey: "qo100.txRadio").flatMap(UUID.init(uuidString:))
        mode = Mode(rawValue: d.string(forKey: "qo100.mode") ?? "") ?? .usb
        followKnob = d.object(forKey: "qo100.followKnob") as? Bool ?? true
        logEnabled = d.object(forKey: "qo100.log") as? Bool ?? false
        wbLog = d.bool(forKey: "qo100.wbLog")
        downlink = d.object(forKey: "qo100.downlink") as? Int ?? 10_489_750_000
    }

    // MARK: Przeliczenia

    var uplink: Int { downlink - Self.translation }
    /// Odbiór w radiu (za LNB): downlink − LO − poprawka (dryf LNB).
    var rxIF: Int { downlink - Int((rxLOMHz * 1e6).rounded()) - rxCorrHz }
    /// Nadawanie w radiu (przed upkonwerterem): uplink − LO − poprawka.
    var txIF: Int { uplink - Int((txLOMHz * 1e6).rounded()) - txCorrHz }
    var inPassband: Bool { (Self.downlinkLow...Self.downlinkHigh).contains(downlink) }

    func downlinkFor(rx hz: Int) -> Int { hz + Int((rxLOMHz * 1e6).rounded()) + rxCorrHz }

    // MARK: Sterowanie radiem

    func start() {
        guard let rig, rig.isConnected else {
            status = L("Połącz radio - albo słuchaj przez WebSDR")
            return
        }
        active = true
        lastSentRX = nil
        lastSentTX = nil
        rig.setMode(mode.rig)
        push()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        guard active else { return }
        active = false
        rig?.satelliteFinish(layout)
        status = L("Sterowanie radiem wyłączone")
    }

    private func restartIfActive(_ old: SatLayout) {
        guard active, old != layout else { return }
        rig?.satelliteFinish(old)
        lastSentRX = nil
        lastSentTX = nil
        push()
    }

    /// Wysłanie częstotliwości do radia (tylko zmienione).
    private func push() {
        guard active, let rig, rig.isConnected else { return }
        let rx = rxIF
        let tx = layout == .rxOnly ? nil : txIF
        guard rx != lastSentRX || tx != lastSentTX else { return }
        lastSentRX = rx
        lastSentTX = tx
        rig.satelliteUpdate(layout, rx: rx, tx: tx, txRadio: txRadioID)
        if let profile = rig.selectedProfile, !profile.covers(rx) {
            status = L("Odbiór {1} MHz poza zakresem radia {2} - sprawdź konwerter LNB",
                       String(format: "%.4f", Double(rx) / 1e6), profile.name)
        } else if let tx, layout != .twoRadios, let profile = rig.selectedProfile, !profile.covers(tx) {
            status = L("Nadawanie {1} MHz poza zakresem radia {2} - sprawdź upkonwerter",
                       String(format: "%.4f", Double(tx) / 1e6), profile.name)
        } else {
            status = inPassband ? L("Radio steruje QO-100") : L("Poza transponderem NB (10489,500–10490,000)")
        }
    }

    /// Gałka radia: zmiana odbioru w radiu przestraja downlink (i nadawanie za nim).
    private func tick() {
        guard active, let rig else { return }
        guard rig.isConnected else { stop(); return }
        guard followKnob, layout != .satMode, let sent = lastSentRX else { return }
        let now = rig.activeFreq
        guard now > 0, abs(now - sent) >= 10, abs(now - sent) < 600_000 else { return }
        lastSentRX = now                                     // to radio stoi już na tej częstotliwości
        downlink = downlinkFor(rx: now)
    }

    // MARK: Strojenie i kalibracja

    func tune(_ hz: Int) { downlink = min(max(hz, Self.downlinkLow - 50_000), Self.downlinkHigh + 50_000) }
    func step(_ hz: Int) { tune(downlink + hz) }

    /// Kalibracja dryfu LNB: obecny odbiór to w rzeczywistości `beacon` (dostrój radio do beaconu, potem kliknij).
    func calibrate(onBeacon beacon: Int) {
        let measured = downlink
        rxCorrHz += measured - beacon
        downlink = beacon
        status = L("Poprawka LNB: {1} Hz", rxCorrHz)
    }

    // MARK: Spoty z DX Cluster

    struct QOSpot: Identifiable {
        let id: UUID
        let call: String
        let downlink: Int
        let received: Date
        let timeUTC: String
        let spotter: String
        let comment: String
    }

    /// Częstotliwość w satelicie ze spotu: downlink 10489,x MHz, uplink 2400,x MHz (+8089,5 MHz) albo - gdy komentarz
    /// wspomina QO-100 - częstotliwość za LNB 9750 MHz (739,5 MHz). nil - spot spoza QO-100.
    static func downlink(for spot: DXSpot) -> Int? {
        let hz = spot.frequencyHz
        if (10_489_400_000...10_490_100_000).contains(hz) { return hz }
        if (2_399_900_000...2_400_600_000).contains(hz) { return hz + translation }
        let comment = spot.comment.uppercased()
        if (739_400_000...740_100_000).contains(hz), comment.contains("QO") || comment.contains("ESHAIL") {
            return hz + 9_750_000_000
        }
        return nil
    }

    /// Spoty QO-100 z ostatniej godziny (wszystkie połączone węzły), najnowszy na znak, od najnowszego.
    func spots(from cluster: DXClusterClient, minutes: Double = 60) -> [QOSpot] {
        let cutoff = Date().addingTimeInterval(-minutes * 60)
        var seen = Set<String>()
        var result: [QOSpot] = []
        for spot in cluster.spots where spot.received > cutoff {
            guard let hz = Self.downlink(for: spot), seen.insert(spot.call).inserted else { continue }
            result.append(QOSpot(id: spot.id, call: spot.call, downlink: hz, received: spot.received,
                                 timeUTC: spot.timeUTC, spotter: spot.spotter, comment: spot.comment))
        }
        return result
    }

    /// Znak ze spotu: do formularza dziennika i karty stacji.
    func selectCall(_ call: String) {
        AppServices.shared.logbook.prefill(call)
        CallLookup.shared.request(call, using: AppServices.shared.qrz, gridHint: nil, debounce: false)
    }

    /// Ostatnie spoty QO-100 z węzła (DXSpider: pasma 3cm i 13cm) - na start, zanim przyjdą nowe.
    func requestClusterSpots(_ cluster: DXClusterClient) {
        guard cluster.state == .connected else { return }
        cluster.send("sh/dx 15 on 3cm")
        cluster.send("sh/dx 15 on 13cm")
    }

    // MARK: Dziennik

    /// Pola QO-100 w zapisywanej łączności: FREQ - nadawanie (2,4 GHz), FREQ_RX - odbiór (10 GHz).
    func apply(to qso: inout QSO) {
        guard isLogging else { return }
        qso.extra["PROP_MODE"] = "SAT"
        qso.extra["SAT_NAME"] = "QO-100"
        qso.extra["SAT_MODE"] = "S/X"
        if wbLog {
            // DATV przez transponder WB: emisja ATV, wybrany sygnał (downlink 10491-10499 MHz)
            let wb = QO100WBMonitor.shared.downlink
            qso.mode = "ATV"
            qso.submode = nil
            qso.freqHz = wb - Self.translation
            qso.band = "13cm"
            qso.extra["FREQ_RX"] = String(format: "%.6f", Double(wb) / 1e6)
            qso.extra["BAND_RX"] = "3cm"
            return
        }
        qso.freqHz = uplink
        qso.band = "13cm"
        qso.extra["FREQ_RX"] = String(format: "%.6f", Double(downlink) / 1e6)
        qso.extra["BAND_RX"] = "3cm"
    }

    // MARK: WebSDR

    /// WebSDR BATC / AMSAT-UK w Goonhilly (oprogramowanie PA3FWM: ?tune=<kHz><emisja>).
    var webSDRURL: URL {
        let khz = String(format: "%.2f", Double(downlink) / 1000)
        let m = mode == .cw ? "cw" : "usb"
        return URL(string: "https://eshail.batc.org.uk/nb/?tune=\(khz)\(m)")!
    }
}

// MARK: - Dźwięk WebSDR do dekoderów (urządzenie pętli)

/// WebSDR gra na domyślne wyjście systemu. Po włączeniu: domyślne wyjście = BlackHole (pętla), „Z radia” = BlackHole,
/// odsłuch na dotychczasowe głośniki - słychać WebSDR jak radio, a FT8, CW, RTTY, PSK i SSTV dekodują jego dźwięk.
@MainActor
final class WebSDRAudioRoute: ObservableObject {
    static let shared = WebSDRAudioRoute()

    @Published private(set) var enabled = false
    @Published private(set) var message = ""

    private var savedSystemOutput: AudioDeviceID = 0
    private var savedRadioIn: AudioDeviceID = 0
    private var savedSpeaker: AudioDeviceID = 0

    static func loopbackName(_ name: String) -> Bool {
        let n = name.lowercased()
        return n.contains("blackhole") || n.contains("loopback") || n.contains("soundflower")
    }

    func enable(audio: AudioManager) {
        audio.refreshDevices()
        guard let loopIn = audio.inputs.first(where: { Self.loopbackName($0.name) }),
              let loopOut = audio.outputs.first(where: { Self.loopbackName($0.name) }) else {
            message = L("Brak urządzenia pętli audio. Zainstaluj BlackHole 2ch (bezpłatny, existential.audio/blackhole albo „brew install blackhole-2ch”) i spróbuj ponownie.")
            return
        }
        savedSystemOutput = Self.defaultOutput()
        savedRadioIn = audio.radioIn
        savedSpeaker = audio.speakerOut
        // odsłuch na głośniki, które były domyślne (inaczej po przełączeniu domyślnego wyjścia byłaby cisza)
        if audio.speakerOut == 0 || audio.speakerOut == loopOut.id {
            audio.selectSpeaker(savedSystemOutput == loopOut.id ? 0 : savedSystemOutput)
        }
        guard Self.setDefaultOutput(loopOut.id) else {
            message = L("Nie udało się ustawić {1} jako wyjścia systemu", loopOut.name)
            return
        }
        audio.useLoopbackInput(loopIn.id)
        enabled = true
        message = L("Dźwięk WebSDR → {1} → dekodery i odsłuch", loopIn.name)
    }

    func disable(audio: AudioManager) {
        guard enabled else { return }
        if savedSystemOutput != 0 { _ = Self.setDefaultOutput(savedSystemOutput) }
        audio.restoreRadioInput(savedRadioIn)
        if savedSpeaker != audio.speakerOut { audio.selectSpeaker(savedSpeaker) }
        enabled = false
        message = L("Dźwięk z radia jak wcześniej")
    }

    private static func address() -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                   mScope: kAudioObjectPropertyScopeGlobal,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    static func defaultOutput() -> AudioDeviceID {
        var addr = address()
        var id = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &id)
        return id
    }

    static func setDefaultOutput(_ id: AudioDeviceID) -> Bool {
        var addr = address()
        var value = id
        let size = UInt32(MemoryLayout<AudioDeviceID>.size)
        return AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, size, &value) == noErr
    }
}
