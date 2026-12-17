import Foundation
var passed = 0, failed = 0
func check(_ c: Bool, _ n: String, _ d: @autoclosure () -> String = "") { if c { passed += 1 } else { failed += 1; print("✗ \(n) \(d())") } }

// 1) rotctld (prawdziwy, wirtualny rotor) przez TCP
let port = UInt16(CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "4533")!
let net = RotctldBackend(host: "127.0.0.1", port: port)
check(net.open() == nil, "rotctld: połączenie")
check(net.position() != nil, "rotctld: odczyt pozycji")
check(net.setPosition(123.4) == nil, "rotctld: P 123.4")
var reached: Double?
for _ in 0..<160 { if let az = net.position(), abs(az - 123.4) < 1 { reached = az; break }; usleep(250_000) }
check(reached != nil, "rotctld: rotor dojechał do 123,4°", "\(net.position() ?? -1)")
check(net.setPosition(1000) != nil, "rotctld: 1000° odrzucone z RPRT", "\(net.setPosition(1000) ?? "nil")")
net.stop(); net.park()
check(net.position() != nil, "rotctld: po stop/park dalej odpowiada")
net.close()
let bad = RotctldBackend(host: "127.0.0.1", port: 1)
check(bad.open()?.contains("brak połączenia") == true, "rotctld: zły port → komunikat", bad.open() ?? "nil")
let badHost = RotctldBackend(host: "no.such.host.invalid", port: 4533)
check(badHost.open()?.contains("nieznany adres") == true, "rotctld: zły adres → komunikat", badHost.open() ?? "nil")

// 2) Wbudowany Hamlib: wirtualny rotor (model 1)
check(HamlibLibrary.shared != nil, "Hamlib: biblioteka załadowana")
let lib = HamlibRotorBackend(model: 1, path: "/dev/null", baud: 9600)
check(lib.open() == nil, "Hamlib: rot_open wirtualnego rotora")
check(lib.setPosition(77) == nil, "Hamlib: rot_set_position 77°")
var got: Double?
for _ in 0..<160 { if let az = lib.position(), abs(az - 77) < 1 { got = az; break }; usleep(250_000) }
check(got != nil, "Hamlib: rot_get_position → 77°", "\(lib.position() ?? -1)")
lib.stop(); lib.park()
lib.close()
let unknown = HamlibRotorBackend(model: 99_999, path: "/dev/null", baud: 9600)
check(unknown.open()?.contains("nie zna rotora") == true, "Hamlib: nieznany model → komunikat", unknown.open() ?? "nil")
let noPort = HamlibRotorBackend(model: 603, path: "/dev/nie-ma-takiego-portu", baud: 9600)
let msg = noPort.open()
check(msg != nil && msg!.contains("/dev/nie-ma-takiego-portu"), "Hamlib: GS-232B bez portu → błąd z nazwą portu", msg ?? "nil")
print("Testy rotora: \(passed) OK, \(failed) błędów")
exit(failed == 0 ? 0 : 1)
