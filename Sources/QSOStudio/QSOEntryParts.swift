import SwiftUI
import CoreLocation

// MARK: - Pola formularza nowej łączności

/// Pole z opisem nad nim (jak w QLog).
struct EntryField<Content: View>: View {
    let title: String
    let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
            content
        }
    }
}

extension View {
    /// Ciemne, zaokrąglone tło pola; podświetlona ramka, gdy pole ma fokus.
    func entryBox(height: CGFloat = 28, highlighted: Bool = false) -> some View {
        self
            .padding(.horizontal, 8)
            .frame(height: height)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(highlighted ? Theme.accent : Color.white.opacity(0.10), lineWidth: highlighted ? 1.5 : 1))
    }
}

// MARK: - Informacje o stacji

/// Kraj z flagą, odległość i azymut (krótka i długa droga), czas lokalny stacji, czy już była w dzienniku.
struct StationInfoBox: View {
    let call: String
    let grid: String
    let record: QRZRecord?
    /// Położenie miejscowości z QRZ, gdy brakuje lokatora i współrzędnych.
    var town: (name: String, coordinate: CLLocationCoordinate2D)? = nil
    let myGrid: String
    let previous: [QSO]
    @ObservedObject private var cty = CTYDatabase.shared

    private var match: CTYMatch? {
        guard call.count >= 2 else { return nil }
        return cty.table?.lookup(call)
    }

    /// Położenie stacji: lokator z formularza, z QRZ, miejscowość, a w ostateczności środek kraju z cty.dat.
    private var target: StationPosition? {
        StationPosition.best(exact: Geo.coordinate(fromGrid: grid) ?? record?.coordinate, town: town,
                             country: match.map { ($0.entity.name, CLLocationCoordinate2D(latitude: $0.entity.latitude,
                                                                                          longitude: $0.entity.longitude)) })
    }

    var body: some View {
        VStack(spacing: 8) {
            if let match {
                HStack(spacing: 10) {
                    Text(CountryFlag.emoji(for: match.entity))
                        .font(.system(size: 40))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(match.entity.name)
                            .font(.system(size: 18, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(verbatim: "\(match.continent) · CQ \(match.cqZone) · ITU \(match.ituZone) · \(match.entity.prefix)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                if let mine = Geo.coordinate(fromGrid: myGrid), let target {
                    let km = Geo.distanceKm(mine, target.coordinate)
                    let sp = Geo.bearing(mine, target.coordinate)
                    let lp = (sp + 180).truncatingRemainder(dividingBy: 360)
                    HStack {
                        Label(String(format: target.isExact ? "%.0f km" : "≈ %.0f km", km), systemImage: "ruler")
                        Spacer()
                        Label(String(format: "%.0f° (LP %.0f°)", sp, lp), systemImage: "location.north.line")
                        RotorBeamButtons(rotator: RotatorController.shared, bearing: sp)
                    }
                    .font(.system(size: 12).monospacedDigit())
                    .onAppear { RotatorController.shared.stationBearing = sp; RotatorController.shared.stationCall = call }
                    .onChange(of: sp) { value in
                        RotatorController.shared.stationBearing = value
                        RotatorController.shared.stationCall = call
                    }
                    .onDisappear { RotatorController.shared.stationBearing = nil }
                    if let note = target.note {
                        Text(note)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else if myGrid.isEmpty {
                    Text(L("Ustaw swój lokator w Profilu stacji, aby widzieć odległość i azymut."))
                        .font(.caption2).foregroundStyle(.secondary)
                }
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    HStack {
                        Image(systemName: "clock")
                        Text(Self.localTime(context.date, offsetHours: match.entity.utcOffsetHours))
                        Spacer()
                    }
                    .font(.system(size: 12).monospacedDigit())
                }
                status
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "person.crop.circle.badge.questionmark")
                        .font(.system(size: 30))
                        .foregroundStyle(.secondary)
                    if cty.table == nil {
                        Text(L("Brak bazy krajów (cty.dat)"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button(cty.updating ? L("Pobieranie…") : L("Pobierz bazę krajów")) { cty.update() }
                            .disabled(cty.updating)
                        if !cty.status.isEmpty {
                            Text(Lr(cty.status)).font(.caption2).foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    } else {
                        Text(call.isEmpty ? L("Wpisz znak - tu pojawi się kraj, odległość, azymut i czas lokalny stacji.")
                                          : L("Nieznany prefiks"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 120)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .top)
        .background(Color.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.white.opacity(0.08)))
    }

    /// „Nowa stacja” albo liczba łączności i ostatnia.
    @ViewBuilder private var status: some View {
        if let last = previous.max(by: { $0.start < $1.start }) {
            VStack(spacing: 2) {
                Text(L("Zrobione: {1} QSO", previous.count))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                Text(verbatim: Self.day.string(from: last.start) + " · " + last.band + " " + last.modeLabel)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
        } else if call.count >= 3 {
            Text(L("Nowa stacja"))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.ok)
                .frame(maxWidth: .infinity)
        }
    }

    private static let day: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    /// Czas lokalny stacji wg strefy kraju z cty.dat, np. „20:13 (UTC+1)”.
    static func localTime(_ date: Date, offsetHours: Double) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: Int(offsetHours * 3600)) ?? TimeZone(identifier: "UTC")
        f.dateFormat = "HH:mm"
        let sign = offsetHours >= 0 ? "+" : "−"
        let hours = abs(offsetHours)
        let offset = hours == hours.rounded() ? String(Int(hours)) : String(format: "%.1f", hours)
        return L("czas lokalny {1} (UTC{2})", f.string(from: date), sign + offset)
    }
}

// MARK: - Flagi krajów

/// Flaga (emoji) dla kraju z cty.dat: nazwa kraju → kod ISO (z nazw systemowych + wyjątki), potem symbole regionu.
enum CountryFlag {
    /// Nazwy z cty.dat różne od angielskich nazw krajów w systemie.
    private static let overrides: [String: String] = [
        "Fed. Rep. of Germany": "DE", "European Russia": "RU", "Asiatic Russia": "RU", "Kaliningrad": "RU",
        "England": "GB", "Scotland": "GB", "Wales": "GB", "Northern Ireland": "GB", "Shetland Islands": "GB",
        "Isle of Man": "IM", "Guernsey": "GG", "Jersey": "JE", "United States": "US", "Alaska": "US", "Hawaii": "US",
        "Czech Republic": "CZ", "Slovak Republic": "SK", "Republic of Korea": "KR", "DPR of Korea": "KP",
        "Sardinia": "IT", "Sicily": "IT", "African Italy": "IT", "Balearic Islands": "ES", "Canary Islands": "ES",
        "Ceuta & Melilla": "ES", "Corsica": "FR", "European Turkey": "TR", "Asiatic Turkey": "TR",
        "Azores": "PT", "Madeira Islands": "PT", "Crete": "GR", "Dodecanese": "GR", "Mount Athos": "GR",
        "Svalbard": "SJ", "Jan Mayen": "SJ", "Aland Islands": "AX", "Market Reef": "AX", "Faroe Islands": "FO",
        "Vatican City": "VA", "Sov Mil Order of Malta": "IT", "Bosnia-Herzegovina": "BA", "North Macedonia": "MK",
        "Moldova": "MD", "Belarus": "BY", "Ukraine": "UA", "Netherlands": "NL", "Bonaire": "BQ", "Curacao": "CW",
        "Sint Maarten": "SX", "Puerto Rico": "PR", "US Virgin Islands": "VI", "Guam": "GU", "Taiwan": "TW",
        "Hong Kong": "HK", "Macao": "MO", "Kosovo": "XK", "Peoples Rep. of China": "CN", "Japan": "JP",
        "Rep. of South Sudan": "SS", "Republic of the Congo": "CG", "Dem. Rep. of the Congo": "CD",
        "Cote d'Ivoire": "CI", "United Arab Emirates": "AE", "Saudi Arabia": "SA", "Vietnam": "VN",
        "Brunei Darussalam": "BN", "Timor - Leste": "TL", "Eswatini": "SZ", "Cabo Verde": "CV"
    ]

    private static let byName: [String: String] = {
        var map: [String: String] = [:]
        let english = Locale(identifier: "en_US")
        // tylko kody krajów (2 litery) - isoRegions zawiera też regiony liczbowe (np. 001 Świat, 150 Europa)
        for code in Locale.Region.isoRegions.map(\.identifier) where code.count == 2 && code.allSatisfy(\.isLetter) {
            if let name = english.localizedString(forRegionCode: code) { map[name.lowercased()] = code }
        }
        return map
    }()

    static func isoCode(for countryName: String) -> String? {
        overrides[countryName] ?? byName[countryName.lowercased()]
    }

    static func emoji(for entity: CTYEntity) -> String {
        guard let code = isoCode(for: entity.name), code.count == 2 else { return "🌐" }
        return code.uppercased().unicodeScalars
            .compactMap { UnicodeScalar(127_397 + $0.value) }
            .map { String($0) }
            .joined()
    }
}

// MARK: - Siatka DX Stats (jak w QLog)

/// Siatka pasmo × rodzaj emisji dla kraju i znaku wpisanego w formularzu: pusta kratka - nie było łączności,
/// pomarańczowa - zrobione, zielona - potwierdzone (LoTW; eQSL/QRZ wg ustawień potwierdzeń). Kolumna bieżącego
/// pasma i wiersz bieżącej emisji są podświetlone - od razu widać „nowy kraj na paśmie” albo „nowa emisja”.
struct DXStatsGrid: View {
    let call: String
    let country: (key: String, name: String, qsos: [QSO])?
    let station: [QSO]
    let band: String?
    let modeFamily: String

    @AppStorage("qsl.countEQSL") private var countEQSL = false
    @AppStorage("qsl.countQRZ") private var countQRZ = false

    enum Category: String, CaseIterable { case cw = "CW", phone = "PHONE", digi = "DIGI" }

    static func category(of family: String) -> Category {
        switch family.uppercased() {
        case "CW": return .cw
        case "SSB", "AM", "FM", "PHONE", "DV", "DIGITALVOICE": return .phone
        default: return .digi
        }
    }

    private enum Status { case none, worked, confirmed }

    /// Pasma w siatce: KF zawsze, UKF - tylko gdy była tam łączność albo radio jest na tym paśmie.
    private var bands: [String] {
        let hf = ["160m", "80m", "60m", "40m", "30m", "20m", "17m", "15m", "12m", "10m", "6m"]
        let used = Set((country?.qsos ?? []).map(\.band) + station.map(\.band) + [band ?? ""])
        let vhf = ["4m", "2m", "70cm", "23cm"].filter { used.contains($0) }
        return hf + vhf
    }

    private func status(_ list: [QSO], band: String, category: Category?) -> Status {
        var result = Status.none
        for qso in list where qso.band == band {
            if let category, Self.category(of: LogbookStore.modeFamily(qso)) != category { continue }
            if qso.isConfirmed(includeEQSL: countEQSL, includeQRZ: countQRZ) { return .confirmed }
            result = .worked
        }
        return result
    }

    private var headline: (String, Color) {
        guard let country else { return (L("Kraj nieznany (cty.dat)"), .secondary) }
        let current = Self.category(of: modeFamily)
        if country.qsos.isEmpty { return (L("NOWY KRAJ: {1}", country.name), Theme.ok) }
        if !country.qsos.contains(where: { $0.isConfirmed(includeEQSL: countEQSL, includeQRZ: countQRZ) }) {
            return (L("{1} - niepotwierdzony", country.name), .orange)
        }
        if let band {
            if status(country.qsos, band: band, category: nil) == .none { return (L("{1} - nowe pasmo {2}", country.name, band), Theme.ok) }
            if status(country.qsos, band: band, category: current) == .none {
                return (L("{1} - nowa emisja {2} na {3}", country.name, current.rawValue, band), Theme.ok)
            }
        }
        return (country.name, .secondary)
    }

    var body: some View {
        let current = Self.category(of: modeFamily)
        let columns = bands
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Text("DX Stats").font(.system(size: 10, weight: .bold)).foregroundStyle(.secondary)
                Text(headline.0).font(.system(size: 11, weight: .semibold)).foregroundStyle(headline.1)
                Spacer()
                legendDot(.orange, L("zrobione"))
                legendDot(Theme.ok, L("potwierdzone"))
            }
            Grid(horizontalSpacing: 2, verticalSpacing: 2) {
                GridRow {
                    Text("").frame(width: 62)
                    ForEach(columns, id: \.self) { name in
                        Text(name.replacingOccurrences(of: "m", with: ""))
                            .font(.system(size: 9, weight: name == band ? .bold : .regular, design: .monospaced))
                            .foregroundStyle(name == band ? Theme.text : .secondary)
                            .frame(width: 26)
                    }
                }
                ForEach(Category.allCases, id: \.self) { category in
                    GridRow {
                        rowLabel(L("Kraj") + " " + category.rawValue, highlighted: category == current)
                        ForEach(columns, id: \.self) { name in
                            cell(status(country?.qsos ?? [], band: name, category: category),
                                 highlighted: name == band && category == current)
                        }
                    }
                }
                GridRow {
                    rowLabel(QRZClient.baseCall(call), highlighted: false)
                    ForEach(columns, id: \.self) { name in
                        cell(status(station, band: name, category: nil), highlighted: name == band)
                    }
                }
            }
        }
        .padding(6)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
    }

    private func rowLabel(_ text: String, highlighted: Bool) -> some View {
        Text(text)
            .font(.system(size: 9, weight: highlighted ? .bold : .regular))
            .foregroundStyle(highlighted ? Theme.text : .secondary)
            .lineLimit(1)
            .frame(width: 62, alignment: .leading)
    }

    private func cell(_ status: Status, highlighted: Bool) -> some View {
        let color: Color = status == .confirmed ? Theme.ok : (status == .worked ? .orange : Color.primary.opacity(0.08))
        return RoundedRectangle(cornerRadius: 2)
            .fill(color.opacity(status == .none ? 1 : 0.85))
            .frame(width: 26, height: 12)
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(highlighted ? Theme.text : .clear, lineWidth: 1.2))
    }

    private func legendDot(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 3) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 10, height: 8)
            Text(text).font(.caption2).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Data i godzina UTC (osobne pola, wygląd jak „Pasmo / częstotliwość”)

/// Pole daty albo godziny UTC w stylu pól formularza (ta sama wysokość, tło, czcionka co „Pasmo / częstotliwość”).
/// Data: d.MM.rrrr (np. 3.12.2026); godzina: GG:MM:SS (wpis „1728”, „17:28” albo „17:28:05”). Enter albo wyjście
/// z pola zapisuje; błędny wpis wraca do poprzedniej wartości. Puste `date` - pole pokazuje bieżący czas.
struct UTCDateTimeField: View {
    enum Part { case date, time }
    @Binding var date: Date?
    let part: Part
    @State private var text = ""
    @FocusState private var focused: Bool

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
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    private func formatted(_ value: Date) -> String {
        part == .date ? Self.dateFormatter.string(from: value) : Self.timeFormatter.string(from: value)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            TextField("", text: Binding(get: { focused ? text : formatted(date ?? context.date) },
                                        set: { text = $0 }))
                .textFieldStyle(.plain)
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundStyle(date == nil && !focused ? Color.secondary : Color.primary)
                .focused($focused)
                .onSubmit { commit() }
                .entryBox(height: 26, highlighted: focused)
        }
        .onChange(of: focused) { isFocused in
            if isFocused { text = formatted(date ?? Date()) } else { commit() }
        }
    }

    private func commit() {
        let input = text.trimmingCharacters(in: .whitespaces)
        guard !input.isEmpty else { return }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let base = date ?? Date()
        switch part {
        case .date:
            let parts = input.split(whereSeparator: { ".-/ ".contains($0) }).compactMap { Int($0) }
            guard parts.count == 3 else { return }
            var c = utc.dateComponents([.hour, .minute, .second], from: base)
            // d.MM.rrrr albo rrrr-MM-dd
            if parts[0] > 31 { c.year = parts[0]; c.month = parts[1]; c.day = parts[2] }
            else { c.day = parts[0]; c.month = parts[1]; c.year = parts[2] < 100 ? 2000 + parts[2] : parts[2] }
            if let new = utc.date(from: c) { date = new }
        case .time:
            let digits = input.filter(\.isNumber)
            let parts: [Int]
            if input.contains(":") {
                parts = input.split(separator: ":").compactMap { Int($0) }
            } else if digits.count == 4 || digits.count == 6 {
                parts = stride(from: 0, to: digits.count, by: 2).compactMap {
                    Int(digits[digits.index(digits.startIndex, offsetBy: $0)..<digits.index(digits.startIndex, offsetBy: $0 + 2)])
                }
            } else { return }
            guard parts.count >= 2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]) else { return }
            var c = utc.dateComponents([.year, .month, .day], from: base)
            c.hour = parts[0]; c.minute = parts[1]; c.second = parts.count > 2 ? min(parts[2], 59) : 0
            if let new = utc.date(from: c) { date = new }
        }
    }
}
