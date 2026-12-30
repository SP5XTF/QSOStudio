import Foundation

/// Opcjonalne zabezpieczenie nadawania (Konfiguracja → Program → „Wymagaj odblokowania nadawania”).
/// Domyślnie wyłączone: nadawanie działa od razu, gdy radio jest połączone. Włączone: na panelu TX jest przełącznik
/// „Odblokuj TX”, po każdym uruchomieniu programu wyłączony, i bez niego żadna emisja nie nadaje.
enum TXLock {
    static let storageKey = "tx.requireUnlock"

    static var enabled: Bool { UserDefaults.standard.bool(forKey: storageKey) }

    /// Czy wolno nadawać: bez zabezpieczenia zawsze, z nim - tylko po zaznaczeniu „Odblokuj TX”.
    static func armed(lock: Bool, unlocked: Bool) -> Bool { !lock || unlocked }

    /// Czy przygotować mikrofon Maca do nadawania. Bez zabezpieczenia dopiero przy połączonym radiu, żeby mikrofon
    /// nie był włączony przez cały czas pracy programu.
    static func micNeeded(lock: Bool, unlocked: Bool, connected: Bool) -> Bool { lock ? unlocked : connected }

    /// Komunikat, gdy nie można nadawać z powodu braku radia albo (z zabezpieczeniem) braku zgody.
    static var requirement: String {
        enabled ? L("Nadawanie wymaga połączenia z radiem i zaznaczenia „Odblokuj TX”.")
                : L("Nadawanie wymaga połączenia z radiem.")
    }
}
