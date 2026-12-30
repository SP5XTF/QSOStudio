import Foundation

// Strażnik zawieszeń: wykrycie, jeden wpis na zawieszenie, wpis po odwieszeniu; odstępy prób radia w tle.
var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String, _ detail: String = "") {
    if ok { passed += 1; print("  ✓ \(name)") } else { failed += 1; print("  ✗ \(name) \(detail)") }
}
func pump(_ seconds: Double) {
    let end = Date().addingTimeInterval(seconds)
    while Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
}
let dir = FileManager.default.temporaryDirectory.appendingPathComponent("hangtest-\(UUID().uuidString)")
AppLog.use(folder: dir)
func logText() -> String { AppLog.flush(); return (try? String(contentsOf: AppLog.app.url, encoding: .utf8)) ?? "" }
func count(_ s: String, _ part: String) -> Int { s.components(separatedBy: part).count - 1 }

let w = HangWatchdog(threshold: 1, maxSamples: 0)
let t0 = HangWatchdog.now()
w.tick(now: t0)                                     // ping w kolejce głównej, bez obsługi
check(count(logText(), "nie odpowiada") == 0, "bez zawieszenia przed progiem")
w.tick(now: t0.addingTimeInterval(1.5))
check(count(logText(), "nie odpowiada") == 1, "zawieszenie po przekroczeniu progu", logText())
w.tick(now: t0.addingTimeInterval(3))
check(count(logText(), "nie odpowiada") == 1, "jeden wpis na jedno zawieszenie")
pump(0.3)                                           // wątek główny obsługuje ping
check(count(logText(), "znów odpowiada") == 1, "wpis po odwieszeniu", logText())
w.tick(now: HangWatchdog.now()); pump(0.2); w.tick(now: HangWatchdog.now().addingTimeInterval(0.5))
check(count(logText(), "nie odpowiada") == 1, "sprawny wątek główny - bez nowych wpisów")
w.tick(now: HangWatchdog.now().addingTimeInterval(5))
check(count(logText(), "nie odpowiada") == 2, "drugie zawieszenie - nowy wpis")
check(HangWatchdog.sampleFiles().isEmpty, "bez zrzutów, gdy maxSamples = 0")

// odstępy prób radia w tle
let delays = (1...8).map { RigController.standbyRetryDelay(failures: $0) }
check(delays == [5, 10, 20, 40, 80, 120, 120, 120], "odstępy 5…120 s", "\(delays)")
check(RigController.standbyRetryDelay(failures: 0) == 0 && RigController.standbyRetryDelay(failures: 1000) == 120, "skrajne wartości")

try? FileManager.default.removeItem(at: dir)
print("Testy strażnika: \(passed) OK, \(failed) błędów")
exit(failed == 0 ? 0 : 1)
