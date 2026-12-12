import Foundation
import Combine
import CoreLocation

/// Nadajnik / transponder satelity (SatNOGS DB, CC BY-SA).
struct SatTransmitter: Codable, Hashable, Identifiable {
    let uuid: String
    let description: String
    let alive: Bool
    let uplink_low: Int?
    let uplink_high: Int?
    let downlink_low: Int?
    let downlink_high: Int?
    let mode: String?
    let invert: Bool?
    let norad_cat_id: Int?
    let status: String?

    var id: String { uuid }
    /// Środek pasma nadawania do satelity (Hz).
    var uplinkHz: Int? { center(uplink_low, uplink_high) }
    /// Środek pasma odbioru z satelity (Hz).
    var downlinkHz: Int? { center(downlink_low, downlink_high) }
    /// Transponder liniowy (zakres częstotliwości), a nie pojedynczy kanał (FM).
    var isTransponder: Bool { (uplink_high ?? 0) > 0 && (downlink_high ?? 0) > 0 }

    private func center(_ low: Int?, _ high: Int?) -> Int? {
        guard let low, low > 0 else { return nil }
        if let high, high > low { return (low + high) / 2 }
        return low
    }

    /// Tryb satelitarny jak w dziennikach (np. „V/U” - nadawanie 2 m, odbiór 70 cm).
    var satMode: String? {
        guard let up = uplinkHz, let down = downlinkHz else { return nil }
        func letter(_ hz: Int) -> String? {
            switch hz {
            case 21_000_000..<30_000_000: return "H"        // 15/10 m (A w starej nomenklaturze)
            case 144_000_000..<148_000_000: return "V"
            case 420_000_000..<450_000_000: return "U"
            case 1_240_000_000..<1_300_000_000: return "L"
            case 2_400_000_000..<2_450_000_000: return "S"
            case 10_000_000_000..<10_500_000_000: return "X"
            default: return nil
            }
        }
        guard let a = letter(up), let b = letter(down) else { return nil }
        return a + "/" + b
    }

    /// Opis do listy: „Mode V/U FM · ↑145.850 ↓436.795”.
    var label: String {
        var parts = [description]
        if let mode, !mode.isEmpty { parts.append(mode) }
        if let up = uplinkHz { parts.append("↑" + String(format: "%.3f", Double(up) / 1e6)) }
        if let down = downlinkHz { parts.append("↓" + String(format: "%.3f", Double(down) / 1e6)) }
        return parts.joined(separator: " · ")
    }
}

/// Satelity amatorskie: orbity (CelesTrak), nadajniki (SatNOGS DB), przeloty nad lokatorem, satelita do dziennika.
@MainActor
final class SatelliteTracker: ObservableObject {
    static let shared = SatelliteTracker()

    static let tleURL = URL(string: "https://celestrak.org/NORAD/elements/gp.php?GROUP=amateur&FORMAT=tle")!
    static let transmittersURL = URL(string: "https://db.satnogs.org/api/transmitters/?format=json")!
    /// Ulubione na start: ISS, SO-50, AO-91, RS-44, AO-7, FO-29, PO-101.
    static let defaultFavorites: Set<Int> = [25544, 27607, 43017, 44909, 7530, 24278, 43678]

    @Published private(set) var satellites: [TLE] = []
    @Published private(set) var transmitters: [Int: [SatTransmitter]] = [:]
    @Published private(set) var passes: [SatellitePass] = []
    @Published private(set) var status = ""
    @Published private(set) var tleDate: Date?
    @Published private(set) var computing = false
    @Published var favorites: Set<Int> {
        didSet {
            UserDefaults.standard.set(Array(favorites), forKey: "sat.favorites")
            schedulePasses()
        }
    }
    @Published var selectedID: Int? {
        didSet { UserDefaults.standard.set(selectedID ?? 0, forKey: "sat.selected") }
    }
    /// Najniższa elewacja przelotu na liście (stopnie).
    @Published var minElevation: Double = UserDefaults.standard.object(forKey: "sat.minElevation") as? Double ?? 10 {
        didSet { UserDefaults.standard.set(minElevation, forKey: "sat.minElevation"); schedulePasses() }
    }

    // MARK: Łączności przez satelitę (dziennik)

    /// Łączności z formularza zapisują się jako satelitarne (PROP_MODE=SAT, SAT_NAME, SAT_MODE).
    @Published var logEnabled = false
    @Published var logSatName = ""
    @Published var logSatMode = ""
    /// Nadajnik wybrany do łączności - częstotliwości nadawania i odbioru w dzienniku (FREQ i FREQ_RX).
    @Published var logTransmitterID: String?

    private var propagators: [Int: SGP4] = [:]
    private var passTask: Task<Void, Never>?
    private var cancellables: Set<AnyCancellable> = []
    private var loaded = false

    private init() {
        let saved = UserDefaults.standard.array(forKey: "sat.favorites") as? [Int]
        favorites = saved.map(Set.init) ?? Self.defaultFavorites
        let selected = UserDefaults.standard.integer(forKey: "sat.selected")
        selectedID = selected > 0 ? selected : 25544
    }

    // MARK: Stacja

    /// Stacja z lokatora w ustawieniach (Profil stacji).
    var station: GroundStation? {
        guard let c = Geo.coordinate(fromGrid: AppServices.shared.logbook.myGrid) else { return nil }
        return GroundStation(latitude: c.latitude, longitude: c.longitude)
    }

    // MARK: Dane

    private var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("QSO Studio", isDirectory: true)
            .appendingPathComponent("Satellites", isDirectory: true)
    }
    private var tleFile: URL { folder.appendingPathComponent("amateur.tle") }
    private var transmittersFile: URL { folder.appendingPathComponent("transmitters.json") }

    /// Pierwsze otwarcie panelu: dane z dysku, a starsze niż dzień - z internetu.
    func start() {
        guard !loaded else { return }
        loaded = true
        loadCached()
        AppServices.shared.logbook.$myGrid.removeDuplicates().dropFirst()
            .sink { [weak self] _ in Task { @MainActor in self?.schedulePasses() } }
            .store(in: &cancellables)
        let age = tleDate.map { Date().timeIntervalSince($0) } ?? .infinity
        if age > 86_400 || satellites.isEmpty { Task { await refresh() } } else { schedulePasses() }
    }

    private func loadCached() {
        if let text = try? String(contentsOf: tleFile, encoding: .utf8) {
            apply(tles: TLE.parse(text))
            tleDate = (try? FileManager.default.attributesOfItem(atPath: tleFile.path))?[.modificationDate] as? Date
        }
        if let data = try? Data(contentsOf: transmittersFile) { apply(transmitterData: data) }
    }

    /// Pobranie orbit (CelesTrak) i nadajników (SatNOGS DB).
    func refresh() async {
        status = L("Pobieranie orbit satelitów…")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do {
            let (data, response) = try await URLSession.shared.data(from: Self.tleURL)
            guard (response as? HTTPURLResponse)?.statusCode == 200, let text = String(data: data, encoding: .utf8)
            else { throw URLError(.badServerResponse) }
            let parsed = TLE.parse(text)
            guard !parsed.isEmpty else { throw URLError(.cannotParseResponse) }
            try? data.write(to: tleFile)
            apply(tles: parsed)
            tleDate = Date()
            status = L("Orbity: {1} satelitów (CelesTrak)", parsed.count)
        } catch {
            status = satellites.isEmpty
                ? L("Nie udało się pobrać orbit: {1}", error.localizedDescription)
                : L("Orbity z dysku - pobieranie nie powiodło się ({1})", error.localizedDescription)
        }
        if let (data, response) = try? await URLSession.shared.data(from: Self.transmittersURL),
           (response as? HTTPURLResponse)?.statusCode == 200 {
            try? data.write(to: transmittersFile)
            apply(transmitterData: data)
        }
        schedulePasses()
    }

    private func apply(tles: [TLE]) {
        var unique: [Int: TLE] = [:]
        for tle in tles where unique[tle.noradID] == nil { unique[tle.noradID] = tle }
        satellites = unique.values.sorted { Self.shortName($0.name) < Self.shortName($1.name) }
        propagators = [:]
        for tle in satellites { propagators[tle.noradID] = try? SGP4(tle) }
    }

    private func apply(transmitterData data: Data) {
        guard let list = try? JSONDecoder().decode([SatTransmitter].self, from: data) else { return }
        var byID: [Int: [SatTransmitter]] = [:]
        for t in list where t.alive && (t.status ?? "active") == "active" {
            guard let id = t.norad_cat_id, t.uplinkHz != nil || t.downlinkHz != nil else { continue }
            byID[id, default: []].append(t)
        }
        // najpierw te z nadawaniem do satelity (przemienniki i transpondery), potem same nadajniki
        for (id, items) in byID {
            byID[id] = items.sorted { ($0.uplinkHz != nil ? 0 : 1, $0.description) < ($1.uplinkHz != nil ? 0 : 1, $1.description) }
        }
        transmitters = byID
    }

    func sgp4(_ id: Int) -> SGP4? { propagators[id] }
    func tle(_ id: Int) -> TLE? { satellites.first { $0.noradID == id } }

    /// Nazwa do listy i dziennika: oznaczenie w nawiasie („SAUDISAT 1C (SO-50)” -> „SO-50”), ISS - „ISS”.
    static func shortName(_ name: String) -> String {
        if name.hasPrefix("ISS") { return "ISS" }
        if let open = name.lastIndex(of: "("), let close = name.lastIndex(of: ")"), open < close {
            let inner = name[name.index(after: open)..<close].trimmingCharacters(in: .whitespaces)
            if !inner.isEmpty { return inner }
        }
        return name
    }

    // MARK: Przeloty

    /// Przeloty ulubionych satelitów w najbliższej dobie (liczone w tle).
    func schedulePasses() {
        passTask?.cancel()
        guard let station else {
            passes = []
            status = L("Ustaw lokator stacji (Konfiguracja → Stacja), żeby liczyć przeloty.")
            return
        }
        let items: [(TLE, SGP4)] = favorites.compactMap { id in
            guard let tle = tle(id), let p = propagators[id] else { return nil }
            return (tle, p)
        }
        let minEl = minElevation
        computing = true
        passTask = Task.detached(priority: .userInitiated) { [weak self] in
            let now = Date()
            var all: [SatellitePass] = []
            for (tle, p) in items {
                if Task.isCancelled { return }
                all += Orbit.passes(p, tle: tle, station: station, from: now.addingTimeInterval(-900),
                                    to: now.addingTimeInterval(86_400), minElevation: minEl)
            }
            all.sort { $0.aos < $1.aos }
            let result = all.filter { $0.los > now }
            if Task.isCancelled { return }
            await self?.finishPasses(result)
        }
    }

    @MainActor private func finishPasses(_ result: [SatellitePass]) {
        passes = result
        computing = false
    }

    // MARK: Dziennik

    /// Wybór satelity do łączności (z panelu): nazwa, tryb i nadajnik.
    func useForLog(_ id: Int, transmitter: SatTransmitter?) {
        guard let tle = tle(id) else { return }
        logSatName = Self.shortName(tle.name).uppercased()
        logTransmitterID = transmitter?.uuid
        logSatMode = transmitter?.satMode ?? ""
        logEnabled = true
    }

    /// Pola satelitarne w zapisywanej łączności (formularz nowej łączności).
    func apply(to qso: inout QSO) {
        guard logEnabled, !logSatName.isEmpty else { return }
        qso.extra["PROP_MODE"] = "SAT"
        qso.extra["SAT_NAME"] = logSatName.trimmingCharacters(in: .whitespaces).uppercased()
        if !logSatMode.isEmpty { qso.extra["SAT_MODE"] = logSatMode }
        // FREQ = nadawanie (do satelity), FREQ_RX = odbiór - tak zapisują łączności satelitarne LoTW i inne dzienniki
        if let uuid = logTransmitterID,
           let t = transmitters.values.joined().first(where: { $0.uuid == uuid }),
           var up = t.uplinkHz, var down = t.downlinkHz {
            // śledzenie Dopplerem: częstotliwości nominalne po strojeniu gałką w transponderze
            let doppler = SatelliteDoppler.shared
            if doppler.enabled, doppler.transmitterUUID == uuid {
                if let nominal = doppler.nominalUp { up = nominal }
                if let nominal = doppler.nominalDown { down = nominal }
            }
            qso.freqHz = up
            qso.band = Bands.name(for: up) ?? qso.band
            qso.extra["FREQ_RX"] = String(format: "%.6f", Double(down) / 1e6)
            if let bandRX = Bands.name(for: down) { qso.extra["BAND_RX"] = bandRX }
        }
    }
}
