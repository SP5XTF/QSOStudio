import Foundation

// Bandmapa pozioma: rozmieszczenie kolumn (BandmapLayout.swift, prawdziwy kod programu).
var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String) {
    if ok { passed += 1 } else { failed += 1; print("  ✗ \(name)") }
}

// układ automatyczny
check(BandmapOrientation.auto.isHorizontal(width: 1570, height: 160), "szeroki, niski panel - poziomo")
check(!BandmapOrientation.auto.isHorizontal(width: 420, height: 800), "wysokie okno - pionowo")
check(!BandmapOrientation.auto.isHorizontal(width: 400, height: 150), "wąski panel - pionowo")
check(BandmapOrientation.horizontal.isHorizontal(width: 300, height: 800), "wymuszony poziomy")
check(!BandmapOrientation.vertical.isHorizontal(width: 1570, height: 160), "wymuszony pionowy")

// nadmiar spotów: zostają najnowsze, w kolejności częstotliwości
check(BandmapLayout.newest(ages: [5, 1, 9, 2], capacity: 2) == [1, 3], "zostają najnowsze")
check(BandmapLayout.newest(ages: [5, 1], capacity: 7) == [0, 1], "wszystkie się mieszczą")
check(BandmapLayout.newest(ages: [3, 3, 3], capacity: 2) == [0, 1], "równy wiek - stała kolejność")

// proste przypadki
check(BandmapLayout.columns(positions: [], width: 1000, minWidth: 100, rows: 5).isEmpty, "brak spotów")
let single = BandmapLayout.columns(positions: [400], width: 1000, minWidth: 100, rows: 5)
check(single == [.init(items: 0..<1, x: 400, width: 600)], "jeden spot przy swojej częstotliwości")
let edge = BandmapLayout.columns(positions: [990], width: 1000, minWidth: 100, rows: 5)
check(edge[0].x == 900, "spot przy prawej krawędzi mieści się w mapie")
let far = BandmapLayout.columns(positions: [100, 500], width: 1000, minWidth: 100, rows: 5)
check(far.map(\.x) == [100, 500], "odległe spoty bez przesunięcia")
let same = BandmapLayout.columns(positions: Array(repeating: 500, count: 10), width: 1000, minWidth: 100, rows: 5)
check(same.map(\.x) == [450, 550], "nadmiar na jednej częstotliwości rozsuwa się w obie strony")

// losowe układy: nic się nie nakłada, nic nie ginie, kolejność zachowana
struct Generator: RandomNumberGenerator {
    var state: UInt64 = 20261227
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
var random = Generator()
var bad: [String: Int] = [:]
for _ in 0..<3000 {
    let width = CGFloat.random(in: 90...2500, using: &random)
    let minWidth: CGFloat = 124
    let rows = Int.random(in: 1...30, using: &random)
    let limit = BandmapLayout.columnCount(width: width, minWidth: minWidth)
    let count = Int.random(in: 1...min(limit * rows, 200), using: &random)
    let clustered = Bool.random(using: &random)
    let positions = (0..<count).map { _ in
        clustered && Bool.random(using: &random) ? width * 0.2 + CGFloat.random(in: 0...20, using: &random)
                                                 : CGFloat.random(in: 0...width, using: &random)
    }.sorted()
    let columns = BandmapLayout.columns(positions: positions, width: width, minWidth: minWidth, rows: rows)
    if columns.flatMap({ Array($0.items) }) != Array(0..<count) { bad["każdy spot raz, w kolejności", default: 0] += 1 }
    if columns.contains(where: { $0.items.count > rows }) { bad["za dużo wierszy", default: 0] += 1 }
    if columns.count > limit { bad["za dużo kolumn", default: 0] += 1 }
    if zip(columns, columns.dropFirst()).contains(where: { $1.x - $0.x < minWidth - 0.01 }) { bad["kolumny się nakładają", default: 0] += 1 }
    if columns[0].x < 0 { bad["kolumna poza lewą krawędzią", default: 0] += 1 }
    if width >= minWidth, columns[columns.count - 1].x + minWidth > width + 0.01 { bad["kolumna poza prawą krawędzią", default: 0] += 1 }
}
for name in ["każdy spot raz, w kolejności", "za dużo wierszy", "za dużo kolumn", "kolumny się nakładają",
             "kolumna poza lewą krawędzią", "kolumna poza prawą krawędzią"] {
    check(bad[name] == nil, "3000 losowych układów: \(name) (\(bad[name] ?? 0))")
}

print("  bandmapa: \(passed) OK, \(failed) błędów")
exit(failed == 0 ? 0 : 1)
