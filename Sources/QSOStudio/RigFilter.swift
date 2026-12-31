import Foundation

/// Filtr odbioru w radiu: szerokość (WIDTH, komenda SH) i przesunięcie (SHIFT, komenda IS).
/// Numery i zakresy z „FT-710 CAT Operation Reference Manual” (SH, tabela 3; IS); szerokości zwykłe z instrukcji obsługi.
enum RigFilter {
    /// Szerokości w Hz dla numerów 01, 02…; nil - w tym trybie szerokość jest stała (AM, FM).
    static func widths(_ mode: RigMode) -> [Int]? {
        switch mode {
        case .lsb, .usb: return ssb
        case .cwU, .cwL, .rttyL, .rttyU, .dataL, .dataU: return narrowModes
        case .am, .amN, .fm, .fmN, .dataFM: return nil
        }
    }

    private static let ssb = [300, 400, 600, 850, 1100, 1200, 1500, 1650, 1800, 1950, 2100, 2250, 2400, 2450, 2500, 2600,
                              2700, 2800, 2900, 3000, 3200, 3500, 4000]
    private static let narrowModes = [50, 100, 150, 200, 250, 300, 350, 400, 450, 500, 600, 800, 1200, 1400, 1700, 2000,
                                      2400, 3000, 3200, 3500, 4000]

    /// Numer 3000 Hz w DATA - tyle potrzebują FT8, FT4 i JS8.
    static let wideDataCode = 18

    /// Ustawienie normalne: SSB 3000 Hz, CW i RTTY 500 Hz (jak w radiu), DATA 3000 Hz (w radiu 600 Hz, za mało dla FT8).
    static func normalCode(_ mode: RigMode) -> Int {
        switch mode {
        case .lsb, .usb: return 20
        case .dataL, .dataU: return wideDataCode
        default: return 10
        }
    }

    /// Szerokość w Hz. Numer 00 oznacza domyślną radia i nie ma jednej wartości - nil.
    static func hz(_ code: Int, _ mode: RigMode) -> Int? {
        guard let widths = widths(mode), widths.indices.contains(code - 1) else { return nil }
        return widths[code - 1]
    }

    static let shiftRange = -1200...1200
    /// Przesunięcie w zakresie radia, co 20 Hz.
    static func shift(_ hz: Double) -> Int {
        min(max(Int((hz / 20).rounded()) * 20, shiftRange.lowerBound), shiftRange.upperBound)
    }

    static func widthCommand(_ code: Int) -> String { String(format: "SH00%02ld;", code) }
    static func shiftCommand(_ hz: Int) -> String { (hz < 0 ? "IS00-" : "IS00+") + String(format: "%04ld;", abs(hz)) }

    /// „SH0018” → 18.
    static func parseWidth(_ token: String) -> Int? {
        guard token.hasPrefix("SH0"), token.count == 6 else { return nil }
        return Int(token.suffix(2))
    }
    /// „IS00-0400” → -400.
    static func parseShift(_ token: String) -> Int? {
        guard token.hasPrefix("IS0"), token.count == 9, let hz = Int(token.suffix(5)), shiftRange.contains(hz) else { return nil }
        return hz
    }
}

/// Stan filtra aktywnego radia dla suwaków WIDTH i SHIFT. Osobny obiekt, żeby przeciąganie suwaka i odczyty
/// co sekundę nie przebudowywały całego okna.
@MainActor
final class RigFilterControl: ObservableObject {
    /// Numer szerokości i przesunięcie w Hz; nil - radio jeszcze ich nie podało.
    @Published private(set) var code: Int?
    @Published private(set) var shift: Int?
    /// Szerokość w DATA wybrana suwakiem: FT8 i JS8 nie przywracają wtedy 3000 Hz. Do zmiany trybu, „Normalny” albo rozłączenia.
    private(set) var userDataWidth = false
    var send: ((_ code: Int?, _ shift: Int?) -> Void)?

    private var mode: RigMode?
    private var pendingCode: Int?
    private var pendingShift: Int?
    private var flushTask: Task<Void, Never>?
    private var changedAt = Date.distantPast
    /// Odpowiedź wysłana przez radio przed naszą zmianą nie może cofnąć suwaka.
    private static let hold = 1.0
    /// Przeciąganie suwaka: najwyżej jedna komenda na 0,1 s, zawsze z ostatnią wartością.
    private static let interval: UInt64 = 100_000_000

    /// Nowe radio albo rozłączenie.
    func reset() {
        dropPending()
        code = nil
        shift = nil
        mode = nil
        userDataWidth = false
        changedAt = .distantPast
    }

    func modeChanged(_ new: RigMode?) {
        guard new != mode else { return }
        let sameTable = mode.flatMap(RigFilter.widths) == new.flatMap(RigFilter.widths)
        mode = new
        dropPending()                                         // numer szerokości znaczy co innego w innym trybie
        userDataWidth = false
        changedAt = Date()
        if !sameTable { code = nil }                          // SSB ⇄ CW: czekamy na odczyt, zamiast pokazać złą wartość
    }

    func reading(code: Int?, shift: Int?) {
        guard mode.flatMap(RigFilter.widths) != nil, Date().timeIntervalSince(changedAt) > Self.hold else { return }
        if let code, code != self.code { self.code = code }
        if let shift, shift != self.shift { self.shift = shift }
    }

    /// Bez odczytu z radia (suwak nieczynny) nic nie wysyłamy - kółko myszy działa też nad nieczynnym suwakiem.
    func setCode(_ new: Int) {
        guard code != nil, let mode, let widths = RigFilter.widths(mode), (1...widths.count).contains(new), new != code else { return }
        if mode == .dataU || mode == .dataL { userDataWidth = true }
        code = new
        pendingCode = new
        changed()
    }

    func setShift(_ hz: Double) {
        let new = RigFilter.shift(hz)
        guard shift != nil, mode.flatMap(RigFilter.widths) != nil, new != shift else { return }
        shift = new
        pendingShift = new
        changed()
    }

    /// Powrót do zwykłej szerokości i zerowego przesunięcia (wysyłane zawsze, także gdy odczyt już je pokazuje).
    func normal() {
        guard let mode, RigFilter.widths(mode) != nil else { return }
        userDataWidth = false
        code = RigFilter.normalCode(mode)
        shift = 0
        pendingCode = code
        pendingShift = 0
        changed()
    }

    var isNormal: Bool {
        guard let mode, let code, let shift else { return true }
        return code == RigFilter.normalCode(mode) && shift == 0
    }

    private func changed() {
        changedAt = Date()
        guard flushTask == nil else { return }
        flush()
        flushTask = Task { @MainActor [weak self] in
            while true {
                try? await Task.sleep(nanoseconds: Self.interval)
                guard !Task.isCancelled, let self else { return }
                guard self.pendingCode != nil || self.pendingShift != nil else { self.flushTask = nil; return }
                self.flush()
            }
        }
    }

    private func flush() {
        send?(pendingCode, pendingShift)
        pendingCode = nil
        pendingShift = nil
        changedAt = Date()
    }

    private func dropPending() {
        flushTask?.cancel()
        flushTask = nil
        pendingCode = nil
        pendingShift = nil
    }
}
