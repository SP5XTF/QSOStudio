import Foundation
import Security

/// Hasła w pęku kluczy macOS (zamiast w zwykłych ustawieniach aplikacji).
///
/// Wszystkie są w jednym wpisie (`KeychainVault`), żeby po aktualizacji programu macOS pytał o zgodę raz, a nie
/// o każde hasło. Odczyt potrafi czekać na odpowiedź użytkownika, dlatego `get` jest asynchroniczne: wywołane
/// z wątku głównego nie zatrzymuje programu. `warmUp()` czyta hasła w tle przy starcie.
enum Keychain {
    private static let removedKey = "keychain.removed"
    private static let vault = KeychainVault(
        backend: SystemKeychain(),
        loadRemoved: {
            (UserDefaults.standard.data(forKey: removedKey)).flatMap { try? JSONDecoder().decode([SecretKey].self, from: $0) } ?? []
        },
        saveRemoved: { UserDefaults.standard.set(try? JSONEncoder().encode($0), forKey: removedKey) })

    static func get(service: String, account: String) async -> String? {
        await vault.get(SecretKey(service: service, account: account))
    }

    static func set(_ password: String, service: String, account: String) {
        vault.set(password, SecretKey(service: service, account: account))
    }

    static func delete(service: String, account: String) {
        vault.delete(SecretKey(service: service, account: account))
    }

    /// Czy hasło jest zapisane - bez odczytu, więc macOS nie pyta o zgodę.
    static func exists(service: String, account: String) -> Bool {
        vault.exists(SecretKey(service: service, account: account))
    }

    static func warmUp() { vault.warmUp() }

    /// Przy zamykaniu programu: hasło wpisane tuż przed zamknięciem zdąży się zapisać.
    static func flush() {
        if !vault.flush(timeout: 3) { AppLog.warn("Pęk kluczy", "zamknięcie bez czekania na pęk kluczy") }
    }
}

/// Prawdziwy pęk kluczy.
private final class SystemKeychain: KeychainBackend {
    private func query(_ key: SecretKey) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: key.service,
         kSecAttrAccount as String: key.account]
    }

    func read(_ key: SecretKey) -> KeychainRead {
        var search = query(key)
        search[kSecReturnData as String] = true
        search[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        let status = SecItemCopyMatching(search as CFDictionary, &result)
        if status == errSecItemNotFound { return .missing }
        guard status == errSecSuccess, let data = result as? Data else { return .denied }
        return .found(data)
    }

    func attributes(_ key: SecretKey) -> (exists: Bool, index: Data?) {
        var search = query(key)
        search[kSecReturnAttributes as String] = true
        search[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(search as CFDictionary, &result) == errSecSuccess else { return (false, nil) }
        return (true, (result as? [String: Any])?[kSecAttrGeneric as String] as? Data)
    }

    func list() -> [SecretKey]? {
        let search: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                     kSecReturnAttributes as String: true,
                                     kSecMatchLimit as String: kSecMatchLimitAll]
        var result: AnyObject?
        let status = SecItemCopyMatching(search as CFDictionary, &result)
        if status == errSecItemNotFound { return [] }
        guard status == errSecSuccess, let items = result as? [[String: Any]] else { return nil }
        return items.compactMap { item in
            guard let service = item[kSecAttrService as String] as? String,
                  let account = item[kSecAttrAccount as String] as? String else { return nil }
            return SecretKey(service: service, account: account)
        }
    }

    func add(_ key: SecretKey, data: Data, index: Data?, label: String?) -> Bool {
        var item = query(key)
        item[kSecValueData as String] = data
        if let index { item[kSecAttrGeneric as String] = index }
        if let label { item[kSecAttrLabel as String] = label }        // nazwa widoczna w pytaniu macOS o zgodę
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    func update(_ key: SecretKey, data: Data, index: Data?) -> Bool {
        var changes: [String: Any] = [kSecValueData as String: data]
        if let index { changes[kSecAttrGeneric as String] = index }
        return SecItemUpdate(query(key) as CFDictionary, changes as CFDictionary) == errSecSuccess
    }

    func delete(_ key: SecretKey) -> Bool {
        SecItemDelete(query(key) as CFDictionary) == errSecSuccess
    }
}
