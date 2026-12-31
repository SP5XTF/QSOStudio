import Foundation
import AppKit
import Combine
import CoreLocation

/// Moduł JS8 (etap 1: odbiór). Dekoduje wszystkie włączone prędkości naraz, składa wiadomości z ramek
/// i prowadzi listę słyszanych stacji.
@MainActor
final class JS8Manager: ObservableObject {
    // MARK: Ustawienia
    @Published var enabled: Bool { didSet { save("enabled", enabled); updateReceiver() } }
    /// Dekodowanie także przy zamkniętym panelu (domyślnie nie - pięć prędkości naraz to stałe obciążenie procesora).
    @Published var inBackground: Bool { didSet { save("background", inBackground); updateReceiver() } }
    @Published var speeds: Set<JS8Speed> {
        didSet { save("speeds", speeds.map { Int($0.rawValue) }.sorted()); updateReceiver() }
    }
    @Published var hideHeartbeats: Bool { didSet { save("hideHB", hideHeartbeats) } }

    // MARK: Wyniki
    @Published private(set) var messages: [JS8Message] = []
    @Published private(set) var stations: [JS8Station] = []
    /// Pokazuj tylko wiadomości blisko tej częstotliwości audio (kliknięcie w widmo albo wiadomość).
    @Published var selectedFreq: Double?
    @Published private(set) var lastSeconds = 0.0

    private var assembler = JS8Assembler()
    private var heard = JS8Heard()
    private let receiver = JS8Receiver()
    private weak var audio: AudioManager?
    private weak var cat: CATClient?
    private weak var logbook: LogbookStore?
    private weak var ft8: FT8Manager?
    private var panels = 0
    private var observers: [AnyCancellable] = []
    private var dial = 0
    private var dialSince = Date.distantPast
    private static let maxMessages = 1000

    init() {
        let d = UserDefaults.standard
        enabled = d.object(forKey: "js8.enabled") as? Bool ?? true
        inBackground = d.object(forKey: "js8.background") as? Bool ?? false
        hideHeartbeats = d.object(forKey: "js8.hideHB") as? Bool ?? false
        speeds = (d.array(forKey: "js8.speeds") as? [Int])
            .map { Set($0.compactMap { JS8Speed(rawValue: Int32($0)) }) } ?? [.slow, .normal, .fast, .turbo]
    }

    private func save(_ key: String, _ value: Any) { UserDefaults.standard.set(value, forKey: "js8." + key) }

    func attach(audio: AudioManager, cat: CATClient, logbook: LogbookStore, ft8: FT8Manager) {
        guard self.audio == nil else { return }
        self.audio = audio
        self.cat = cat
        self.logbook = logbook
        self.ft8 = ft8
        receiver.onDecodes = { [weak self] _, slot, frames, seconds in
            Task { @MainActor [weak self] in self?.handle(slot: slot, frames: frames, seconds: seconds) }
        }
        observers.append(cat.$rigFreq.removeDuplicates().sink { [weak self] hz in
            Task { @MainActor [weak self] in self?.dialChanged(hz) }
        })
        updateReceiver()
    }

    /// Panel JS8 na ekranie (dół okna głównego i osobne okno mogą się na chwilę nakładać - stąd licznik).
    func setPanelVisible(_ visible: Bool) {
        panels = max(0, panels + (visible ? 1 : -1))
        updateReceiver()
    }

    private func updateReceiver() {
        guard let audio else { return }
        let active = enabled && !speeds.isEmpty && (panels > 0 || inBackground)
        receiver.configure(active: active, speeds: speeds)
        if active {
            audio.sampleTap.set("js8") { [receiver] samples, rate in receiver.append(samples, sampleRate: rate) }
        } else {
            audio.sampleTap.set("js8", nil)
            merge(assembler.closeAll())
        }
    }

    // MARK: Radio

    var currentBand: String { LogFrequency.band(for: cat?.activeFreq ?? 0) ?? "" }

    /// Standardowa częstotliwość JS8 na bieżącym paśmie; nil - pasmo bez takiej częstotliwości.
    func dialFrequency(sameBandAs hz: Int) -> Int? {
        guard let band = LogFrequency.band(for: hz) else { return nil }
        return JS8Speed.dialFrequencies.first { LogFrequency.band(for: $0) == band }
    }

    func tune(to hz: Int) {
        guard let cat, cat.isConnected else { return }
        if let ft8, ft8.transmitting || ft8.txEnabled { ft8.haltTX(L("Zmiana pasma - nadawanie zatrzymane.")) }
        cat.tune(hz: hz, mode: cat.digitalModeCode)
        cat.widenDataFilter()
    }

    func setRadioDataU() {
        guard let cat else { return }
        cat.setMode(cat.digitalModeCode)
        cat.widenDataFilter()
    }

    private func dialChanged(_ hz: Int) {
        let old = dial
        guard hz != old else { return }
        dial = hz
        dialSince = Date()
        guard abs(hz - old) > 10 else { return }
        merge(assembler.closeAll())                            // ten sam ton audio to teraz inna stacja
        selectedFreq = nil
        if old != 0, hz != 0, LogFrequency.band(for: old) != LogFrequency.band(for: hz) {
            heard.clear()                                      // lista dotyczy bieżącego pasma
            stations = []
        }
    }

    // MARK: Wyniki dekodowania

    private func handle(slot: Date, frames: [JS8Frame], seconds: Double) {
        lastSeconds = seconds
        var changed: [JS8Message] = []
        for frame in frames { changed += assembler.add(frame) }
        changed += assembler.closeStale(now: Date())
        guard !changed.isEmpty else { return }
        merge(changed)
        // cykl zaczęty przed zmianą częstotliwości radia: stacja jest z poprzedniego miejsca
        guard slot > dialSince else { return }
        for message in changed { heard.add(message) }
        stations = heard.stations.values.sorted { $0.last == $1.last ? $0.call < $1.call : $0.last > $1.last }
        report(changed.filter { $0.last == slot })
    }

    /// Nowe wiadomości na koniec listy, dalszy ciąg - w miejscu, w którym wiadomość się zaczęła.
    private func merge(_ changed: [JS8Message]) {
        guard !changed.isEmpty else { return }
        var list = messages
        for message in changed {
            if let i = list.lastIndex(where: { $0.id == message.id }) { list[i] = message } else { list.append(message) }
        }
        if list.count > Self.maxMessages { list.removeFirst(list.count - Self.maxMessages) }
        messages = list
    }

    /// PSKReporter: te same ustawienia i to samo połączenie co FT8, tryb „JS8”.
    private func report(_ items: [JS8Message]) {
        guard let cat, cat.isConnected, cat.activeFreq > 0 else { return }
        let dial = cat.activeFreq
        ft8?.reportToPSK(items.compactMap { m in
            guard !m.lowQuality, JS8Assembler.isCallsign(m.from) else { return nil }
            return PSKSpot(call: m.from, freqHz: dial + Int(m.freq.rounded()), snr: m.snr, mode: "JS8",
                           grid: m.grid, time: m.last)
        })
    }

    // MARK: Widok

    var shownMessages: [JS8Message] {
        messages.filter { m in
            if let f = selectedFreq { return abs(m.freq - f) <= JS8Assembler.tolerance }
            return !hideHeartbeats || isToMe(m) || !(m.isHeartbeat || m.command == "HEARTBEAT SNR")
        }
    }

    func isToMe(_ m: JS8Message) -> Bool {
        let my = QRZClient.baseCall(logbook?.myCall.trimmingCharacters(in: .whitespaces) ?? "")
        return my.count >= 3 && JS8Assembler.isCallsign(m.to) && QRZClient.baseCall(m.to) == my
    }

    func country(of call: String) -> String { CTYDatabase.shared.table?.lookup(call)?.entity.name ?? "" }

    /// Odległość w km: z lokatora, a bez niego - do środka kraju („~”).
    func distanceText(_ station: JS8Station) -> String {
        guard let home = Geo.coordinate(fromGrid: logbook?.myGrid ?? "") else { return "" }
        if !station.grid.isEmpty, let there = Geo.coordinate(fromGrid: station.grid) {
            return "\(Int(Geo.distanceKm(home, there).rounded()))"
        }
        guard let entity = CTYDatabase.shared.table?.lookup(station.call)?.entity else { return "" }
        let center = CLLocationCoordinate2D(latitude: entity.latitude, longitude: entity.longitude)
        return "~\(Int(Geo.distanceKm(home, center).rounded()))"
    }

    func grid(of call: String) -> String { heard.stations[call]?.grid ?? "" }

    func clear() {
        _ = assembler.closeAll()
        messages = []
        heard.clear()
        stations = []
        selectedFreq = nil
    }

    func copyMessages() {
        let lines = shownMessages.map { m in
            String(format: "%@ %+3ld dB %4ld Hz %@  %@", Self.time.string(from: m.start), m.snr, Int(m.freq.rounded()),
                   m.speed.name, m.text)
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
    }

    static let time: DateFormatter = {
        let f = DateFormatter()
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "HH:mm:ss"
        return f
    }()
}
