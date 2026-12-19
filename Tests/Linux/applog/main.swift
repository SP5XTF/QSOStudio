import Foundation
var passed = 0, failed = 0
func check(_ c: Bool, _ n: String, _ d: @autoclosure () -> String = "") { if c { passed += 1 } else { failed += 1; print("✗ \(n) \(d())") } }
let dir = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("qslog-\(UUID().uuidString)")
AppLog.use(folder: dir)

// maskowanie
check(AppLog.redact("login user=SP5XTF password=tajne123 ok") == "login user=SP5XTF password=•••• ok", "hasło", AppLog.redact("login user=SP5XTF password=tajne123 ok"))
check(AppLog.redact("GET /api?call=SP5XTF&key=ABCD1234&x=1") == "GET /api?call=SP5XTF&key=••••&x=1", "klucz w URL", AppLog.redact("GET /api?call=SP5XTF&key=ABCD1234&x=1"))
check(AppLog.redact("Authorization: Bearer abc.def-123") == "Authorization: •••• abc.def-123" || AppLog.redact("Authorization: Bearer abc.def-123").contains("••••") && !AppLog.redact("Authorization: Bearer abc.def-123").contains("abc.def-123"),
      "Bearer", AppLog.redact("Authorization: Bearer abc.def-123"))
check(AppLog.redact(#"{"token": "xyz789"}"#).range(of: "xyz789") == nil, "token w JSON", AppLog.redact(#"{"token": "xyz789"}"#))
check(AppLog.redact("api_key: Q1W2E3") == "api_key: ••••", "api_key", AppLog.redact("api_key: Q1W2E3"))
AppLog.registerSecret("MojeHasloKST")
check(AppLog.redact("wysłano MojeHasloKST do serwera") == "wysłano •••• do serwera", "zarejestrowane hasło", AppLog.redact("wysłano MojeHasloKST do serwera"))
check(AppLog.redact("keyer CW 25 WPM, monkey business") == "keyer CW 25 WPM, monkey business", "słowa z „key” nietknięte", AppLog.redact("keyer CW 25 WPM, monkey business"))
check(AppLog.redact("FA00014074000;") == "FA00014074000;", "polecenie CAT nietknięte")

// zapis i format
AppLog.info("FT8", "start dekodowania")
AppLog.warn("Audio", "cisza 4 s")
AppLog.error("CAT", "brak odpowiedzi, password=xyz")
AppLog.catLine("12:00:01 → FA;")
AppLog.flush()
let text = (try? String(contentsOf: dir.appendingPathComponent("qsostudio.log"), encoding: .utf8)) ?? ""
let lines = text.split(separator: "\n").map(String.init)
check(lines.count == 3, "trzy wpisy", "\(lines)")
check(lines.first?.range(of: #"^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d{3}Z INFO  \[FT8\] start dekodowania$"#, options: .regularExpression) != nil, "format linii", lines.first ?? "")
check(lines.last?.hasSuffix("[CAT] brak odpowiedzi, password=••••") == true, "maskowanie w pliku", lines.last ?? "")
let cat = (try? String(contentsOf: dir.appendingPathComponent("cat.log"), encoding: .utf8)) ?? ""
check(cat.hasSuffix("12:00:01 → FA;\n"), "dziennik CAT", cat)

// rotacja: mały plik, 3 sztuki
let small = LogFile(url: dir.appendingPathComponent("rot.log"), maxBytes: 1000, keep: 3)
for i in 0..<200 { small.append(String(format: "linia %04d ", i) + String(repeating: "x", count: 40)) }
small.flush()
let fm = FileManager.default
let sizes = small.allFiles.map { (try? fm.attributesOfItem(atPath: $0.path)[.size] as? Int) ?? -1 }
check(sizes.allSatisfy { $0 > 0 && $0 <= 1000 }, "rotacja: 3 pliki ≤ 1000 B", "\(sizes)")
check(!fm.fileExists(atPath: dir.appendingPathComponent("rot.3.log").path), "rotacja: nie więcej niż 3 pliki")
let newest = (try? String(contentsOf: small.url, encoding: .utf8)) ?? ""
check(newest.contains("linia 0199"), "najnowszy wpis w głównym pliku")
let oldest = (try? String(contentsOf: small.allFiles[2], encoding: .utf8)) ?? ""
check(!oldest.contains("linia 0000") && !oldest.isEmpty, "najstarsze wpisy usunięte")

// wiele wątków
let many = LogFile(url: dir.appendingPathComponent("many.log"), maxBytes: 10_000_000, keep: 1)
DispatchQueue.concurrentPerform(iterations: 8) { t in for i in 0..<500 { many.append("w\(t) \(i)") } }
many.flush()
let all = ((try? String(contentsOf: many.url, encoding: .utf8)) ?? "").split(separator: "\n")
check(all.count == 4000, "4000 wpisów z 8 wątków", "\(all.count)")
check(Set(all).count == 4000, "bez pomieszanych linii")
// zapis po ponownym otwarciu dopisuje
let again = LogFile(url: many.url, maxBytes: 10_000_000, keep: 1)
again.append("po ponownym otwarciu"); again.flush()
let after = ((try? String(contentsOf: many.url, encoding: .utf8)) ?? "").split(separator: "\n")
check(after.count == 4001 && after.last == "po ponownym otwarciu", "dopisywanie do istniejącego pliku")
try? fm.removeItem(at: dir)
print("Testy dziennika: \(passed) OK, \(failed) błędów")
exit(failed == 0 ? 0 : 1)
