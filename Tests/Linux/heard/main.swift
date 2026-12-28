import Foundation

// Mapa „Jak mnie słychać”: stacje nie mogą migać, gdy dane się nie zmieniły (prawdziwy kod programu).
var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String) {
    if ok { passed += 1 } else { failed += 1; print("  ✗ \(name)") }
}

let start = Date(timeIntervalSince1970: 1_800_000_000)
func report(_ call: String, _ cycle: Int, hz: Int = 14_074_000, grid: String = "JO90", snr: Int? = -10) -> HeardReport {
    HeardReport(receiver: call, grid: grid, hz: hz, mode: "FT8", snr: snr, time: start.addingTimeInterval(Double(cycle) * 15))
}
// jak na nagraniu: 349 odbiorców, wielu z tego samego cyklu FT8 (ten sam czas)
let raw = (0..<349).map { report("RX\($0)", $0 * 7 % 130, snr: $0 % 30 - 20) }
let home = CLLocationCoordinate2D(latitude: 52, longitude: 21)
func points(_ r: [HeardReport], labels: Bool = true, db: Bool = true, bySNR: Bool = true,
            home h: CLLocationCoordinate2D? = home) -> [HeardMapPoints.Point] {
    HeardMapPoints.build(reports: r, home: h, showLabels: labels, labelSNR: db, colorBySNR: bySNR)
}
func keys(_ p: [HeardMapPoints.Point]) -> Set<String> { Set(p.map(\.key)) }
func count(_ p: [HeardMapPoints.Point], _ kind: HeardMapPoints.Kind) -> Int { p.filter { $0.kind == kind }.count }

let list = HeardMeService.latestPerReceiver(raw)
let order = list.map(\.id)
check((0..<200).allSatisfy { _ in HeardMeService.latestPerReceiver(raw).map(\.id) == order }, "stała kolejność przy równych czasach")
check(HeardMeService.latestPerReceiver(raw.shuffled()).map(\.id) == order, "kolejność nie zależy od kolejności danych")
check(zip(list, list.dropFirst()).allSatisfy { $0.time >= $1.time }, "najnowsze na początku")
check(HeardMeService.latestPerReceiver([report("A", 1, snr: -5), report("A", 3, snr: 2)]).map(\.snr) == [2], "najnowszy raport stacji")

let all = points(list), drawn = keys(all)
check(count(all, .home) == 1 && count(all, .dot) == 349 && count(all, .plate) == 349, "kropki, tabliczki i własna stacja")
check(count(all, .path) == 0, "powyżej 300 odbiorców bez linii")
check(drawn.count == all.count, "klucze się nie powtarzają")
check((0..<50).allSatisfy { _ in
    HeardMapPoints.change(from: drawn, to: points(HeardMeService.latestPerReceiver(raw))).isEmpty
}, "odświeżenie okna bez nowych danych niczego nie rusza")
check(HeardMapPoints.change(from: drawn, to: points(list.map { r in
    HeardReport(receiver: r.receiver, grid: r.grid, hz: r.hz, mode: r.mode, snr: r.snr, time: r.time.addingTimeInterval(300))
})).isEmpty, "sam nowszy czas raportów niczego nie rusza")

let gone = HeardMapPoints.change(from: drawn, to: points(Array(list.dropLast())))
check(gone.added.isEmpty && gone.removed.count == 2, "stacja spoza okresu: znika tylko jej kropka i tabliczka")
let fresh = HeardMapPoints.change(from: drawn, to: points([report("NOWA", 200)] + list))
check(fresh.removed.isEmpty && fresh.added.map(\.kind) == [.dot, .plate], "nowa stacja: dochodzi tylko ona")
var louder = list; louder[5] = report(list[5].receiver, 200, snr: 9)
let changed = HeardMapPoints.change(from: drawn, to: points(louder))
check(changed.removed.count == 2 && changed.added.count == 2, "inny raport: podmiana jednej stacji")

let noLabels = HeardMapPoints.change(from: drawn, to: points(list, labels: false))
check(noLabels.added.isEmpty && noLabels.removed.count == 349, "wyłączenie znaków zostawia kropki")
let noDB = HeardMapPoints.change(from: drawn, to: points(list, db: false))
check(noDB.added.allSatisfy { $0.kind == .plate } && noDB.added.count == 349, "raport dB zmienia tylko tabliczki")
check(HeardMapPoints.change(from: drawn, to: points(list, bySNR: false)).added.count == 698, "zmiana kolorowania przerysowuje stacje")

let few = points(Array(list.prefix(10)))
check(count(few, .path) == 10, "do 300 odbiorców z liniami")
check(count(points(Array(list.prefix(10)), home: nil), .path) == 0, "bez własnego położenia nie ma linii")
let moved = HeardMapPoints.change(from: keys(few), to: points(Array(list.prefix(10)), home: .init(latitude: 50, longitude: 20)))
check(Set(moved.added.map(\.kind)) == [.home, .path] && moved.added.count == 11, "nowe QTH: własna stacja i linie")
check(count(points([report("X", 1, grid: "")]), .dot) == 0, "bez lokatora nie ma punktu")
check(count(points((0..<600).map { report("Z\($0)", 1) }), .dot) == 500, "najwyżej 500 odbiorców")

print("  mapa „Jak mnie słychać”: \(passed) OK, błędów: \(failed)")
exit(failed == 0 ? 0 : 1)
