import Foundation

var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String) { if ok { passed += 1 } else { failed += 1; print("  ✗ \(name)") } }

@MainActor func make(_ cat: CATClient, line: CWKeyer.Line = .dtr, method: CWManager.TXMethod = .line) -> CWManager {
    let cw = CWManager()
    cw.attach(audio: AudioManager(), cat: cat, logbook: LogbookStore())
    cw.method = method; cw.keyLine = line; cw.keyPort = "/dev/cu.usbserial-1"
    return cw
}
@MainActor func finish(_ cw: CWManager) async {
    for _ in 0..<100 where cw.checkingRadio { try? await Task.sleep(nanoseconds: 10_000_000) }
    check(!cw.checkingRadio, "sprawdzanie się kończy")
}
@MainActor func item(_ cw: CWManager, _ name: String) -> CWManager.RadioCheckItem? { cw.radioCheck.first { $0.name == name } }

@MainActor func run() async {
    // FTX-1: wszystko dobrze
    var cat = CATClient("Yaesu FTX-1", .yaesu, ["BI": "1", "EX020114": "2"])
    var cw = make(cat)
    cw.checkRadio(); await finish(cw)
    check(item(cw, "BK-IN")?.value == "ON" && item(cw, "BK-IN")?.status == .ok, "FTX-1 BK-IN ON")
    check(item(cw, "PC KEYING")?.value == "DTR" && item(cw, "PC KEYING")?.status == .ok, "FTX-1 PC KEYING DTR")
    check(!cw.radioCheck.contains { !$0.ok }, "FTX-1 bez problemów")
    check(cat.sent.isEmpty, "samo sprawdzenie niczego nie zmienia w radiu")

    // FTX-1: BK-IN wyłączony, PC KEYING na innej linii, potem „Popraw ustawienia”
    cat = CATClient("Yaesu FTX-1", .yaesu, ["BI": "0", "EX020114": "1"])
    cw = make(cat)
    cw.checkRadio(); await finish(cw)
    check(item(cw, "BK-IN")?.status == .problem, "FTX-1 BK-IN OFF to problem")
    check(item(cw, "PC KEYING")?.value == "RTS" && item(cw, "PC KEYING")?.status == .problem, "FTX-1 inna linia to problem")
    cw.fixRadio()
    check(cat.sent == ["EX0201142;", "BI1;"], "FTX-1 naprawa: \(cat.sent)")
    try? await Task.sleep(nanoseconds: 800_000_000); await finish(cw)
    check(!cw.radioCheck.contains { !$0.ok }, "FTX-1 po naprawie bez problemów")
    cat = CATClient("Yaesu FTX-1", .yaesu, ["BI": "1", "EX020114": "0"])
    cw = make(cat, line: .rts)
    cw.fixRadio()
    check(cat.sent.first == "EX0201141;", "FTX-1 linia RTS")

    // inne Yaesu: BK-IN tak, numer menu PC KEYING nieznany - bez pytania i bez zapisu
    cat = CATClient("Yaesu FTDX10", .yaesu, ["BI": "0"])
    cw = make(cat)
    cw.checkRadio(); await finish(cw)
    check(item(cw, "BK-IN")?.status == .problem && item(cw, "PC KEYING")?.status == .info, "FTDX10")
    check(cat.asked == ["BI;"], "FTDX10 bez pytań o menu")
    cw.fixRadio()
    check(cat.sent == ["BI1;"], "FTDX10 naprawa tylko BK-IN")

    // radio nie odpowiada: zostaje podpowiedź
    cat = CATClient("Yaesu FTX-1", .yaesu, [:])
    cw = make(cat)
    cw.checkRadio(); await finish(cw)
    check(item(cw, "BK-IN")?.status == .info && item(cw, "PC KEYING")?.status == .info, "brak odpowiedzi to nie problem")

    // Kenwood: komend Yaesu nie dostaje
    cat = CATClient("Kenwood TS-590", .kenwood, ["BI": "0"])
    cw = make(cat)
    cw.checkRadio(); cw.fixRadio()
    check(cat.asked.isEmpty && cat.sent.isEmpty, "Kenwood bez komend Yaesu")

    // FT-710 bez zmian
    cat = CATClient("Yaesu FT-710", .yaesu, ["BI": "1", "EX020115": "2"])
    cw = make(cat)
    cw.checkRadio(); await finish(cw)
    check(!cw.radioCheck.contains { !$0.ok } && item(cw, "PC KEYING")?.value == "DTR", "FT-710 sprawdzenie")
    cw.fixRadio()
    check(cat.sent == ["EX0201152;", "BI1;"], "FT-710 naprawa")

    // zabezpieczenie „Odblokuj TX”: domyślnie wyłączone
    UserDefaults.standard.removeObject(forKey: TXLock.storageKey)
    check(!TXLock.enabled, "zabezpieczenie domyślnie wyłączone")
    check(TXLock.armed(lock: false, unlocked: false), "bez zabezpieczenia można nadawać od razu")
    check(!TXLock.armed(lock: true, unlocked: false) && TXLock.armed(lock: true, unlocked: true), "z zabezpieczeniem po odblokowaniu")
    check(!TXLock.micNeeded(lock: false, unlocked: false, connected: false)
          && TXLock.micNeeded(lock: false, unlocked: false, connected: true), "mikrofon dopiero przy połączonym radiu")
    check(!TXLock.micNeeded(lock: true, unlocked: false, connected: true)
          && TXLock.micNeeded(lock: true, unlocked: true, connected: true), "mikrofon z zabezpieczeniem po odblokowaniu")
    CWKeyer.sent = []
    cat.isConnected = false
    cw.send("TEST", armed: TXLock.armed(lock: TXLock.enabled, unlocked: false))
    check(CWKeyer.sent.isEmpty && cw.txMessage == "Nadawanie wymaga połączenia z radiem.", "bez radia nic nie wychodzi, bez wzmianki o „Odblokuj TX”")
    cat.isConnected = true
    cw = make(cat)
    cw.send("TEST", armed: TXLock.armed(lock: TXLock.enabled, unlocked: false))
    check(CWKeyer.sent == ["open /dev/cu.usbserial-1 DTR", "TET"], "bez zabezpieczenia nadaje od razu")

    // zabezpieczenie włączone: działa jak dotąd
    UserDefaults.standard.set(true, forKey: TXLock.storageKey)
    CWKeyer.sent = []
    cw = make(cat)
    cw.send("TEST", armed: false)
    check(CWKeyer.sent.isEmpty && cw.txMessage?.contains("Odblokuj TX") == true, "bez zgody nic nie wychodzi")
    cw.send("TEST", armed: true)
    check(CWKeyer.sent == ["open /dev/cu.usbserial-1 DTR", "TET"], "ze zgodą kluczuje wybrany port i linię")
    UserDefaults.standard.removeObject(forKey: TXLock.storageKey)
}
await run()
print("  CW: \(passed) OK, \(failed) błędów")
exit(failed == 0 ? 0 : 1)
