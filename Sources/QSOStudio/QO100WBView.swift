import SwiftUI

// MARK: - Zakładka QO-100 WB (DATV)

/// Widmo transpondera WB na żywo (monitor BATC w Goonhilly), plan kanałów DATV, wykryte sygnały z prędkością
/// symbolową, strojenie MiniTiounera / WinterHilla przez UDP i zapis łączności DATV (ATV).
struct QO100WBView: View {
    @ObservedObject var station: QO100Station
    @ObservedObject private var monitor = QO100WBMonitor.shared
    @State private var signalSelection: Int?

    static let symbolRates = [33, 66, 125, 250, 333, 500, 1000, 1500]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            spectrumBox
            HStack(alignment: .top, spacing: 14) {
                selectedBox.frame(width: 330)
                tunerBox.frame(width: 360)
                VStack(alignment: .leading, spacing: 10) {
                    logBox
                    signalsBox
                }
                .frame(minWidth: 260, maxWidth: .infinity)
            }
        }
        .onAppear { monitor.attach() }
        .onDisappear { monitor.detach() }
    }

    private static func mhz(_ hz: Int, _ digits: Int = 3) -> String {
        String(format: "%.\(digits)f", Double(hz) / 1e6)
    }

    // MARK: Widmo

    private var spectrumBox: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                QO100WBSpectrum(monitor: monitor, selected: monitor.downlink) { hz, sr in
                    monitor.select(downlink: hz, symbolRate: sr, station: station)
                }
                .frame(height: 240)
                HStack(spacing: 12) {
                    Circle().fill(monitor.live ? Color.green : Color.secondary).frame(width: 8, height: 8)
                    Text(monitor.status.isEmpty ? L("Łączenie z monitorem BATC…") : monitor.status)
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    legend(color: .yellow, text: L("Beacon"))
                    legend(color: .blue, text: L("Kanały szerokie"))
                    legend(color: .teal, text: L("Kanały wąskie"))
                    Link(L("Czat WB (BATC)"), destination: URL(string: "https://eshail.batc.org.uk/wb/")!)
                        .font(.caption)
                        .help(L("Monitor i czat koordynacyjny DATV w przeglądarce - przed nadawaniem zapowiedz się na czacie"))
                }
                Text(L("Kliknięcie sygnału wybiera go (częstotliwość i prędkość symbolowa); kliknięcie w pustym miejscu - najbliższy kanał z planu pasma."))
                    .font(.caption2).foregroundStyle(.secondary)
            }
        } label: { Label(L("Transponder WB (DATV) - widmo z Goonhilly"), systemImage: "tv") }
    }

    private func legend(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2).fill(color.opacity(0.7)).frame(width: 12, height: 6)
            Text(text).font(.caption2).foregroundStyle(.secondary)
        }
    }

    // MARK: Wybrany sygnał

    private var selectedBox: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                Text(Self.mhz(monitor.downlink, 3) + " MHz")
                    .font(.system(size: 26, weight: .medium, design: .monospaced))
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 4) {
                    GridRow {
                        Text(L("Nadawanie")).foregroundStyle(.secondary)
                        Text(Self.mhz(monitor.downlink - QO100Station.translation, 3) + " MHz").monospacedDigit()
                    }
                    GridRow {
                        Text(L("Za LNB (LO {1})", String(format: "%.3f", station.rxLOMHz))).foregroundStyle(.secondary)
                        Text(Self.mhz(monitor.downlink - Int(station.rxLOMHz * 1e6) - station.rxCorrHz, 3) + " MHz")
                            .monospacedDigit()
                    }
                    GridRow {
                        Text(L("Prędkość symbolowa")).foregroundStyle(.secondary)
                        Picker("", selection: $monitor.symbolRate) {
                            ForEach(Self.symbolRates, id: \.self) { Text("\($0) kS").tag($0) }
                            if !Self.symbolRates.contains(monitor.symbolRate) {
                                Text("\(monitor.symbolRate) kS").tag(monitor.symbolRate)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 110)
                    }
                }
                .font(.callout)
                if let channel = nearestChannel {
                    Text(L("Plan pasma: {1}", channel))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Button(L("Strój tuner")) { monitor.tune(station: station) }
                    .disabled(!monitor.tunerEnabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: { Label(L("Wybrany sygnał"), systemImage: "scope") }
    }

    private var nearestChannel: String? {
        let hz = monitor.downlink
        guard let c = QO100WBMonitor.channels
            .filter({ abs($0.downlink - hz) < 60_000 })
            .min(by: { abs($0.downlink - hz) < abs($1.downlink - hz) }) else { return nil }
        let kind: String
        switch c.kind {
        case .beacon: kind = L("beacon DVB-S2")
        case .wide: kind = L("kanał szeroki")
        case .narrow: kind = L("kanał wąski")
        case .veryNarrow: kind = L("kanał bardzo wąski")
        }
        return "\(kind) \(Self.mhz(c.downlink, 2)) MHz (\(c.rates))"
    }

    // MARK: Tuner

    private var tunerBox: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                Toggle(L("Strój tuner po wybraniu sygnału"), isOn: $monitor.tunerEnabled)
                Picker(L("Program"), selection: $monitor.tunerKind) {
                    ForEach(QO100WBMonitor.TunerKind.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                HStack {
                    TextField(L("Adres"), text: $monitor.tunerHost, prompt: Text("127.0.0.1"))
                        .textFieldStyle(.roundedBorder)
                    TextField(L("Port"), value: $monitor.tunerPort, format: .number.grouping(.never))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 70)
                    if monitor.tunerKind == .minitioune {
                        Picker("", selection: $monitor.tunerSocket) {
                            Text("A").tag("A")
                            Text("B").tag("B")
                        }
                        .labelsHidden()
                        .frame(width: 60)
                        .help(L("Gniazdo LNB tunera (FPlug)"))
                    }
                }
                if !monitor.tunerMessage.isEmpty {
                    Text(monitor.tunerMessage).font(.caption).foregroundStyle(.secondary)
                }
                Text(L("Polecenie UDP jak w QO-100 WB Quick Tune: częstotliwość downlinku, prędkość symbolowa i LO z panelu konwerterów (z kalibracją). MiniTioune: włącz sterowanie UDP w pliku ini; WinterHill: port odbiornika."))
                    .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: { Label(L("Tuner DATV (MiniTiouner)"), systemImage: "dot.radiowaves.left.and.right") }
    }

    // MARK: Dziennik i lista sygnałów

    private var logBox: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 4) {
                Toggle(L("Łączności DATV przez QO-100"), isOn: $station.wbLog)
                Text(L("Zapis: MODE=ATV, PROP_MODE=SAT, SAT_NAME=QO-100; FREQ – nadawanie 2,4 GHz, FREQ_RX – wybrany sygnał 10 GHz. Wyłącza zapis łączności NB."))
                    .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: { Label(L("Dziennik"), systemImage: "book") }
    }

    private var signalsBox: some View {
        GroupBox {
            if monitor.signals.isEmpty {
                Text(monitor.live ? L("Brak sygnałów poza beaconem") : "–")
                    .font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(monitor.signals) { signal in
                        Button {
                            monitor.select(downlink: signal.downlink, symbolRate: signal.symbolRate, station: station)
                        } label: {
                            HStack {
                                Text(Self.mhz(signal.downlink, 2)).monospacedDigit().bold()
                                Text("\(signal.symbolRate) kS").monospacedDigit().frame(width: 70, alignment: .trailing)
                                if signal.isBeacon { Text(L("beacon")).foregroundStyle(.yellow) }
                                Spacer()
                                ProgressView(value: signal.level).frame(width: 60)
                            }
                            .font(.callout)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.vertical, 2)
                        .background(abs(signal.downlink - monitor.downlink) < 60_000 ? Color.accentColor.opacity(0.15) : .clear,
                                    in: RoundedRectangle(cornerRadius: 4))
                    }
                }
            }
        } label: { Label(L("Wykryte sygnały"), systemImage: "list.bullet") }
    }
}

// MARK: - Widmo WB

struct QO100WBSpectrum: View {
    @ObservedObject var monitor: QO100WBMonitor
    var selected: Int
    var onSelect: (Int, Int) -> Void

    private static let low = Double(QO100WBMonitor.spanLow)
    private static let high = Double(QO100WBMonitor.spanHigh)

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let plotH = h - 34                                         // pod spodem plan kanałów i oś MHz
            Canvas { ctx, _ in
                ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: plotH)), with: .color(Color.black.opacity(0.85)))
                // siatka co 1 MHz
                for mhz in 10491...10499 {
                    let x = Self.x(Double(mhz) * 1e6, w)
                    var line = Path(); line.move(to: CGPoint(x: x, y: 0)); line.addLine(to: CGPoint(x: x, y: plotH))
                    ctx.stroke(line, with: .color(.white.opacity(0.08)), lineWidth: 1)
                }
                // widmo
                let fft = monitor.fft
                if fft.count > 4 {
                    var trace = Path()
                    trace.move(to: CGPoint(x: 0, y: plotH))
                    for (i, v) in fft.enumerated() {
                        let x = CGFloat(i) / CGFloat(fft.count - 1) * w
                        let y = plotH - CGFloat(Double(v) / 65535) * plotH
                        trace.addLine(to: CGPoint(x: x, y: y))
                    }
                    trace.addLine(to: CGPoint(x: w, y: plotH))
                    trace.closeSubpath()
                    ctx.fill(trace, with: .linearGradient(Gradient(colors: [.red.opacity(0.75), .blue.opacity(0.55)]),
                                                         startPoint: .zero, endPoint: CGPoint(x: 0, y: plotH)))
                    ctx.stroke(trace, with: .color(.green.opacity(0.9)), lineWidth: 1)
                }
                // wybrany sygnał
                let sx = Self.x(Double(selected), w)
                let bw = Double(monitor.symbolRate) * 1.25 * 1000 / (Self.high - Self.low) * w
                ctx.fill(Path(CGRect(x: sx - max(2, bw) / 2, y: 0, width: max(2, bw), height: plotH)),
                         with: .color(.accentColor.opacity(0.25)))
                var mark = Path(); mark.move(to: CGPoint(x: sx, y: 0)); mark.addLine(to: CGPoint(x: sx, y: plotH))
                ctx.stroke(mark, with: .color(.accentColor), lineWidth: 1.5)
                // opisy wykrytych sygnałów
                for s in monitor.signals {
                    let x = Self.x(Double(s.downlink), w)
                    let y = plotH - CGFloat(0.2 + s.level * 0.8) * plotH * 0.8 - 30
                    let text = Text("\(String(format: "%.2f", Double(s.downlink) / 1e6))\n\(s.symbolRate) kS")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white)
                    ctx.draw(text, at: CGPoint(x: min(max(x, 32), w - 32), y: max(14, y)))
                }
                // plan kanałów
                let rowY: [QO100WBMonitor.Channel.Kind: CGFloat] = [.beacon: plotH + 2, .wide: plotH + 2,
                                                                    .narrow: plotH + 9, .veryNarrow: plotH + 16]
                for c in QO100WBMonitor.channels {
                    let x = Self.x(Double(c.downlink), w)
                    let color: Color
                    let width: Double
                    switch c.kind {
                    case .beacon: color = .yellow; width = 1500
                    case .wide: color = .blue; width = 1500
                    case .narrow: color = .teal; width = 333
                    case .veryNarrow: color = .teal.opacity(0.5); width = 125
                    }
                    let px = width * 1.25 * 1000 / (Self.high - Self.low) * w
                    ctx.fill(Path(roundedRect: CGRect(x: x - px / 2 + 0.5, y: rowY[c.kind] ?? plotH, width: max(2, px - 1), height: 5),
                                  cornerRadius: 1.5), with: .color(color.opacity(0.7)))
                }
                // oś MHz
                for mhz in 10491...10499 {
                    let x = Self.x(Double(mhz) * 1e6, w)
                    ctx.draw(Text("\(mhz)").font(.system(size: 9, design: .monospaced)).foregroundColor(.secondary),
                             at: CGPoint(x: x, y: h - 6))
                }
            }
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { value in pick(at: value.location.x, width: w) })
        }
    }

    static func x(_ hz: Double, _ w: CGFloat) -> CGFloat { CGFloat((hz - low) / (high - low)) * w }

    /// Klik: wykryty sygnał pod kursorem, a jeśli go nie ma - najbliższy kanał z planu pasma.
    private func pick(at x: CGFloat, width w: CGFloat) {
        let fraction = Double(x / w)
        if let s = monitor.signals.first(where: { fraction >= $0.startFraction - 0.004 && fraction <= $0.endFraction + 0.004 }) {
            onSelect(s.downlink, s.symbolRate)
            return
        }
        let hz = Self.low + fraction * (Self.high - Self.low)
        let candidates = QO100WBMonitor.channels.filter { $0.kind != .veryNarrow || monitor.symbolRate <= 125 }
        if let c = candidates.min(by: { abs(Double($0.downlink) - hz) < abs(Double($1.downlink) - hz) }) {
            let sr = c.kind == .beacon ? 1500 : (c.kind == .wide ? max(1000, monitor.symbolRate)
                                                  : (c.kind == .narrow ? min(max(250, monitor.symbolRate), 500) : min(monitor.symbolRate, 125)))
            onSelect(c.downlink, sr)
        }
    }
}
