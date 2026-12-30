import SwiftUI

/// Przycisk „Filtr krajów” nad listą dekodów FT8/FT4: podświetlony, gdy filtr działa.
struct CountryFilterButton: View {
    @ObservedObject private var filter = CountryFilter.shared
    @State private var showSettings = false

    var body: some View {
        Button { showSettings.toggle() } label: {
            Text(filter.isActive ? L("Filtr krajów ({1})", filter.rules.count) : L("Filtr krajów…"))
                .foregroundStyle(filter.isActive ? Theme.warn : Color.primary)
        }
        .controlSize(.mini)
        .popover(isPresented: $showSettings, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("Filtr krajów FT8/FT4")).font(.headline)
                CountryFilterForm()
            }
            .padding(14)
            .frame(width: 440)
        }
        .help(L("Kraje i znaki, z którymi program nie robi łączności FT8/FT4 (jak Filters → Territory w WSJT-X)"))
    }
}

/// Ustawienia filtra - wspólne dla okienka nad listą dekodów i działu FT8/FT4 w Konfiguracji.
struct CountryFilterForm: View {
    @ObservedObject private var filter = CountryFilter.shared
    @ObservedObject private var cty = CTYDatabase.shared
    @State private var query = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(L("Filtr włączony"), isOn: $filter.enabled)
                .help(L("Wyłączenie nie kasuje listy krajów i znaków"))
            countryPicker
            callRanges
            Divider()
            options
        }
    }

    // MARK: Kraje

    @ViewBuilder
    private var countryPicker: some View {
        Text(L("Kraje")).font(.caption.bold()).foregroundStyle(.secondary)
        if let table = cty.table {
            TextField(L("Szukaj: nazwa albo prefiks, np. Rosja, UA"), text: $query)
                .textFieldStyle(.roundedBorder)
            let entries = visibleEntries(table)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(entries) { entry in
                        Toggle(isOn: binding(entry.id)) {
                            HStack(spacing: 6) {
                                Text(entry.id).font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary).frame(width: 44, alignment: .leading)
                                Text(title(entry)).lineLimit(1)
                            }
                        }
                        .toggleStyle(.checkbox)
                    }
                    if entries.isEmpty {
                        Text(L("Brak kraju o takiej nazwie albo prefiksie.")).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(6)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 190)
            .background(Theme.well.opacity(0.25), in: RoundedRectangle(cornerRadius: 4))
            HStack {
                Text(L("Wybrane kraje: {1}", filter.countries.count)).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button(L("Odznacz wszystkie")) { filter.countries = [] }
                    .controlSize(.small)
                    .disabled(filter.countries.isEmpty)
            }
        } else {
            Text(L("Brak bazy krajów (cty.dat) - filtr po nazwie kraju nie działa, dopóki program jej nie pobierze. Filtr po znakach działa."))
                .font(.caption).foregroundStyle(Theme.warn).fixedSize(horizontal: false, vertical: true)
            Button(L("Aktualizuj bazę krajów")) { cty.update() }
                .controlSize(.small)
                .disabled(cty.updating)
        }
    }

    /// Bez szukania - wybrane kraje na górze.
    private func visibleEntries(_ table: CTYTable) -> [CountryFilterEntry] {
        let all = CountryFilterEntry.all(in: table).filter { $0.matches(query) }
        return all.filter { filter.countries.contains($0.id) } + all.filter { !filter.countries.contains($0.id) }
    }

    private func title(_ entry: CountryFilterEntry) -> String {
        guard AppLanguage.current == .pl, let polish = entry.polish else { return entry.name }
        return polish + " · " + entry.name
    }

    private func binding(_ id: String) -> Binding<Bool> {
        Binding(get: { filter.countries.contains(id) },
                set: { on in if on { filter.countries.insert(id) } else { filter.countries.remove(id) } })
    }

    // MARK: Znaki

    @ViewBuilder
    private var callRanges: some View {
        Text(L("Znaki i zakresy znaków")).font(.caption.bold()).foregroundStyle(.secondary)
        TextField(L("np. R0-R9, UA-UI, EU1, =R1ABC"), text: $filter.calls)
            .textFieldStyle(.roundedBorder)
        Text(L("Oddzielaj spacją albo przecinkiem. EU1 - znaki zaczynające się od EU1; UA-UI - zakres (tyle samo znaków po obu stronach); =R1ABC - tylko ten znak."))
            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        if !filter.rules.invalid.isEmpty {
            Text(L("Nie rozumiem: {1}", filter.rules.invalid.joined(separator: ", ")))
                .font(.caption).foregroundStyle(Theme.warn).fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Działanie

    @ViewBuilder
    private var options: some View {
        Picker(L("Na listach dekodów:"), selection: $filter.hideDecodes) {
            Text(L("ukryj")).tag(true)
            Text(L("pokaż przygaszone")).tag(false)
        }
        .fixedSize()
        Toggle(L("Pomijaj te stacje w alertach (FT8, DX Cluster, POTA)"), isOn: $filter.skipAlerts)
        Text(L("Program nie odpowiada tym stacjom po Twoim CQ ani po zakończonym QSO i nie nadaje do nich także po dwukliku. Żeby zrobić łączność, wyłącz filtr."))
            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
}
