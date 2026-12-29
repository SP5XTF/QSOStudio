import Foundation

var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String) {
    if ok { passed += 1 } else { failed += 1; print("  ✗ \(name)") }
}

/// Ramka jak z radia: znacznik trybu w starszych 4 bitach bajtu spanu (CURSOR 0x40, FIX 0x80).
func frame(mode: UInt8, span: UInt8, vfo: Int, start: Int = 0, tx: Bool = false, peakAt: Int? = nil) -> [UInt8] {
    var f = [UInt8](repeating: 0, count: 4096)
    for i in 0..<850 { f[i] = 0xFF }
    if let peakAt { f[peakAt] = 0x00 }
    func put(_ hz: Int, _ at: Int) { for k in 0..<4 { f[2900 + at + k] = UInt8(hz >> (24 - 8 * k) & 0xFF) } }
    f[2900 + 32] = span | (tx ? 0 : [0x00, 0x40, 0x80][Int(mode)])
    f[2900 + 52] = tx ? 0 : mode                      // przy nadawaniu radio zeruje tryb
    f[2900 + 22] = tx ? 0x80 : 0
    put(vfo, 132); put(start, 144)
    return f
}
func edges(_ frames: [[UInt8]]) -> (Int, Int)? {
    var tracker = FT710ScopeWindowTracker(); var out: (Int, Int)?
    for f in frames { if let p = FT710ScopeFrame(f) { out = tracker.update(p).map { ($0.lowHz, $0.highHz) } } }
    return out
}
func same(_ a: (Int, Int)?, _ low: Int, _ high: Int) -> Bool { a.map { $0.0 == low && $0.1 == high } ?? false }

// Zgłoszenie z 29.12: span 200 kHz w radiu, program pokazywał 50 kHz w FIX i CURSOR
let fix = frame(mode: 2, span: 7, vfo: 14_280_000, start: 14_150_000)
let cursor = frame(mode: 1, span: 7, vfo: 14_280_000, start: 14_150_000)
let center = frame(mode: 0, span: 7, vfo: 14_250_000)
check(same(edges([fix, fix]), 14_150_000, 14_350_000), "FIX 200 kHz: 14150-14350")
check(same(edges([cursor, cursor]), 14_150_000, 14_350_000), "CURSOR 200 kHz: 14150-14350")
check(same(edges([center, center]), 14_150_000, 14_350_000), "CENTER ±100 kHz")

// Wszystkie spany we wszystkich trybach
for (i, hz) in FT710ScopeFrame.spans.enumerated() {
    for mode in 0...2 {
        let p = FT710ScopeFrame(frame(mode: UInt8(mode), span: UInt8(i), vfo: 14_200_000, start: 14_000_000))
        check(p?.window.spanHz == hz && p?.window.mode.rawValue == UInt8(mode), "span \(hz) Hz, tryb \(mode)")
    }
}

// Szerokość linii: 850 punktów to 850/790 spanu; sygnał z punktu 520 zrzutu leży w radiu na ok. 14274 kHz
let line = FT710ScopeFrame.amplitudes(frame(mode: 2, span: 7, vfo: 14_280_000, start: 14_150_000, peakAt: 520))
check(line.count == 790, "790 punktów okna")
if let at = line.firstIndex(of: 0xFF) {
    let hz = 14_150_000 + Int((Double(at) + 0.5) / Double(line.count) * 200_000)
    check(abs(hz - 14_274_200) < 500, "sygnał 14274 kHz pod właściwą częstotliwością (\(hz))")
} else { check(false, "sygnał w linii") }

// Zmiana trybu i spanu dopiero po potwierdzeniu, zmiana brzegu od razu
let fix50 = frame(mode: 2, span: 5, vfo: 14_280_000, start: 14_150_000)
let fix7 = frame(mode: 2, span: 7, vfo: 7_100_000, start: 7_000_000)
check(edges([fix]) == nil, "pierwsza ramka czeka na potwierdzenie")
check(same(edges([fix, fix, fix50]), 14_150_000, 14_350_000), "pojedyncza ramka z innym spanem nie zmienia skali")
check(same(edges([fix, fix, fix50, fix]), 14_150_000, 14_350_000), "po zakłóceniu zostaje poprzednia skala")
check(same(edges([fix, fix, fix50, fix50]), 14_150_000, 14_200_000), "potwierdzony span zmienia skalę")
check(same(edges([fix, fix, fix7]), 7_000_000, 7_200_000), "zmiana pasma w FIX od razu")

// Nadawanie: radio zeruje tryb okna, skala zostaje
let tx = frame(mode: 2, span: 7, vfo: 14_280_000, start: 14_150_000, tx: true)
check(same(edges([fix, fix, tx, tx, tx]), 14_150_000, 14_350_000), "nadawanie nie zmienia skali FIX")
check(same(edges([center, center, frame(mode: 0, span: 7, vfo: 14_260_000)]), 14_160_000, 14_360_000), "CENTER idzie za VFO")

// Ramki bez sensu
check(FT710ScopeFrame([UInt8](repeating: 0, count: 4096)) == nil, "ramka bez częstotliwości")
check(FT710ScopeFrame([UInt8](repeating: 0, count: 100)) == nil, "za krótka ramka")
check(FT710ScopeFrame(frame(mode: 0, span: 0x0C, vfo: 14_000_000)) == nil, "span spoza tabeli")

print("  zaliczone: \(passed), błędy: \(failed)")
exit(failed == 0 ? 0 : 1)
