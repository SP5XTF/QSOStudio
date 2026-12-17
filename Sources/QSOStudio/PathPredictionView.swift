import SwiftUI
import CoreLocation

// MARK: - Propagacja → „Prognoza do stacji”

/// Siatka 24 h × pasma KF z niezawodnością łączności (kolor), MUF trasy, najlepsze pasmo teraz.
/// Stacja: z formularza dziennika (znak w formularzu) albo wpisana tu (znak lub lokator).
struct PathPredictionPanel: View {
    @ObservedObject var service: PropagationService
    @ObservedObject private var lookup = CallLookup.shared
    @ObservedObject private var rotator = RotatorController.shared
    let myGrid: String

    @AppStorage("pp.power") private var power = 100.0
    @AppStorage("pp.gain") private var gain = 2.0
    @AppStorage("pp.mode") private var modeRaw = PathPrediction.Mode.ssb.rawValue
    @AppStorage("pp.noise") private var noiseRaw = PathPrediction.Noise.rural.rawValue
    @AppStorage("pp.longPath") private var longPath = false
    @AppStorage("pp.target") private var manualTarget = ""
    @State private var tomorrow = false
    @State private var hover: (band: String, hour: Int)?

    private var mode: PathPrediction.Mode { PathPrediction.Mode(rawValue: modeRaw) ?? .ssb }
    private var noise: PathPrediction.Noise { PathPrediction.Noise(rawValue: noiseRaw) ?? .rural }

    /// SFI z HamQSL; bez danych - 120.
    private var sfi: Double { service.solar?.number("solarflux") ?? 120 }

    /// Cel: wpisany znak/lokator, a gdy pusto - stacja z formularza dziennika.
    private var target: (label: String, coordinate: CLLocationCoordinate2D, source: String)? {
        let text = manualTarget.trimmingCharacters(in: .whitespaces).uppercased()
        if !text.isEmpty {
            if text.range(of: #"^[A-R]{2}[0-9]{2}([A-X]{2})?$"#, options: .regularExpression) != nil,
               let c = Geo.coordinate(fromGrid: text) {
                return (text, c, L("lokator"))
            }
            if let match = CTYDatabase.shared.table?.lookup(text) {
                return (text, CLLocationCoordinate2D(latitude: match.entity.latitude, longitude: match.entity.longitude),
                        L("środek kraju: {1}", match.entity.name))
            }
            return nil
        }
        if !lookup.call.isEmpty, let c = lookup.coordinate {
            return (lookup.call, c, lookup.grid.isEmpty ? L("z formularza") : lookup.grid)
        }
        return nil
    }

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                controls
                if let home = Geo.coordinate(fromGrid: myGrid) {
                    if let target {
                        let date = tomorrow ? Date().addingTimeInterval(86400) : Date()
                        let prediction = PathPrediction(from: home, to: target.coordinate, date: date,
                                                        ssn: PathPrediction.ssn(fromSFI: sfi), powerW: power,
                                                        antennaGainDBi: gain, mode: mode, noise: noise, longPath: longPath)
                        let hours = prediction.compute()
                        summary(prediction, hours: hours, target: target)
                        grid(hours)
                        detail(hours)
                    } else {
                        Text(L("Wpisz znak w formularzu dziennika albo tutaj znak / lokator stacji."))
                            .font(.callout).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                    }
                } else {
                    Text(L("Ustaw swój lokator w profilu stacji - prognoza liczy trasę od Twojego QTH."))
                        .font(.callout).foregroundStyle(.secondary)
                }
                Text(L("Model uproszczony (MUF z F2/E, tłumienie D, szum ITU-R P.372, rozrzut dzień do dnia) - orientacyjny, do porównania pasm i godzin. Dokładna prognoza: VOACAP Online."))
                    .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        } label: {
            Label(L("Prognoza do stacji"), systemImage: "point.topleft.down.to.point.bottomright.curvepath")
        }
    }

    // MARK: Ustawienia

    private var controls: some View {
        FlowLayout(spacing: 10) {
            HStack(spacing: 4) {
                TextField(L("Znak albo lokator"), text: $manualTarget,
                          prompt: Text(lookup.call.isEmpty ? L("znak / lokator") : lookup.call))
                    .textFieldStyle(.roundedBorder).frame(width: 130)
                if !manualTarget.isEmpty {
                    Button { manualTarget = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain)
                        .help(L("Wróć do stacji z formularza dziennika"))
                }
            }
            Picker("", selection: $longPath) {
                Text(L("Krótka droga")).tag(false)
                Text(L("Długa droga")).tag(true)
            }
            .pickerStyle(.segmented).labelsHidden().frame(width: 190)
            Picker("", selection: $tomorrow) {
                Text(L("Dziś")).tag(false)
                Text(L("Jutro")).tag(true)
            }
            .pickerStyle(.segmented).labelsHidden().frame(width: 110)
            Picker(L("Emisja"), selection: $modeRaw) {
                ForEach(PathPrediction.Mode.allCases) { Text($0.rawValue).tag($0.rawValue) }
            }
            .frame(width: 130)
            HStack(spacing: 4) {
                Text(L("Moc")).font(.caption)
                TextField("", value: $power, format: .number.precision(.fractionLength(0)))
                    .textFieldStyle(.roundedBorder).frame(width: 52)
                Text("W").font(.caption)
            }
            HStack(spacing: 4) {
                Text(L("Antena")).font(.caption)
                TextField("", value: $gain, format: .number.precision(.fractionLength(0...1)))
                    .textFieldStyle(.roundedBorder).frame(width: 44)
                Text("dBi").font(.caption)
            }
            .help(L("Zysk anteny (ten sam po obu stronach): dipol ok. 2 dBi, pionowa 0, Yagi 3-el. ok. 7 dBi"))
            Picker(L("Szum"), selection: $noiseRaw) {
                ForEach(PathPrediction.Noise.allCases) { Text($0.title).tag($0.rawValue) }
            }
            .frame(width: 150)
            .help(L("Poziom zakłóceń przy odbiorniku (ITU-R P.372)"))
            Text(L("SFI {1} → plamy {2}", Int(sfi), Int(PathPrediction.ssn(fromSFI: sfi).rounded())))
                .font(.caption).foregroundStyle(.secondary)
            Link(L("VOACAP Online"), destination: URL(string: "https://www.voacap.com/hf/")!)
                .font(.caption)
        }
        .controlSize(.small)
    }

    // MARK: Podsumowanie

    private func summary(_ p: PathPrediction, hours: [PathPrediction.Hour],
                         target: (label: String, coordinate: CLLocationCoordinate2D, source: String)) -> some View {
        let hourNow = Calendar.utc.component(.hour, from: Date())
        let now = hours[tomorrow ? 12 : hourNow]
        let best = PathPrediction.bands
            .compactMap { band in now.cells[band.name].map { (band.name, $0) } }
            .max { $0.1.reliability < $1.1.reliability }
        let hops = max(1, Int((p.distanceKm / 4000).rounded(.up)))
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(target.label).font(.title3.bold())
                Text(target.source).font(.caption).foregroundStyle(.secondary)
            }
            Divider().frame(height: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(L("{1} km · azymut {2}° · skoków: {3}", Int(p.distanceKm.rounded()), Int(p.bearing.rounded()), hops))
                    .font(.callout.monospacedDigit())
                Text(L("MUF teraz {1} MHz", String(format: "%.1f", now.muf)))
                    .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
            }
            if !tomorrow, let best, best.1.reliability > 0.05 {
                Divider().frame(height: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("Teraz najlepiej: {1}", best.0)).font(.callout.bold()).foregroundStyle(Theme.ok)
                    Text(L("{1}% · {2}", Int((best.1.reliability * 100).rounded()), PathPrediction.sUnits(best.1.signalDBW)))
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            } else if !tomorrow {
                Divider().frame(height: 30)
                Text(L("Teraz trasa zamknięta")).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            RotorBeamButtons(rotator: rotator, bearing: Geo.bearing(p.from, p.to))
        }
    }

    // MARK: Siatka

    private func grid(_ hours: [PathPrediction.Hour]) -> some View {
        let hourNow = Calendar.utc.component(.hour, from: Date())
        let bands = PathPrediction.bands.map(\.name).reversed()
        return VStack(alignment: .leading, spacing: 1) {
            // MUF
            HStack(spacing: 1) {
                Text("MUF").font(.caption2.bold()).frame(width: 40, alignment: .leading)
                ForEach(hours, id: \.hour) { h in
                    Text(String(format: "%.0f", h.muf))
                        .font(.system(size: 9).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(Array(bands), id: \.self) { band in
                HStack(spacing: 1) {
                    Text(band).font(.caption.monospaced()).frame(width: 40, alignment: .leading)
                    ForEach(hours, id: \.hour) { h in
                        let cell = h.cells[band]
                        let rel = cell?.reliability ?? 0
                        Rectangle()
                            .fill(Self.color(rel))
                            .frame(maxWidth: .infinity, minHeight: 16, maxHeight: 16)
                            .overlay(
                                Rectangle().stroke(Color.primary, lineWidth: (!tomorrow && h.hour == hourNow) ? 1 : 0)
                            )
                            .overlay(
                                Text(rel >= 0.1 ? "\(Int((rel * 100).rounded()))" : "")
                                    .font(.system(size: 8).monospacedDigit())
                                    .foregroundStyle(rel > 0.55 ? Color.black : Color.white.opacity(0.85))
                            )
                            .onHover { inside in hover = inside ? (band, h.hour) : nil }
                            .help(Self.tooltip(band: band, hour: h, cell: cell))
                    }
                }
            }
            HStack(spacing: 1) {
                Text("UTC").font(.caption2).foregroundStyle(.secondary).frame(width: 40, alignment: .leading)
                ForEach(hours, id: \.hour) { h in
                    Text(h.hour % 3 == 0 ? String(format: "%02d", h.hour) : "")
                        .font(.system(size: 9).monospacedDigit())
                        .foregroundStyle(!tomorrow && h.hour == hourNow ? Color.primary : Color.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            HStack(spacing: 6) {
                Text(L("Niezawodność:")).font(.caption2).foregroundStyle(.secondary)
                ForEach([0.05, 0.2, 0.4, 0.6, 0.8, 0.95], id: \.self) { r in
                    HStack(spacing: 2) {
                        Rectangle().fill(Self.color(r)).frame(width: 14, height: 8)
                        Text("\(Int(r * 100))%").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.top, 4)
        }
    }

    private func detail(_ hours: [PathPrediction.Hour]) -> some View {
        Group {
            if let hover, let hour = hours.first(where: { $0.hour == hover.hour }), let cell = hour.cells[hover.band] {
                Text(Self.tooltip(band: hover.band, hour: hour, cell: cell)).font(.caption.monospacedDigit())
            } else {
                Text(L("Najedź na komórkę: niezawodność, SNR, siła sygnału (S) i MUF w tej godzinie."))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(height: 16, alignment: .leading)
    }

    static func tooltip(band: String, hour: PathPrediction.Hour, cell: PathPrediction.Cell?) -> String {
        guard let cell else { return band }
        return L("{1} {2}Z: niezawodność {3}% · SNR {4} dB · {5} · MUF {6} MHz{7}", band, String(format: "%02d", hour.hour),
                 Int((cell.reliability * 100).rounded()), Int(cell.snr.rounded()), PathPrediction.sUnits(cell.signalDBW),
                 String(format: "%.1f", hour.muf), cell.aboveMUF ? L(" (powyżej MUF)") : "")
    }

    /// Kolor niezawodności: ciemny → niebieski → zielony → żółty.
    static func color(_ r: Double) -> Color {
        switch r {
        case ..<0.05: return Color.primary.opacity(0.06)
        case ..<0.2: return Color(red: 0.15, green: 0.25, blue: 0.55)
        case ..<0.4: return Color(red: 0.10, green: 0.45, blue: 0.70)
        case ..<0.6: return Color(red: 0.10, green: 0.62, blue: 0.45)
        case ..<0.8: return Color(red: 0.45, green: 0.80, blue: 0.25)
        default: return Color(red: 0.95, green: 0.85, blue: 0.20)
        }
    }
}

extension Calendar {
    /// Kalendarz gregoriański w UTC.
    static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()
}
