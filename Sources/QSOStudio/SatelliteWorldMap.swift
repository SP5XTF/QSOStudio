import SwiftUI
import MapKit
import AppKit

// MARK: - Mapa świata satelity (płaska, cała Ziemia)

/// Podkład: zdjęcie satelitarne całej Ziemi (Mercator) z MapKit - pobierane raz, rysowane wielokrotnie obok siebie.
/// Płaska mapa MapKit (MKMapView) nie daje się oddalić dalej niż na szerokość świata, dlatego mapa świata satelity
/// jest rysowana samodzielnie: można zobaczyć całą Ziemię naraz, a ślad przechodzi płynnie przez południk 180°.
///
/// Jedna migawka całego świata nie działa: MapKit nie oddala migawki tak daleko i zwraca wycinek (Europa wypadała
/// wtedy nad Afryką, a ślad i stacja nie pasowały do podkładu). Dlatego świat jest składany z 8 kafelków
/// (4 × 2), a położenie każdego kafelka jest wyznaczane z samej migawki (point(for:)), nie zakładane.
@MainActor
final class WorldBaseMap: ObservableObject {
    static let shared = WorldBaseMap()

    struct Tile {
        let image: CGImage
        /// Położenie obrazu w układzie świata (0…1 w poziomie i w pionie, Mercator).
        let unitRect: CGRect
    }

    @Published private(set) var tiles: [Tile] = []
    private var loading = false
    private var pending = 0
    private static let columns = 4, rows = 2

    var isLoaded: Bool { tiles.count == Self.columns * Self.rows }

    func load() {
        guard tiles.isEmpty, !loading else { return }
        loading = true
        let world = MKMapSize.world
        let tileW = world.width / Double(Self.columns), tileH = world.height / Double(Self.rows)
        pending = Self.columns * Self.rows
        for col in 0..<Self.columns {
            for row in 0..<Self.rows {
                let rect = MKMapRect(x: Double(col) * tileW, y: Double(row) * tileH, width: tileW, height: tileH)
                let options = MKMapSnapshotter.Options()
                options.mapRect = rect
                options.size = NSSize(width: 512, height: 512 * tileH / tileW)
                if #available(macOS 14.0, *) {
                    let config = MKHybridMapConfiguration(elevationStyle: .flat)
                    config.pointOfInterestFilter = .excludingAll
                    options.preferredConfiguration = config
                } else {
                    options.mapType = .hybrid                                // macOS 13: bez konfiguracji mapy w migawce
                    options.pointOfInterestFilter = .excludingAll
                }
                options.appearance = NSAppearance(named: .darkAqua)
                // dwa punkty wewnątrz kafelka (w układzie świata) - do wyznaczenia, gdzie MapKit naprawdę je narysował
                let p1 = MKMapPoint(x: rect.minX + rect.width * 0.2, y: rect.minY + rect.height * 0.2)
                let p2 = MKMapPoint(x: rect.minX + rect.width * 0.8, y: rect.minY + rect.height * 0.8)
                MKMapSnapshotter(options: options).start { snapshot, _ in
                    var tile: Tile?
                    if let snapshot, let picture = snapshot.image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                        let s1 = snapshot.point(for: p1.coordinate), s2 = snapshot.point(for: p2.coordinate)
                        let u1 = p1.x / world.width, u2 = p2.x / world.width
                        let v1 = p1.y / world.height, v2 = p2.y / world.height
                        let size = snapshot.image.size
                        if s2.x != s1.x, s2.y != s1.y {
                            let ax = (s2.x - s1.x) / (u2 - u1), ay = (s2.y - s1.y) / (v2 - v1)   // punkty obrazu na jednostkę świata
                            let u0 = u1 - s1.x / ax, v0 = v1 - s1.y / ay
                            tile = Tile(image: picture, unitRect: CGRect(x: u0, y: v0, width: size.width / ax,
                                                                         height: size.height / ay))
                        }
                    }
                    let result = tile
                    Task { @MainActor in
                        if let result { self.tiles.append(result) }
                        self.pending -= 1
                        if self.pending == 0 { self.loading = false }
                    }
                }
            }
        }
    }
}

/// Noc na mapie (Mercator): przezroczystość wg wysokości Słońca, ze zmierzchem (0° … -12°). Liczona raz na minutę.
@MainActor
enum NightMask {
    private static var cached: (minute: Int, image: CGImage)?

    static func image(at date: Date) -> CGImage? {
        let minute = Int(date.timeIntervalSince1970 / 60)
        if let cached, cached.minute == minute { return cached.image }
        let size = 256
        let sun = SolarTerminator.subsolarPoint(at: date)
        let rad = Double.pi / 180
        let sinD = sin(sun.latitude * rad), cosD = cos(sun.latitude * rad)
        var pixels = [UInt8](repeating: 0, count: size * size * 4)
        for row in 0..<size {
            let v = (Double(row) + 0.5) / Double(size)
            let lat = atan(sinh(Double.pi * (1 - 2 * v)))
            let sinL = sin(lat), cosL = cos(lat)
            for col in 0..<size {
                let lon = (-180 + 360 * (Double(col) + 0.5) / Double(size)) * rad
                let elevation = asin(sinL * sinD + cosL * cosD * cos(lon - sun.longitude * rad)) / rad
                let t = min(max(-elevation / 12, 0), 1)                 // 0 - dzień, 1 - pełna noc
                let alpha = UInt8(t * 0.55 * 255)
                let i = (row * size + col) * 4
                pixels[i + 3] = alpha                                   // czarny, premultiplied: RGB = 0
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let image = CGImage(width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: size * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        cached = (minute, image)
        return image
    }
}

/// Mapa świata: podkład powtarzany w poziomie, noc, ślad satelity (−45…+100 min), koło zasięgu, satelita,
/// Twoja stacja i Słońce. Przeciąganie przesuwa, kółko / szczypanie / przyciski przybliżają (od całej Ziemi).
struct SatelliteWorldMap: View {
    let sgp4: SGP4?
    let satName: String
    let look: LookAngles?
    let home: CLLocationCoordinate2D?
    let station: GroundStation?
    let now: Date
    var worldRequest = 0

    @ObservedObject private var base = WorldBaseMap.shared
    /// 1 - wysokość świata = wysokość mapy (cała Ziemia), większe - przybliżenie.
    @State private var zoom: CGFloat = 1
    /// Środek widoku w układzie świata (0…1; x zawija się).
    @State private var center = CGPoint(x: 0.5, y: 0.5)
    @State private var dragOrigin: CGPoint?
    @State private var pinchStart: CGFloat?
    @State private var centered = false

    private static let minZoom: CGFloat = 0.8
    private static let maxZoom: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            Canvas { context, _ in draw(&context, size: size) }
                .background(Color(red: 0.02, green: 0.07, blue: 0.16))
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 1)
                    .onChanged { drag in
                        let origin = dragOrigin ?? center
                        if dragOrigin == nil { dragOrigin = center }
                        let world = worldSize(size)
                        center = clamped(CGPoint(x: origin.x - drag.translation.width / world,
                                                 y: origin.y - drag.translation.height / world), size: size)
                    }
                    .onEnded { _ in dragOrigin = nil })
                .simultaneousGesture(MagnificationGesture()
                    .onChanged { value in
                        let start = pinchStart ?? zoom
                        if pinchStart == nil { pinchStart = zoom }
                        setZoom(start * value, size: size)
                    }
                    .onEnded { _ in pinchStart = nil })
                .background(ScopeScrollCatcher { dx, dy, precise in
                    if precise {                                   // gładzik: przesuwanie
                        let world = worldSize(size)
                        center = clamped(CGPoint(x: center.x - dx / world, y: center.y - dy / world), size: size)
                    } else if dy != 0 {                            // kółko myszy: przybliżanie
                        setZoom(zoom * pow(1.15, max(-6, min(6, dy))), size: size)
                    }
                })
                .overlay(alignment: .topTrailing) { zoomButtons(size: size) }
                .onAppear {
                    base.load()
                    if !centered { centered = true; resetView(size: size) }
                }
                .onChange(of: worldRequest) { _ in resetView(size: size) }
                .onChange(of: satName) { _ in centerOnSatellite(size: size) }
        }
    }

    // MARK: Widok

    private func worldSize(_ size: CGSize) -> CGFloat { max(size.height, 1) * zoom }

    private func setZoom(_ value: CGFloat, size: CGSize) {
        zoom = min(max(value, Self.minZoom), Self.maxZoom)
        center = clamped(center, size: size)
    }

    /// Pion: przy przybliżeniu bez pustych pasów nad biegunami; przy całej Ziemi - na środku.
    private func clamped(_ p: CGPoint, size: CGSize) -> CGPoint {
        let world = worldSize(size)
        var x = p.x.truncatingRemainder(dividingBy: 1)
        if x < 0 { x += 1 }
        let half = size.height / 2 / world
        let y = half >= 0.5 ? 0.5 : min(max(p.y, half), 1 - half)
        return CGPoint(x: x, y: y)
    }

    /// Cała Ziemia, Twoja stacja na środku w poziomie.
    private func resetView(size: CGSize) {
        zoom = 1
        let lon = home?.longitude ?? 15
        center = clamped(CGPoint(x: (lon + 180) / 360, y: 0.5), size: size)
    }

    /// Po wybraniu innego satelity - przesunięcie widoku na niego (przybliżenie bez zmian).
    private func centerOnSatellite(size: CGSize) {
        guard let look else { return }
        let p = Self.unit(CLLocationCoordinate2D(latitude: look.subLatitude, longitude: look.subLongitude))
        center = clamped(p, size: size)
    }

    private func zoomButtons(size: CGSize) -> some View {
        VStack(spacing: 2) {
            zoomButton("plus", L("Przybliż (także kółko myszy albo szczypanie na gładziku)")) { setZoom(zoom * 1.6, size: size) }
            zoomButton("minus", L("Oddal")) { setZoom(zoom / 1.6, size: size) }
            zoomButton("arrow.counterclockwise", L("Cała Ziemia")) { resetView(size: size) }
        }
        .padding(6)
    }

    private func zoomButton(_ symbol: String, _ help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .bold))
                .frame(width: 22, height: 22)
                .foregroundStyle(.white)
                .background(Color.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
        .help(help)
    }

    // MARK: Rzutowanie (Mercator, jak podkład MapKit)

    private static func unit(_ c: CLLocationCoordinate2D) -> CGPoint {
        let lat = min(max(c.latitude, -85.05), 85.05) * .pi / 180
        let u = (c.longitude + 180) / 360
        let v = (1 - log(tan(.pi / 4 + lat / 2)) / .pi) / 2
        return CGPoint(x: u, y: v)
    }

    /// Punkty o ciągłej długości geograficznej (bez skoku 360° na południku 180°) - linia przechodzi na kolejną kopię świata.
    private static func unwrapped(_ coords: [CLLocationCoordinate2D]) -> [CLLocationCoordinate2D] {
        var out: [CLLocationCoordinate2D] = []
        var shift = 0.0
        for c in coords {
            if let last = out.last {
                let lon = c.longitude + shift
                if lon - last.longitude > 180 { shift -= 360 } else if lon - last.longitude < -180 { shift += 360 }
            }
            out.append(CLLocationCoordinate2D(latitude: c.latitude, longitude: c.longitude + shift))
        }
        return out
    }

    /// Koło zasięgu: punkty w odległości `radiusKm` od punktu pod satelitą (wzór na punkt docelowy po kole wielkim).
    private static func circle(center: CLLocationCoordinate2D, radiusKm: Double) -> [CLLocationCoordinate2D] {
        let rad = Double.pi / 180
        let d = radiusKm / 6371.0
        let lat1 = center.latitude * rad, lon1 = center.longitude * rad
        return stride(from: 0.0, through: 360.0, by: 5).map { bearing in
            let b = bearing * rad
            let lat2 = asin(sin(lat1) * cos(d) + cos(lat1) * sin(d) * cos(b))
            let lon2 = lon1 + atan2(sin(b) * sin(d) * cos(lat1), cos(d) - sin(lat1) * sin(lat2))
            return CLLocationCoordinate2D(latitude: lat2 / rad, longitude: lon2 / rad)
        }
    }

    // MARK: Rysowanie

    private func draw(_ context: inout GraphicsContext, size: CGSize) {
        let world = worldSize(size)
        let origin = CGPoint(x: size.width / 2 - center.x * world, y: size.height / 2 - center.y * world)
        // kopie świata potrzebne do zakrycia szerokości mapy
        let first = Int(floor(-origin.x / world)) - 1
        let last = Int(ceil((size.width - origin.x) / world)) + 1
        let offsets = (first...last).map { origin.x + CGFloat($0) * world }

        func point(_ c: CLLocationCoordinate2D, _ dx: CGFloat) -> CGPoint {
            let p = Self.unit(c)
            return CGPoint(x: dx + p.x * world, y: origin.y + p.y * world)
        }

        // podkład i noc
        let night = NightMask.image(at: now)
        for dx in offsets {
            let rect = CGRect(x: dx, y: origin.y, width: world, height: world)
            guard rect.maxX > 0, rect.minX < size.width else { continue }
            context.fill(Path(rect), with: .color(Color(red: 0.05, green: 0.12, blue: 0.22)))   // pod kafelkami
            for tile in base.tiles {
                let r = CGRect(x: dx + tile.unitRect.minX * world, y: origin.y + tile.unitRect.minY * world,
                               width: tile.unitRect.width * world, height: tile.unitRect.height * world)
                guard r.maxX > 0, r.minX < size.width else { continue }
                context.draw(Image(decorative: tile.image, scale: 1), in: r)
            }
            if let night { context.draw(Image(decorative: night, scale: 1), in: rect) }
        }
        if base.tiles.isEmpty {
            context.draw(Text(L("Pobieranie mapy świata…")).font(.caption).foregroundColor(.secondary),
                         at: CGPoint(x: size.width / 2, y: size.height / 2))
        }

        // ślad satelity
        if let sgp4, let station {
            let track = Self.unwrapped(Orbit.groundTrack(sgp4, station: station, from: now.addingTimeInterval(-45 * 60),
                                                         to: now.addingTimeInterval(100 * 60), step: 30))
            if track.count > 1 {
                for dx in offsets {
                    var path = Path()
                    path.move(to: point(track[0], dx))
                    for c in track.dropFirst() { path.addLine(to: point(c, dx)) }
                    context.stroke(path, with: .color(.yellow.opacity(0.85)), style: StrokeStyle(lineWidth: 1.6, dash: [6, 4]))
                }
            }
        }

        // zasięg i satelita
        if let look {
            let sub = CLLocationCoordinate2D(latitude: look.subLatitude, longitude: look.subLongitude)
            let ring = Self.unwrapped(Self.circle(center: sub, radiusKm: look.footprintRadiusKm))
            for dx in offsets {
                var path = Path()
                path.move(to: point(ring[0], dx))
                for c in ring.dropFirst() { path.addLine(to: point(c, dx)) }
                path.closeSubpath()
                context.fill(path, with: .color(.yellow.opacity(0.10)))
                context.stroke(path, with: .color(.yellow.opacity(0.7)), lineWidth: 1.2)
                // elewacja ≥ 10° - praktyczny zasięg łączności (przerywana)
                let radius10 = look.footprintRadiusKm(minElevation: 10)
                if radius10 > 50 {
                    let inner = Self.unwrapped(Self.circle(center: sub, radiusKm: radius10))
                    var innerPath = Path()
                    innerPath.move(to: point(inner[0], dx))
                    for c in inner.dropFirst() { innerPath.addLine(to: point(c, dx)) }
                    innerPath.closeSubpath()
                    context.stroke(innerPath, with: .color(.yellow.opacity(0.55)),
                                   style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
                let p = point(sub, dx)
                guard p.x > -40, p.x < size.width + 40 else { continue }
                context.fill(Path(ellipseIn: CGRect(x: p.x - 7, y: p.y - 7, width: 14, height: 14)), with: .color(.yellow))
                context.stroke(Path(ellipseIn: CGRect(x: p.x - 7, y: p.y - 7, width: 14, height: 14)), with: .color(.black), lineWidth: 1)
                context.draw(Image(systemName: "antenna.radiowaves.left.and.right").resizable(),
                             in: CGRect(x: p.x - 5, y: p.y - 5, width: 10, height: 10))
                context.draw(Text(verbatim: satName).font(.caption.bold()).foregroundColor(.white),
                             at: CGPoint(x: p.x, y: p.y + 16))
            }
        }

        // Twoja stacja i Słońce
        let sun = SolarTerminator.subsolarPoint(at: now)
        for dx in offsets {
            if let home {
                let p = point(home, dx)
                if p.x > -20, p.x < size.width + 20 {
                    context.fill(Path(ellipseIn: CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12)), with: .color(.green))
                    context.stroke(Path(ellipseIn: CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12)), with: .color(.white), lineWidth: 1.5)
                }
            }
            let s = point(CLLocationCoordinate2D(latitude: sun.latitude, longitude: sun.longitude), dx)
            if s.x > -20, s.x < size.width + 20 {
                var symbol = context.resolve(Image(systemName: "sun.max.fill"))
                symbol.shading = .color(.yellow)
                context.draw(symbol, in: CGRect(x: s.x - 9, y: s.y - 9, width: 18, height: 18))
            }
        }
    }
}
