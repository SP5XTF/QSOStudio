import Foundation
import CoreLocation

// MARK: - Uproszczona prognoza propagacji KF na trasie (orientacyjna, w stylu VOACAP)

/// Prognoza godzina po godzinie i pasmo po paśmie dla trasy QTH → stacja. Model uproszczony (nie VOACAP):
/// - foF2 w punktach kontrolnych (środek trasy albo 2000 km od końców) z kąta zenitalnego Słońca, liczby plam
///   (z SFI) i szerokości geomagnetycznej; MUF warstwy F2 z prawa secansów dla skoku ≤ 4000 km (h = 300 km);
///   współczynniki dobrane tak, by typowe trasy z Europy dawały obraz zbliżony do VOACAP (np. W, JA, ZS, VK);
/// - warstwa E dla skoków do 2000 km (foE z kąta zenitalnego, h = 110 km);
/// - tłumienie w warstwie D (wzór typu ITU-R P.533), straty wolnej przestrzeni, odbicia od ziemi, strata powyżej MUF;
/// - szum otoczenia ITU-R P.372 (wiejski / mieszkalny / miejski), wymagany SNR dla SSB, CW, FT8;
/// - niezawodność: P(f < MUF dnia) × P(SNR ≥ wymagany) przy rozrzucie dzień do dnia.
/// Wynik jest szacunkiem - do porównań pasm i godzin, nie do dokładnych poziomów sygnału.
struct PathPrediction {
    struct Cell {
        let reliability: Double      // 0…1
        let snr: Double              // dB w paśmie emisji
        let signalDBW: Double        // moc na wejściu odbiornika
        let aboveMUF: Bool
    }

    struct Hour {
        let hour: Int
        let muf: Double              // MHz, mediana MUF trasy
        let cells: [String: Cell]    // pasmo → komórka
    }

    enum Mode: String, CaseIterable, Identifiable {
        case ssb = "SSB", cw = "CW", ft8 = "FT8"
        var id: String { rawValue }
        /// Wymagany SNR w paśmie odbiornika i szerokość pasma.
        var requiredSNR: Double { switch self { case .ssb: return 10; case .cw: return 3; case .ft8: return -20 } }
        var bandwidth: Double { switch self { case .ssb: return 2700; case .cw: return 500; case .ft8: return 2500 } }
    }

    enum Noise: String, CaseIterable, Identifiable {
        case quiet, rural, residential, city
        var id: String { rawValue }
        var title: String {
            switch self {
            case .quiet: return L("cicha wieś")
            case .rural: return L("wieś")
            case .residential: return L("osiedle")
            case .city: return L("miasto")
            }
        }
        /// Fam (dB powyżej kTB) wg ITU-R P.372: c − d·log10(f MHz).
        func fam(_ mhz: Double) -> Double {
            switch self {
            case .quiet: return 53.6 - 28.6 * log10(mhz)
            case .rural: return 67.2 - 27.7 * log10(mhz)
            case .residential: return 72.5 - 27.7 * log10(mhz)
            case .city: return 76.8 - 27.7 * log10(mhz)
            }
        }
    }

    /// Pasma KF i częstotliwości obliczeń.
    static let bands: [(name: String, mhz: Double)] = [
        ("80m", 3.6), ("60m", 5.36), ("40m", 7.1), ("30m", 10.12), ("20m", 14.1), ("17m", 18.1),
        ("15m", 21.1), ("12m", 24.94), ("10m", 28.3), ("6m", 50.2),
    ]

    let from: CLLocationCoordinate2D
    let to: CLLocationCoordinate2D
    let date: Date
    let ssn: Double
    let powerW: Double
    let antennaGainDBi: Double
    let mode: Mode
    let noise: Noise
    let longPath: Bool

    static let earthRadius = 6371.0

    /// Liczba plam (R12) z SFI: SFI = 63,7 + 0,728·R + 0,00089·R².
    static func ssn(fromSFI sfi: Double) -> Double {
        let a = 0.00089, b = 0.728, c = 63.7 - sfi
        let disc = b * b - 4 * a * c
        guard disc > 0 else { return 0 }
        return max(0, min(250, (-b + disc.squareRoot()) / (2 * a)))
    }

    /// Długość trasy (km): krótka albo długa droga.
    var distanceKm: Double {
        let short = Geo.distanceKm(from, to)
        return longPath ? 2 * .pi * Self.earthRadius - short : short
    }

    var bearing: Double {
        let b = Geo.bearing(from, to)
        return longPath ? (b + 180).truncatingRemainder(dividingBy: 360) : b
    }

    // MARK: Obliczenia

    func compute() -> [Hour] {
        let distance = max(50, distanceKm)
        let hops = max(1, Int((distance / 4000).rounded(.up)))
        let hopKm = distance / Double(hops)
        // punkty kontrolne: środek trasy, a dla długich - 2000 km od obu końców
        let controlFractions: [Double] = distance <= 4000 ? [0.5] : [2000 / distance, 1 - 2000 / distance]
        let absorptionFractions: [Double] = (0..<hops).map { (Double($0) + 0.5) / Double(hops) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let day = calendar.startOfDay(for: date)

        return (0..<24).map { hour in
            let time = day.addingTimeInterval(Double(hour) * 3600 + 1800)
            // MUF F2: najmniejsza w punktach kontrolnych
            var mufF2 = Double.greatestFiniteMagnitude
            var mufE = 0.0
            for fraction in controlFractions {
                let point = self.point(at: fraction)
                let chi = Self.zenithAngle(point, time)
                let foF2 = Self.foF2(point: point, chi: chi, ssn: ssn, date: time)
                mufF2 = min(mufF2, foF2 * Self.obliquity(hopKm: hopKm, layerKm: 300))
                if hopKm <= 2000 {
                    let foE = Self.foE(chi: chi, ssn: ssn)
                    mufE = max(mufE, foE * Self.obliquity(hopKm: min(hopKm, 2000), layerKm: 110))
                }
            }
            let muf = max(mufF2, mufE)
            // tłumienie w D na każdym skoku (dwa przejścia przez warstwę)
            let chis = absorptionFractions.map { Self.zenithAngle(self.point(at: $0), time) }
            var cells: [String: Cell] = [:]
            for band in Self.bands {
                cells[band.name] = cell(f: band.mhz, muf: muf, hops: hops, hopKm: hopKm, chis: chis, distance: distance)
            }
            return Hour(hour: hour, muf: muf, cells: cells)
        }
    }

    private func cell(f: Double, muf: Double, hops: Int, hopKm: Double, chis: [Double], distance: Double) -> Cell {
        // droga wirtualna: skoki przez warstwę F na 300 km
        let slant = Self.slantKm(hopKm: hopKm, layerKm: 300) * Double(hops)
        let freeSpace = 32.45 + 20 * log10(f) + 20 * log10(slant)
        var absorption = 0.0
        for chi in chis {
            let cosChi = max(0, cos(0.881 * chi))
            let secI = min(Self.obliquity(hopKm: hopKm, layerKm: 100), 3.5)
            absorption += 2 * 230 * secI * (1 + 0.0037 * ssn) * pow(cosChi, 1.3) / (pow(f + 1.2, 1.98) + 10.2)
        }
        // nocne minimum (warstwa D zanika, ale nie do zera)
        absorption = max(absorption, Double(hops) * 2 * 230 * 0.03 / (pow(f + 1.2, 1.98) + 10.2))
        let groundLoss = 2.0 * Double(hops - 1)
        let excess = 10.0                                            // straty systemu, polaryzacja, sporadyczne
        let ratio = f / max(muf, 0.1)
        let aboveMUFLoss = ratio > 1 ? min(60, 130 * pow(ratio - 1, 2)) : 0
        let loss = freeSpace + absorption + groundLoss + excess + aboveMUFLoss
        let txDBW = 10 * log10(max(powerW, 0.1))
        let signal = txDBW + 2 * antennaGainDBi - loss
        let noiseDBW = noise.fam(f) - 204 + 10 * log10(mode.bandwidth)
        let snr = signal - noiseDBW
        // dzień do dnia: MUF ±15%, sygnał ±8 dB
        let pMUF = Self.normalCDF((muf - f) / max(0.15 * muf, 0.3))
        let pSNR = Self.normalCDF((snr - mode.requiredSNR) / 8)
        return Cell(reliability: max(0, min(1, pMUF * pSNR)), snr: snr, signalDBW: signal, aboveMUF: f > muf)
    }

    // MARK: Geometria

    /// Punkt na trasie (ułamek długości) po wielkim kole - krótką albo długą drogą.
    func point(at fraction: Double) -> CLLocationCoordinate2D {
        Self.destination(from: from, bearing: bearing, km: distanceKm * fraction)
    }

    static func destination(from p: CLLocationCoordinate2D, bearing: Double, km: Double) -> CLLocationCoordinate2D {
        let d = km / earthRadius, b = bearing * .pi / 180
        let lat1 = p.latitude * .pi / 180, lon1 = p.longitude * .pi / 180
        let lat2 = asin(sin(lat1) * cos(d) + cos(lat1) * sin(d) * cos(b))
        let lon2 = lon1 + atan2(sin(b) * sin(d) * cos(lat1), cos(d) - sin(lat1) * sin(lat2))
        var lon = lon2 * 180 / .pi
        lon = (lon + 540).truncatingRemainder(dividingBy: 360) - 180
        return CLLocationCoordinate2D(latitude: lat2 * 180 / .pi, longitude: lon)
    }

    /// Kąt elewacji i secans kąta padania na warstwę na wysokości h dla skoku o długości d (krzywizna Ziemi).
    static func obliquity(hopKm: Double, layerKm: Double) -> Double {
        let theta = hopKm / (2 * earthRadius)
        let r = earthRadius, h = layerKm
        let elevation = max(atan((cos(theta) - r / (r + h)) / sin(max(theta, 1e-6))), 3 * .pi / 180)   // min. 3°
        let sinI = r * cos(elevation) / (r + h)
        return 1 / max(0.05, (1 - sinI * sinI).squareRoot())
    }

    /// Długość drogi promienia na jednym skoku (ziemia → warstwa → ziemia).
    static func slantKm(hopKm: Double, layerKm: Double) -> Double {
        let theta = hopKm / (2 * earthRadius)
        let r = earthRadius, h = layerKm
        let x = (r + h) * sin(theta), y = (r + h) * cos(theta) - r
        return 2 * (x * x + y * y).squareRoot()
    }

    // MARK: Jonosfera

    /// Kąt zenitalny Słońca (radiany).
    static func zenithAngle(_ p: CLLocationCoordinate2D, _ date: Date) -> Double {
        let sub = Greyline.subsolarPoint(at: date)
        let lat = p.latitude * .pi / 180, dec = sub.declination * .pi / 180
        let h = (p.longitude - sub.longitude) * .pi / 180
        let cosChi = sin(lat) * sin(dec) + cos(lat) * cos(dec) * cos(h)
        return acos(max(-1, min(1, cosChi)))
    }

    /// Szerokość geomagnetyczna (dipol, biegun 80,7° N 72,7° W).
    static func magneticLatitude(_ p: CLLocationCoordinate2D) -> Double {
        let lat = p.latitude * .pi / 180, lon = p.longitude * .pi / 180
        let pLat = 80.7 * .pi / 180, pLon = -72.7 * .pi / 180
        return asin(sin(lat) * sin(pLat) + cos(lat) * cos(pLat) * cos(lon - pLon)) * 180 / .pi
    }

    /// Krytyczna częstotliwość F2 (MHz): dzień / noc, liczba plam, anomalia równikowa, wysokie szerokości, pora roku.
    static func foF2(point: CLLocationCoordinate2D, chi: Double, ssn: Double, date: Date) -> Double {
        let mlat = abs(magneticLatitude(point))
        let latFactor: Double
        switch mlat {
        case ..<8: latFactor = 1.05
        case ..<25: latFactor = 1.2               // grzbiety anomalii równikowej
        case ..<45: latFactor = 1.0
        case ..<60: latFactor = 0.9
        default: latFactor = 0.75                 // owal zorzowy, czapa polarna
        }
        // zimą w dzień na średnich szerokościach F2 jest wyższa (anomalia zimowa), latem niższa
        let dayOfYear = Double(Calendar(identifier: .gregorian).ordinality(of: .day, in: .year, for: date) ?? 172)
        let northSummer = cos((dayOfYear - 172) * 2 * .pi / 365.25)          // +1 w czerwcu, -1 w grudniu
        let summer = point.latitude >= 0 ? northSummer : -northSummer
        let seasonDay = (mlat > 25 && mlat < 60) ? 1 - 0.12 * summer : 1.0
        let seasonNight = 1 + 0.08 * summer                                   // latem noce „cieplejsze”
        let day = (5.5 + 0.060 * ssn) * latFactor * seasonDay
        let night = (2.3 + 0.020 * ssn) * (mlat > 60 ? 0.85 : 1.0) * seasonNight
        // przejście dzień/noc z zapasem na zmierzch (jonosfera „gaśnie” z opóźnieniem)
        let x = cos(min(chi, 105 * .pi / 180) * 90 / 105)
        let weight = pow(max(0, x), 0.3)
        return night + (day - night) * weight
    }

    /// Krytyczna częstotliwość warstwy E (MHz), tylko w dzień.
    static func foE(chi: Double, ssn: Double) -> Double {
        let c = cos(chi)
        guard c > 0.02 else { return 0.5 }
        return 0.9 * pow((180 + 1.44 * ssn) * c, 0.25)
    }

    static func normalCDF(_ x: Double) -> Double { 0.5 * erfc(-x / 2.0.squareRoot()) }

    /// Moc sygnału w jednostkach S (S9 = −73 dBm = −103 dBW, 6 dB na S).
    static func sUnits(_ dbw: Double) -> String {
        let s = (dbw + 103) / 6 + 9
        if s >= 9 {
            let over = Int(((dbw + 103) / 10).rounded()) * 10
            return over > 0 ? "S9+\(over)" : "S9"
        }
        return s < 1 ? "<S1" : "S\(Int(s.rounded(.down)))"
    }
}
