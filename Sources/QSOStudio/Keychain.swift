import Foundation
import Security

/// Hasła w pęku kluczy macOS (zamiast w zwykłych ustawieniach aplikacji).
///
/// Odczyt hasła z pęku kluczy potrafi trwać kilka-kilkanaście sekund (pierwszy odczyt po uruchomieniu, a po każdej
/// aktualizacji programu macOS pyta o zgodę). Wywołany z wątku głównego - np. przy wysyłce QSO po zapisie
/// łączności - zatrzymywał cały program. Dlatego hasła są pamiętane w pamięci programu (każde czytane z pęku
/// najwyżej raz na uruchomienie), a `warmUp()` przy starcie czyta je w tle.
enum Keychain {
    private static let lock = NSLock()
    /// Odczytane hasła; `nil` w słowniku = wiadomo, że wpisu nie ma.
    nonisolated(unsafe) private static var cache: [String: String?] = [:]
    private static func key(_ service: String, _ account: String) -> String { service + "\u{1}" + account }

    private static func cached(_ service: String, _ account: String) -> String?? {
        lock.lock(); defer { lock.unlock() }
        return cache[key(service, account)]
    }
    private static func remember(_ value: String?, _ service: String, _ account: String) {
        lock.lock(); cache[key(service, account)] = .some(value); lock.unlock()
    }
    private static func forget(_ service: String, _ account: String) {
        lock.lock(); cache[key(service, account)] = nil; lock.unlock()
    }

    private static func query(service: String, account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    @discardableResult
    static func set(_ password: String, service: String, account: String) -> Bool {
        SecItemDelete(query(service: service, account: account) as CFDictionary)
        var item = query(service: service, account: account)
        item[kSecValueData as String] = Data(password.utf8)
        let ok = SecItemAdd(item as CFDictionary, nil) == errSecSuccess
        if ok { remember(password, service, account) } else { forget(service, account) }
        return ok
    }

    /// Wcześniejsze nazwy programu - hasła zapisane przez MacLoggera albo FT710Control.
    private static let legacyPrefixes = ["MacLogger.", "FT710Control."]

    private static func legacyServices(for service: String) -> [String] {
        guard service.hasPrefix("QSOStudio.") else { return [] }
        let name = service.dropFirst("QSOStudio.".count)
        return legacyPrefixes.map { $0 + name }
    }

    /// Hasło; brak pod nową nazwą - szuka pod starą (MacLogger, FT710Control) i przenosi do QSO Studio.
    static func get(service: String, account: String) -> String? {
        if let hit = cached(service, account) { return hit }
        let started = Date()
        defer {
            let took = Date().timeIntervalSince(started)
            if took > 1 {
                AppLog.warn("Pęk kluczy", String(format: "odczyt hasła %@ trwał %.1f s%@", service, took,
                                                 Thread.isMainThread ? " (wątek główny)" : ""))
            }
        }
        switch read(service: service, account: account) {
        case .found(let password):
            AppLog.registerSecret(password)                    // hasło nigdy nie trafi do dziennika programu
            remember(password, service, account)
            return password
        case .denied:
            return nil                                         // odmowa / błąd - bez zapamiętywania, spróbujemy znowu
        case .missing:
            break
        }
        for legacy in legacyServices(for: service) {
            if case .found(let password) = read(service: legacy, account: account) {
                AppLog.registerSecret(password)
                set(password, service: service, account: account)
                return password
            }
        }
        remember(nil, service, account)
        return nil
    }

    private enum ReadResult { case found(String), missing, denied }

    private static func read(service: String, account: String) -> ReadResult {
        var search = query(service: service, account: account)
        search[kSecReturnData as String] = true
        search[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        let status = SecItemCopyMatching(search as CFDictionary, &result)
        if status == errSecItemNotFound { return .missing }
        guard status == errSecSuccess, let data = result as? Data,
              let text = String(data: data, encoding: .utf8) else { return .denied }
        return .found(text)
    }

    /// Przy starcie programu, w tle: odczyt wszystkich haseł QSO Studio, żeby później (np. wysyłka po zapisie
    /// QSO) brać je z pamięci. Ewentualne pytania macOS o dostęp pojawią się od razu po uruchomieniu.
    static func warmUp() {
        DispatchQueue.global(qos: .utility).async {
            let search: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                         kSecReturnAttributes as String: true,
                                         kSecMatchLimit as String: kSecMatchLimitAll]
            var result: AnyObject?
            guard SecItemCopyMatching(search as CFDictionary, &result) == errSecSuccess,
                  let items = result as? [[String: Any]] else { return }
            let started = Date()
            var count = 0
            for item in items {
                guard let service = item[kSecAttrService as String] as? String, service.hasPrefix("QSOStudio."),
                      let account = item[kSecAttrAccount as String] as? String,
                      cached(service, account) == nil else { continue }
                _ = get(service: service, account: account)
                count += 1
            }
            if count > 0 {
                AppLog.info("Pęk kluczy", String(format: "wczytane hasła: %d (%.1f s)", count, Date().timeIntervalSince(started)))
            }
        }
    }

    /// Czy wpis istnieje - bez odczytu samego hasła, więc macOS nie pyta o zgodę.
    static func exists(service: String, account: String) -> Bool {
        ([service] + legacyServices(for: service)).contains { name in
            var search = query(service: name, account: account)
            search[kSecReturnAttributes as String] = true
            search[kSecMatchLimit as String] = kSecMatchLimitOne
            var result: AnyObject?
            return SecItemCopyMatching(search as CFDictionary, &result) == errSecSuccess
        }
    }

    static func delete(service: String, account: String) {
        SecItemDelete(query(service: service, account: account) as CFDictionary)
        remember(nil, service, account)
    }
}
