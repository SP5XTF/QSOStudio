import Foundation

var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String, _ detail: String = "") {
    if ok { passed += 1; print("  ✓ \(name)") } else { failed += 1; print("  ✗ \(name) \(detail)") }
    fflush(stdout)
}
func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
let dir = FileManager.default.temporaryDirectory.appendingPathComponent("rigfilter-\(UUID().uuidString)")
AppLog.use(folder: dir)

func tables() {
    print(" tabela i komendy (instrukcja CAT FT-710)")
    check(RigFilter.widths(.usb)?.count == 23 && RigFilter.widths(.cwU)?.count == 21, "23 szerokości w SSB, 21 w CW i DATA")
    check(RigFilter.hz(20, .lsb) == 3000 && RigFilter.hz(23, .usb) == 4000 && RigFilter.hz(9, .usb) == 1800, "numery SSB")
    check(RigFilter.hz(10, .cwU) == 500 && RigFilter.hz(18, .dataU) == 3000 && RigFilter.hz(21, .rttyL) == 4000, "numery CW, DATA, RTTY")
    check(RigFilter.hz(0, .usb) == nil && RigFilter.hz(24, .usb) == nil && RigFilter.hz(22, .cwU) == nil, "numer spoza tabeli")
    check([RigMode.am, .amN, .fm, .fmN, .dataFM].allSatisfy { RigFilter.widths($0) == nil }, "AM i FM: szerokość stała")
    check(RigFilter.widthCommand(9) == "SH0009;" && RigFilter.widthCommand(18) == "SH0018;", "komenda SH")
    check(RigFilter.shiftCommand(-400) == "IS00-0400;" && RigFilter.shiftCommand(0) == "IS00+0000;" && RigFilter.shiftCommand(1200) == "IS00+1200;", "komenda IS")
    check(RigFilter.shift(-411) == -420 && RigFilter.shift(5000) == 1200 && RigFilter.shift(-5000) == -1200, "krok 20 Hz i zakres ±1200")
    check(RigFilter.parseWidth("SH0009") == 9 && RigFilter.parseWidth("SH1") == nil && RigFilter.parseShift("IS00-0400") == -400
          && RigFilter.parseShift("IS00+0020") == 20 && RigFilter.parseShift("IS0") == nil, "odczyt odpowiedzi")
}

@MainActor func run() async {
    for k in ["rigProfiles", "rigSelected", "rigAutoConnect", "rig.multiRadio", "manualFreq"] { UserDefaults.standard.removeObject(forKey: k) }
    let radio = FakeRadio.shared
    let rig = RigController()
    rig.autoConnect = false
    rig.add(RigProfile(name: "FT-710", model: "FT-710", proto: .yaesu, port: "/dev/test"))
    rig.connect(); await wait(2.5)
    let f = rig.filter

    print(" odczyt z radia")
    check(rig.isConnected && f.code == 20 && f.shift == 0 && f.isNormal, "po połączeniu 3000 Hz i 0", "\(String(describing: f.code)) \(String(describing: f.shift))")
    check(radio.filterSets.isEmpty, "samo połączenie niczego nie ustawia", "\(radio.filterSets)")
    radio.width["2"] = 9; radio.shift = -200; await wait(1.4)
    check(f.code == 9 && f.shift == -200 && !f.isNormal, "gałki na radiu widać w programie")
    let asks = radio.filterAsks; await wait(3)
    check((2...4).contains(radio.filterAsks - asks), "pytanie raz na sekundę", "\(radio.filterAsks - asks)")

    print(" suwaki")
    radio.log = []
    for i in stride(from: 9, through: 1, by: -1) { f.setCode(i); f.setShift(Double(i * -50)); await wait(0.01) }
    check(f.code == 1 && f.shift == -60, "suwak pokazuje wartość od razu", "\(String(describing: f.shift))")
    await wait(0.3)
    check(radio.width["2"] == 1 && radio.shift == -60, "do radia dochodzi ostatnia wartość", "\(radio.shift)")
    check(radio.filterSets.count <= 6, "przeciąganie nie zalewa radia", "\(radio.filterSets)")
    await wait(1.5)
    check(f.code == 1 && f.shift == -60, "odczyt nie cofa suwaka")
    f.normal(); await wait(0.2)
    check(radio.width["2"] == 20 && radio.shift == 0 && f.isNormal, "Normalny: 3000 Hz i 0")

    print(" tryby")
    radio.mode = "3"; await wait(2.2)
    check(rig.rigMode == .cwU && f.code == 10 && RigFilter.hz(f.code ?? 0, .cwU) == 500, "CW na radiu: 500 Hz z tabeli CW", "\(String(describing: f.code))")
    radio.mode = "4"; await wait(1)
    radio.log = []; await wait(2.2)
    check(radio.filterAsks == 0 && f.code == nil, "FM: bez pytań, suwak bez wartości")
    f.setCode(5); f.setShift(100); f.normal(); await wait(0.2)
    check(radio.filterSets.isEmpty, "FM: nic nie wysyła")

    print(" FT8 i szeroki filtr DATA")
    rig.setMode(.usb); await wait(1.5); f.setCode(9); await wait(0.3)
    rig.setMode(.dataU); rig.widenDataFilter(); await wait(1)
    check(radio.width["C"] == 18 && radio.width["2"] == 9, "FT8 ustawia 3000 Hz w DATA, a SSB zostaje 1800 Hz", "\(radio.width)")
    await wait(1.2); f.setCode(12); await wait(0.2)
    rig.widenDataFilter(); await wait(1)
    check(radio.width["C"] == 12 && f.code == 12, "szerokości z suwaka FT8 nie nadpisuje", "\(radio.width)")
    f.normal(); await wait(0.2)
    check(radio.width["C"] == 18, "Normalny w DATA: 3000 Hz")
    radio.width["C"] = 6; await wait(0.1); rig.widenDataFilter(); await wait(1)
    check(radio.width["C"] == 18, "po „Normalny” FT8 znów pilnuje 3000 Hz")
    f.setCode(12); await wait(0.2); rig.setMode(.usb); await wait(1.5); rig.setMode(.dataU); rig.widenDataFilter(); await wait(1)
    check(radio.width["C"] == 18, "po zmianie trybu FT8 znów pilnuje 3000 Hz")

    print(" nadawanie, odmowy, rozłączenie")
    rig.setMode(.usb); await wait(1.5)
    radio.tx = "1"; await wait(0.6); radio.log = []; f.setCode(3); await wait(1.3)
    check(radio.filterSets.isEmpty && radio.filterAsks == 0, "w trakcie nadawania bez komend filtra", "\(radio.filterSets)")
    radio.tx = "0"; await wait(2.5)
    check(f.code == radio.width["2"], "po nadawaniu wraca wartość z radia")
    radio.refuseFilter = true; await wait(5); radio.log = []; await wait(2.5)
    check(radio.filterAsks == 0, "po odmowach przestaje pytać", "\(radio.filterAsks)")
    radio.refuseFilter = false
    rig.userDisconnect()
    check(f.code == nil && f.shift == nil, "po rozłączeniu bez wartości")

    let other = RigProfile(name: "FTDX10", model: "FTDX10", proto: .yaesu, port: "/dev/test")
    rig.add(other); rig.select(other.id); radio.log = []; rig.connect(); await wait(2)
    rig.setMode(.dataU); rig.widenDataFilter(); f.setCode(5); await wait(1)
    check(rig.isConnected && radio.filterSets.isEmpty && radio.filterAsks == 0, "inne Yaesu: bez komend filtra", "\(radio.filterSets)")
    rig.userDisconnect()
}

tables()
await run()
print("  WIDTH i SHIFT: \(passed) sprawdzeń, błędów: \(failed)")
exit(failed == 0 ? 0 : 1)
