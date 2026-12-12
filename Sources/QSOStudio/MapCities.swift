import MapKit
import AppKit

/// Duże miasta na mapie „Jak mnie słychać” (widok Satelita bez gęstych nazw MapKit).
/// Poziom 1 - stolice i największe miasta świata, poziom 2 - duże miasta Polski i regionalne metropolie.
/// MapKit sam chowa nazwy, które na siebie nachodzą (najpierw poziom 2), więc przy oddaleniu zostają tylko główne.
enum MapCities {
    struct City { let pl: String; let en: String; let lat: Double; let lon: Double; let tier: Int }

    static let all: [City] = [
        // Polska
        City(pl: "Warszawa", en: "Warsaw", lat: 52.23, lon: 21.01, tier: 1),
        City(pl: "Kraków", en: "Kraków", lat: 50.06, lon: 19.94, tier: 2),
        City(pl: "Łódź", en: "Łódź", lat: 51.76, lon: 19.46, tier: 2),
        City(pl: "Wrocław", en: "Wrocław", lat: 51.11, lon: 17.03, tier: 2),
        City(pl: "Poznań", en: "Poznań", lat: 52.41, lon: 16.93, tier: 2),
        City(pl: "Gdańsk", en: "Gdańsk", lat: 54.35, lon: 18.65, tier: 2),
        City(pl: "Szczecin", en: "Szczecin", lat: 53.43, lon: 14.55, tier: 2),
        City(pl: "Bydgoszcz", en: "Bydgoszcz", lat: 53.12, lon: 18.01, tier: 2),
        City(pl: "Lublin", en: "Lublin", lat: 51.25, lon: 22.57, tier: 2),
        City(pl: "Białystok", en: "Białystok", lat: 53.13, lon: 23.16, tier: 2),
        City(pl: "Katowice", en: "Katowice", lat: 50.26, lon: 19.02, tier: 2),
        City(pl: "Częstochowa", en: "Częstochowa", lat: 50.81, lon: 19.12, tier: 2),
        City(pl: "Rzeszów", en: "Rzeszów", lat: 50.04, lon: 22.00, tier: 2),
        City(pl: "Olsztyn", en: "Olsztyn", lat: 53.78, lon: 20.49, tier: 2),
        City(pl: "Kielce", en: "Kielce", lat: 50.87, lon: 20.63, tier: 2),
        City(pl: "Opole", en: "Opole", lat: 50.67, lon: 17.93, tier: 2),
        City(pl: "Zielona Góra", en: "Zielona Góra", lat: 51.94, lon: 15.51, tier: 2),
        // Europa
        City(pl: "Londyn", en: "London", lat: 51.51, lon: -0.13, tier: 1),
        City(pl: "Paryż", en: "Paris", lat: 48.86, lon: 2.35, tier: 1),
        City(pl: "Berlin", en: "Berlin", lat: 52.52, lon: 13.40, tier: 1),
        City(pl: "Madryt", en: "Madrid", lat: 40.42, lon: -3.70, tier: 1),
        City(pl: "Rzym", en: "Rome", lat: 41.90, lon: 12.50, tier: 1),
        City(pl: "Moskwa", en: "Moscow", lat: 55.76, lon: 37.62, tier: 1),
        City(pl: "Kijów", en: "Kyiv", lat: 50.45, lon: 30.52, tier: 1),
        City(pl: "Wiedeń", en: "Vienna", lat: 48.21, lon: 16.37, tier: 1),
        City(pl: "Praga", en: "Prague", lat: 50.08, lon: 14.44, tier: 1),
        City(pl: "Budapeszt", en: "Budapest", lat: 47.50, lon: 19.04, tier: 1),
        City(pl: "Sztokholm", en: "Stockholm", lat: 59.33, lon: 18.07, tier: 1),
        City(pl: "Oslo", en: "Oslo", lat: 59.91, lon: 10.75, tier: 1),
        City(pl: "Helsinki", en: "Helsinki", lat: 60.17, lon: 24.94, tier: 1),
        City(pl: "Kopenhaga", en: "Copenhagen", lat: 55.68, lon: 12.57, tier: 1),
        City(pl: "Amsterdam", en: "Amsterdam", lat: 52.37, lon: 4.90, tier: 1),
        City(pl: "Bruksela", en: "Brussels", lat: 50.85, lon: 4.35, tier: 1),
        City(pl: "Lizbona", en: "Lisbon", lat: 38.72, lon: -9.14, tier: 1),
        City(pl: "Ateny", en: "Athens", lat: 37.98, lon: 23.73, tier: 1),
        City(pl: "Stambuł", en: "Istanbul", lat: 41.01, lon: 28.98, tier: 1),
        City(pl: "Bukareszt", en: "Bucharest", lat: 44.43, lon: 26.10, tier: 1),
        City(pl: "Sofia", en: "Sofia", lat: 42.70, lon: 23.32, tier: 1),
        City(pl: "Belgrad", en: "Belgrade", lat: 44.79, lon: 20.45, tier: 1),
        City(pl: "Mińsk", en: "Minsk", lat: 53.90, lon: 27.56, tier: 1),
        City(pl: "Wilno", en: "Vilnius", lat: 54.69, lon: 25.28, tier: 1),
        City(pl: "Ryga", en: "Riga", lat: 56.95, lon: 24.11, tier: 1),
        City(pl: "Tallin", en: "Tallinn", lat: 59.44, lon: 24.75, tier: 1),
        City(pl: "Dublin", en: "Dublin", lat: 53.35, lon: -6.26, tier: 1),
        City(pl: "Reykjavík", en: "Reykjavík", lat: 64.15, lon: -21.94, tier: 1),
        City(pl: "Bratysława", en: "Bratislava", lat: 48.15, lon: 17.11, tier: 2),
        City(pl: "Zagrzeb", en: "Zagreb", lat: 45.81, lon: 15.98, tier: 2),
        City(pl: "Lublana", en: "Ljubljana", lat: 46.06, lon: 14.51, tier: 2),
        City(pl: "Hamburg", en: "Hamburg", lat: 53.55, lon: 9.99, tier: 2),
        City(pl: "Monachium", en: "Munich", lat: 48.14, lon: 11.58, tier: 2),
        City(pl: "Frankfurt", en: "Frankfurt", lat: 50.11, lon: 8.68, tier: 2),
        City(pl: "Mediolan", en: "Milan", lat: 45.46, lon: 9.19, tier: 2),
        City(pl: "Barcelona", en: "Barcelona", lat: 41.39, lon: 2.17, tier: 2),
        City(pl: "Marsylia", en: "Marseille", lat: 43.30, lon: 5.37, tier: 2),
        City(pl: "Manchester", en: "Manchester", lat: 53.48, lon: -2.24, tier: 2),
        City(pl: "Zurych", en: "Zurich", lat: 47.38, lon: 8.54, tier: 2),
        City(pl: "Lwów", en: "Lviv", lat: 49.84, lon: 24.03, tier: 2),
        City(pl: "Petersburg", en: "St Petersburg", lat: 59.93, lon: 30.34, tier: 2),
        City(pl: "Göteborg", en: "Gothenburg", lat: 57.71, lon: 11.97, tier: 2),
        // Afryka i Bliski Wschód
        City(pl: "Kair", en: "Cairo", lat: 30.04, lon: 31.24, tier: 1),
        City(pl: "Lagos", en: "Lagos", lat: 6.52, lon: 3.38, tier: 1),
        City(pl: "Nairobi", en: "Nairobi", lat: -1.29, lon: 36.82, tier: 1),
        City(pl: "Johannesburg", en: "Johannesburg", lat: -26.20, lon: 28.05, tier: 1),
        City(pl: "Kapsztad", en: "Cape Town", lat: -33.92, lon: 18.42, tier: 1),
        City(pl: "Casablanca", en: "Casablanca", lat: 33.57, lon: -7.59, tier: 1),
        City(pl: "Dubaj", en: "Dubai", lat: 25.20, lon: 55.27, tier: 1),
        City(pl: "Rijad", en: "Riyadh", lat: 24.71, lon: 46.68, tier: 1),
        City(pl: "Teheran", en: "Tehran", lat: 35.69, lon: 51.39, tier: 1),
        City(pl: "Tel Awiw", en: "Tel Aviv", lat: 32.09, lon: 34.78, tier: 2),
        // Azja i Oceania
        City(pl: "Mumbaj", en: "Mumbai", lat: 19.08, lon: 72.88, tier: 1),
        City(pl: "Delhi", en: "Delhi", lat: 28.61, lon: 77.21, tier: 1),
        City(pl: "Pekin", en: "Beijing", lat: 39.90, lon: 116.41, tier: 1),
        City(pl: "Szanghaj", en: "Shanghai", lat: 31.23, lon: 121.47, tier: 1),
        City(pl: "Tokio", en: "Tokyo", lat: 35.68, lon: 139.69, tier: 1),
        City(pl: "Seul", en: "Seoul", lat: 37.57, lon: 126.98, tier: 1),
        City(pl: "Bangkok", en: "Bangkok", lat: 13.76, lon: 100.50, tier: 1),
        City(pl: "Singapur", en: "Singapore", lat: 1.35, lon: 103.82, tier: 1),
        City(pl: "Dżakarta", en: "Jakarta", lat: -6.21, lon: 106.85, tier: 1),
        City(pl: "Manila", en: "Manila", lat: 14.60, lon: 120.98, tier: 1),
        City(pl: "Sydney", en: "Sydney", lat: -33.87, lon: 151.21, tier: 1),
        City(pl: "Melbourne", en: "Melbourne", lat: -37.81, lon: 144.96, tier: 1),
        City(pl: "Perth", en: "Perth", lat: -31.95, lon: 115.86, tier: 1),
        City(pl: "Auckland", en: "Auckland", lat: -36.85, lon: 174.76, tier: 1),
        City(pl: "Nowosybirsk", en: "Novosibirsk", lat: 55.01, lon: 82.93, tier: 2),
        City(pl: "Władywostok", en: "Vladivostok", lat: 43.12, lon: 131.89, tier: 2),
        City(pl: "Hongkong", en: "Hong Kong", lat: 22.32, lon: 114.17, tier: 2),
        // Ameryki
        City(pl: "Nowy Jork", en: "New York", lat: 40.71, lon: -74.01, tier: 1),
        City(pl: "Waszyngton", en: "Washington", lat: 38.91, lon: -77.04, tier: 1),
        City(pl: "Chicago", en: "Chicago", lat: 41.88, lon: -87.63, tier: 1),
        City(pl: "Los Angeles", en: "Los Angeles", lat: 34.05, lon: -118.24, tier: 1),
        City(pl: "San Francisco", en: "San Francisco", lat: 37.77, lon: -122.42, tier: 1),
        City(pl: "Dallas", en: "Dallas", lat: 32.78, lon: -96.80, tier: 1),
        City(pl: "Miami", en: "Miami", lat: 25.76, lon: -80.19, tier: 1),
        City(pl: "Toronto", en: "Toronto", lat: 43.65, lon: -79.38, tier: 1),
        City(pl: "Montreal", en: "Montreal", lat: 45.50, lon: -73.57, tier: 1),
        City(pl: "Vancouver", en: "Vancouver", lat: 49.28, lon: -123.12, tier: 1),
        City(pl: "Meksyk", en: "Mexico City", lat: 19.43, lon: -99.13, tier: 1),
        City(pl: "Bogota", en: "Bogotá", lat: 4.71, lon: -74.07, tier: 1),
        City(pl: "Lima", en: "Lima", lat: -12.05, lon: -77.04, tier: 1),
        City(pl: "Santiago", en: "Santiago", lat: -33.45, lon: -70.67, tier: 1),
        City(pl: "Buenos Aires", en: "Buenos Aires", lat: -34.60, lon: -58.38, tier: 1),
        City(pl: "São Paulo", en: "São Paulo", lat: -23.55, lon: -46.63, tier: 1),
        City(pl: "Rio de Janeiro", en: "Rio de Janeiro", lat: -22.91, lon: -43.17, tier: 1),
        City(pl: "Anchorage", en: "Anchorage", lat: 61.22, lon: -149.90, tier: 1),
        City(pl: "Honolulu", en: "Honolulu", lat: 21.31, lon: -157.86, tier: 1),
        City(pl: "Seattle", en: "Seattle", lat: 47.61, lon: -122.33, tier: 2),
        City(pl: "Denver", en: "Denver", lat: 39.74, lon: -104.99, tier: 2),
        City(pl: "Houston", en: "Houston", lat: 29.76, lon: -95.37, tier: 2),
        City(pl: "Atlanta", en: "Atlanta", lat: 33.75, lon: -84.39, tier: 2),
        City(pl: "Boston", en: "Boston", lat: 42.36, lon: -71.06, tier: 2),
        City(pl: "Caracas", en: "Caracas", lat: 10.48, lon: -66.90, tier: 2),
    ]

    /// Punkt na mapie z nazwą miasta (bez kliknięcia i dymka).
    final class Annotation: NSObject, MKAnnotation {
        let coordinate: CLLocationCoordinate2D
        let name: String
        let tier: Int
        init(_ city: City) {
            coordinate = CLLocationCoordinate2D(latitude: city.lat, longitude: city.lon)
            name = AppLanguage.current == .en ? city.en : city.pl
            tier = city.tier
        }
    }

    static func annotations() -> [Annotation] { all.map(Annotation.init) }

    /// Kolor nazw jak w Mapach Apple: delikatny szaroniebieski #DAE4ED (biały za mocno raził).
    static let labelColor = NSColor(srgbRed: 0xDA / 255.0, green: 0xE4 / 255.0, blue: 0xED / 255.0, alpha: 1)

    /// Mała kropka i jasnoszary napis z lekkim cieniem (czytelny na zdjęciach satelitarnych).
    static func view(for city: Annotation) -> MKAnnotationView {
        let view = MKAnnotationView(annotation: city, reuseIdentifier: nil)
        let font = NSFont.systemFont(ofSize: city.tier == 1 ? 12 : 11, weight: city.tier == 1 ? .bold : .semibold)
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.6)
        shadow.shadowBlurRadius = 2
        shadow.shadowOffset = .zero
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: labelColor.withAlphaComponent(city.tier == 1 ? 0.95 : 0.8), .shadow: shadow,
        ]
        let text = city.name as NSString
        let textSize = text.size(withAttributes: attributes)
        let dot: CGFloat = 5
        let width = dot + 4 + textSize.width + 4, height = textSize.height + 4
        view.image = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            let circle = NSBezierPath(ovalIn: NSRect(x: 1, y: (height - dot) / 2, width: dot, height: dot))
            labelColor.withAlphaComponent(0.85).setFill()
            circle.fill()
            NSColor.black.withAlphaComponent(0.5).setStroke()
            circle.lineWidth = 1
            circle.stroke()
            text.draw(at: NSPoint(x: dot + 5, y: 2), withAttributes: attributes)
            return true
        }
        view.centerOffset = CGPoint(x: (width - dot) / 2 - 1, y: 0)
        view.canShowCallout = false
        view.isEnabled = false
        view.collisionMode = .rectangle
        view.displayPriority = city.tier == 1 ? .defaultHigh : .defaultLow
        view.zPriority = .min
        return view
    }
}
