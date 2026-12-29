import Foundation

/// Pilnowanie dźwięku nadawanego do radia (SSTV, RTTY, PSK) - sama logika, bez AVFoundation (testy na Linuksie).
/// Silnik audio potrafi stanąć w trakcie nadawania (zmiana urządzeń audio w systemie, np. zdalny pulpit). PTT zostaje
/// wtedy włączone i w eterze jest sama nośna, a pasek postępu, liczony zegarem, idzie dalej.
struct TXAudioMonitor {
    enum Verdict: Equatable {
        case ok
        case interrupted                         // dźwięk nie płynie - uruchomić ponownie
        case finished                            // cały sygnał powinien być już odtworzony
    }

    /// Tyle razy wznawiamy dźwięk w jednym nadawaniu; potem nadawanie się kończy.
    static let maxRestarts = 3
    /// Odtwarzacz stoi w miejscu dłużej niż tyle sekund - przerwa.
    static let stallLimit = 1.5
    /// Tyle przed końcem uznajemy sygnał za odtworzony w całości.
    static let endMargin = 0.25

    let duration: Double
    let startedAt: Double
    private(set) var restarts = 0
    private var position: Int64?
    private var advanced = false                 // odtwarzacz podaje pozycję i choć raz ruszył
    private var lastAdvance: Double

    init(duration: Double, now: Double) {
        self.duration = duration
        startedAt = now
        lastAdvance = now
    }

    func elapsed(_ now: Double) -> Double { max(0, now - startedAt) }

    /// Sprawdzenie co ok. 0,5 s. `position` - numer próbki odtwarzacza; nil - nieznany (wtedy liczy się tylko silnik).
    mutating func check(now: Double, engineRunning: Bool, position new: Int64?) -> Verdict {
        if !engineRunning { return elapsed(now) >= duration - Self.endMargin ? .finished : .interrupted }
        if let new, new != position {
            advanced = position != nil
            position = new
            lastAdvance = now
        }
        guard advanced, now - lastAdvance > Self.stallLimit else { return .ok }
        return elapsed(now) >= duration ? .finished : .interrupted
    }

    /// System zgłosił koniec odtwarzania: naprawdę koniec czy zatrzymanie w połowie.
    func completed(now: Double) -> Verdict {
        elapsed(now) >= duration - Self.endMargin ? .finished : .interrupted
    }

    /// Wznowienie: miejsce w sygnale (s), od którego grać dalej - według zegara, więc linie obrazu po przerwie są tam,
    /// gdzie oczekuje ich odbiorca, a nadawanie się nie wydłuża. nil - limit wznowień albo nie ma już czego grać.
    mutating func restart(now: Double) -> Double? {
        guard restarts < Self.maxRestarts, elapsed(now) < duration - Self.endMargin else { return nil }
        restarts += 1
        position = nil
        advanced = false
        lastAdvance = now
        return elapsed(now)
    }
}
