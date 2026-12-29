import Foundation

/// Jedno hasło w programie: serwis (np. „QSOStudio.clublog”) i konto (np. „secret” albo znak).
struct SecretKey: Hashable, Codable {
    var service: String
    var account: String
}

/// Dostęp do pęku kluczy - osobno, żeby logikę wspólnego wpisu dało się sprawdzić na Linuksie.
protocol KeychainBackend: AnyObject {
    /// Odczyt treści wpisu. macOS może wtedy zapytać o zgodę i czekać na odpowiedź.
    func read(_ key: SecretKey) -> KeychainRead
    /// Czy wpis jest i jaki ma jawny spis - bez odczytu treści, więc bez pytania o zgodę.
    func attributes(_ key: SecretKey) -> (exists: Bool, index: Data?)
    /// Nazwy wszystkich wpisów - bez odczytu treści. `nil` = błąd.
    func list() -> [SecretKey]?
    /// Nowy wpis; `false` także wtedy, gdy wpis już jest.
    func add(_ key: SecretKey, data: Data, index: Data?, label: String?) -> Bool
    /// Podmiana treści istniejącego wpisu w jednym kroku (bez usuwania).
    func update(_ key: SecretKey, data: Data, index: Data?) -> Bool
    @discardableResult func delete(_ key: SecretKey) -> Bool
}

enum KeychainRead: Equatable { case found(Data), missing, denied }

/// Wszystkie hasła programu w jednym wpisie pęku kluczy.
///
/// Program jest podpisywany bez certyfikatu Apple, więc po aktualizacji macOS uznaje go za obcy i pyta o zgodę na
/// każdy wpis z osobna. Przy jednym wpisie pyta raz.
///
/// Zasady, które chronią hasła:
/// - wspólny wpis zapisujemy tylko po jego udanym odczycie albo gdy na pewno go nie ma; odmowa, błąd
///   i nieczytelna treść nigdy nie kończą się zapisem,
/// - wpis jest podmieniany w jednym kroku, nigdy usuwany i dodawany od nowa,
/// - osobny wpis znika dopiero, gdy jego hasło odczytano z powrotem ze wspólnego,
/// - osobny wpis jest zawsze nowszy niż wspólny: powstaje tylko, gdy wspólnego nie dało się zapisać (albo zapisała
///   go starsza wersja programu), i przy następnym odczycie jest do niego dołączany.
///
/// Pęk kluczy czyta i zapisuje tylko kolejka `io`. Wątek główny korzysta z pamięci i nigdy nie czeka na zgodę.
final class KeychainVault: @unchecked Sendable {
    static let vaultKey = SecretKey(service: "QSOStudio", account: "passwords")
    private static let label = "QSO Studio - hasła"
    private static let prefix = "QSOStudio."
    /// Wcześniejsze nazwy programu - hasła zapisane przez MacLoggera albo FT710Control. Tych wpisów nie usuwamy.
    private static let legacyPrefixes = ["MacLogger.", "FT710Control."]

    private struct Entry: Codable { var service: String; var account: String; var password: String }
    private struct Payload: Codable { var version = 1; var entries: [Entry] }

    private let backend: KeychainBackend
    private let retryAfter: TimeInterval
    private let saveRemoved: ([SecretKey]) -> Void
    private let io = DispatchQueue(label: "qsostudio.keychain", qos: .userInitiated)

    // Pod blokadą - dostępne z każdego wątku. Blokada nigdy nie jest trzymana podczas pracy z pękiem kluczy.
    private let lock = NSLock()
    /// Znane hasła; `nil` = wiadomo, że hasła nie ma.
    private var known: [SecretKey: String?] = [:]
    /// Hasła usunięte przez użytkownika - żeby nie wróciły ze starego wpisu ani po nieudanym zapisie.
    private var removed: Set<SecretKey>
    private var index: Set<SecretKey>?

    // Tylko na kolejce `io`.
    private var vault: [SecretKey: String] = [:]
    private var vaultExists = false
    private var loaded = false
    private var deniedAt: [SecretKey: Date] = [:]

    /// `removed` to same nazwy (serwis i konto), bez haseł. `retryAfter`: po odmowie nie pytamy od razu ponownie,
    /// bo kilka serwisów naraz pokazałoby kilka okien pod rząd.
    init(backend: KeychainBackend, retryAfter: TimeInterval = 60,
         loadRemoved: () -> [SecretKey], saveRemoved: @escaping ([SecretKey]) -> Void) {
        self.backend = backend
        self.retryAfter = retryAfter
        self.saveRemoved = saveRemoved
        removed = Set(loadRemoved())
    }

    // MARK: Dla programu

    /// Hasło; z pamięci od razu, a za pierwszym razem z pęku kluczy (w tle).
    func get(_ key: SecretKey) async -> String? {
        if let hit = cached(key) { return hit }
        return await withCheckedContinuation { done in
            io.async { done.resume(returning: self.fetch(key)) }
        }
    }

    /// Od razu widoczne w programie, zapis do pęku kluczy w tle.
    func set(_ password: String, _ key: SecretKey) {
        AppLog.registerSecret(password)                        // hasło nigdy nie trafi do dziennika programu
        locked {
            known[key] = .some(password)
            if removed.remove(key) != nil { saveRemoved(Array(removed)) }
        }
        io.async { self.store(password, key) }
    }

    func delete(_ key: SecretKey) {
        locked {
            known[key] = .some(nil)
            if removed.insert(key).inserted { saveRemoved(Array(removed)) }
        }
        io.async { self.erase(key) }
    }

    /// Czy hasło jest zapisane - bez odczytu treści, więc macOS nie pyta o zgodę.
    func exists(_ key: SecretKey) -> Bool {
        if let hit = cached(key) { return hit != nil }
        if locked({ removed.contains(key) }) { return false }
        if storedIndex().contains(key) { return true }
        return ([key] + legacyKeys(key)).contains { backend.attributes($0).exists }
    }

    /// Przy starcie, w tle: odczyt wspólnego wpisu i dołączenie osobnych. Pytanie macOS pojawia się od razu.
    func warmUp() {
        io.async {
            let started = Date()
            guard self.ensureLoaded(), !self.vault.isEmpty else { return }
            AppLog.info("Pęk kluczy", String(format: "wczytane hasła: %d (%.1f s)", self.vault.count, Date().timeIntervalSince(started)))
        }
    }

    /// Przy zamykaniu programu: czeka na zapisy, ale nie dłużej niż `timeout` (może wisieć pytanie o zgodę).
    @discardableResult
    func flush(timeout: TimeInterval) -> Bool {
        let done = DispatchSemaphore(value: 0)
        io.async { done.signal() }
        return done.wait(timeout: .now() + timeout) == .success
    }

    // MARK: Pamięć

    private func locked<T>(_ body: () -> T) -> T {
        lock.lock(); defer { lock.unlock() }
        return body()
    }

    private func cached(_ key: SecretKey) -> String?? { locked { known[key] } }

    /// Zapamiętuje odczytaną wartość, chyba że użytkownik w tym czasie wpisał lub usunął hasło - wtedy liczy się jego zmiana.
    @discardableResult
    private func learn(_ password: String?, _ key: SecretKey) -> String? {
        if let password { AppLog.registerSecret(password) }
        return locked {
            if let newer = known[key] { return newer }
            known[key] = .some(password)
            return password
        }
    }

    private func storedIndex() -> Set<SecretKey> {
        if let index = locked({ index }) { return index }
        let names = Self.decodeIndex(backend.attributes(Self.vaultKey).index)
        return locked {
            if index == nil { index = names }
            return index ?? names
        }
    }

    private func legacyKeys(_ key: SecretKey) -> [SecretKey] {
        guard key.service.hasPrefix(Self.prefix) else { return [] }
        let name = key.service.dropFirst(Self.prefix.count)
        return Self.legacyPrefixes.map { SecretKey(service: $0 + name, account: key.account) }
    }

    // MARK: Kolejka `io`

    private func readText(_ key: SecretKey) -> (text: String?, denied: Bool) {
        if let last = deniedAt[key], Date().timeIntervalSince(last) < retryAfter { return (nil, true) }
        let started = Date()
        let result = backend.read(key)
        let took = Date().timeIntervalSince(started)
        if took > 1 { AppLog.warn("Pęk kluczy", String(format: "odczyt %@ trwał %.1f s", key.service, took)) }
        switch result {
        case .missing:
            return (nil, false)
        case .found(let data):
            if let text = String(data: data, encoding: .utf8) { deniedAt[key] = nil; return (text, false) }
        case .denied:
            break
        }
        deniedAt[key] = Date()
        AppLog.warn("Pęk kluczy", "brak dostępu do \(key.service)")
        return (nil, true)
    }

    /// Wczytuje wspólny wpis i dołącza osobne. `false` = nie dało się go odczytać, więc nie wolno go też zapisać.
    private func ensureLoaded() -> Bool {
        if loaded { return true }
        let stored = readText(Self.vaultKey)
        if stored.denied { return false }
        if let text = stored.text {
            guard let entries = Self.decode(text) else {
                deniedAt[Self.vaultKey] = Date()
                AppLog.error("Pęk kluczy", "nieczytelny wspólny wpis z hasłami - zostaje bez zmian")
                return false
            }
            vault = entries
            vaultExists = true
        }
        loaded = true
        absorbSeparateItems()
        for (key, password) in vault { learn(password, key) }
        return true
    }

    /// Przenosi osobne wpisy do wspólnego. Przerwane w dowolnym miejscu niczego nie gubi: osobne wpisy
    /// zostają, aż ich hasła wrócą z zapisanego wspólnego wpisu.
    private func absorbSeparateItems() {
        let erased = locked { removed }
        let before = vault
        for key in erased { vault[key] = nil }
        var moved: [SecretKey] = []
        for key in backend.list() ?? [] where key.service.hasPrefix(Self.prefix) {
            if erased.contains(key) { backend.delete(key); continue }
            guard let password = readText(key).text else { continue }        // odmowa - wpis zostaje na swoim miejscu
            vault[key] = password
            moved.append(key)
        }
        guard vault != before || !moved.isEmpty else { return }
        guard vault == before || write() else { return }
        guard !moved.isEmpty, verified() else { return }
        moved.forEach { backend.delete($0) }
        AppLog.info("Pęk kluczy", "przeniesione do wspólnego wpisu: \(moved.count)")
    }

    private func write() -> Bool {
        guard loaded, let data = Self.encode(vault), let names = try? JSONEncoder().encode(Self.sorted(vault.keys)) else { return false }
        let ok = vaultExists ? backend.update(Self.vaultKey, data: data, index: names)
                             : backend.add(Self.vaultKey, data: data, index: names, label: Self.label)
        if ok {
            vaultExists = true
            let keys = Set(vault.keys)
            locked { index = keys }
        } else {
            AppLog.error("Pęk kluczy", "nie udało się zapisać wspólnego wpisu z hasłami")
        }
        return ok
    }

    /// Czy w pęku kluczy naprawdę jest to, co w pamięci - razem ze spisem, z którego korzysta `exists`.
    private func verified() -> Bool {
        guard case .found(let data) = backend.read(Self.vaultKey), let text = String(data: data, encoding: .utf8),
              Self.decode(text) == vault,
              Self.decodeIndex(backend.attributes(Self.vaultKey).index) == Set(vault.keys) else {
            AppLog.warn("Pęk kluczy", "wspólny wpis niepotwierdzony - osobne wpisy zostają")
            return false
        }
        return true
    }

    private func fetch(_ key: SecretKey) -> String? {
        if let hit = cached(key) { return hit }
        let open = ensureLoaded()
        if let hit = cached(key) { return hit }
        if locked({ removed.contains(key) }) { return nil }
        let own = readText(key)
        if let text = own.text {
            if open { store(text, key) }
            return learn(text, key)
        }
        // Bez zapamiętywania: po odmowie spróbujemy znowu. Starszego hasła spod dawnej nazwy wtedy nie bierzemy.
        if own.denied || (!open && storedIndex().contains(key)) { return nil }
        for legacy in legacyKeys(key) {
            let old = readText(legacy)
            if old.denied { return nil }
            if let text = old.text {
                store(text, key)
                return learn(text, key)
            }
        }
        return open ? learn(nil, key) : nil
    }

    private func store(_ password: String, _ key: SecretKey) {
        if ensureLoaded() {
            vault[key] = password
            if write() {
                if backend.attributes(key).exists { backend.delete(key) }
                return
            }
        }
        // Wspólny wpis niedostępny - hasło trafia do osobnego i zostanie dołączone później.
        let data = Data(password.utf8)
        if backend.update(key, data: data, index: nil) || backend.add(key, data: data, index: nil, label: nil) { return }
        backend.delete(key)
        if !backend.add(key, data: data, index: nil, label: nil) {
            AppLog.error("Pęk kluczy", "nie udało się zapisać hasła \(key.service)")
        }
    }

    private func erase(_ key: SecretKey) {
        if backend.attributes(key).exists { backend.delete(key) }
        if ensureLoaded(), vault.removeValue(forKey: key) != nil { _ = write() }
    }

    // MARK: Zapis

    private static func sorted<S: Sequence>(_ keys: S) -> [SecretKey] where S.Element == SecretKey {
        keys.sorted { ($0.service, $0.account) < ($1.service, $1.account) }
    }

    private static func encode(_ vault: [SecretKey: String]) -> Data? {
        let entries = sorted(vault.keys).map { Entry(service: $0.service, account: $0.account, password: vault[$0] ?? "") }
        return try? JSONEncoder().encode(Payload(entries: entries))
    }

    private static func decode(_ text: String) -> [SecretKey: String]? {
        guard let payload = try? JSONDecoder().decode(Payload.self, from: Data(text.utf8)), payload.version == 1 else { return nil }
        return Dictionary(payload.entries.map { (SecretKey(service: $0.service, account: $0.account), $0.password) },
                          uniquingKeysWith: { _, last in last })
    }

    private static func decodeIndex(_ data: Data?) -> Set<SecretKey> {
        Set(data.flatMap { try? JSONDecoder().decode([SecretKey].self, from: $0) } ?? [])
    }
}
