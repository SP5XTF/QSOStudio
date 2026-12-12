import SwiftUI

/// Nazwany zestaw filtrów dziennika (jak „Filtry” w QLog): wyszukiwanie, pasmo, emisja, okres, potwierdzenia
/// i warunki dodatkowe - kraj, mój znak (profil stacji), komentarz, POTA/SOTA. Zapisany w ustawieniach programu.
struct SavedLogFilter: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var search = ""
    var band = ""
    var mode = ""
    var period = QSOMapPeriod.all.rawValue
    var qsl = 0                     // 0 wszystkie, 1 potwierdzone, 2 niepotwierdzone
    // warunki dodatkowe (puste - bez warunku)
    var country = ""
    var stationCall = ""
    var comment = ""
    var reference = ""              // POTA/SOTA/WWFF/IOTA - korespondenta albo mój (SIG_INFO, POTA_REF, MY_POTA_REF…)

    var hasExtra: Bool { !(country + stationCall + comment + reference).trimmingCharacters(in: .whitespaces).isEmpty }

    /// Warunki dodatkowe (podstawowe sprawdza dziennik swoimi filtrami).
    func matchesExtra(_ qso: QSO) -> Bool {
        let country = self.country.trimmingCharacters(in: .whitespaces).uppercased()
        if !country.isEmpty, !qso.country.uppercased().contains(country) { return false }
        let station = stationCall.trimmingCharacters(in: .whitespaces).uppercased()
        if !station.isEmpty, qso.stationCall.uppercased() != station { return false }
        let text = comment.trimmingCharacters(in: .whitespaces).uppercased()
        if !text.isEmpty, !qso.comment.uppercased().contains(text) { return false }
        let ref = reference.trimmingCharacters(in: .whitespaces).uppercased()
        if !ref.isEmpty {
            let keys = ["SIG_INFO", "POTA_REF", "SOTA_REF", "WWFF_REF", "IOTA",
                        "MY_SIG_INFO", "MY_POTA_REF", "MY_SOTA_REF", "MY_WWFF_REF", "MY_IOTA"]
            if !keys.contains(where: { (qso.extra[$0] ?? "").uppercased().contains(ref) }) { return false }
        }
        return true
    }
}

@MainActor
final class SavedLogFilterStore: ObservableObject {
    static let shared = SavedLogFilterStore()
    private static let key = "logbook.savedFilters"

    @Published private(set) var filters: [SavedLogFilter] = [] {
        didSet {
            if let data = try? JSONEncoder().encode(filters) { UserDefaults.standard.set(data, forKey: Self.key) }
        }
    }

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let list = try? JSONDecoder().decode([SavedLogFilter].self, from: data) {
            filters = list
        }
    }

    func save(_ filter: SavedLogFilter) {
        if let index = filters.firstIndex(where: { $0.id == filter.id }) {
            filters[index] = filter
        } else if let index = filters.firstIndex(where: { $0.name.caseInsensitiveCompare(filter.name) == .orderedSame }) {
            var replaced = filter
            replaced.id = filters[index].id                   // ta sama nazwa - nadpisz
            filters[index] = replaced
        } else {
            filters.append(filter)
        }
    }

    func delete(_ id: UUID) { filters.removeAll { $0.id == id } }
}

/// Okno zapisu filtru: nazwa i warunki dodatkowe; podstawowe filtry są pokazane (ustawione w oknie dziennika).
struct SaveLogFilterView: View {
    @State var filter: SavedLogFilter
    let bandName: String
    let modeName: String
    let periodName: String
    let onSave: (SavedLogFilter) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Zapisz filtr dziennika")).font(.title3.bold())
            Form {
                TextField(L("Nazwa"), text: $filter.name, prompt: Text(L("np. Niepotwierdzone DX na 6 m")))
                Section(L("Z okna dziennika")) {
                    LabeledContent(L("Szukaj"), value: filter.search.isEmpty ? "–" : filter.search)
                    LabeledContent(L("Pasmo"), value: bandName)
                    LabeledContent(L("Emisja"), value: modeName)
                    LabeledContent(L("Okres"), value: periodName)
                    LabeledContent("QSL", value: [L("Wszystkie"), L("Potwierdzone"), L("Niepotwierdzone")][max(0, min(2, filter.qsl))])
                }
                Section(L("Warunki dodatkowe (opcjonalnie)")) {
                    TextField(L("Kraj zawiera"), text: $filter.country)
                    TextField(L("Mój znak (pole STATION_CALLSIGN)"), text: $filter.stationCall)
                    TextField(L("Komentarz zawiera"), text: $filter.comment)
                    TextField(L("Numer POTA / SOTA / WWFF / IOTA"), text: $filter.reference)
                }
            }
            .formStyle(.grouped)
            HStack {
                Text(L("Filtr o tej samej nazwie zostanie zastąpiony.")).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button(L("Anuluj"), role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(L("Zapisz")) {
                    filter.name = filter.name.trimmingCharacters(in: .whitespaces)
                    onSave(filter)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(filter.name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 480, height: 560)
    }
}
