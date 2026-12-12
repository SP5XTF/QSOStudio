import SwiftUI

// MARK: - Kolumny dziennika (wybór i kolejność)

/// Kolumna tabeli dziennika. Kolejność i widoczność ustawia się w menu „Kolumny…” (zapamiętane).
enum LogColumn: String, CaseIterable, Identifiable {
    case number, date, time, call, band, mode, freq, qsl, rst, country, nameQTH, grid, comment, distance

    var id: String { rawValue }

    static let defaultOrder: [LogColumn] = [.number, .date, .time, .call, .band, .mode, .freq, .qsl, .rst, .country,
                                            .nameQTH, .grid, .comment]
    static let storageKey = "logbook.columns"

    var title: String {
        switch self {
        case .number: return L("Nr")
        case .date: return L("Data (UTC)")
        case .time: return L("Godzina")
        case .call: return L("Znak")
        case .band: return L("Pasmo")
        case .mode: return L("Emisja")
        case .freq: return L("Częstotliwość")
        case .qsl: return "QSL"
        case .rst: return "RST"
        case .country: return L("Kraj")
        case .nameQTH: return L("Imię / QTH")
        case .grid: return L("Lokator")
        case .comment: return L("Uwagi")
        case .distance: return L("Odległość")
        }
    }

    var width: (min: CGFloat, ideal: CGFloat) {
        switch self {
        // najmniejsza szerokość mieści nagłówek i typową wartość (np. „Godzina”, „Częstotliwość”, „144.175.606”)
        case .number: return (44, 52)
        case .date: return (84, 90)
        case .time: return (62, 66)
        case .call: return (90, 110)
        case .band: return (52, 56)
        case .mode: return (56, 60)
        case .freq: return (104, 110)
        case .qsl: return (40, 50)
        case .rst: return (64, 72)
        case .country: return (90, 120)
        case .nameQTH: return (120, 180)
        case .grid: return (70, 74)
        case .comment: return (100, 200)
        case .distance: return (70, 76)
        }
    }

    /// Sortowanie po kliknięciu nagłówka (numer = kolejność czasu).
    var comparator: KeyPathComparator<QSO> {
        switch self {
        case .number, .date, .time: return KeyPathComparator(\QSO.start)
        case .call: return KeyPathComparator(\QSO.call)
        case .band, .freq: return KeyPathComparator(\QSO.freqHz)
        case .mode: return KeyPathComparator(\QSO.modeLabel)
        case .qsl: return KeyPathComparator(\QSO.qslMarks)
        case .rst: return KeyPathComparator(\QSO.rstSent)
        case .country: return KeyPathComparator(\QSO.country)
        case .nameQTH: return KeyPathComparator(\QSO.name)
        case .grid: return KeyPathComparator(\QSO.grid)
        case .comment: return KeyPathComparator(\QSO.comment)
        case .distance: return KeyPathComparator(\QSO.grid)
        }
    }

    static func load(_ raw: String) -> [LogColumn] {
        let list = raw.split(separator: ",").compactMap { LogColumn(rawValue: String($0)) }
        return list.isEmpty ? defaultOrder : list
    }

    static func save(_ list: [LogColumn]) -> String { list.map(\.rawValue).joined(separator: ",") }

    // Formaty jak w formularzu: 3.12.2026 i 17:28
    static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "d.MM.yyyy"
        return f
    }()

    static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "HH:mm"
        return f
    }()
}

/// Komórka tabeli dziennika.
struct LogColumnCell: View {
    let column: LogColumn
    let qso: QSO
    let number: Int?
    let myGrid: String

    var body: some View {
        switch column {
        case .number: Text(number.map(String.init) ?? "").monospacedDigit().foregroundStyle(.secondary)
        case .date: Text(LogColumn.dateFormatter.string(from: qso.start)).monospacedDigit()
        case .time: Text(LogColumn.timeFormatter.string(from: qso.start)).monospacedDigit()
        case .call: CallSignLink(call: qso.call)
        case .band: Text(qso.band).foregroundStyle(BandColors.color(qso.band))
        case .mode: Text(qso.modeLabel)
        case .freq: Text(qso.freqHz > 0 ? formatFrequency(qso.freqHz) : "").monospacedDigit()
        case .qsl: Text(qso.qslMarks).monospaced().foregroundStyle(Theme.ok)
        case .rst: Text("\(qso.rstSent)/\(qso.rstRcvd)")
        case .country: Text(qso.country)
        case .nameQTH: Text([qso.name, qso.qth].filter { !$0.isEmpty }.joined(separator: ", "))
        case .grid: Text(qso.grid)
        case .comment: Text(qso.comment)
        case .distance: Text(qso.distanceKm(fallbackMyGrid: myGrid).map { "\($0) km" } ?? "").monospacedDigit()
        }
    }
}

/// Wybór i kolejność kolumn (menu „Kolumny…” w oknie dziennika).
struct LogColumnsEditor: View {
    @AppStorage(LogColumn.storageKey) private var raw = LogColumn.save(LogColumn.defaultOrder)

    private var visible: [LogColumn] { LogColumn.load(raw) }
    private var hidden: [LogColumn] { LogColumn.allCases.filter { !visible.contains($0) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("Kolumny dziennika")).font(.headline)
            ForEach(Array(visible.enumerated()), id: \.element) { index, column in
                HStack(spacing: 6) {
                    Toggle("", isOn: Binding(get: { true }, set: { _ in remove(column) }))
                        .toggleStyle(.checkbox).labelsHidden()
                        .disabled(column == .call)                          // znak zostaje zawsze
                    Text(column.title).frame(width: 130, alignment: .leading)
                    Button { move(index, -1) } label: { Image(systemName: "chevron.up") }
                        .buttonStyle(.borderless).disabled(index == 0)
                    Button { move(index, 1) } label: { Image(systemName: "chevron.down") }
                        .buttonStyle(.borderless).disabled(index == visible.count - 1)
                }
            }
            if !hidden.isEmpty {
                Divider()
                ForEach(hidden) { column in
                    HStack(spacing: 6) {
                        Toggle("", isOn: Binding(get: { false }, set: { _ in raw = LogColumn.save(visible + [column]) }))
                            .toggleStyle(.checkbox).labelsHidden()
                        Text(column.title).foregroundStyle(.secondary)
                    }
                }
            }
            Divider()
            Button(L("Domyślne")) { raw = LogColumn.save(LogColumn.defaultOrder) }
            Text(L("Strzałki zmieniają kolejność kolumn."))
                .font(.caption2).foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(width: 260)
    }

    private func remove(_ column: LogColumn) { raw = LogColumn.save(visible.filter { $0 != column }) }

    private func move(_ index: Int, _ offset: Int) {
        var list = visible
        let target = index + offset
        guard list.indices.contains(target) else { return }
        list.swapAt(index, target)
        raw = LogColumn.save(list)
    }
}
