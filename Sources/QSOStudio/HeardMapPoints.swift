import Foundation
import CoreLocation

/// Co narysować na mapie „Jak mnie słychać” i co się zmieniło od ostatniego razu.
/// Klucz punktu zawiera wszystko, co wpływa na jego wygląd: ten sam klucz - punkt zostaje na mapie nietknięty.
enum HeardMapPoints {
    enum Kind: String { case home, dot, plate, path }

    struct Point {
        let key: String
        let kind: Kind
        let coordinate: CLLocationCoordinate2D
        /// nil - własna stacja.
        let report: HeardReport?
    }

    struct Change {
        var removed: [String] = []
        var added: [Point] = []
        var isEmpty: Bool { removed.isEmpty && added.isEmpty }
    }

    /// Najwięcej odbiorców na mapie i najwięcej, przy których rysowane są linie.
    static let maxReceivers = 500
    static let maxPaths = 300

    static func build(reports: [HeardReport], home: CLLocationCoordinate2D?, showLabels: Bool,
                      labelSNR: Bool, colorBySNR: Bool) -> [Point] {
        var points: [Point] = []
        let homeKey = home.map { "\($0.latitude),\($0.longitude)" } ?? ""
        if let home { points.append(Point(key: "home|" + homeKey, kind: .home, coordinate: home, report: nil)) }
        for report in reports.prefix(maxReceivers) {
            guard let coordinate = report.coordinate else { continue }
            // id zawiera znak i pasmo; czasu raportu mapa nie pokazuje, więc sam nowszy czas niczego nie przerysowuje
            let look = "\(report.id)|\(coordinate.latitude),\(coordinate.longitude)|\(report.mode)|"
                + "\(report.snr.map(String.init) ?? "-")|\(colorBySNR ? "S" : "B")"
            points.append(Point(key: "dot|" + look, kind: .dot, coordinate: coordinate, report: report))
            if showLabels {
                points.append(Point(key: "plate|\(labelSNR ? "D" : "")|" + look, kind: .plate,
                                    coordinate: coordinate, report: report))
            }
            if home != nil, reports.count <= maxPaths {
                points.append(Point(key: "path|\(homeKey)|" + look, kind: .path, coordinate: coordinate, report: report))
            }
        }
        return points
    }

    static func change(from drawn: Set<String>, to points: [Point]) -> Change {
        let wanted = Set(points.map(\.key))
        return Change(removed: drawn.filter { !wanted.contains($0) }, added: points.filter { !drawn.contains($0.key) })
    }
}
