import Foundation

var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String) { if ok { passed += 1 } else { failed += 1; print("  BŁĄD: \(name)") } }

let all = Array(0..<8000)
check(!LogTableRebuild.needed(old: all, new: all), "bez zmian")
check(!LogTableRebuild.needed(old: all, new: [5, 900, 7000]), "zawężenie do stacji - wiersze tylko znikają")
check(LogTableRebuild.needed(old: [5, 900, 7000], new: all), "powrót do całego dziennika")
check(LogTableRebuild.needed(old: [], new: all), "powrót, gdy stacji nie było w dzienniku")
check(LogTableRebuild.needed(old: Array(0..<500), new: Array(1000..<1500)), "inne pasmo - tyle samo, ale innych wierszy")
check(!LogTableRebuild.needed(old: all, new: [8000] + all), "zapisane QSO - zwykłe dodanie wiersza")
check(!LogTableRebuild.needed(old: all, new: all.reversed()), "sortowanie - te same wiersze")
check(!LogTableRebuild.needed(old: [], new: Array(0..<50)) && LogTableRebuild.needed(old: [], new: Array(0..<51)), "granica")

let limit = Date(timeIntervalSince1970: 1_800_000_000), older = limit - 86_400, newer = limit + 86_400
check(LogDefaultPeriod.searchesWholeLog(chosen: false, query: "SP5BOM"), "domyślny okres: szukanie w całym dzienniku")
check(!LogDefaultPeriod.searchesWholeLog(chosen: true, query: "SP5BOM"), "wybrany okres obowiązuje przy szukaniu")
check(!LogDefaultPeriod.searchesWholeLog(chosen: false, query: ""), "bez szukania - domyślny okres")
check(LogDefaultPeriod.since(limit, chosen: false, starts: [older, newer]) == limit, "są nowe łączności - 30 dni")
check(LogDefaultPeriod.since(limit, chosen: false, starts: [older]) == nil, "brak nowych - cały dziennik")
check(LogDefaultPeriod.since(limit, chosen: true, starts: [older]) == limit, "wybrany okres może być pusty")
check(LogDefaultPeriod.since(nil, chosen: true, starts: [older]) == nil, "cały okres")

print("  tabela dziennika: \(passed) OK, \(failed) błędów")
exit(failed == 0 ? 0 : 1)
