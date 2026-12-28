import Foundation
import CoreLocation

/// Położenie oglądanej stacji i to, skąd je znamy - od najdokładniejszego: lokator albo współrzędne, miejscowość z QRZ,
/// a w ostateczności środek kraju. Dokładność widać na mapie i przy odległości, a położeń przybliżonych nie zapisujemy
/// do dziennika (lokator i odległość łączności liczą się tylko z danych stacji).
struct StationPosition {
    enum Source: Equatable {
        /// Lokator albo współrzędne stacji.
        case exact
        /// Miejscowość z QRZ/HamQTH (nazwa).
        case town(String)
        /// Środek kraju z cty.dat (nazwa kraju) - ten sam punkt dla wszystkich stacji z kraju.
        case country(String)
    }

    let coordinate: CLLocationCoordinate2D
    let source: Source

    var isExact: Bool { source == .exact }
    var isCountryCenter: Bool {
        if case .country = source { return true }
        return false
    }

    /// Dopisek przy odległości i azymucie; nil dla dokładnego położenia.
    var note: String? {
        switch source {
        case .exact: return nil
        case .town(let name): return L("przybliżone: do miejscowości {1}", name)
        case .country(let name): return L("tylko do środka kraju ({1}) - brak lokatora stacji", name)
        }
    }

    /// Najdokładniejsze ze znanych położeń.
    static func best(exact: CLLocationCoordinate2D?, town: (name: String, coordinate: CLLocationCoordinate2D)?,
                     country: (name: String, coordinate: CLLocationCoordinate2D)?) -> StationPosition? {
        if let exact { return StationPosition(coordinate: exact, source: .exact) }
        if let town { return StationPosition(coordinate: town.coordinate, source: .town(town.name)) }
        if let country { return StationPosition(coordinate: country.coordinate, source: .country(country.name)) }
        return nil
    }

    /// Lokator z FT8 ma 4 znaki (kwadrat ok. 140 × 110 km), a mapa pokazuje jego środek. Gdy z innej łączności znamy
    /// dokładny lokator tej stacji w tym samym kwadracie, bierzemy dokładny. Inny kwadrat = stacja pracowała skądinąd.
    static func refinedGrid(_ grid: String, known: [String]) -> String {
        let short = grid.trimmingCharacters(in: .whitespaces).uppercased()
        guard short.count == 4 else { return grid }
        return known.first {
            let full = $0.trimmingCharacters(in: .whitespaces)
            return full.count == 6 && full.uppercased().hasPrefix(short) && Geo.coordinate(fromGrid: full) != nil
        } ?? grid
    }

    /// Zapytanie o położenie miejscowości: „Łódź, Poland”. nil - brak nazwy miejscowości albo kraju
    /// (sama nazwa trafiłaby do przypadkowej miejscowości na świecie).
    static func townQuery(city: String, state: String, country: String) -> String? {
        let parts = [city, state, country].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard parts[0].contains(where: \.isLetter), !parts[2].isEmpty else { return nil }
        return parts.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// QRZ podaje w polu geoloc, skąd ma współrzędne; „dxcc” to środek kraju, a „none” - brak położenia.
    static func isStationLocation(geoloc: String?) -> Bool {
        !["dxcc", "none"].contains((geoloc ?? "").trimmingCharacters(in: .whitespaces).lowercased())
    }
}

/// Położenie miejscowości z map Apple. Wyniki zapamiętywane do końca działania programu.
@MainActor
final class TownGeocoder {
    static let shared = TownGeocoder()

    private var cache: [String: CLLocationCoordinate2D] = [:]
    private var unknown: Set<String> = []

    func coordinate(of query: String) async -> CLLocationCoordinate2D? {
        let key = query.lowercased()
        if let known = cache[key] { return known }
        if unknown.contains(key) { return nil }
        do {
            // osobny CLGeocoder na zapytanie: jeden obiekt obsługuje tylko jedno naraz
            let places = try await CLGeocoder().geocodeAddressString(query)
            // bez nazwy miejscowości wynik jest środkiem kraju albo regionu - nie udajemy, że to QTH
            guard let place = places.first(where: { ($0.locality ?? $0.subLocality ?? $0.subAdministrativeArea) != nil }),
                  let coordinate = place.location?.coordinate else {
                unknown.insert(key)
                return nil
            }
            cache[key] = coordinate
            return coordinate
        } catch {
            // brak wyniku zapamiętujemy, a przy błędzie sieci albo limicie zapytań spróbujemy następnym razem
            if (error as? CLError)?.code == .geocodeFoundNoResult { unknown.insert(key) }
            else { AppLog.warn("Mapa", "położenie miejscowości: \(error.localizedDescription)") }
            return nil
        }
    }
}
