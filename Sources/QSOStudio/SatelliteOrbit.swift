import Foundation
import CoreLocation

// MARK: - SGP4 (satelity na niskich orbitach)

/// Elementy orbity z TLE (trzy linie: nazwa, linia 1, linia 2).
struct TLE: Hashable, Codable {
    let name: String
    let line1: String
    let line2: String

    /// Numer katalogowy NORAD (kolumny 3-7 linii 1).
    var noradID: Int { Int(Self.columns(line1, 2, 7).trimmingCharacters(in: .whitespaces)) ?? 0 }

    static func columns(_ line: String, _ from: Int, _ to: Int) -> String {
        let chars = Array(line)
        guard from < chars.count else { return "" }
        return String(chars[from..<min(to, chars.count)])
    }

    /// Plik TLE (CelesTrak, format trzyliniowy) -> lista elementów.
    static func parse(_ text: String) -> [TLE] {
        let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
        var result: [TLE] = []
        var i = 0
        while i + 2 < lines.count {
            let name = lines[i], l1 = lines[i + 1], l2 = lines[i + 2]
            if l1.hasPrefix("1 "), l2.hasPrefix("2 "), l1.count >= 69, l2.count >= 69 {
                result.append(TLE(name: name, line1: l1, line2: l2))
                i += 3
            } else {
                i += 1
            }
        }
        return result
    }
}

/// Propagator SGP4 (Vallado i in., „Revisiting Spacetrack Report #3”, 2006) - tylko orbity bliskie
/// (okres poniżej 225 min: wszystkie satelity amatorskie LEO). Stałe WGS-72 jak w TLE. Sprawdzony na wzorcowym
/// teście 00005 (położenie i prędkość w 0, 360 i 720 min zgodne co do mm).
struct SGP4 {
    enum Failure: Error { case deepSpace, decayed, badElements }

    private static let mu = 398600.8
    static let earthRadius = 6378.135                         // km (WGS-72)
    private static let xke = 60.0 / (earthRadius * earthRadius * earthRadius / mu).squareRoot()
    private static let j2 = 0.001082616
    private static let j3 = -0.00000253881
    private static let j4 = -0.00000165597
    private static let j3oj2 = j3 / j2
    private static let x2o3 = 2.0 / 3.0
    private static let twoPi = 2 * Double.pi

    /// Epoka elementów (data juliańska, UTC).
    let epochJD: Double
    let meanMotionRevPerDay: Double

    private let bstar, inclo, nodeo, ecco, argpo, mo, no: Double
    private let isimp: Bool
    private let mdot, argpdot, nodedot, omgcof, xmcof, nodecf, t2cof, xlcof, aycof, delmo, sinmao, x7thm1: Double
    private let cc1, cc4, cc5, eta, con41, x1mth2: Double
    private let d2, d3, d4, t3cof, t4cof, t5cof: Double

    init(_ tle: TLE) throws {
        let l1 = tle.line1, l2 = tle.line2
        func num(_ line: String, _ a: Int, _ b: Int) -> Double? {
            Double(TLE.columns(line, a, b).trimmingCharacters(in: .whitespaces))
        }
        guard let yy = Int(TLE.columns(l1, 18, 20).trimmingCharacters(in: .whitespaces)),
              let day = num(l1, 20, 32),
              let mant = Double("0." + TLE.columns(l1, 54, 59).trimmingCharacters(in: .whitespaces)),
              let expo = Int(TLE.columns(l1, 59, 61).trimmingCharacters(in: .whitespaces)),
              let incl = num(l2, 8, 16), let raan = num(l2, 17, 25),
              let ecc = Double("0." + TLE.columns(l2, 26, 33).trimmingCharacters(in: .whitespaces)),
              let argp = num(l2, 34, 42), let ma = num(l2, 43, 51), let n = num(l2, 52, 63), n > 0
        else { throw Failure.badElements }

        let deg = Double.pi / 180
        let sign: Double = TLE.columns(l1, 53, 54) == "-" ? -1 : 1
        bstar = sign * mant * pow(10, Double(expo))
        inclo = incl * deg
        nodeo = raan * deg
        ecco = ecc
        argpo = argp * deg
        mo = ma * deg
        meanMotionRevPerDay = n
        let year = yy < 57 ? 2000 + yy : 1900 + yy
        epochJD = Self.julianDayJan1(year) + day - 1

        // initl
        var no = n * Self.twoPi / 1440
        let ss = 78 / Self.earthRadius + 1
        let qzms2t = pow((120 - 78) / Self.earthRadius, 4)
        let eccsq = ecco * ecco
        let omeosq = 1 - eccsq
        let rteosq = omeosq.squareRoot()
        let cosio = cos(inclo), cosio2 = cosio * cosio
        let ak = pow(Self.xke / no, Self.x2o3)
        let d1 = 0.75 * Self.j2 * (3 * cosio2 - 1) / (rteosq * omeosq)
        var del = d1 / (ak * ak)
        let adel = ak * (1 - del * del - del * (1.0 / 3.0 + 134 * del * del / 81))
        del = d1 / (adel * adel)
        no = no / (1 + del)
        self.no = no
        // okres powyżej 225 min - orbita daleka (SDP4), tu nieobsługiwana
        guard Self.twoPi / no < 225 else { throw Failure.deepSpace }
        let ao = pow(Self.xke / no, Self.x2o3)
        let sinio = sin(inclo)
        let po = ao * omeosq
        let con42 = 1 - 5 * cosio2
        let con41 = -con42 - cosio2 - cosio2
        let posq = po * po
        let rp = ao * (1 - ecco)
        isimp = rp < (220 / Self.earthRadius + 1)

        var sfour = ss, qzms24 = qzms2t
        let perige = (rp - 1) * Self.earthRadius
        if perige < 156 {
            sfour = perige - 78
            if perige < 98 { sfour = 20 }
            qzms24 = pow((120 - sfour) / Self.earthRadius, 4)
            sfour = sfour / Self.earthRadius + 1
        }
        let pinvsq = 1 / posq
        let tsi = 1 / (ao - sfour)
        let eta = ao * ecco * tsi
        let etasq = eta * eta
        let eeta = ecco * eta
        let psisq = abs(1 - etasq)
        let coef = qzms24 * pow(tsi, 4)
        let coef1 = coef / pow(psisq, 3.5)
        let cc2 = coef1 * no * (ao * (1 + 1.5 * etasq + eeta * (4 + etasq))
            + 0.375 * Self.j2 * tsi / psisq * con41 * (8 + 3 * etasq * (8 + etasq)))
        let cc1 = bstar * cc2
        var cc3 = 0.0
        if ecco > 1e-4 { cc3 = -2 * coef * tsi * Self.j3oj2 * no * sinio / ecco }
        let x1mth2 = 1 - cosio2
        let cc4 = 2 * no * coef1 * ao * omeosq * (eta * (2 + 0.5 * etasq) + ecco * (0.5 + 2 * etasq)
            - Self.j2 * tsi / (ao * psisq) * (-3 * con41 * (1 - 2 * eeta + etasq * (1.5 - 0.5 * eeta))
            + 0.75 * x1mth2 * (2 * etasq - eeta * (1 + etasq)) * cos(2 * argpo)))
        let cc5 = 2 * coef1 * ao * omeosq * (1 + 2.75 * (etasq + eeta) + eeta * etasq)
        let cosio4 = cosio2 * cosio2
        let temp1 = 1.5 * Self.j2 * pinvsq * no
        let temp2 = 0.5 * temp1 * Self.j2 * pinvsq
        let temp3 = -0.46875 * Self.j4 * pinvsq * pinvsq * no
        mdot = no + 0.5 * temp1 * rteosq * con41 + 0.0625 * temp2 * rteosq * (13 - 78 * cosio2 + 137 * cosio4)
        argpdot = -0.5 * temp1 * con42 + 0.0625 * temp2 * (7 - 114 * cosio2 + 395 * cosio4)
            + temp3 * (3 - 36 * cosio2 + 49 * cosio4)
        let xhdot1 = -temp1 * cosio
        nodedot = xhdot1 + (0.5 * temp2 * (4 - 19 * cosio2) + 2 * temp3 * (3 - 7 * cosio2)) * cosio
        omgcof = bstar * cc3 * cos(argpo)
        xmcof = ecco > 1e-4 ? -Self.x2o3 * coef * bstar / eeta : 0
        nodecf = 3.5 * omeosq * xhdot1 * cc1
        t2cof = 1.5 * cc1
        xlcof = abs(cosio + 1) > 1.5e-12
            ? -0.25 * Self.j3oj2 * sinio * (3 + 5 * cosio) / (1 + cosio)
            : -0.25 * Self.j3oj2 * sinio * (3 + 5 * cosio) / 1.5e-12
        aycof = -0.5 * Self.j3oj2 * sinio
        delmo = pow(1 + eta * cos(mo), 3)
        sinmao = sin(mo)
        x7thm1 = 7 * cosio2 - 1
        self.cc1 = cc1; self.cc4 = cc4; self.cc5 = cc5; self.eta = eta; self.con41 = con41; self.x1mth2 = x1mth2
        if !isimp {
            let cc1sq = cc1 * cc1
            let d2 = 4 * ao * tsi * cc1sq
            let temp = d2 * tsi * cc1 / 3
            let d3 = (17 * ao + sfour) * temp
            let d4 = 0.5 * temp * ao * tsi * (221 * ao + 31 * sfour) * cc1
            self.d2 = d2; self.d3 = d3; self.d4 = d4
            t3cof = d2 + 2 * cc1sq
            t4cof = 0.25 * (3 * d3 + cc1 * (12 * d2 + 10 * cc1sq))
            t5cof = 0.2 * (3 * d4 + 12 * cc1 * d3 + 6 * d2 * d2 + 15 * cc1sq * (2 * d2 + cc1sq))
        } else {
            d2 = 0; d3 = 0; d4 = 0; t3cof = 0; t4cof = 0; t5cof = 0
        }
    }

    /// Data juliańska 1 stycznia danego roku, 0 h UTC.
    static func julianDayJan1(_ year: Int) -> Double {
        let y = Double(year)
        return 367 * y - Double(Int(7 * (y + Double(Int(10.0 / 12.0))) * 0.25)) + Double(Int(275.0 / 9.0)) + 1 + 1721013.5
    }

    /// Położenie (km) i prędkość (km/s) w układzie TEME po `minutes` minutach od epoki.
    func propagate(minutes t: Double) throws -> (r: SIMD3<Double>, v: SIMD3<Double>) {
        let xmdf = mo + mdot * t
        let argpdf = argpo + argpdot * t
        let nodedf = nodeo + nodedot * t
        var argpm = argpdf, mm = xmdf
        let t2 = t * t
        var nodem = nodedf + nodecf * t2
        var tempa = 1 - cc1 * t
        var tempe = bstar * cc4 * t
        var templ = t2cof * t2
        if !isimp {
            let delomg = omgcof * t
            let delm = xmcof * (pow(1 + eta * cos(xmdf), 3) - delmo)
            let temp = delomg + delm
            mm = xmdf + temp
            argpm = argpdf - temp
            let t3 = t2 * t, t4 = t3 * t
            tempa = tempa - d2 * t2 - d3 * t3 - d4 * t4
            tempe = tempe + bstar * cc5 * (sin(mm) - sinmao)
            templ = templ + t3cof * t3 + t4 * (t4cof + t * t5cof)
        }
        var nm = no
        var em = ecco
        let inclm = inclo
        let am = pow(Self.xke / nm, Self.x2o3) * tempa * tempa
        nm = Self.xke / pow(am, 1.5)
        em = em - tempe
        guard am > 0.95, em < 1 else { throw Failure.decayed }
        if em < 1e-6 { em = 1e-6 }
        mm = mm + no * templ
        var xlm = mm + argpm + nodem
        nodem = fmod(nodem, Self.twoPi)
        argpm = fmod(argpm, Self.twoPi)
        xlm = fmod(xlm, Self.twoPi)
        mm = fmod(xlm - argpm - nodem, Self.twoPi)
        let sinip = sin(inclm), cosip = cos(inclm)
        let ep = em, xincp = inclm, argpp = argpm, nodep = nodem, mp = mm

        // okresowe długookresowe
        let axnl = ep * cos(argpp)
        var temp = 1 / (am * (1 - ep * ep))
        let aynl = ep * sin(argpp) + temp * aycof
        let xl = mp + argpp + nodep + temp * xlcof * axnl

        // równanie Keplera
        let u = fmod(xl - nodep, Self.twoPi)
        var eo1 = u, tem5 = 9999.9, ktr = 1
        var sineo1 = 0.0, coseo1 = 0.0
        while abs(tem5) >= 1e-12 && ktr <= 10 {
            sineo1 = sin(eo1)
            coseo1 = cos(eo1)
            tem5 = 1 - coseo1 * axnl - sineo1 * aynl
            tem5 = (u - aynl * coseo1 + axnl * sineo1 - eo1) / tem5
            if abs(tem5) >= 0.95 { tem5 = tem5 > 0 ? 0.95 : -0.95 }
            eo1 += tem5
            ktr += 1
        }

        // krótkookresowe
        let ecose = axnl * coseo1 + aynl * sineo1
        let esine = axnl * sineo1 - aynl * coseo1
        let el2 = axnl * axnl + aynl * aynl
        let pl = am * (1 - el2)
        guard pl > 0 else { throw Failure.decayed }
        let rl = am * (1 - ecose)
        let rdotl = am.squareRoot() * esine / rl
        let rvdotl = pl.squareRoot() / rl
        let betal = (1 - el2).squareRoot()
        temp = esine / (1 + betal)
        let sinu = am / rl * (sineo1 - aynl - axnl * temp)
        let cosu = am / rl * (coseo1 - axnl + aynl * temp)
        var su = atan2(sinu, cosu)
        let sin2u = (cosu + cosu) * sinu
        let cos2u = 1 - 2 * sinu * sinu
        temp = 1 / pl
        let temp1 = 0.5 * Self.j2 * temp
        let temp2 = temp1 * temp
        let mrt = rl * (1 - 1.5 * temp2 * betal * con41) + 0.5 * temp1 * x1mth2 * cos2u
        guard mrt >= 1 else { throw Failure.decayed }
        su = su - 0.25 * temp2 * x7thm1 * sin2u
        let xnode = nodep + 1.5 * temp2 * cosip * sin2u
        let xinc = xincp + 1.5 * temp2 * cosip * sinip * cos2u
        let mvt = rdotl - nm * temp1 * x1mth2 * sin2u / Self.xke
        let rvdot = rvdotl + nm * temp1 * (x1mth2 * cos2u + 1.5 * con41) / Self.xke

        let sinsu = sin(su), cossu = cos(su)
        let snod = sin(xnode), cnod = cos(xnode)
        let sini = sin(xinc), cosi = cos(xinc)
        let xmx = -snod * cosi, xmy = cnod * cosi
        let ux = xmx * sinsu + cnod * cossu
        let uy = xmy * sinsu + snod * cossu
        let uz = sini * sinsu
        let vx = xmx * cossu - cnod * sinsu
        let vy = xmy * cossu - snod * sinsu
        let vz = sini * cossu
        let vkmpersec = Self.earthRadius * Self.xke / 60
        let r = SIMD3(mrt * ux, mrt * uy, mrt * uz) * Self.earthRadius
        let v = SIMD3(mvt * ux + rvdot * vx, mvt * uy + rvdot * vy, mvt * uz + rvdot * vz) * vkmpersec
        return (r, v)
    }

    func propagate(at date: Date) throws -> (r: SIMD3<Double>, v: SIMD3<Double>) {
        try propagate(minutes: (Orbit.julianDay(date) - epochJD) * 1440)
    }
}

// MARK: - Geometria: stacja, azymut, elewacja, Doppler

/// Stacja naziemna (z lokatora).
struct GroundStation: Equatable {
    let latitude: Double     // stopnie
    let longitude: Double
    var altitudeKm: Double = 0.1
}

/// Położenie satelity widziane ze stacji.
struct LookAngles {
    let azimuth: Double      // stopnie od północy
    let elevation: Double    // stopnie nad horyzontem
    let rangeKm: Double
    /// Prędkość zbliżania (-) / oddalania (+) w km/s - do efektu Dopplera.
    let rangeRateKmS: Double
    /// Punkt pod satelitą.
    let subLatitude: Double
    let subLongitude: Double
    let altitudeKm: Double

    /// Przesunięcie Dopplera dla częstotliwości `hz` odbieranej z satelity (Hz; dodatnie - satelita się zbliża).
    func downlinkShift(_ hz: Double) -> Double { -hz * rangeRateKmS / 299_792.458 }
    /// Promień zasięgu (km po powierzchni Ziemi) - obszar, z którego satelita jest nad horyzontem.
    var footprintRadiusKm: Double {
        let re = 6378.137
        return re * acos(re / (re + altitudeKm))
    }
    /// Promień obszaru, z którego satelita jest co najmniej `degrees` nad horyzontem (km po powierzchni Ziemi).
    /// Kąt środkowy λ = arccos(Re·cos(el) / (Re + h)) − el. Przy 10° - praktyczny zasięg łączności.
    func footprintRadiusKm(minElevation degrees: Double) -> Double {
        let re = 6378.137
        let el = degrees * .pi / 180
        let lambda = acos(re * cos(el) / (re + altitudeKm)) - el
        return re * max(0, lambda)
    }
}

enum Orbit {
    static let earthRotation = 7.292115146706979e-5          // rad/s

    static func julianDay(_ date: Date) -> Double { date.timeIntervalSince1970 / 86400 + 2440587.5 }

    /// Średni czas gwiazdowy Greenwich (rad), IAU-82 (jak w SGP4 Vallado).
    static func gmst(_ jd: Double) -> Double {
        let tut1 = (jd - 2451545.0) / 36525.0
        var temp = -6.2e-6 * tut1 * tut1 * tut1 + 0.093104 * tut1 * tut1
            + (876600.0 * 3600 + 8640184.812866) * tut1 + 67310.54841
        temp = fmod(temp * Double.pi / 180 / 240, 2 * Double.pi)
        if temp < 0 { temp += 2 * Double.pi }
        return temp
    }

    /// Stacja w układzie ECEF (WGS-84, km).
    static func ecef(_ station: GroundStation) -> SIMD3<Double> {
        let a = 6378.137, f = 1 / 298.257223563
        let e2 = f * (2 - f)
        let lat = station.latitude * .pi / 180, lon = station.longitude * .pi / 180
        let n = a / (1 - e2 * sin(lat) * sin(lat)).squareRoot()
        return SIMD3((n + station.altitudeKm) * cos(lat) * cos(lon),
                     (n + station.altitudeKm) * cos(lat) * sin(lon),
                     (n * (1 - e2) + station.altitudeKm) * sin(lat))
    }

    /// Azymut, elewacja, odległość i prędkość radialna satelity w chwili `date`.
    static func look(_ sgp4: SGP4, from station: GroundStation, at date: Date) throws -> LookAngles {
        let (r, v) = try sgp4.propagate(at: date)
        let theta = gmst(julianDay(date))
        // TEME -> ECEF (obrót o GMST; ruch bieguna pomijany - błąd rzędu metrów)
        let c = cos(theta), s = sin(theta)
        let rEcef = SIMD3(c * r.x + s * r.y, -s * r.x + c * r.y, r.z)
        let vEcef = SIMD3(c * v.x + s * v.y, -s * v.x + c * v.y, v.z)
            + SIMD3(earthRotation * rEcef.y, -earthRotation * rEcef.x, 0)   // prędkość względem obracającej się Ziemi
        let obs = ecef(station)
        let d = rEcef - obs
        let range = (d * d).sum().squareRoot()
        let lat = station.latitude * .pi / 180, lon = station.longitude * .pi / 180
        // układ lokalny: południe (S), wschód (E), zenit (Z)
        let sx = sin(lat) * cos(lon) * d.x + sin(lat) * sin(lon) * d.y - cos(lat) * d.z
        let ey = -sin(lon) * d.x + cos(lon) * d.y
        let zz = cos(lat) * cos(lon) * d.x + cos(lat) * sin(lon) * d.y + sin(lat) * d.z
        let elevation = asin(zz / range) * 180 / .pi
        var azimuth = atan2(ey, -sx) * 180 / .pi
        if azimuth < 0 { azimuth += 360 }
        let rate = (d * vEcef).sum() / range
        // punkt pod satelitą (szerokość geodezyjna, iteracja Bowringa uproszczona)
        let a = 6378.137, f = 1 / 298.257223563, e2 = f * (2 - f)
        let p = (rEcef.x * rEcef.x + rEcef.y * rEcef.y).squareRoot()
        var glat = atan2(rEcef.z, p)
        var n = a
        for _ in 0..<5 {
            n = a / (1 - e2 * sin(glat) * sin(glat)).squareRoot()
            glat = atan2(rEcef.z + n * e2 * sin(glat), p)
        }
        let altitude = p / cos(glat) - n
        var glon = atan2(rEcef.y, rEcef.x) * 180 / .pi
        if glon > 180 { glon -= 360 }
        return LookAngles(azimuth: azimuth, elevation: elevation, rangeKm: range, rangeRateKmS: rate,
                          subLatitude: glat * 180 / .pi, subLongitude: glon, altitudeKm: altitude)
    }

    /// Ślad satelity na mapie od `from` do `to` (punkt co `step` s).
    static func groundTrack(_ sgp4: SGP4, station: GroundStation, from: Date, to: Date, step: TimeInterval = 30)
        -> [CLLocationCoordinate2D] {
        var points: [CLLocationCoordinate2D] = []
        var t = from
        while t <= to {
            if let angles = try? look(sgp4, from: station, at: t) {
                points.append(CLLocationCoordinate2D(latitude: angles.subLatitude, longitude: angles.subLongitude))
            }
            t = t.addingTimeInterval(step)
        }
        return points
    }

    /// Koło zasięgu satelity (punkty na powierzchni Ziemi wokół punktu pod satelitą).
    static func footprint(center: CLLocationCoordinate2D, radiusKm: Double, points: Int = 90) -> [CLLocationCoordinate2D] {
        let r = radiusKm / 6371.0
        let lat1 = center.latitude * .pi / 180, lon1 = center.longitude * .pi / 180
        return (0...points).map { i in
            let bearing = Double(i) / Double(points) * 2 * .pi
            let lat2 = asin(sin(lat1) * cos(r) + cos(lat1) * sin(r) * cos(bearing))
            let lon2 = lon1 + atan2(sin(bearing) * sin(r) * cos(lat1), cos(r) - sin(lat1) * sin(lat2))
            var lon = lon2 * 180 / .pi
            lon = fmod(lon + 540, 360) - 180
            return CLLocationCoordinate2D(latitude: lat2 * 180 / .pi, longitude: lon)
        }
    }
}

// MARK: - Przeloty

/// Przelot satelity nad stacją: początek (AOS), koniec (LOS), najwyższa elewacja.
struct SatellitePass: Identifiable, Hashable {
    var id: String { "\(noradID)-\(Int(aos.timeIntervalSince1970))" }
    let noradID: Int
    let name: String
    let aos: Date
    let los: Date
    let maxElevation: Double
    let maxTime: Date
    let aosAzimuth: Double
    let losAzimuth: Double

    var duration: TimeInterval { los.timeIntervalSince(aos) }
}

extension Orbit {
    /// Przeloty w oknie `from`…`to` (krok 30 s, początek i koniec doprecyzowane do sekundy).
    /// `minElevation` - najniższa najwyższa elewacja przelotu, który warto pokazać.
    static func passes(_ sgp4: SGP4, tle: TLE, station: GroundStation, from: Date, to: Date,
                       minElevation: Double = 0) -> [SatellitePass] {
        func elevation(_ t: Date) -> Double? { try? look(sgp4, from: station, at: t).elevation }
        func edge(_ a: Date, _ b: Date, rising: Bool) -> Date {
            var lo = a, hi = b
            for _ in 0..<12 {
                let mid = lo.addingTimeInterval(hi.timeIntervalSince(lo) / 2)
                let up = (elevation(mid) ?? -90) > 0
                if up == rising { hi = mid } else { lo = mid }
            }
            return hi
        }
        var result: [SatellitePass] = []
        let step: TimeInterval = 30
        var t = from
        guard var previous = elevation(t) else { return [] }
        var aos: Date? = previous > 0 ? from : nil
        var best = previous, bestTime = from
        while t < to {
            let next = t.addingTimeInterval(step)
            guard let e = elevation(next) else { break }
            if previous <= 0 && e > 0 {
                aos = edge(t, next, rising: true)
                best = e; bestTime = next
            } else if let start = aos, previous > 0 && e <= 0 {
                let end = edge(t, next, rising: false)
                if best >= minElevation, let a = try? look(sgp4, from: station, at: start),
                   let b = try? look(sgp4, from: station, at: end) {
                    result.append(SatellitePass(noradID: tle.noradID, name: tle.name, aos: start, los: end,
                                                maxElevation: best, maxTime: bestTime,
                                                aosAzimuth: a.azimuth, losAzimuth: b.azimuth))
                }
                aos = nil
            }
            if aos != nil, e > best { best = e; bestTime = next }
            previous = e
            t = next
        }
        return result
    }

    /// Tor przelotu (azymut i elewacja co 10 s) - do wykresu biegunowego.
    static func skyTrack(_ sgp4: SGP4, station: GroundStation, pass: SatellitePass) -> [(az: Double, el: Double)] {
        var points: [(az: Double, el: Double)] = []
        var t = pass.aos
        while t <= pass.los {
            if let angles = try? look(sgp4, from: station, at: t) { points.append((az: angles.azimuth, el: max(angles.elevation, 0))) }
            t = t.addingTimeInterval(10)
        }
        return points
    }
}
