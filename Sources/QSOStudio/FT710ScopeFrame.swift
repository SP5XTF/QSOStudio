import Foundation

/// Ramka skopu FT-710 (4096 bajtów z FT4222): widmo i opis okna, które radio ma na ekranie. Bez USB i interfejsu -
/// testy w `Tests/Linux/scope`.
///
/// Opis zaczyna się od bajtu 2900 (pozycje niżej liczone od niego):
/// - 22: bit 7 = nadawanie (radio zeruje wtedy tryb okna),
/// - 32: span w młodszych 4 bitach (0 = 1 kHz … 9 = 1 MHz). Starsze 4 bity to znacznik trybu: 4 = CURSOR, 8 = FIX.
///   Czytanie całego bajtu dawało w FIX i CURSOR numer spoza tabeli i zawsze 50 kHz,
/// - 52: tryb okna: 0 = CENTER, 1 = CURSOR, 2 = FIX,
/// - 132: częstotliwość VFO (Hz, 4 bajty, najstarszy pierwszy),
/// - 144: dolny brzeg okna w CURSOR i FIX (Hz, jak wyżej).
///
/// Znaczenie bajtów 22, 32 i 144 oraz potwierdzanie okna drugą ramką: wfview (GPL-3) i n1mm-scope-bridge (GPL-3),
/// szerokość linii: RigControl Web - patrz THIRD_PARTY_NOTICES.md.
struct FT710ScopeFrame: Equatable {
    enum Mode: UInt8 { case center = 0, cursor = 1, fixed = 2 }

    /// Okno skopu. `startHz` ma znaczenie tylko w CURSOR i FIX (w CENTER zawsze 0).
    struct Window: Equatable {
        var mode: Mode
        var spanHz: Int
        var startHz: Int
    }

    static let size = 4096
    static let statusOffset = 2900
    static let spans = [1_000, 2_000, 5_000, 10_000, 20_000, 50_000, 100_000, 200_000, 500_000, 1_000_000]

    /// Radio wysyła 850 punktów, ale na ustawiony span przypada środkowych 790 - po 30 z każdej strony leży poza
    /// oknem widocznym w radiu. Bez ich odcięcia sygnały przy brzegach wypadały o 3,5% spanu za blisko środka.
    static let rawPoints = 850
    static let guardPoints = 30
    static let points = rawPoints - 2 * guardPoints

    let window: Window
    let vfoHz: Int
    let transmitting: Bool

    /// nil - opis nie ma sensu (np. ramka przesunięta).
    init?(_ frame: [UInt8]) {
        guard frame.count >= Self.size else { return nil }
        func byte(_ i: Int) -> UInt8 { frame[Self.statusOffset + i] }
        func uint32(_ i: Int) -> Int { (0..<4).reduce(0) { $0 << 8 | Int(byte(i + $1)) } }

        let spanIndex = Int(byte(32) & 0x0F)
        let vfo = uint32(132), start = uint32(144)
        guard spanIndex < Self.spans.count, Self.plausible(vfo), let mode = Mode(rawValue: byte(52)) else { return nil }
        if mode != .center, start > Self.maxHz { return nil }
        window = Window(mode: mode, spanHz: Self.spans[spanIndex], startHz: mode == .center ? 0 : start)
        vfoHz = vfo
        transmitting = byte(22) & 0x80 != 0
    }

    private static let maxHz = 80_000_000
    private static func plausible(_ hz: Int) -> Bool { hz >= 20_000 && hz <= maxHz }

    /// Widmo okna: bajty są zanegowane przez radio, po negacji większa wartość = silniejszy sygnał.
    static func amplitudes(_ frame: [UInt8]) -> [UInt8] {
        frame[guardPoints..<(rawPoints - guardPoints)].map { ~$0 }
    }
}

/// Okno do narysowania: radio przepisuje opis w trakcie wysyłania ramki, więc nowy tryb albo span liczy się dopiero,
/// gdy powtórzy go następna ramka. Przy nadawaniu zostaje okno sprzed nadawania.
struct FT710ScopeWindowTracker {
    private(set) var window: FT710ScopeFrame.Window?
    private var candidate: FT710ScopeFrame.Window?

    /// Granice okna dla ramki; nil - okno jeszcze niepotwierdzone (początek odbioru).
    mutating func update(_ frame: FT710ScopeFrame) -> (window: FT710ScopeFrame.Window, lowHz: Int, highHz: Int)? {
        if !frame.transmitting || window == nil { accept(frame.window) }
        guard let window else { return nil }
        let low = window.mode == .center ? max(frame.vfoHz - window.spanHz / 2, 0) : window.startHz
        return (window, low, low + window.spanHz)
    }

    private mutating func accept(_ new: FT710ScopeFrame.Window) {
        // sam brzeg (zmiana pasma, okno CURSOR idące za VFO) - od razu, inaczej skala stałaby przez całe strojenie
        if let window, window.mode == new.mode, window.spanHz == new.spanHz {
            self.window = new
            candidate = nil
        } else if let last = candidate, last.mode == new.mode, last.spanHz == new.spanHz {
            window = new
            candidate = nil
        } else {
            candidate = new
        }
    }
}
