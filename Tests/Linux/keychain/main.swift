import Foundation

// Wspólny wpis z hasłami: prawdziwy KeychainVault i podstawiony pęk kluczy, który jak macOS pyta o zgodę
// na każdy wpis utworzony przez inną wersję programu.
var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String, _ detail: @autoclosure () -> String = "") {
    if ok { passed += 1 } else { failed += 1; print("  ✗ \(name) \(detail())") }
}
AppLog.use(folder: FileManager.default.temporaryDirectory.appendingPathComponent("keychaintest-\(UUID().uuidString)"))

final class Disk {
    struct Item { var data: Data; var index: Data?; var trusted: Set<Int> }
    var items: [SecretKey: Item] = [:]
    var removed: [SecretKey] = []
}

final class FakeKeychain: KeychainBackend {
    enum Answer { case always, deny }
    let disk: Disk, version: Int
    var answer: (SecretKey) -> Answer = { _ in .always }
    var prompts: [SecretKey] = []
    var onPrompt: () -> Void = {}
    var mainThreadReads = 0
    var failWrites = false, dropIndex = false, listFails = false
    /// Po tylu zmianach program „ginie”: dalej nic się nie zapisuje.
    var changesLeft = Int.max
    init(_ disk: Disk, version: Int) { self.disk = disk; self.version = version }

    private func change() -> Bool {
        if failWrites || changesLeft <= 0 { return false }
        changesLeft -= 1
        return true
    }
    func read(_ key: SecretKey) -> KeychainRead {
        if Thread.isMainThread { mainThreadReads += 1 }
        guard let item = disk.items[key] else { return .missing }
        if !item.trusted.contains(version) {
            prompts.append(key)
            onPrompt()
            if answer(key) == .deny { return .denied }
            disk.items[key]?.trusted.insert(version)
        }
        return .found(item.data)
    }
    func attributes(_ key: SecretKey) -> (exists: Bool, index: Data?) { (disk.items[key] != nil, disk.items[key]?.index) }
    func list() -> [SecretKey]? { listFails ? nil : disk.items.keys.sorted { $0.service + $0.account < $1.service + $1.account } }
    func add(_ key: SecretKey, data: Data, index: Data?, label: String?) -> Bool {
        guard disk.items[key] == nil, change() else { return false }
        disk.items[key] = .init(data: data, index: dropIndex ? nil : index, trusted: [version])
        return true
    }
    func update(_ key: SecretKey, data: Data, index: Data?) -> Bool {
        guard disk.items[key] != nil, change() else { return false }
        disk.items[key]!.data = data
        if let index, !dropIndex { disk.items[key]!.index = index }
        return true
    }
    func delete(_ key: SecretKey) -> Bool {
        guard change() else { return false }
        return disk.items.removeValue(forKey: key) != nil
    }
}

let names = ["QRZ:SP5XTF", "clublog:secret", "clublog:secret2", "eqsl:secret", "hrdlog:secret", "cluster:password", "KST:SP5XTF", "HamQTH:SP5XTF"]
func key(_ s: String, _ prefix: String = "QSOStudio.") -> SecretKey {
    let p = s.split(separator: ":").map(String.init)
    return SecretKey(service: prefix + p[0], account: p[1])
}
let vaultKey = KeychainVault.vaultKey
/// Dysk po starej wersji programu: każde hasło osobno.
func oldDisk() -> Disk {
    let d = Disk()
    for n in names { d.items[key(n)] = .init(data: Data("haslo-\(n)".utf8), index: nil, trusted: [1]) }
    return d
}
func open(_ disk: Disk, _ version: Int, retry: TimeInterval = 60, _ setup: (FakeKeychain) -> Void = { _ in }) -> (KeychainVault, FakeKeychain) {
    let b = FakeKeychain(disk, version: version)
    setup(b)
    return (KeychainVault(backend: b, retryAfter: retry, loadRemoved: { disk.removed }, saveRemoved: { disk.removed = $0 }), b)
}
func allThere(_ v: KeychainVault) async -> Bool {
    for n in names { if await v.get(key(n)) != "haslo-\(n)" { return false } }
    return true
}
func separate(_ d: Disk) -> Int { d.items.keys.filter { $0.service.hasPrefix("QSOStudio.") }.count }

func run() async {
    // przeniesienie i kolejne wersje
    do {
        let d = oldDisk()
        let (v, b) = open(d, 2)
        check(names.allSatisfy { v.exists(key($0)) } && b.prompts.isEmpty, "przed odczytem widać zapisane hasła, bez pytania")
        v.warmUp(); v.flush(timeout: 5)
        check(b.prompts.count == names.count, "pierwsza wersja pyta o każdy stary wpis raz", "\(b.prompts.count)")
        let ok = await allThere(v)
        check(ok && separate(d) == 0 && d.items.count == 1, "wszystko w jednym wpisie")
        for version in 3...5 {
            let (n, nb) = open(d, version)
            check(names.allSatisfy { n.exists(key($0)) } && !n.exists(key("eqsl:brak")) && nb.prompts.isEmpty, "spis bez pytania")
            n.warmUp()
            let ok = await allThere(n)
            check(ok && nb.prompts == [vaultKey], "wersja \(version): jedno pytanie", "\(nb.prompts)")
        }
        let (same, sb) = open(d, 5)
        let ok2 = await allThere(same)
        check(ok2 && sb.prompts.isEmpty, "ta sama wersja po ponownym starcie nie pyta")
    }
    // przerwanie po każdej kolejnej zmianie na dysku
    for n in 0...(names.count + 2) {
        let d = oldDisk()
        let (v, _) = open(d, 2) { $0.changesLeft = n }
        v.warmUp(); v.flush(timeout: 5)
        let (next, _) = open(d, 2)
        let ok = await allThere(next)
        check(ok, "przerwanie po \(n) zmianach niczego nie gubi")
        next.flush(timeout: 5)
        check(separate(d) == 0, "następny start kończy przenoszenie po \(n) zmianach")
    }
    // odmowa przy części starych wpisów
    do {
        let d = oldDisk()
        let (v, _) = open(d, 2) { $0.answer = { $0 == key("eqsl:secret") ? .deny : .always } }
        let denied = await v.get(key("eqsl:secret"))
        let other = await v.get(key("clublog:secret"))
        check(denied == nil && other == "haslo-clublog:secret", "odmowa dotyczy tylko jednego hasła")
        check(d.items[key("eqsl:secret")] != nil && v.exists(key("eqsl:secret")), "odmówiony wpis zostaje")
        let (next, _) = open(d, 3)
        let ok = await allThere(next)
        check(ok && separate(d) == 0, "po zgodzie dołącza do wspólnego")
    }
    // odmowa dostępu do wspólnego wpisu
    do {
        let d = oldDisk()
        let (v, _) = open(d, 2); v.warmUp(); v.flush(timeout: 5)
        let before = d.items[vaultKey]!.data
        let (no, nb) = open(d, 3) { $0.answer = { _ in .deny } }
        no.warmUp()
        for n in names { let p = await no.get(key(n)); check(p == nil, "bez zgody nie ma hasła") }
        check(nb.prompts == [vaultKey], "po odmowie nie ma serii pytań", "\(nb.prompts.count)")
        check(names.allSatisfy { no.exists(key($0)) }, "odmowa nie udaje, że haseł nie ma")
        no.set("nowe-eqsl", key("eqsl:secret"))
        no.delete(key("hrdlog:secret"))
        no.flush(timeout: 5)
        check(d.items[vaultKey]!.data == before, "wspólny wpis po odmowie bez zmian")
        let now = await no.get(key("eqsl:secret"))
        check(now == "nowe-eqsl" && !no.exists(key("hrdlog:secret")), "zmiany działają od razu")
        let (next, _) = open(d, 4)
        check(!next.exists(key("hrdlog:secret")), "usunięte nie wraca w spisie")
        let a = await next.get(key("eqsl:secret")), h = await next.get(key("hrdlog:secret")), q = await next.get(key("QRZ:SP5XTF"))
        check(a == "nowe-eqsl" && h == nil && q == "haslo-QRZ:SP5XTF", "po zgodzie: nowe hasło, usunięte nie wraca, reszta cała")
        next.flush(timeout: 5)
        check(!String(decoding: d.items[vaultKey]!.data, as: UTF8.self).contains("haslo-hrdlog"), "usunięte znika też ze wspólnego wpisu")
        let (retry, rb) = open(d, 5, retry: 0) { $0.answer = { _ in .deny } }
        let r1 = await retry.get(key("QRZ:SP5XTF"))
        rb.answer = { _ in .always }
        let r2 = await retry.get(key("QRZ:SP5XTF"))
        check(r1 == nil && r2 == "haslo-QRZ:SP5XTF", "zgoda po wcześniejszej odmowie działa bez restartu")
    }
    // nieczytelny wspólny wpis
    do {
        let d = Disk()
        for junk in [Data("{zepsute".utf8), Data([0xff, 0xfe]), Data(#"{"version":9,"entries":[]}"#.utf8), Data()] {
            d.items = [vaultKey: .init(data: junk, index: nil, trusted: [2])]
            let (v, _) = open(d, 2)
            v.set("abcd", key("eqsl:secret")); v.flush(timeout: 5)
            check(d.items[vaultKey]!.data == junk, "nieczytelny wpis nie jest nadpisywany")
            let (n, _) = open(d, 2)
            let p = await n.get(key("eqsl:secret"))
            check(p == "abcd", "hasło wpisane obok nieczytelnego wpisu działa po restarcie")
        }
    }
    // błędy zapisu, brak spisu, błąd listy
    do {
        let d = oldDisk()
        let (v, b) = open(d, 2) { $0.failWrites = true }
        let ok = await allThere(v)
        check(ok && separate(d) == names.count && d.items[vaultKey] == nil, "błąd zapisu: osobne wpisy zostają, hasła działają")
        b.failWrites = false
        v.set("zmienione", key("QRZ:SP5XTF")); v.flush(timeout: 5)
        let (n, _) = open(d, 2)
        let q = await n.get(key("QRZ:SP5XTF")), e = await n.get(key("eqsl:secret"))
        check(q == "zmienione" && e == "haslo-eqsl:secret", "po błędzie zapisu nowsze hasło wygrywa")

        let d2 = oldDisk()
        let (v2, _) = open(d2, 2) { $0.dropIndex = true }
        v2.warmUp(); v2.flush(timeout: 5)
        let (n2, _) = open(d2, 2)
        check(separate(d2) == names.count && names.allSatisfy { n2.exists(key($0)) }, "bez spisu osobne wpisy zostają")

        let d3 = oldDisk()
        let (v3, _) = open(d3, 2) { $0.listFails = true }
        v3.set("nowe", key("wrl:secret"))
        let ok3 = await allThere(v3)
        let w = await v3.get(key("wrl:secret"))
        check(ok3 && w == "nowe", "błąd listy wpisów nie gubi haseł")
        let (n3, _) = open(d3, 2)
        let ok4 = await allThere(n3)
        check(ok4, "ani po restarcie")
    }
    // zapis, zmiana, usunięcie; powrót do starszej wersji i z powrotem
    do {
        let d = Disk()
        let (v, b) = open(d, 2)
        v.warmUp(); v.flush(timeout: 5)
        check(d.items.isEmpty && b.prompts.isEmpty, "bez haseł nie powstaje pusty wpis")
        v.set("pierwsze", key("eqsl:secret")); v.set("drugie \"ąę\" 😀\n", key("eqsl:secret")); v.set("inne", key("QRZ:SP5XTF"))
        check(v.exists(key("eqsl:secret")), "wpisane widać od razu")
        v.flush(timeout: 5)
        let (n, _) = open(d, 2)
        let e = await n.get(key("eqsl:secret"))
        check(e == "drugie \"ąę\" 😀\n" && d.items.count == 1, "zmiana hasła i znaki specjalne")
        n.delete(key("eqsl:secret")); n.flush(timeout: 5)
        let (m, _) = open(d, 2)
        let gone = await m.get(key("eqsl:secret")), stays = await m.get(key("QRZ:SP5XTF"))
        check(gone == nil && !m.exists(key("eqsl:secret")) && stays == "inne", "usunięcie jednego hasła")
        m.set("znowu", key("eqsl:secret")); m.flush(timeout: 5)
        let (k, _) = open(d, 2)
        let again = await k.get(key("eqsl:secret"))
        check(again == "znowu" && d.removed.isEmpty, "ponowne wpisanie po usunięciu")
        d.items[key("QRZ:SP5XTF")] = .init(data: Data("ze starej wersji".utf8), index: nil, trusted: [1])
        let (l, _) = open(d, 2)
        let q = await l.get(key("QRZ:SP5XTF"))
        check(q == "ze starej wersji", "hasło zmienione w starszej wersji programu wygrywa")
    }
    // MacLogger i FT710Control
    do {
        let d = Disk()
        d.items[key("QRZ:SP5XTF", "MacLogger.")] = .init(data: Data("ml".utf8), index: nil, trusted: [0])
        d.items[key("eqsl:secret", "FT710Control.")] = .init(data: Data("ft".utf8), index: nil, trusted: [0])
        d.items[SecretKey(service: "Safari", account: "x")] = .init(data: Data("obce".utf8), index: nil, trusted: [0])
        let (v, b) = open(d, 2)
        check(v.exists(key("QRZ:SP5XTF")), "hasło spod starej nazwy widać")
        v.warmUp()
        let q = await v.get(key("QRZ:SP5XTF")), e = await v.get(key("eqsl:secret"))
        v.flush(timeout: 5)
        check(q == "ml" && e == "ft", "hasła z MacLoggera i FT710Control")
        check(!b.prompts.contains(SecretKey(service: "Safari", account: "x")) && d.items.count == 4, "obce i stare wpisy zostają nietknięte")
        v.delete(key("QRZ:SP5XTF")); v.flush(timeout: 5)
        let (n, nb) = open(d, 3)
        let back = await n.get(key("QRZ:SP5XTF"))
        check(back == nil && !n.exists(key("QRZ:SP5XTF")) && nb.prompts == [vaultKey], "usunięte nie wraca ze starej nazwy")
    }
    // zmiana hasła w czasie, gdy czeka pytanie o zgodę
    do {
        let d = oldDisk()
        let (v, b) = open(d, 2)
        let gate = DispatchSemaphore(value: 0), asked = DispatchSemaphore(value: 0)
        var first = true
        b.onPrompt = { if first { first = false; asked.signal(); gate.wait() } }
        v.warmUp()
        DispatchQueue.global().sync { asked.wait() }
        let t = Date()
        v.set("w trakcie", key("eqsl:secret")); v.delete(key("QRZ:SP5XTF"))
        _ = names.map { v.exists(key($0)) }
        let now = await v.get(key("eqsl:secret"))
        check(now == "w trakcie" && Date().timeIntervalSince(t) < 0.5, "wiszące pytanie nie zatrzymuje programu")
        check(!v.flush(timeout: 0.2), "zamykanie nie czeka bez końca")
        gate.signal(); v.flush(timeout: 5)
        let (n, _) = open(d, 2)
        let e = await n.get(key("eqsl:secret")), q = await n.get(key("QRZ:SP5XTF")), c = await n.get(key("clublog:secret"))
        check(e == "w trakcie" && q == nil && c == "haslo-clublog:secret", "zmiany z czasu pytania wygrywają")
    }
    // wiele wątków naraz
    do {
        let d = oldDisk()
        let (v, b) = open(d, 2)
        await withTaskGroup(of: Void.self) { g in
            for i in 0..<400 {
                g.addTask {
                    let k = key(names[i % names.count])
                    if i % 5 == 0 { v.set("w\(i)", key("t\(i):secret")) } else { _ = await v.get(k); _ = v.exists(k) }
                }
            }
        }
        v.flush(timeout: 10)
        let (n, _) = open(d, 2)
        let ok = await allThere(n)
        var extra = true
        for i in stride(from: 0, to: 400, by: 5) { if await n.get(key("t\(i):secret")) != "w\(i)" { extra = false } }
        check(ok && extra && b.prompts.count == names.count, "400 równoległych operacji")
    }
}

/// Odczyt wywołany z wątku głównego nie może się na nim odbyć.
@MainActor func mainThread() async {
    let (v, b) = open(oldDisk(), 2)
    let ok = await allThere(v)
    v.set("x123", key("eqsl:secret")); v.delete(key("QRZ:SP5XTF")); v.flush(timeout: 5)
    check(ok && b.mainThreadReads == 0, "wątek główny nie czyta pęku kluczy", "\(b.mainThreadReads)")
}

await run()
await mainThread()
AppLog.flush()
let log = (try? String(contentsOf: AppLog.app.url, encoding: .utf8)) ?? ""
check(!log.isEmpty && !log.contains("haslo-") && !log.contains("nowe-eqsl"), "hasła nie trafiają do dziennika programu")
print("  Pęk kluczy: \(passed) OK, \(failed) błędów")
exit(failed == 0 ? 0 : 1)
