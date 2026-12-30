import SwiftUI
import AppKit

// MARK: - Plan pasma (bandmap guide)

/// Odcinek planu pasma: zakres, rodzaj emisji i kolor na bandmapie.
struct BandSegment: Identifiable {
    enum Kind: String {
        case cw = "CW", digi = "DIGI", phone = "SSB", fm = "FM", beacon = "BEACON", satellite = "SAT", atv = "ATV", mixed = "ALL"

        var color: Color {
            switch self {
            case .cw: return Color(red: 0.30, green: 0.55, blue: 1.0)
            case .digi: return Color(red: 0.20, green: 0.80, blue: 0.60)
            case .phone: return Color(red: 1.0, green: 0.62, blue: 0.25)
            case .fm: return Color(red: 0.70, green: 0.50, blue: 1.0)
            case .beacon: return Color(red: 0.95, green: 0.85, blue: 0.25)
            case .satellite: return Color(red: 1.0, green: 0.45, blue: 0.70)
            case .atv: return Color(white: 0.6)
            case .mixed: return Color(white: 0.45)
            }
        }

        /// Kolor na napisy: w motywie jasnym przyciemniony.
        var textColor: Color { Self.textColors[self] ?? Theme.text }
        private static let textColors: [Kind: Color] = Dictionary(uniqueKeysWithValues:
            [Kind.cw, .digi, .phone, .fm, .beacon, .satellite, .atv, .mixed].map { ($0, Theme.readable($0.color)) })
    }

    let low: Int
    let high: Int
    let kind: Kind
    var label: String { kind.rawValue }
    var id: Int { low }
}

/// Uproszczony plan pasm IARU Region 1 (kHz) - orientacyjny podział na CW, emisje cyfrowe, fonię, FM, beacony,
/// satelity. Do kolorowania bandmapy; nie zastępuje aktualnego planu pasm PZK/IARU.
enum BandGuide {
    private static func s(_ low: Double, _ high: Double, _ kind: BandSegment.Kind) -> BandSegment {
        BandSegment(low: Int(low * 1000), high: Int(high * 1000), kind: kind)
    }

    static let segments: [String: [BandSegment]] = [
        "160m": [s(1810, 1838, .cw), s(1838, 1843, .digi), s(1843, 2000, .phone)],
        "80m": [s(3500, 3570, .cw), s(3570, 3600, .digi), s(3600, 3800, .phone)],
        "60m": [s(5351.5, 5354, .digi), s(5354, 5366.5, .phone)],
        "40m": [s(7000, 7040, .cw), s(7040, 7060, .digi), s(7060, 7200, .phone)],
        "30m": [s(10100, 10130, .cw), s(10130, 10150, .digi)],
        "20m": [s(14000, 14070, .cw), s(14070, 14099, .digi), s(14099, 14101, .beacon), s(14101, 14350, .phone)],
        "17m": [s(18068, 18095, .cw), s(18095, 18109, .digi), s(18109, 18111, .beacon), s(18111, 18168, .phone)],
        "15m": [s(21000, 21070, .cw), s(21070, 21149, .digi), s(21149, 21151, .beacon), s(21151, 21450, .phone)],
        "12m": [s(24890, 24915, .cw), s(24915, 24929, .digi), s(24929, 24931, .beacon), s(24931, 24990, .phone)],
        "10m": [s(28000, 28070, .cw), s(28070, 28190, .digi), s(28190, 28225, .beacon), s(28225, 29200, .phone),
                s(29200, 29300, .digi), s(29300, 29510, .satellite), s(29510, 29700, .fm)],
        "6m": [s(50000, 50100, .cw), s(50100, 50300, .phone), s(50300, 50400, .digi), s(50400, 50500, .beacon),
               s(50500, 51410, .mixed), s(51410, 52000, .fm)],
        "4m": [s(70000, 70100, .cw), s(70100, 70250, .phone), s(70250, 71000, .fm)],
        "2m": [s(144000, 144110, .cw), s(144110, 144360, .phone), s(144360, 144400, .digi), s(144400, 144491, .beacon),
               s(144491, 144794, .mixed), s(144794, 144990, .digi), s(144990, 145194, .fm), s(145194, 145594, .fm),
               s(145594, 145806, .fm), s(145806, 146000, .satellite)],
        "70cm": [s(430000, 432000, .fm), s(432000, 432100, .cw), s(432100, 432400, .phone), s(432400, 432490, .beacon),
                 s(432490, 433000, .digi), s(433000, 435000, .fm), s(435000, 438000, .satellite), s(438000, 440000, .fm)],
        "23cm": [s(1240000, 1243250, .digi), s(1243250, 1260000, .atv), s(1260000, 1270000, .satellite),
                 s(1270000, 1291500, .fm), s(1296000, 1296150, .cw), s(1296150, 1296800, .phone),
                 s(1296800, 1296994, .beacon), s(1297500, 1300000, .fm)]
    ]

    static func segments(for band: String) -> [BandSegment] { segments[band] ?? [] }
}

// MARK: - Spot na bandmapie

/// Spot z DX Cluster albo POTA w jednej postaci (do rysowania i klikania).
struct BandmapSpot: Identifiable {
    enum Source { case cluster(DXSpot), pota(POTASpot) }
    let id: String
    let call: String
    let hz: Int
    let detail: String
    let age: TimeInterval
    let source: Source

    var isPOTA: Bool { if case .pota = source { return true } else { return false } }
}

// MARK: - Widok

/// Bandmapa: skala pasma z planem pasma (kolorowy pasek), częstotliwością radia (czerwona linia)
/// i spotami z DX Cluster i POTA. Układ pionowy albo poziomy (w szerokim, niskim panelu), patrz BandmapOrientation. Kliknięcie spotu stroi radio i wpisuje znak, kliknięcie skali - stroi radio.
/// Kółko myszy przesuwa widok; „Za radiem” - widok podąża za częstotliwością radia.
struct BandmapView: View {
    @ObservedObject var rig: RigController
    @ObservedObject var cluster: DXClusterClient
    @ObservedObject var pota: POTAManager
    let onClusterSpot: (DXSpot) -> Void
    let onPOTASpot: (POTASpot) -> Void

    @AppStorage("bandmap.spanKHz") private var spanKHz = 0          // 0 - całe pasmo (albo 200 kHz na UKF)
    @AppStorage("bandmap.maxAge") private var maxAgeMinutes = 30
    @AppStorage("bandmap.showPOTA") private var showPOTA = true
    @AppStorage("bandmap.showCluster") private var showCluster = true
    /// Część pasma: "" - całe, "CW" / "DIGI" / "PHONE" - tylko ten odcinek planu pasma na całej skali
    /// (na 20 m odcinek CW to 70 kHz z 350 - przy całym paśmie spoty CW były ściśnięte).
    @AppStorage("bandmap.segment") private var segmentRaw = ""
    @AppStorage("bandmap.orientation") private var orientation = BandmapOrientation.auto
    @State private var follow = true
    @State private var manualCenter: Int?
    @State private var pinnedBand: String?
    @State private var hoverHz: Int?

    private static let spans = [0, 1000, 500, 200, 100, 50, 25]

    /// Pasmo bandmapy: pasmo radia albo wybrane ręcznie.
    private var band: String { pinnedBand ?? Bands.name(for: rig.activeFreq) ?? "20m" }
    private var bandRange: ClosedRange<Int> {
        Bands.table.first { $0.name == band }?.range ?? 14_000_000...14_350_000
    }

    /// Zakres wybranej części pasma (CW / cyfrowe / fonia) z małym zapasem; całe pasmo, gdy brak takiego odcinka.
    private var baseRange: ClosedRange<Int> {
        let band = bandRange
        guard !segmentRaw.isEmpty else { return band }
        let kinds: Set<BandSegment.Kind>
        switch segmentRaw {
        case "CW": kinds = [.cw]
        case "DIGI": kinds = [.digi]
        default: kinds = [.phone, .mixed]
        }
        let parts = BandGuide.segments(for: self.band).filter { kinds.contains($0.kind) }
        guard let low = parts.map(\.low).min(), let high = parts.map(\.high).max(), high > low else { return band }
        let margin = max((high - low) / 20, 1_000)
        return max(band.lowerBound, low - margin)...min(band.upperBound, high + margin)
    }

    /// Widoczny zakres (Hz).
    private var window: ClosedRange<Int> {
        let range = baseRange
        let width = range.upperBound - range.lowerBound
        var span = spanKHz * 1000
        if spanKHz == 0 { span = width > 2_000_000 ? 500_000 : width }         // UKF: całe pasmo byłoby nieczytelne
        span = min(span, width)
        guard span < width else { return range }
        let radio = Bands.name(for: rig.activeFreq) == band && range.contains(rig.activeFreq)
            ? rig.activeFreq : range.lowerBound + width / 2
        let center = follow ? radio : (manualCenter ?? radio)
        let low = min(max(center - span / 2, range.lowerBound), range.upperBound - span)
        return low...(low + span)
    }

    private var spots: [BandmapSpot] {
        let limit = TimeInterval(maxAgeMinutes * 60)
        let range = window
        var list: [BandmapSpot] = []
        if showCluster {
            var seen = Set<String>()
            for spot in cluster.spots where range.contains(spot.frequencyHz) {     // najnowsze pierwsze
                let age = Date().timeIntervalSince(spot.received)
                guard age <= limit, seen.insert(spot.call + "@" + String(spot.frequencyHz / 1000)).inserted else { continue }
                list.append(BandmapSpot(id: spot.id.uuidString, call: spot.call, hz: spot.frequencyHz,
                                        detail: spot.comment, age: age, source: .cluster(spot)))
            }
        }
        if showPOTA {
            for spot in pota.spots where spot.endedAt == nil && range.contains(spot.frequencyHz) {
                let age = Date().timeIntervalSince(spot.spotTime)
                guard age <= limit else { continue }
                list.append(BandmapSpot(id: "pota-" + spot.id, call: spot.activator, hz: spot.frequencyHz,
                                        detail: (spot.source == .pota ? "" : spot.sourceName + " ") + spot.reference + " " + spot.mode,
                                        age: age, source: .pota(spot)))
            }
        }
        return list.sorted { $0.hz < $1.hz }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            controls
            GeometryReader { geo in
                map(size: geo.size)
            }
            legend
        }
    }

    // MARK: Pasek ustawień

    private var controls: some View {
        FlowLayout(spacing: 10) {                     // w wąskim panelu ustawienia przechodzą do drugiego wiersza
            Picker("", selection: Binding(get: { band }, set: { pinnedBand = $0 == Bands.name(for: rig.activeFreq) ? nil : $0 })) {
                ForEach(Bands.table.map(\.name), id: \.self) { Text($0).tag($0) }
            }
            .labelsHidden()
            .frame(width: 90)
            .help(L("Pasmo bandmapy (domyślnie pasmo radia)"))
            Picker(L("Zakres"), selection: $spanKHz) {
                ForEach(Self.spans, id: \.self) { span in
                    Text(span == 0 ? L("Pasmo") : "\(span) kHz").tag(span)
                }
            }
            .frame(width: 170)
            Picker(L("Część"), selection: $segmentRaw) {
                Text(L("Całe pasmo")).tag("")
                Text("CW").tag("CW")
                Text(L("Cyfrowe")).tag("DIGI")
                Text(L("Fonia")).tag("PHONE")
            }
            .frame(width: 170)
            .help(L("Tylko wybrany odcinek planu pasma na całej skali bandmapy - spoty CW nie są ściśnięte"))
            Picker(L("Układ"), selection: $orientation) {
                Text(L("Automatyczny")).tag(BandmapOrientation.auto)
                Text(L("Poziomy")).tag(BandmapOrientation.horizontal)
                Text(L("Pionowy")).tag(BandmapOrientation.vertical)
            }
            .frame(width: 170)
            .help(L("Automatyczny: w szerokim, niskim panelu skala biegnie poziomo, w wysokim oknie - pionowo"))
            Toggle(L("Za radiem"), isOn: Binding(get: { follow }, set: { follow = $0; if $0 { manualCenter = nil } }))
                .toggleStyle(.checkbox)
                .help(L("Widok podąża za częstotliwością radia; kółko myszy przesuwa widok i wyłącza tę opcję"))
            Toggle("DX Cluster", isOn: $showCluster).toggleStyle(.checkbox)
            Toggle("POTA", isOn: $showPOTA).toggleStyle(.checkbox)
            Picker(L("Spoty z"), selection: $maxAgeMinutes) {
                Text("10 min").tag(10)
                Text("30 min").tag(30)
                Text("60 min").tag(60)
                Text("2 h").tag(120)
            }
            .frame(width: 140)
            if let hoverHz {
                Text(formatFrequency(hoverHz)).font(.system(.callout, design: .monospaced)).foregroundStyle(.secondary)
            }
        }
        .controlSize(.small)
    }

    private var legend: some View {
        HStack(spacing: 12) {
            ForEach([BandSegment.Kind.cw, .digi, .phone, .fm, .beacon, .satellite], id: \.rawValue) { kind in
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2).fill(kind.color).frame(width: 12, height: 8)
                    Text(kind.rawValue).font(.caption2).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(L("Plan pasma uproszczony (IARU R1). Kliknięcie spotu - strojenie i znak do formularza; kliknięcie skali - strojenie."))
                .font(.caption2).foregroundStyle(.secondary)
        }
    }

    // MARK: Skala i spoty

    /// Miejsce częstotliwości na skali o danej długości (wysokość mapy w układzie pionowym, szerokość w poziomym).
    private func position(_ hz: Int, _ length: CGFloat) -> CGFloat {
        let range = window
        let span = CGFloat(max(range.upperBound - range.lowerBound, 1))
        return CGFloat(hz - range.lowerBound) / span * length
    }

    private func hz(at value: CGFloat, _ length: CGFloat) -> Int {
        let range = window
        let raw = range.lowerBound + Int(Double(value / max(length, 1)) * Double(range.upperBound - range.lowerBound))
        let step = (range.upperBound - range.lowerBound) > 1_000_000 ? 5_000 : ((range.upperBound - range.lowerBound) > 200_000 ? 1_000 : 100)
        return (raw / step) * step
    }

    /// Krok podziałki: 1, 2 albo 5 × 10ⁿ Hz, kreski co najmniej co `spacing` punktów (i nie mniej niż ok. 6).
    private func tickStep(_ span: Int, _ length: CGFloat, spacing: CGFloat) -> Int {
        let target = Double(span) / Double(max(6, Int(length / spacing)))
        let exponent = pow(10, floor(log10(target)))
        for factor in [1.0, 2.0, 5.0, 10.0] where factor * exponent >= target { return Int(factor * exponent) }
        return Int(10 * exponent)
    }

    private func tickLabel(_ hz: Int, _ step: Int) -> String {
        String(format: step >= 1000 ? "%.0f" : "%.1f", Double(hz) / 1000)
    }

    private func map(size: CGSize) -> some View {
        let horizontal = orientation.isHorizontal(width: size.width, height: size.height)
        return Group {
            if horizontal { horizontalMap(size: size) } else { verticalMap(size: size) }
        }
        .frame(width: size.width, height: size.height)
        .background(Theme.well.opacity(0.25), in: RoundedRectangle(cornerRadius: 8))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            ScrollWheelCatcher(enabled: true, horizontal: horizontal) { steps in
                // kółko: przesuwanie widoku o 1/10 zakresu; w układzie poziomym w górę = w prawo (wyższe częstotliwości)
                let range = window
                let shift = steps * (range.upperBound - range.lowerBound) / 10
                manualCenter = (range.lowerBound + range.upperBound) / 2 + (horizontal ? shift : -shift)
                follow = false
            }
        )
    }

    // MARK: Układ pionowy

    private func verticalMap(size: CGSize) -> some View {
        let height = size.height
        let range = window
        let scaleX: CGFloat = 110                        // oś: częstotliwości po lewej, plan pasma, linia skali
        let all = spots
        let kept = BandmapLayout.newest(ages: all.map(\.age), capacity: max(1, Int(height / 16)))
        let placed = layout(kept.map { all[$0] }, height: height)
        return ZStack(alignment: .topLeading) {
            Canvas { context, canvasSize in
                // plan pasma - kolorowy pasek przy skali
                for segment in BandGuide.segments(for: band) where segment.high > range.lowerBound && segment.low < range.upperBound {
                    let top = position(max(segment.low, range.lowerBound), height)
                    let bottom = position(min(segment.high, range.upperBound), height)
                    let rect = CGRect(x: scaleX - 14, y: top, width: 10, height: max(bottom - top, 1))
                    context.fill(Path(rect), with: .color(segment.kind.color.opacity(0.85)))
                    if bottom - top > 26 {
                        var text = context.resolve(Text(segment.label).font(.system(size: 8, weight: .bold)))
                        text.shading = .color(segment.kind.textColor)
                        context.draw(text, at: CGPoint(x: scaleX - 26, y: (top + bottom) / 2))
                    }
                }
                // podziałka
                let span = range.upperBound - range.lowerBound
                let step = tickStep(span, height, spacing: 40)
                var tick = (range.lowerBound / step + 1) * step
                while tick < range.upperBound {
                    let ty = position(tick, height)
                    var line = Path()
                    line.move(to: CGPoint(x: scaleX - 3, y: ty))
                    line.addLine(to: CGPoint(x: scaleX + 6, y: ty))
                    context.stroke(line, with: .color(Theme.ink.opacity(0.5)), lineWidth: 1)
                    let label = tickLabel(tick, step)
                    let text = context.resolve(Text(label).font(.system(size: 10, design: .monospaced)).foregroundColor(.secondary))
                    context.draw(text, at: CGPoint(x: scaleX - 32, y: ty), anchor: .trailing)
                    tick += step
                }
                var axis = Path()
                axis.move(to: CGPoint(x: scaleX, y: 0))
                axis.addLine(to: CGPoint(x: scaleX, y: canvasSize.height))
                context.stroke(axis, with: .color(Theme.ink.opacity(0.35)), lineWidth: 1)
                // linie od skali do etykiet spotów
                for item in placed {
                    var leader = Path()
                    leader.move(to: CGPoint(x: scaleX, y: item.freqY))
                    leader.addLine(to: CGPoint(x: scaleX + 16, y: item.freqY))
                    leader.addLine(to: CGPoint(x: scaleX + 26, y: item.labelY))
                    context.stroke(leader, with: .color(item.color.opacity(0.6)), lineWidth: 1)
                }
                // częstotliwość radia
                if range.contains(rig.activeFreq) {
                    let ry = position(rig.activeFreq, height)
                    var marker = Path()
                    marker.move(to: CGPoint(x: 0, y: ry))
                    marker.addLine(to: CGPoint(x: canvasSize.width, y: ry))
                    context.stroke(marker, with: .color(rig.transmitting ? Theme.tx : Color.red.opacity(0.9)), lineWidth: 1.5)
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onEnded { value in
                rig.setFrequency(hz(at: value.location.y, height))
            })
            .onContinuousHover { phase in
                if case .active(let point) = phase { hoverHz = hz(at: point.y, height) } else { hoverHz = nil }
            }
            ForEach(placed) { item in
                spotButton(item.spot, color: item.color, showDetail: true)
                .frame(width: 300, alignment: .leading)
                .position(x: scaleX + 30 + 150, y: item.labelY)
            }
            hiddenBadge(all.count - kept.count, size: size)
        }
    }

    // MARK: Układ poziomy

    /// Skala u góry na całą szerokość, pod nią spoty w kolumnach przy swoich częstotliwościach.
    private func horizontalMap(size: CGSize) -> some View {
        let width = size.width
        let range = window
        let axisY: CGFloat = 30                          // od góry: częstotliwości, plan pasma, linia skali
        let labelsTop: CGFloat = 44
        let rowHeight: CGFloat = 16
        let columnWidth: CGFloat = 124                   // znak i częstotliwość; opis, gdy obok jest miejsce
        let rows = max(1, Int((size.height - labelsTop) / rowHeight))
        let all = spots
        let kept = BandmapLayout.newest(
            ages: all.map(\.age),
            capacity: rows * BandmapLayout.columnCount(width: width, minWidth: columnWidth))
        let placed = flags(kept.map { all[$0] }, width: width, columnWidth: columnWidth, rows: rows,
                           top: labelsTop, rowHeight: rowHeight)
        return ZStack(alignment: .topLeading) {
            Canvas { context, canvasSize in
                // plan pasma - kolorowy pasek nad skalą
                for segment in BandGuide.segments(for: band) where segment.high > range.lowerBound && segment.low < range.upperBound {
                    let left = position(max(segment.low, range.lowerBound), width)
                    let right = position(min(segment.high, range.upperBound), width)
                    let rect = CGRect(x: left, y: 16, width: max(right - left, 1), height: 10)
                    context.fill(Path(rect), with: .color(segment.kind.color.opacity(0.85)))
                    if right - left > 40 {
                        let text = context.resolve(Text(segment.label).font(.system(size: 8, weight: .bold))
                            .foregroundColor(.black.opacity(0.75)))
                        context.draw(text, at: CGPoint(x: (left + right) / 2, y: 21))
                    }
                }
                // podziałka
                let step = tickStep(range.upperBound - range.lowerBound, width, spacing: 70)
                var tick = (range.lowerBound / step + 1) * step
                while tick < range.upperBound {
                    let tx = position(tick, width)
                    var line = Path()
                    line.move(to: CGPoint(x: tx, y: axisY - 4))
                    line.addLine(to: CGPoint(x: tx, y: axisY + 3))
                    context.stroke(line, with: .color(Theme.ink.opacity(0.5)), lineWidth: 1)
                    let text = context.resolve(Text(tickLabel(tick, step)).font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary))
                    context.draw(text, at: CGPoint(x: min(max(tx, 26), width - 26), y: 8))
                    tick += step
                }
                var axis = Path()
                axis.move(to: CGPoint(x: 0, y: axisY))
                axis.addLine(to: CGPoint(x: canvasSize.width, y: axisY))
                context.stroke(axis, with: .color(Theme.ink.opacity(0.35)), lineWidth: 1)
                // linie od skali do etykiet: najpierw do dolnych, żeby górne nie były zasłonięte
                for item in placed.reversed() {
                    var leader = Path()
                    leader.move(to: CGPoint(x: item.freqX, y: axisY))
                    leader.addLine(to: CGPoint(x: item.freqX, y: axisY + 3))
                    leader.addLine(to: CGPoint(x: item.x + 1, y: labelsTop - 3))
                    leader.addLine(to: CGPoint(x: item.x + 1, y: item.y))
                    leader.addLine(to: CGPoint(x: item.x + 4, y: item.y))
                    context.stroke(leader, with: .color(item.color.opacity(0.6)), lineWidth: 1)
                }
                // częstotliwość radia
                if range.contains(rig.activeFreq) {
                    let rx = position(rig.activeFreq, width)
                    var marker = Path()
                    marker.move(to: CGPoint(x: rx, y: 0))
                    marker.addLine(to: CGPoint(x: rx, y: canvasSize.height))
                    context.stroke(marker, with: .color(rig.transmitting ? Theme.tx : Color.red.opacity(0.9)), lineWidth: 1.5)
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onEnded { value in
                rig.setFrequency(hz(at: value.location.x, width))
            })
            .onContinuousHover { phase in
                if case .active(let point) = phase { hoverHz = hz(at: point.x, width) } else { hoverHz = nil }
            }
            ForEach(placed) { item in
                spotButton(item.spot, color: item.color, showDetail: item.width >= 180)
                    .frame(width: item.width, alignment: .leading)
                    .position(x: item.x + 7 + item.width / 2, y: item.y)
            }
            hiddenBadge(all.count - kept.count, size: size)
        }
    }

    // MARK: Etykiety

    private func spotButton(_ spot: BandmapSpot, color: Color, showDetail: Bool) -> some View {
        Button { tap(spot) } label: {
            HStack(spacing: 6) {
                Text(spot.call)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(color)
                    .lineLimit(1)
                    .layoutPriority(2)
                Text(verbatim: String(format: "%.1f", Double(spot.hz) / 1000))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .layoutPriority(1)
                if showDetail {
                    Text(spot.detail)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .opacity(spot.age > 900 ? 0.55 : 1)
        }
        .buttonStyle(.plain)
        .help(spot.detail)
    }

    /// Ile starszych spotów nie zmieściło się na mapie (prawy dolny róg).
    @ViewBuilder
    private func hiddenBadge(_ count: Int, size: CGSize) -> some View {
        if count > 0 {
            Text(verbatim: "+\(count)")
                .font(.system(size: 10, weight: .semibold))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.black.opacity(0.7), in: Capsule())
                .darkSurface()
                .help(L("Tyle starszych spotów się nie zmieściło - zmniejsz zakres, wybierz część pasma albo powiększ panel"))
                .position(x: size.width - 24, y: size.height - 11)
        }
    }

    private func tap(_ spot: BandmapSpot) {
        switch spot.source {
        case .cluster(let dx): onClusterSpot(dx)
        case .pota(let park): onPOTASpot(park)
        }
    }

    // MARK: Rozmieszczenie etykiet

    private struct Placed: Identifiable {
        let spot: BandmapSpot
        let freqY: CGFloat
        var labelY: CGFloat
        let color: Color
        var id: String { spot.id }
    }

    /// Etykieta w układzie poziomym: miejsce na skali, lewa krawędź kolumny, środek wiersza.
    private struct Flag: Identifiable {
        let spot: BandmapSpot
        let freqX: CGFloat
        let x: CGFloat
        let y: CGFloat
        let width: CGFloat
        let color: Color
        var id: String { spot.id }
    }

    private func flags(_ spots: [BandmapSpot], width: CGFloat, columnWidth: CGFloat, rows: Int,
                       top: CGFloat, rowHeight: CGFloat) -> [Flag] {
        let positions = spots.map { position($0.hz, width) }
        var result: [Flag] = []
        for column in BandmapLayout.columns(positions: positions, width: width, minWidth: columnWidth, rows: rows) {
            for (row, index) in column.items.enumerated() {
                let spot = spots[index]
                result.append(Flag(spot: spot, freqX: positions[index], x: column.x,
                                   y: top + (CGFloat(row) + 0.5) * rowHeight, width: min(column.width - 10, 300),
                                   color: spot.isPOTA ? Theme.ok : Self.color(for: spot)))
            }
        }
        return result
    }

    /// Etykiety w kolejności częstotliwości, rozsunięte tak, żeby się nie nakładały (najmniej 16 pt).
    private func layout(_ spots: [BandmapSpot], height: CGFloat) -> [Placed] {
        let gap: CGFloat = 16
        var result: [Placed] = []
        for spot in spots {
            let freqY = position(spot.hz, height)
            let color = spot.isPOTA ? Theme.ok : Self.color(for: spot)
            var labelY = max(freqY, gap / 2)
            if let last = result.last, labelY - last.labelY < gap { labelY = last.labelY + gap }
            result.append(Placed(spot: spot, freqY: freqY, labelY: labelY, color: color))
        }
        // nie wychodź poza dół - przesuń od końca w górę
        var bottom = height - gap / 2
        for index in result.indices.reversed() {
            if result[index].labelY > bottom { result[index].labelY = bottom }
            bottom = result[index].labelY - gap
        }
        return result
    }

    private static func color(for spot: BandmapSpot) -> Color {
        guard case .cluster(let dx) = spot.source else { return Theme.ok }
        switch dx.mode {
        case .cw: return BandSegment.Kind.cw.textColor
        case .digi: return BandSegment.Kind.digi.textColor
        case .ssb: return BandSegment.Kind.phone.textColor
        }
    }
}
