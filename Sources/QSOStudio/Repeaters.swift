import Foundation
import CoreLocation

// MARK: - Baza przemienników

/// Przemiennik: wyjście (na nim słuchamy), wejście (na nim nadajemy), ton dostępu, tryby, położenie.
struct Repeater: Identifiable, Codable, Hashable {
    var id: String
    var call: String
    /// Wyjście przemiennika = nasz odbiór.
    var outputHz: Int
    /// Wejście przemiennika = nasze nadawanie.
    var inputHz: Int
    /// Ton CTCSS potrzebny do otwarcia (nasz ton nadawania).
    var toneHz: Double?
    /// FM, DMR, C4FM, D-STAR, ECHOLINK…
    var modes: [String]
    var qth = ""
    var locator = ""
    var latitude: Double?
    var longitude: Double?
    /// Działa / wyłączony / planowany - z bazy.
    var working = true
    var source: String
    var note = ""

    var coordinate: CLLocationCoordinate2D? {
        if let latitude, let longitude, latitude != 0 || longitude != 0 {
            return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        }
        return Geo.coordinate(fromGrid: locator)
    }

    var offsetHz: Int { inputHz - outputHz }
    var band: String { Bands.name(for: outputHz) ?? "" }
    var isFM: Bool { modes.isEmpty || modes.contains { $0.uppercased().contains("FM") } }
    var modeLabel: String { modes.isEmpty ? "FM" : modes.joined(separator: "+") }
}

enum RepeaterSource: String, CaseIterable, Identifiable, Codable {
    case przemiennikiNet, hearHam, file
    var id: String { rawValue }
    var name: String {
        switch self {
        case .przemiennikiNet: return "przemienniki.net"
        case .hearHam: return "HearHam"
        case .file: return L("Plik")
        }
    }
    var note: String {
        switch self {
        case .przemiennikiNet: return L("Polska - baza przemienniki.net (eksport za zgodą SQ5LWN)")
        case .hearHam: return L("Cały świat - hearham.com (darmowe API, najwięcej USA)")
        case .file: return L("Import pliku: CHIRP CSV, KML, GPX")
        }
    }
}

@MainActor
final class RepeaterStore: ObservableObject {
    static let shared = RepeaterStore()

    @Published private(set) var repeaters: [Repeater] = []
    @Published private(set) var loading = false
    @Published var status = ""
    @Published private(set) var updated: [RepeaterSource: Date] = [:]
    @Published var favorites: Set<String> {
        didSet { UserDefaults.standard.set(Array(favorites), forKey: "rpt.favorites") }
    }
    @Published var enabledSources: Set<RepeaterSource> {
        didSet { UserDefaults.standard.set(enabledSources.map(\.rawValue), forKey: "rpt.sources"); rebuild() }
    }
    /// Łączności z formularza „przez przemiennik” - PROP_MODE=RPT i „via …” w uwagach.
    @Published var logVia: Repeater? = nil
    @Published var logEnabled = false

    private var bySource: [RepeaterSource: [Repeater]] = [:]
    private let folder: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("QSO Studio/Przemienniki", isDirectory: true)
    }()

    private init() {
        favorites = Set(UserDefaults.standard.stringArray(forKey: "rpt.favorites") ?? [])
        let saved = UserDefaults.standard.stringArray(forKey: "rpt.sources")?.compactMap(RepeaterSource.init(rawValue:))
        enabledSources = Set(saved ?? [.przemiennikiNet, .hearHam, .file])
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for source in RepeaterSource.allCases { loadCache(source) }
        rebuild()
    }

    // MARK: Odświeżanie

    private static let maxAge: TimeInterval = 7 * 86_400

    /// Pobranie baz starszych niż tydzień (albo wszystkich: `force`).
    func refresh(force: Bool = false) {
        guard !loading else { return }
        let due = [RepeaterSource.przemiennikiNet, .hearHam].filter {
            enabledSources.contains($0) && (force || (updated[$0].map { Date().timeIntervalSince($0) > Self.maxAge } ?? true))
        }
        guard !due.isEmpty else { return }
        loading = true
        status = L("Pobieranie bazy przemienników…")
        Task {
            var errors: [String] = []
            for source in due {
                do {
                    let list = try await Self.download(source)
                    store(list, for: source)
                } catch {
                    errors.append(source.name + ": " + error.localizedDescription)
                }
            }
            loading = false
            status = errors.isEmpty ? L("Baza przemienników: {1}", repeaters.count) : errors.joined(separator: " · ")
        }
    }

    private static func download(_ source: RepeaterSource) async throws -> [Repeater] {
        var request: URLRequest
        switch source {
        case .przemiennikiNet:
            request = URLRequest(url: URL(string: "https://przemienniki.net/export/rxf.xml?country=pl")!)
        case .hearHam:
            request = URLRequest(url: URL(string: "https://hearham.com/api/repeaters/v1")!)
        case .file:
            return []
        }
        request.setValue("QSO Studio/\(ADIF.programVersion)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 60
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw NSError(domain: "Repeaters", code: http.statusCode,
                          userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode)"])
        }
        let list = source == .przemiennikiNet ? RXFParser.parse(data) : HearHamParser.parse(data)
        if list.isEmpty {
            throw NSError(domain: "Repeaters", code: 0, userInfo: [NSLocalizedDescriptionKey: L("pusta odpowiedź")])
        }
        return list
    }

    // MARK: Import pliku

    /// CHIRP CSV, KML albo GPX - dopisywane do przemienników „z pliku”.
    func importFile(_ url: URL) -> Int {
        guard let data = try? Data(contentsOf: url) else { return 0 }
        let ext = url.pathExtension.lowercased()
        let name = url.deletingPathExtension().lastPathComponent
        let list: [Repeater]
        switch ext {
        case "kml", "gpx": list = PlacemarkParser.parse(data, file: name)
        default: list = ChirpCSVParser.parse(String(decoding: data, as: UTF8.self), file: name)
        }
        guard !list.isEmpty else { return 0 }
        var current = bySource[.file] ?? []
        let ids = Set(list.map(\.id))
        current.removeAll { ids.contains($0.id) }
        store(current + list, for: .file)
        return list.count
    }

    func clearFiles() { store([], for: .file) }

    // MARK: Pamięć podręczna

    private func cacheURL(_ source: RepeaterSource) -> URL { folder.appendingPathComponent(source.rawValue + ".json") }

    private func loadCache(_ source: RepeaterSource) {
        let url = cacheURL(source)
        guard let data = try? Data(contentsOf: url), let list = try? JSONDecoder().decode([Repeater].self, from: data)
        else { return }
        bySource[source] = list
        updated[source] = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }

    private func store(_ list: [Repeater], for source: RepeaterSource) {
        bySource[source] = list
        updated[source] = Date()
        if let data = try? JSONEncoder().encode(list) { try? data.write(to: cacheURL(source), options: .atomic) }
        rebuild()
    }

    private func rebuild() {
        repeaters = RepeaterSource.allCases.filter { enabledSources.contains($0) }.flatMap { bySource[$0] ?? [] }
    }

    func count(_ source: RepeaterSource) -> Int { bySource[source]?.count ?? 0 }

    // MARK: Dziennik

    /// Łączność przez przemiennik: PROP_MODE=RPT, „via SR3XX” w uwagach.
    func apply(to qso: inout QSO) {
        guard logEnabled, let via = logVia else { return }
        qso.extra["PROP_MODE"] = "RPT"
        let tag = "via " + via.call
        if !qso.comment.contains(tag) { qso.comment = qso.comment.isEmpty ? tag : qso.comment + " " + tag }
    }
}

// MARK: - przemienniki.net (RXF XML)

/// Eksport RXF z przemienniki.net: <repeater> z elementami qra, qrg type=tx/rx, ctcss type=tx/rx, mode, qth,
/// locator, location (latitude / longitude), status… Parser zbiera elementy niezależnie od zagnieżdżenia,
/// więc drobne zmiany formatu go nie psują. TX przemiennika = nasz odbiór, RX przemiennika = nasze nadawanie.
final class RXFParser: NSObject, XMLParserDelegate {
    private var result: [Repeater] = []
    private var current: [String: String]?
    private var modes: [String] = []
    private var text = ""
    private var attributes: [String: String] = [:]

    static func parse(_ data: Data) -> [Repeater] {
        let delegate = RXFParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.result
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?,
                attributes attributeDict: [String: String] = [:]) {
        if name.lowercased() == "repeater" { current = [:]; modes = [] }
        text = ""
        attributes = attributeDict
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        let key = name.lowercased()
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        defer { text = "" }
        if key == "repeater" {
            if let fields = current, let repeater = make(fields) { result.append(repeater) }
            current = nil
            return
        }
        guard current != nil, !value.isEmpty else { return }
        let type = attributes["type"]?.lowercased()
        switch key {
        case "mode": modes.append(value.uppercased() == "MOTOTRBO" ? "DMR" : value.uppercased())
        case "qrg", "ctcss": current?[key + "." + (type ?? "tx")] = value
        default: if current?[key] == nil { current?[key] = value }
        }
    }

    private func make(_ f: [String: String]) -> Repeater? {
        func number(_ key: String) -> Double? {
            f[key].flatMap { Double($0.replacingOccurrences(of: ",", with: ".")) }
        }
        guard let call = f["qra"] ?? f["callsign"], let tx = number("qrg.tx") else { return nil }
        let rx = number("qrg.rx") ?? tx
        // MHz (439.025), kHz (439025) albo Hz (439025000)
        let mhz = { (v: Double) -> Int in Int((v > 10_000_000 ? v : (v > 10_000 ? v * 1e3 : v * 1e6)).rounded()) }
        let tone = number("ctcss.rx") ?? number("activation") ?? number("ctcss.tx")
        let status = (f["status"] ?? "").lowercased()
        return Repeater(id: "pn:\(call):\(mhz(tx))", call: call.uppercased(), outputHz: mhz(tx), inputHz: mhz(rx),
                        toneHz: tone.flatMap { $0 > 30 && $0 < 300 ? $0 : nil }, modes: modes,
                        qth: f["qth"] ?? f["location"] ?? "", locator: f["locator"] ?? f["qth_locator"] ?? "",
                        latitude: number("latitude") ?? number("lat"), longitude: number("longitude") ?? number("lon"),
                        working: status.isEmpty || status.contains("work") || status.contains("dzia"),
                        source: "przemienniki.net", note: f["remarks"] ?? f["info"] ?? "")
    }
}

// MARK: - HearHam (JSON)

/// hearham.com/api/repeaters/v1: lista z polami callsign, latitude, longitude, city, mode, encode (ton), frequency (Hz),
/// offset (Hz), description, operational.
enum HearHamParser {
    /// Pola bywają liczbą albo tekstem - bez tego jeden nietypowy wpis psułby całą listę.
    private struct Flexible: Decodable {
        let text: String?
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let s = try? c.decode(String.self) { text = s }
            else if let d = try? c.decode(Double.self) { text = String(d) }
            else if let b = try? c.decode(Bool.self) { text = b ? "1" : "0" }
            else { text = nil }
        }
        var double: Double? { text.flatMap { Double($0.trimmingCharacters(in: .whitespaces)) } }
    }

    private struct Item: Decodable {
        let id: Flexible?
        let callsign: Flexible?
        let latitude: Flexible?
        let longitude: Flexible?
        let city: Flexible?
        let mode: Flexible?
        let encode: Flexible?
        let frequency: Flexible?
        let offset: Flexible?
        let description: Flexible?
        let operational: Flexible?
    }

    static func parse(_ data: Data) -> [Repeater] {
        guard let items = try? JSONDecoder().decode([Item].self, from: data) else { return [] }
        return items.compactMap { item in
            guard let call = item.callsign?.text, !call.isEmpty, let f = item.frequency?.double, f > 1_000_000
            else { return nil }
            let out = Int(f), input = Int(f + (item.offset?.double ?? 0))
            let tone = item.encode?.double.flatMap { $0 > 30 && $0 < 300 ? $0 : nil }
            return Repeater(id: "hh:\(item.id?.text ?? String(out)):\(call)", call: call.uppercased(), outputHz: out,
                            inputHz: input, toneHz: tone, modes: [(item.mode?.text ?? "FM").uppercased()],
                            qth: item.city?.text ?? "", latitude: item.latitude?.double, longitude: item.longitude?.double,
                            working: (item.operational?.double ?? 1) != 0, source: "HearHam",
                            note: item.description?.text ?? "")
        }
    }
}

// MARK: - CHIRP CSV

/// CSV z CHIRP (eksport RepeaterBook, przemienniki.net i innych): Name, Frequency, Duplex, Offset, Tone, rToneFreq,
/// Mode, Comment. CHIRP nie zapisuje położenia - takie przemienniki są na liście, bez punktu na mapie
/// (chyba że w komentarzu jest lokator).
enum ChirpCSVParser {
    static func parse(_ text: String, file: String) -> [Repeater] {
        var lines = text.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !lines.isEmpty else { return [] }
        let header = split(lines.removeFirst()).map { $0.lowercased() }
        func index(_ name: String) -> Int? { header.firstIndex(of: name) }
        guard let iFreq = index("frequency") else { return [] }
        let iName = index("name"), iDuplex = index("duplex"), iOffset = index("offset"), iTone = index("tone"),
            iRTone = index("rtonefreq"), iMode = index("mode"), iComment = index("comment")
        return lines.compactMap { line in
            let c = split(line)
            func v(_ i: Int?) -> String { i.flatMap { $0 < c.count ? c[$0] : nil } ?? "" }
            guard let mhz = Double(v(iFreq)), mhz > 1 else { return nil }
            let out = Int((mhz * 1e6).rounded())
            let offset = Int(((Double(v(iOffset)) ?? 0) * 1e6).rounded())
            let input: Int
            switch v(iDuplex) {
            case "+": input = out + offset
            case "-": input = out - offset
            case "split": input = offset
            default: input = out
            }
            let toneType = v(iTone)
            let tone = (toneType == "Tone" || toneType == "TSQL") ? Double(v(iRTone)) : nil
            let comment = v(iComment)
            let locator = comment.range(of: #"\b[A-Ra-r]{2}[0-9]{2}[A-Xa-x]{2}\b"#, options: .regularExpression)
                .map { String(comment[$0]).uppercased() } ?? ""
            let name = v(iName).isEmpty ? String(format: "%.4f", mhz) : v(iName)
            return Repeater(id: "f:\(file):\(name):\(out)", call: name.uppercased(), outputHz: out, inputHz: input,
                            toneHz: tone, modes: [v(iMode).isEmpty ? "FM" : v(iMode).uppercased()], qth: comment,
                            locator: locator, source: file, note: "")
        }
    }

    /// Pole CSV z cudzysłowami.
    static func split(_ line: String) -> [String] {
        var fields: [String] = [], field = "", quoted = false
        for ch in line {
            if ch == "\"" { quoted.toggle() } else if ch == ",", !quoted { fields.append(field); field = "" } else { field.append(ch) }
        }
        fields.append(field)
        return fields.map { $0.trimmingCharacters(in: .whitespaces) }
    }
}

// MARK: - KML / GPX

/// Punkty z map (KML: Placemark, GPX: wpt): nazwa, opis, współrzędne. Częstotliwości z nazwy lub opisu
/// (np. „SR5W 145.650 -0.6 88.5”): pierwsza liczba w zakresie 28-1300 MHz to wyjście, przesunięcie ±0,6 / ±7,6 MHz
/// i ton (67-254 Hz), jeśli są.
final class PlacemarkParser: NSObject, XMLParserDelegate {
    private var result: [Repeater] = []
    private var file = ""
    private var inPoint = false
    private var name = "", desc = "", coords = "", text = ""
    private var lat: Double?, lon: Double?

    static func parse(_ data: Data, file: String) -> [Repeater] {
        let delegate = PlacemarkParser()
        delegate.file = file
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.result
    }

    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?, qualifiedName: String?,
                attributes: [String: String] = [:]) {
        let key = element.lowercased()
        if key == "placemark" || key == "wpt" {
            inPoint = true
            name = ""; desc = ""; coords = ""
            lat = attributes["lat"].flatMap(Double.init)
            lon = attributes["lon"].flatMap(Double.init)
        }
        text = ""
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }
    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) { text += String(decoding: CDATABlock, as: UTF8.self) }

    func parser(_ parser: XMLParser, didEndElement element: String, namespaceURI: String?, qualifiedName: String?) {
        let key = element.lowercased()
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        defer { text = "" }
        guard inPoint else { return }
        switch key {
        case "name": name = value
        case "description", "desc", "cmt": desc += " " + value
        case "coordinates": coords = value
        case "placemark", "wpt":
            inPoint = false
            if lat == nil, !coords.isEmpty {
                let parts = coords.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
                if parts.count >= 2 { lon = parts[0]; lat = parts[1] }
            }
            if let repeater = make() { result.append(repeater) }
        default: break
        }
    }

    private func make() -> Repeater? {
        let all = name + " " + desc.replacingOccurrences(of: ",", with: ".")
        let numbers = all.matches(#"[-+]?\d+(\.\d+)?"#).compactMap(Double.init)
        guard let out = numbers.first(where: { $0 >= 28 && $0 <= 1300 }) else { return nil }
        let offset = numbers.first { [0.6, -0.6, 7.6, -7.6, 1.6, -1.6, 9.4, -9.4, 0.1, -0.1, 6.0, -6.0].contains($0) } ?? 0
        let tone = numbers.first { CTCSS.index($0, in: CTCSS.tones) != nil }
        let callText = name.split(separator: " ").first.map(String.init) ?? name
        let outHz = Int((out * 1e6).rounded())
        return Repeater(id: "f:\(file):\(callText):\(outHz)", call: callText.uppercased(), outputHz: outHz,
                        inputHz: outHz + Int((offset * 1e6).rounded()), toneHz: tone,
                        modes: [all.uppercased().contains("DMR") ? "DMR" : "FM"], qth: desc.trimmingCharacters(in: .whitespaces),
                        latitude: lat, longitude: lon, source: file, note: "")
    }
}

private extension String {
    func matches(_ pattern: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        return regex.matches(in: self, range: NSRange(startIndex..., in: self)).compactMap {
            Range($0.range, in: self).map { String(self[$0]) }
        }
    }
}
