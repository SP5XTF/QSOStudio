import Foundation

/// Kiedy wolno ponownie uruchomić tor dźwięku. Start silnika trwa zwykle ułamek sekundy, ale gdy macOS nie oddaje
/// urządzeń audio (np. monitor z głośnikami jest wyłączony), potrafi trwać kilkanaście sekund i blokuje okno.
/// Dlatego po powolnej próbie przerwa jest dłuższa, a przy uśpionym Macu prób nie ma wcale.
/// Czas w sekundach od startu systemu, bez uśpienia (`systemUptime`).
struct AudioRecoveryPolicy {
    static let minimumPause = 10.0
    static let maximumPause = 300.0

    private(set) var asleep = false
    /// Zgłoszenie odrzucone (uśpienie albo przerwa między próbami) - do wykonania, gdy znów będzie wolno.
    private(set) var missed = false
    private var nextAllowed = -Double.infinity

    /// Dziesięć razy dłuższa niż próba: okno stoi najwyżej ok. 1/10 czasu.
    static func pause(afterAttemptLasting duration: Double) -> Double {
        min(maximumPause, max(minimumPause, duration * 10))
    }

    func allows(now: Double) -> Bool { !asleep && now >= nextAllowed }

    mutating func skipped() { missed = true }

    mutating func attempted(started: Double, ended: Double) {
        missed = false
        nextAllowed = ended + Self.pause(afterAttemptLasting: ended - started)
    }

    mutating func willSleep() { asleep = true }

    /// Wybudzenie: urządzenia wracają, więc próba od razu.
    mutating func didWake() {
        asleep = false
        nextAllowed = -.infinity
    }
}
