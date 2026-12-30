import SwiftUI
import AppKit

/// Częstotliwość jako „MHz.kHz.Hz”, np. 14.074.000 albo 1296.200.000.
func formatFrequency(_ hz: Int) -> String {
    String(format: "%ld.%03ld.%03ld", hz / 1_000_000, (hz / 1_000) % 1_000, hz % 1_000)
}

/// Kolory pasm: `color` na mapach (zawsze ciemnych), `text` na napisy i znaczniki w oknach.
enum BandColors {
    private static let colors: [String: Color] = [
        "160m": .brown, "80m": .purple, "60m": .indigo, "40m": .blue, "30m": .cyan, "20m": .green, "17m": .mint,
        "15m": .yellow, "12m": .orange, "10m": .red, "6m": .pink, "4m": .teal, "2m": .white, "70cm": .gray,
        "23cm": Color(red: 0.75, green: 0.55, blue: 1.0)]
    private static let texts = colors.mapValues(Theme.readable)
    private static let otherText = Theme.readable(.gray)

    static func color(_ band: String) -> Color { colors[band] ?? .gray }
    static func text(_ band: String) -> Color { texts[band] ?? otherText }
}

/// Wynik automatycznej wysyłki ostatniej łączności (np. „SP5XX: LoTW ✓ · QRZ Logbook ✓”).
/// Osobny widok - zmiany stanu wysyłki nie przerysowują okna.
struct UploadSummaryLine: View {
    @ObservedObject var uploader: LogUploader

    var body: some View {
        if !uploader.lastSummary.isEmpty {
            Text(L("Wysyłka: {1}", uploader.lastSummary))
                .font(.caption)
                .foregroundStyle(uploader.lastSummary.contains("✗") ? Theme.warn : Theme.ok)
        }
    }
}

/// Komunikacja z radiem (okno „Dziennik CAT”): obserwuje tylko dziennik, nie całe radio.
struct CATLogView: View {
    @ObservedObject var log: CATLogModel

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(Array(log.lines.enumerated()), id: \.offset) { index, line in
                        Text(line)
                            .font(.system(size: 11, design: .monospaced))
                            .textSelection(.enabled)
                            .id(index)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: .infinity)
            .padding(6)
            .background(Theme.ink.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
            .onAppear {
                guard !log.lines.isEmpty else { return }
                DispatchQueue.main.async { proxy.scrollTo(log.lines.count - 1, anchor: .bottom) }
            }
            .onChange(of: log.lines.count) { count in
                if count > 0 { proxy.scrollTo(count - 1, anchor: .bottom) }
            }
        }
    }
}
struct ColumnGrid<Element, ID: Hashable, Cell: View>: View {
    let items: [Element]
    let id: KeyPath<Element, ID>
    let columns: Int
    let spacing: CGFloat
    let cell: (Element) -> Cell

    init(_ items: [Element], id: KeyPath<Element, ID>, columns: Int, spacing: CGFloat = 5,
         @ViewBuilder cell: @escaping (Element) -> Cell) {
        self.items = items
        self.id = id
        self.columns = max(1, columns)
        self.spacing = spacing
        self.cell = cell
    }

    var body: some View {
        let rows = stride(from: 0, to: items.count, by: columns).map { Array(items[$0..<min($0 + columns, items.count)]) }
        Grid(horizontalSpacing: spacing, verticalSpacing: spacing) {
            ForEach(rows.indices, id: \.self) { r in
                GridRow {
                    ForEach(rows[r], id: id) { item in
                        cell(item).frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }
}


/// Widok SwiftUI we własnym kontenerze AppKit, który nie zgłasza zmian rozmiaru na zewnątrz (sizingOptions = []).

/// Czcionka AppKit z listy nazw (pierwsza dostępna), w ostateczności systemowa o stałej szerokości.
enum SafeFont {
    static func make(_ names: [String], size: CGFloat) -> NSFont {
        for name in names { if let font = NSFont(name: name, size: size) { return font } }
        return NSFont.userFixedPitchFont(ofSize: size) ?? NSFont.labelFont(ofSize: size)
    }
}

/// Wartość trzymana przez widok bez obserwowania zmian (np. uchwyt monitora klawiatury).
final class Unobserved<Value>: ObservableObject {
    var value: Value
    init(_ value: Value) { self.value = value }
}
