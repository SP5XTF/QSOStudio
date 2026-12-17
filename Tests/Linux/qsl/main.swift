import Foundation
var passed = 0, failed = 0
func check(_ c: Bool, _ n: String, _ d: @autoclosure () -> String = "") { if c { passed += 1 } else { failed += 1; print("✗ \(n) \(d())") } }
let t0 = Date(timeIntervalSince1970: 1_790_000_000)
func q(_ call: String, _ country: String, _ i: Int, via: String = "", rcvd: String = "") -> QSO {
    var x = QSO(call: call, country: country, start: t0.addingTimeInterval(Double(i) * 60))
    if !via.isEmpty { x.extra["QSL_VIA"] = via }
    if !rcvd.isEmpty { x.extra["QSL_RCVD"] = rcvd }
    return x
}
var list: [QSO] = []
for i in 0..<6 { list.append(q("DL1ABC", "Germany", i)) }               // 6 QSO → 4 + 2
list.append(q("JA1XYZ", "Japan", 10, via: "JA1QSL"))
list.append(q("JA1XYZ", "Japan", 11))                                     // inny manager → osobna karta
list.append(q("sp9abc", "Poland", 12, rcvd: "Y"))
list.append(q("SP9ABC", "Poland", 13))
list.append(q("A61ZZ", "United Arab Emirates", 14))
let m = Model()
let items = m.items(list)
check(items.count == 6, "liczba kart", "\(items.map { "\($0.call)/\($0.via)/\($0.qsos.count)" })")
let dl = items.filter { $0.call == "DL1ABC" }
check(dl.map(\.qsos.count) == [4, 2], "DL1ABC: 4 + 2 QSO", "\(dl.map(\.qsos.count))")
check(items.filter { $0.call == "JA1XYZ" }.count == 2, "JA1XYZ: osobno z managerem i bez")
check(items.contains { $0.call == "JA1XYZ" && $0.via == "JA1QSL" }, "via manager zachowany")
let sp = items.filter { $0.call == "SP9ABC" }
check(sp.count == 1 && sp[0].qsos.count == 2, "SP9ABC: wielkość liter nie dzieli kart")
check(sp.first?.received == true, "TNX QSL gdy karta otrzymana")
check(items.first { $0.call == "A61ZZ" }?.received == false, "PSE QSL gdy brak karty")
check(items.map(\.country) == items.map(\.country).sorted(), "kolejność wg krajów", "\(items.map(\.country))")
m.excluded = Set(list.filter { $0.call == "A61ZZ" }.map(\.id))
check(!m.items(list).contains { $0.call == "A61ZZ" }, "odznaczone QSO pominięte")
m.maxPerItem = 6; m.excluded = []
check(m.items(list).filter { $0.call == "DL1ABC" }.count == 1, "max 6 na kartę → jedna karta")
m.sortByCountry = false
let calls = m.items(list).map(\.call)
check(calls == calls.sorted(), "kolejność wg znaków", "\(calls)")
check(m.items([]).isEmpty, "pusta kolejka")
print("Testy QSL: \(passed) OK, \(failed) błędów")
