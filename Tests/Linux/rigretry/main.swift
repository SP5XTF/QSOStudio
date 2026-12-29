import Foundation
import Glibc

// Aktywne radio wyłączone: coraz rzadsze próby, „połączone” dopiero po odpowiedzi radia. Czas skrócony 50 razy.
var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String, _ detail: String = "") {
    if ok { passed += 1; print("  ✓ \(name)") } else { failed += 1; print("  ✗ \(name) \(detail)") }
    fflush(stdout)
}
func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
let dir = FileManager.default.temporaryDirectory.appendingPathComponent("rigretry-\(UUID().uuidString)")
AppLog.use(folder: dir)
func logCount(_ part: String) -> Int {
    AppLog.flush()
    return ((try? String(contentsOf: AppLog.app.url, encoding: .utf8)) ?? "").components(separatedBy: part).count - 1
}
/// Serwer TCP, który przyjmuje połączenie i od razu je zamyka (jak w raporcie z 29.12) albo odpowiada jak rigctld.
final class Server: @unchecked Sendable {
    var accepted = 0, reply: String?
    let port: UInt16
    init() {
        let s = socket(AF_INET, Int32(SOCK_STREAM.rawValue), 0)
        var a = sockaddr_in(); a.sin_family = sa_family_t(AF_INET); inet_pton(AF_INET, "127.0.0.1", &a.sin_addr)
        var n = socklen_t(MemoryLayout<sockaddr_in>.size)
        withUnsafeMutablePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
            _ = bind(s, $0, n); _ = listen(s, 16); _ = getsockname(s, $0, &n) } }
        port = UInt16(bigEndian: a.sin_port)
        Thread.detachNewThread { [self] in
            while true {
                let c = accept(s, nil, nil); accepted += 1
                guard let reply else { Glibc.close(c); continue }
                Thread.detachNewThread {
                    var b = [UInt8](repeating: 0, count: 4096)
                    while recv(c, &b, b.count, 0) > 0 { _ = Array(reply.utf8).withUnsafeBytes { Glibc.send(c, $0.baseAddress, $0.count, Int32(MSG_NOSIGNAL)) } }
                    Glibc.close(c)
                }
            }
        }
    }
}

@MainActor func run() async {
    for k in ["rigProfiles", "rigSelected", "rigAutoConnect", "rig.multiRadio", "manualFreq"] { UserDefaults.standard.removeObject(forKey: k) }
    var made: [FakeDriver] = []
    var openError: String?
    testDriver = { _ in let d = FakeDriver(); d.openError = openError; made.append(d); return d }
    let rig = RigController()
    rig.add(RigProfile(name: "IC-706", model: "IC-706MKIIG", proto: .rigctld))
    rig.setFrequency(14_074_000)

    print(" radio wyłączone")
    rig.startAutoConnect(); await wait(0.03)
    check(made.count == 1 && rig.isConnecting && !rig.isConnected, "otwarte połączenie to jeszcze nie połączone radio")
    check(rig.activeFreq == 14_074_000, "do odpowiedzi radia działa częstotliwość ręczna", "\(rig.activeFreq)")
    rig.setFrequency(14_075_000)
    check(rig.activeFreq == 14_075_000 && made[0].sent.isEmpty, "praca ręczna w trakcie łączenia")
    made[0].onReading?(RigReading()); made[0].onReading?(RigReading(transmitting: false))
    check(!rig.isConnected, "błąd albo stan PTT z serwera nie oznacza połączenia")
    var gaps: [Double] = []
    for _ in 0..<5 {
        let n = made.count, t = Date()
        made.last!.onFailure?("zamknięte")
        while made.count == n, Date().timeIntervalSince(t) < 3 { await wait(0.002) }
        gaps.append(Date().timeIntervalSince(t) * 50)
    }
    let want: [Double] = [5, 10, 20, 40, 80]
    var gapsOK = true
    for i in 0..<want.count { let g: Double = gaps[i], w: Double = want[i]; if g < w - 0.1 || g > w + 4 { gapsOK = false } }
    check(gapsOK, "odstępy 5, 10, 20, 40, 80 s", "\(gaps)")
    var closedOK = true
    for d in made.dropLast() where !d.closed || d.sent.contains("T 0") { closedOK = false }
    check(closedOK, "nieudane połączenia zamknięte, bez T 0")
    check(logCount("Radio nie odpowiada") == 1, "jeden wpis o braku radia", "\(logCount("Radio nie odpowiada"))")
    check(logCount("połączone:") == 0 && logCount("rozłączone") == 0, "bez wpisów połączone / rozłączone")
    let catLines = rig.logModel.lines
    check(catLines.count == 2 && catLines[0].contains("połączenie:") && catLines[1].contains("nie odpowiada"),
          "Dziennik CAT: jedna próba i jeden błąd", "\(catLines)")

    print(" Połącz i powrót radia")
    made.last!.onFailure?("zamknięte")
    check(rig.status.contains("za 120 s"), "na pasku czas do próby", rig.status)
    var n = made.count
    rig.connect()
    check(made.count == n + 1, "Połącz próbuje od razu")
    await wait(0.3); check(made.count == n + 1, "po Połącz stare ponawianie nie otwiera drugiego połączenia", "\(made.count - n)")
    made[0].onFailure?("spóźniony"); made[0].onReading?(RigReading(freqHz: 1))
    check(rig.isConnecting, "spóźnione zdarzenia starego sterownika bez skutku")
    made.last!.onReading?(RigReading(freqHz: 145_500_000))
    check(rig.isConnected && !rig.isConnecting && rig.activeFreq == 145_500_000, "pierwszy odczyt: połączone")
    check(logCount("połączone: IC-706") == 1, "jeden wpis po powrocie radia")
    n = made.count
    made.last!.onFailure?("zerwane")
    check(!rig.isConnected && rig.status.contains("za 5 s"), "po udanym połączeniu odstępy od początku", rig.status)
    await wait(0.2); check(made.count == n + 1, "ponowna próba po zerwaniu")

    print(" rozłączanie i ustawienia")
    rig.userDisconnect(); n = made.count
    await wait(0.3); check(made.count == n && made.last!.closed && !rig.isConnecting, "Rozłącz w trakcie łączenia kończy próby")
    rig.connect(); made.last!.onFailure?("x"); rig.select(nil); n = made.count
    await wait(0.3); check(made.count == n, "Bez radia kończy próby")
    rig.select(rig.profiles[0].id); await wait(0.03); made.last!.onFailure?("x"); made.last!.onFailure?("x")
    rig.autoConnect = false; n = made.count
    await wait(0.3); check(made.count == n && !rig.status.contains("następna"), "wyłączone łączenie automatyczne: bez prób", rig.status)
    rig.connect(); made.last!.onFailure?("powód")
    n = made.count; await wait(0.2)
    check(made.count == n && rig.status == "powód", "Połącz bez automatu: jedna próba i powód", rig.status)
    rig.autoConnect = true
    openError = "zajęty"; n = made.count
    rig.connect(); await wait(0.36)
    check((2...3).contains(made.count - n), "błąd otwarcia też z odstępami", "\(made.count - n)")
    openError = nil
    var p = rig.profiles[0]; p.tcpPort = 4599; n = made.count
    rig.update(p); check(made.count == n + 1, "zmiana ustawień: próba od razu")
    rig.userDisconnect()

    print(" port szeregowy")
    var s = RigProfile(name: "FT-710", model: "FT-710", proto: .yaesu); s.port = "/dev/x"
    rig.add(s); n = made.count; rig.select(s.id); await wait(0.25)
    check(made.count == n && rig.status.contains("Czekam na radio"), "brak portu: czeka, nic nie otwiera", rig.status)
    SerialPort.available = ["/dev/x"]; await wait(0.2)
    check(made.count == n + 1 && rig.isConnecting, "port się pojawił: otwarty")
    await wait(3.4)
    check(made.count == n + 1 && made.last!.polls > 8 && rig.status.contains("Brak odpowiedzi radia"), "radio milczy: jeden otwarty port, dalej odpytywane", rig.status)
    made.last!.onReading?(RigReading(freqHz: 14_010_000))
    check(rig.isConnected && rig.status == "Połączono: FT-710", "radio włączone później: połączone", rig.status)
    rig.ptt(true); let last = made.last!; last.onFailure?("wyjęty kabel")
    check(last.sent.contains("T 0") && !rig.transmitting, "zerwanie przy nadawaniu zwalnia PTT")
    rig.userDisconnect()

    print(" zwolnienie PTT")
    rig.select(s.id); rig.connect(); let r = made.last!
    r.onReading?(RigReading(freqHz: 14_010_000))
    func rx() -> Int { r.sent.filter { $0 == "T 0" }.count }
    rig.ptt(true); await wait(0.1); rig.ptt(false)
    r.onReading?(RigReading(transmitting: true)); await wait(0.7)
    check(rx() == 2, "radio dalej nadaje: RX powtórzone", "\(rx())")
    await wait(0.7); check(rx() == 2, "bez nowego odczytu nie powtarza", "\(rx())")
    r.onReading?(RigReading(transmitting: true)); await wait(0.6)
    check(rx() == 3, "nadal nadaje: kolejne RX", "\(rx())")
    r.onReading?(RigReading(transmitting: false)); await wait(0.1)
    r.onReading?(RigReading(transmitting: true)); await wait(1.2)
    check(rx() == 3 && rig.transmitting, "mikrofon radia po potwierdzonym odbiorze nietknięty", "\(rx())")
    rig.ptt(true); rig.ptt(false); r.onReading?(RigReading(transmitting: true)); rig.ptt(true)
    let before = rx(); await wait(1.2)
    check(rx() == before && rig.transmitting, "nowe nadawanie kasuje powtarzanie")
    rig.ptt(false)
    for _ in 0..<56 { r.onReading?(RigReading(transmitting: true)); await wait(0.1) }
    check(rig.status.contains("nadal nadaje"), "ostrzeżenie po 10 próbach", rig.status)
    rig.userDisconnect(); let closed = rx(); await wait(0.8)
    check(rx() == closed, "po rozłączeniu bez powtórek")

    print(" kilka radiostacji")
    rig.profiles[0].bands = ["2m"]; rig.profiles[1].bands = ["20m"]
    rig.multiRadio = true; rig.connect(); let ft = made.last!; ft.onReading?(RigReading(freqHz: 14_010_000))
    rig.tune(hz: 145_500_000, mode: "4")
    check(rig.selectedProfile?.name == "IC-706" && !rig.isConnected && rig.activeFreq == 145_500_000, "spot na paśmie wyłączonego radia: częstotliwość spotu", "\(rig.activeFreq)")
    check(!ft.closed, "poprzednie radio zostaje w tle")
    rig.select(rig.profiles[1].id)
    check(rig.isConnected && rig.activeFreq == 14_010_000, "powrót do radia w tle bez łączenia", rig.status)
    rig.multiRadio = false; rig.userDisconnect()

    print(" prawdziwy RigctldDriver i serwer TCP")
    testDriver = nil
    let server = Server()
    var q = rig.profiles[0]; q.tcpPort = Int(server.port); rig.update(q)
    rig.select(q.id); rig.connect(); await wait(1.0)
    check((3...5).contains(server.accepted), "serwer od razu zamyka: 3-5 prób w 50 s zamiast ok. 300", "\(server.accepted)")
    check(!rig.isConnected, "bez fałszywego połączenia")
    server.reply = "RPRT -5\n"; rig.connect(); await wait(0.8)
    check(rig.isConnecting && !rig.isConnected, "serwer działa, radio wyłączone (RPRT -5): niepołączone", rig.status)
    server.reply = "145500000\n"; rig.connect(); await wait(0.8)
    check(rig.isConnected && rig.activeFreq == 145_500_000, "radio odpowiada: połączone", rig.status)
    rig.userDisconnect()
}
await run()
try? FileManager.default.removeItem(at: dir)
print("Testy łączenia z radiem: \(passed) OK, \(failed) błędów")
exit(failed == 0 ? 0 : 1)
