import Foundation

/// Reguły filtra krajów FT8/FT4 (jak Filters → Territory w WSJT-X): kraje DXCC z cty.dat oraz znaki -
/// prefiksy, zakresy prefiksów i pojedyncze znaki. Sama logika, bez interfejsu (testy: Tests/Linux/filter).
struct CountryFilterRules: Equatable {
    /// Klucze krajów DXCC (prefiks główny z cty.dat, np. „UA”, „UA9”).
    var countries: Set<String> = []
    private(set) var patterns: [Pattern] = []
    /// Wpisy, których nie da się odczytać (pokazywane w ustawieniach - nic nie jest pomijane po cichu).
    private(set) var invalid: [String] = []

    enum Pattern: Equatable {
        case prefix(String)                 // R1, SP5
        case range(String, String)          // UA-UI, R0-R9: tyle samo znaków po obu stronach
        case exact(String)                  // =R1ABC
    }

    init(countries: Set<String> = [], calls: String = "") {
        self.countries = countries
        // odstępy wokół kreski są dozwolone: „UA - UI”
        let joined = calls.uppercased()
            .replacingOccurrences(of: "\\s*[-–—]\\s*", with: "-", options: .regularExpression)
        for token in joined.split(whereSeparator: { " ,;\n\r\t".contains($0) }).map(String.init) {
            if let pattern = Self.parse(token) {
                if !patterns.contains(pattern) { patterns.append(pattern) }
            } else {
                invalid.append(token)
            }
        }
    }

    var isEmpty: Bool { countries.isEmpty && patterns.isEmpty }
    var count: Int { countries.count + patterns.count }

    private static func parse(_ token: String) -> Pattern? {
        func valid(_ s: String) -> Bool {
            !s.isEmpty && s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "/") }
        }
        if token.hasPrefix("=") {
            let call = String(token.dropFirst())
            return valid(call) ? .exact(call) : nil
        }
        // „R1*” to samo co „R1”
        let sides = token.split(separator: "-", omittingEmptySubsequences: false)
            .map { $0.hasSuffix("*") ? String($0.dropLast()) : String($0) }
        guard sides.allSatisfy(valid) else { return nil }
        switch sides.count {
        case 1: return .prefix(sides[0])
        case 2 where sides[0].count == sides[1].count: return .range(min(sides[0], sides[1]), max(sides[0], sides[1]))
        default: return nil
        }
    }

    /// Człony znaku porównywane z prefiksami: DL/R1ABC → DL i R1ABC. Bez przyrostków (/P, /M, /MM, /QRP)
    /// i cyfry okręgu - inaczej prefiks „M” (Anglia) łapałby SP5XTF/M.
    static func parts(of call: String) -> [String] {
        let all = call.uppercased().split(separator: "/").map(String.init)
        guard all.count > 1 else { return all }
        return all.filter { part in
            !CTYTable.ignoredSuffixes.contains(part) && part != "MM" && !(part.count == 1 && part.first!.isNumber)
        }
    }

    /// Czy znak jest odfiltrowany. Kraj liczy się wg miejsca pracy (DL/R1ABC = Niemcy), znak - wg każdego członu.
    func matches(_ rawCall: String, table: CTYTable?) -> Bool {
        guard !isEmpty else { return false }
        let call = rawCall.uppercased().trimmingCharacters(in: .whitespaces)
        guard !call.isEmpty else { return false }
        if !countries.isEmpty, let match = table?.lookup(call), countries.contains(CTYTable.dxccKey(match)) { return true }
        guard !patterns.isEmpty else { return false }
        let parts = Self.parts(of: call)
        return patterns.contains { pattern in
            switch pattern {
            case .exact(let wanted): return call == wanted || parts.contains(wanted)
            case .prefix(let prefix): return parts.contains { $0.hasPrefix(prefix) }
            case .range(let low, let high):
                return parts.contains { part in
                    guard part.count >= low.count else { return false }
                    let head = String(part.prefix(low.count))
                    return head >= low && head <= high
                }
            }
        }
    }
}

/// Pozycja listy krajów do wyboru w filtrze.
struct CountryFilterEntry: Identifiable, Equatable {
    let id: String              // klucz DXCC (prefiks główny)
    let name: String            // nazwa z cty.dat (angielska)
    let polish: String?         // nazwa polska, jeśli jest w tabeli

    /// Wyszukiwanie po nazwie angielskiej, polskiej albo prefiksie; bez rozróżniania wielkości liter i ogonków.
    func matches(_ query: String) -> Bool {
        let q = Self.fold(query.trimmingCharacters(in: .whitespaces))
        if q.isEmpty { return true }
        return Self.fold(name).contains(q) || (polish.map { Self.fold($0).contains(q) } ?? false) || id.lowercased().hasPrefix(q)
    }

    private static func fold(_ s: String) -> String {
        s.lowercased().replacingOccurrences(of: "ł", with: "l")
            .folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US_POSIX"))
    }

    /// Wszystkie kraje DXCC z cty.dat (bez pozycji tylko z listy WAE - te należą do kraju DXCC).
    static func all(in table: CTYTable) -> [CountryFilterEntry] {
        table.entitiesByPrefix.values.filter { !$0.waeOnly }
            .map { CountryFilterEntry(id: $0.prefix, name: $0.name, polish: polishNames[$0.prefix]) }
            .sorted { $0.name < $1.name }
    }

    /// Polskie nazwy częściej spotykanych krajów - żeby dało się szukać „Rosja”, a nie tylko „Russia”.
    static let polishNames: [String: String] = [
        "UA": "Rosja europejska", "UA9": "Rosja azjatycka", "UA2": "Kaliningrad (Rosja)", "R1FJ": "Ziemia Franciszka Józefa (Rosja)",
        "EU": "Białoruś", "UR": "Ukraina", "SP": "Polska", "DL": "Niemcy", "OK": "Czechy", "OM": "Słowacja",
        "LY": "Litwa", "YL": "Łotwa", "ES": "Estonia", "OH": "Finlandia", "SM": "Szwecja", "LA": "Norwegia",
        "OZ": "Dania", "TF": "Islandia", "OY": "Wyspy Owcze", "G": "Anglia", "GM": "Szkocja", "GW": "Walia",
        "GI": "Irlandia Północna", "EI": "Irlandia", "F": "Francja", "TK": "Korsyka", "PA": "Holandia", "ON": "Belgia",
        "LX": "Luksemburg", "HB": "Szwajcaria", "HB0": "Liechtenstein", "OE": "Austria", "HA": "Węgry", "YO": "Rumunia",
        "ER": "Mołdawia", "LZ": "Bułgaria", "SV": "Grecja", "SV5": "Dodekanez", "SV9": "Kreta", "YU": "Serbia",
        "E7": "Bośnia i Hercegowina", "9A": "Chorwacja", "S5": "Słowenia", "Z3": "Macedonia Północna", "Z6": "Kosowo",
        "4O": "Czarnogóra", "ZA": "Albania", "I": "Włochy", "IS": "Sardynia", "9H": "Malta", "HV": "Watykan",
        "EA": "Hiszpania", "EA6": "Baleary", "EA8": "Wyspy Kanaryjskie", "CT": "Portugalia", "CU": "Azory", "CT3": "Madera",
        "TA": "Turcja", "5B": "Cypr", "4X": "Izrael", "E4": "Palestyna", "OD": "Liban", "YK": "Syria", "JY": "Jordania",
        "YI": "Irak", "EP": "Iran", "HZ": "Arabia Saudyjska", "A4": "Oman", "A6": "Zjednoczone Emiraty Arabskie",
        "A7": "Katar", "A9": "Bahrajn", "9K": "Kuwejt", "7O": "Jemen", "4L": "Gruzja", "EK": "Armenia", "4J": "Azerbejdżan",
        "UN": "Kazachstan", "UK": "Uzbekistan", "EX": "Kirgistan", "EY": "Tadżykistan", "EZ": "Turkmenistan",
        "BY": "Chiny", "BV": "Tajwan", "VR": "Hongkong", "JA": "Japonia", "HL": "Korea Południowa", "P5": "Korea Północna",
        "JT": "Mongolia", "VU": "Indie", "AP": "Pakistan", "S2": "Bangladesz", "4S": "Sri Lanka", "HS": "Tajlandia",
        "3W": "Wietnam", "YB": "Indonezja", "9M2": "Malezja Zachodnia", "9M6": "Malezja Wschodnia", "9V": "Singapur",
        "DU": "Filipiny", "VK": "Australia", "ZL": "Nowa Zelandia", "K": "Stany Zjednoczone (USA)", "KL": "Alaska",
        "KH6": "Hawaje", "KP4": "Portoryko", "VE": "Kanada", "XE": "Meksyk", "CM": "Kuba", "HI": "Dominikana",
        "PY": "Brazylia", "LU": "Argentyna", "CE": "Chile", "HK": "Kolumbia", "YV": "Wenezuela", "OA": "Peru",
        "CX": "Urugwaj", "ZP": "Paragwaj", "CP": "Boliwia", "HC": "Ekwador", "ZS": "Republika Południowej Afryki",
        "SU": "Egipt", "CN": "Maroko", "7X": "Algieria", "3V": "Tunezja", "5A": "Libia", "ST": "Sudan", "5N": "Nigeria",
        "5Z": "Kenia", "ET": "Etiopia", "OX": "Grenlandia", "JW": "Svalbard",
    ]
}

/// Filtr krajów w programie: ustawienia (UserDefaults) i odpowiedź „czy ta stacja jest odfiltrowana”.
/// Działa na listę dekodów, auto-sekwencję, nadawanie FT8/FT4 i alerty (FT8, DX Cluster, POTA).
@MainActor
final class CountryFilter: ObservableObject {
    static let shared = CountryFilter()

    /// Wyłączenie zostawia listę krajów i znaków (jak „Bypass” w WSJT-X Improved).
    @Published var enabled: Bool { didSet { save("enabled", enabled) } }
    @Published var countries: Set<String> { didSet { save("countries", countries.sorted()); rebuild() } }
    @Published var calls: String { didSet { save("calls", calls); rebuild() } }
    /// true - odfiltrowane stacje znikają z list dekodów; false - zostają, przygaszone.
    @Published var hideDecodes: Bool { didSet { save("hideDecodes", hideDecodes) } }
    @Published var skipAlerts: Bool { didSet { save("skipAlerts", skipAlerts) } }

    private(set) var rules: CountryFilterRules

    private init() {
        let d = UserDefaults.standard
        let countries = Set(d.stringArray(forKey: "countryFilter.countries") ?? [])
        let calls = d.string(forKey: "countryFilter.calls") ?? ""
        enabled = d.object(forKey: "countryFilter.enabled") as? Bool ?? true
        hideDecodes = d.object(forKey: "countryFilter.hideDecodes") as? Bool ?? true
        skipAlerts = d.object(forKey: "countryFilter.skipAlerts") as? Bool ?? true
        self.countries = countries
        self.calls = calls
        rules = CountryFilterRules(countries: countries, calls: calls)
    }

    private func save(_ key: String, _ value: Any) { UserDefaults.standard.set(value, forKey: "countryFilter." + key) }
    private func rebuild() { rules = CountryFilterRules(countries: countries, calls: calls) }

    var isActive: Bool { enabled && !rules.isEmpty }

    func blocks(_ call: String?) -> Bool {
        guard isActive, let call else { return false }
        return rules.matches(call, table: CTYDatabase.shared.table)
    }

    func skipsAlert(_ call: String) -> Bool { skipAlerts && blocks(call) }
}
