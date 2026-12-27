import Foundation

/// Układ bandmapy: pionowy (skala z góry na dół), poziomy (skala wzdłuż szerokości panelu) albo dobierany do kształtu.
enum BandmapOrientation: String, CaseIterable, Identifiable {
    case auto, horizontal, vertical
    var id: String { rawValue }

    /// Czy przy tym rozmiarze mapy rysować układ poziomy. Automatycznie: gdy mapa jest wyraźnie szersza niż wyższa
    /// (panel na dole okna głównego), a w wysokim, wąskim oknie zostaje skala pionowa.
    func isHorizontal(width: CGFloat, height: CGFloat) -> Bool {
        switch self {
        case .horizontal: return true
        case .vertical: return false
        case .auto: return width >= 500 && width >= height * 1.5
        }
    }
}

/// Rozmieszczenie etykiet spotów na bandmapie poziomej (bez SwiftUI - testowane w Tests/Linux/bandmap).
/// Spoty bliskie na skali stoją jeden pod drugim w kolumnie, a kolumny są rozsunięte tak, żeby się nie nakładały.
enum BandmapLayout {
    struct Column: Equatable {
        /// Numery spotów (w kolejności częstotliwości), od góry kolumny.
        var items: Range<Int>
        /// Lewa krawędź kolumny.
        var x: CGFloat
        /// Miejsce do następnej kolumny albo do krawędzi mapy.
        var width: CGFloat
    }

    static func columnCount(width: CGFloat, minWidth: CGFloat) -> Int { max(1, Int(width / minWidth)) }

    /// Numery spotów, które się zmieszczą: gdy jest ich za dużo, odpadają najstarsze. Kolejność bez zmian.
    static func newest(ages: [TimeInterval], capacity: Int) -> [Int] {
        guard ages.count > capacity else { return Array(ages.indices) }
        let byAge = ages.indices.sorted { ages[$0] == ages[$1] ? $0 < $1 : ages[$0] < ages[$1] }
        return byAge.prefix(max(0, capacity)).sorted()
    }

    /// Kolumny dla spotów o rosnących pozycjach na skali. Najwyżej `rows` spotów w kolumnie; liczba spotów nie może
    /// przekraczać `columnCount * rows` (nadmiar odrzuca wcześniej `newest`).
    static func columns(positions: [CGFloat], width: CGFloat, minWidth: CGFloat, rows: Int) -> [Column] {
        guard !positions.isEmpty, rows > 0 else { return [] }
        let limit = columnCount(width: width, minWidth: minWidth)

        // 1. grupy spotów bliższych niż szerokość kolumny
        var groups: [Range<Int>] = []
        var start = 0
        for index in positions.indices.dropFirst()
        where index - start >= rows || positions[index] - positions[start] >= minWidth {
            groups.append(start..<index)
            start = index
        }
        groups.append(start..<positions.count)

        // 2. za dużo kolumn - łącz sąsiednie, najpierw te najbliżej siebie
        func anchor(_ group: Range<Int>) -> CGFloat {
            positions[group].reduce(0, +) / CGFloat(group.count)
        }
        while groups.count > limit {
            var best: Int?
            var bestGap = CGFloat.infinity
            for index in 0..<(groups.count - 1) where groups[index].count + groups[index + 1].count <= rows {
                let gap = anchor(groups[index + 1]) - anchor(groups[index])
                if gap < bestGap { best = index; bestGap = gap }
            }
            guard let best else {                       // nie ma czego łączyć - pełne kolumny po kolei
                groups = stride(from: 0, to: positions.count, by: rows).map { $0..<min($0 + rows, positions.count) }
                break
            }
            groups[best] = groups[best].lowerBound..<groups[best + 1].upperBound
            groups.remove(at: best + 1)
        }

        // 3. kolumny jak najbliżej swoich częstotliwości, w odstępach co najmniej minWidth
        //    (regresja izotoniczna: nachodzące kolumny rozsuwają się po równo w obie strony)
        var blocks: [(sum: CGFloat, count: Int)] = []
        for (index, group) in groups.enumerated() {
            blocks.append((anchor(group) - CGFloat(index) * minWidth, 1))
            while blocks.count > 1 {
                let last = blocks[blocks.count - 1], previous = blocks[blocks.count - 2]
                guard previous.sum / CGFloat(previous.count) > last.sum / CGFloat(last.count) else { break }
                blocks.removeLast(2)
                blocks.append((previous.sum + last.sum, previous.count + last.count))
            }
        }
        let slack = max(0, width - CGFloat(groups.count) * minWidth)
        let offsets = blocks.flatMap { block in
            Array(repeating: min(max(block.sum / CGFloat(block.count), 0), slack), count: block.count)
        }
        let xs = offsets.enumerated().map { $0.element + CGFloat($0.offset) * minWidth }
        return groups.indices.map { index in
            let end = index + 1 < xs.count ? xs[index + 1] : max(width, xs[index] + minWidth)
            return Column(items: groups[index], x: xs[index], width: end - xs[index])
        }
    }
}
